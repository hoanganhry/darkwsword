#import "DSGame.h"
#import "DSMemoryIOS.h"

#include <cstdio>
#include <memory>
#include <string>
#include <vector>

#include "ds_aim.h"
#include "ds_chain.h"
#include "ds_entities.h"
#include "ds_memory.h"
#include "ds_math.h"

using ds::AimConfig;
using ds::AimResult;
using ds::Config;
using ds::Entity;
using ds::EntityLayout;
using ds::EntityReader;
using ds::Mat4;
using ds::Memory;
using ds::Vec2;
using ds::Vec3;

@implementation DSDrawEntity
@end

// ---------------------------------------------------------------------------
@implementation DSGameEngine {
    std::unique_ptr<Config> _cfg;
    __strong DSMemoryIOS *_mem;
    std::unique_ptr<ds::MachMemory> _memory;
    std::unique_ptr<EntityReader> _reader;
    std::unique_ptr<ds::Aimbot> _aimbot;

    uint64_t _moduleBase;
    uint64_t _listAddr;
    Mat4 _view, _proj, _vp;
    Vec3 _camPos, _camForward;
    BOOL _cameraOk;
    float _accum;
    NSMutableArray<DSDrawEntity *> *_mutableDrawables;
    AimResult _aimResult;
    NSString *_status;
}
@synthesize hasAim = _hasAim;
@synthesize aimScreen = _aimScreen;
@synthesize aimDeltaYaw = _aimDeltaYaw;
@synthesize aimDeltaPitch = _aimDeltaPitch;

+ (instancetype)shared {
    static DSGameEngine *inst;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [DSGameEngine new]; });
    return inst;
}

- (NSArray<DSDrawEntity *> *)drawables {
    return _mutableDrawables;
}

- (instancetype)init {
    if ((self = [super init])) {
        _mutableDrawables = [NSMutableArray array];
        _aimbot = std::make_unique<ds::Aimbot>();
        _cfg = std::make_unique<Config>();
        _status = @"chua attach";
        _espEnabled = YES;
        _aimEnabled = NO;
        _showLine = YES;
        _showName = YES;
        _showHp = YES;
        _showDistance = YES;
        _skipDead = YES;
        _teamCheck = YES;
        _localTeam = -1;
        _aimFov = 10.f;
        _aimSmooth = 5.f;
        _aimMaxDist = 300.f;
        _aimPrediction = 0.f;
        _silentAim = NO;
    }
    return self;
}

// ------------------------------------------------------------------ config
- (NSString *)configPath {
    // 1) app mode: sandbox cua chinh app (Documents, hien trong Files app)
    // 2) tweak mode: /var/jb (rootless) hoac /var/mobile (roothide/legacy)
    NSString *docs = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents"];
    NSArray *dirs = @[
        docs,
        @"/var/jb/var/mobile/Library/Preferences/DarkSword",
        @"/var/mobile/Library/Preferences/DarkSword"
    ];
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *d in dirs) {
        NSString *p = [d stringByAppendingPathComponent:@"darksword.cfg"];
        if ([fm fileExistsAtPath:p]) return p;
    }
    for (NSString *d in dirs) {
        if ([fm fileExistsAtPath:d] && [fm isWritableFileAtPath:d]) {
            return [d stringByAppendingPathComponent:@"darksword.cfg"];
        }
    }
    return [docs stringByAppendingPathComponent:@"darksword.cfg"];
}

- (void)loadConfigFromDisk {
    NSString *path = [self configPath];
    if (!_cfg->load(path.UTF8String ?: "")) {
        // fallback: config nam canh bundle
        NSString *b = [[NSBundle mainBundle] pathForResource:@"darksword" ofType:@"cfg"];
        if (b) _cfg->load(b.UTF8String);
    }
    if (_memory) {
        EntityLayout l = EntityLayout::fromConfig(*_cfg);
        _reader = std::make_unique<EntityReader>(*_memory, l);
    }

    _espEnabled = _cfg->b("esp.enabled", _espEnabled);
    _aimEnabled = _cfg->b("aim.enabled", _aimEnabled);
    _showLine = _cfg->b("esp.line", _showLine);
    _showName = _cfg->b("esp.name", _showName);
    _showHp = _cfg->b("esp.hp", _showHp);
    _showDistance = _cfg->b("esp.distance", _showDistance);
    _skipDead = _cfg->b("esp.skip_dead", _skipDead);
    _teamCheck = _cfg->b("esp.team_check", _teamCheck);
    _localTeam = _cfg->i("esp.local_team", _localTeam);
    _aimFov = _cfg->f("aim.fov", _aimFov);
    _aimSmooth = _cfg->f("aim.smooth", _aimSmooth);
    _aimMaxDist = _cfg->f("aim.max_dist", _aimMaxDist);
    _aimPrediction = _cfg->f("aim.prediction", _aimPrediction);
    _silentAim = _cfg->b("aim.silent", _silentAim);
}

- (void)saveConfigToDisk {
    NSString *path = [self configPath];
    [[NSFileManager defaultManager] createDirectoryAtPath:[path stringByDeletingLastPathComponent]
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    // Nap lai file dang co de khong lam mat cac key khong thuoc UI
    // ([layout] / [camera] / cac chain) - ban cu ghi de lam mat offset.
    ds::Config merged;
    if (!merged.load(path.UTF8String ?: "")) {
        NSString *b = [[NSBundle mainBundle] pathForResource:@"darksword" ofType:@"cfg"];
        if (b) merged.load(b.UTF8String);
    }
    if (!merged.has("game.pid_name") && _cfg->has("game.pid_name")) {
        // file moi tinh: chep toan bo config dang dung
        merged = *_cfg;
    }

    auto setI = [&merged](const char *k, int v) { merged.set(k, std::to_string(v)); };
    auto setF = [&merged](const char *k, float v) {
        char buf[32];
        snprintf(buf, sizeof(buf), "%.4g", v);
        merged.set(k, buf);
    };

    setI("esp.enabled", _espEnabled);
    setI("esp.line", _showLine);
    setI("esp.name", _showName);
    setI("esp.hp", _showHp);
    setI("esp.distance", _showDistance);
    setI("esp.skip_dead", _skipDead);
    setI("esp.team_check", _teamCheck);
    setI("esp.local_team", _localTeam);

    setI("aim.enabled", _aimEnabled);
    setF("aim.fov", _aimFov);
    setF("aim.smooth", _aimSmooth);
    setF("aim.max_dist", _aimMaxDist);
    setF("aim.prediction", _aimPrediction);
    setI("aim.silent", _silentAim);

    std::string out = "# DarkSword - tu sinh tu menu, sua tay duoc\n\n" + merged.serialize();
    NSString *text = [NSString stringWithUTF8String:out.c_str()];
    NSError *err = nil;
    if (![text writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:&err]) {
        _status = [NSString stringWithFormat:@"loi luu config: %@", err.localizedDescription];
        return;
    }
    *_cfg = merged;
}

// ------------------------------------------------------------------ attach
- (BOOL)attached { return _memory && _mem && _mem.attached; }
- (NSString *)statusText { return _status; }

- (BOOL)attach {
    if ([self attached]) return YES;
    NSString *procName = [NSString stringWithUTF8String:_cfg->str("game.pid_name", "COW").c_str()];
    NSString *bundle = [NSString stringWithUTF8String:_cfg->str("game.bundle_id", "").c_str()];

    pid_t pid = -1;
    if (bundle.length) pid = DSFindPidByBundleId(bundle);
    if (pid <= 0) pid = DSFindPidByName(procName);
    if (pid <= 0) {
        _status = [NSString stringWithFormat:@"khong thay process %@", procName];
        return NO;
    }
    _mem = [DSMemoryIOS attachToPid:pid];
    if (!_mem || !_mem.attached) {
        // khong co task port: van cho phep chay neu da dang ky kernel rw
        _status = @"khong lay duoc task port (xem docs: kernel rw)";
    }
    _memory = std::make_unique<ds::MachMemory>(_mem);

    NSString *mod = [NSString stringWithUTF8String:_cfg->str("game.module", "UnityFramework").c_str()];
    _moduleBase = _memory->moduleBase(mod.UTF8String);
    if (!_moduleBase) {
        _status = [NSString stringWithFormat:@"khong tim thay module %@", mod];
        return NO;
    }
    EntityLayout l = EntityLayout::fromConfig(*_cfg);
    _reader = std::make_unique<EntityReader>(*_memory, l);
    _status = [NSString stringWithFormat:@"attach %d | %@ @ 0x%llx", pid, mod, _moduleBase];
    return YES;
}

// ------------------------------------------------------------------ camera
- (BOOL)updateCamera {
    ds::ChainContext ctx;
    ctx.mem = _memory.get();
    ctx.moduleBase = _moduleBase;

    std::string vpChain = _cfg->str("camera.vp_chain", "");
    if (!vpChain.empty()) {
        uint64_t a = ds::resolveChain(vpChain, ctx);
        if (a && _memory->read(a, _vp.m, sizeof(_vp.m)) && _vp.sane()) {
            _cameraOk = YES;
            return YES;
        }
    }
    std::string vChain = _cfg->str("camera.view_chain", "");
    std::string pChain = _cfg->str("camera.proj_chain", "");
    if (!vChain.empty() && !pChain.empty()) {
        uint64_t va = ds::resolveChain(vChain, ctx);
        uint64_t pa = ds::resolveChain(pChain, ctx);
        if (va && pa && _memory->read(va, _view.m, sizeof(_view.m)) &&
            _memory->read(pa, _proj.m, sizeof(_proj.m)) && _view.sane() && _proj.sane()) {
            _vp = Mat4::multiply(_proj, _view);
            _cameraOk = _vp.sane();
            return _cameraOk;
        }
    }
    _cameraOk = NO;
    return NO;
}

- (void)updateCameraPosition {
    ds::ChainContext ctx;
    ctx.mem = _memory.get();
    ctx.moduleBase = _moduleBase;
    std::string posChain = _cfg->str("camera.pos_chain", "");
    if (!posChain.empty()) {
        uint64_t a = ds::resolveChain(posChain, ctx);
        if (a) {
            Vec3 p = ds::readVec3(*_memory, a);
            if (p.valid()) _camPos = p;
        }
    }
    // forward lay tu view matrix: hang 3 cua ma tran xoay = -forward
    Vec3 f{-_view.m[2], -_view.m[6], -_view.m[10]};
    if (f.len() > 0.1f) _camForward = f.normalized();
}

// ------------------------------------------------------------------ loop
- (void)tickWithDelta:(float)dt screenSize:(CGSize)size {
    if (!_memory) {
        if (![self attach]) return;
        [self loadConfigFromDisk];
    }
    if (!_memory) return;

    ds::ChainContext ctx;
    ctx.mem = _memory.get();
    ctx.moduleBase = _moduleBase;

    BOOL camOk = [self updateCamera];
    [self updateCameraPosition];

    std::vector<uint64_t> addrs;
    std::string listChain = _cfg->str("game.list_chain", "");
    if (!listChain.empty() && _reader) {
        addrs = _reader->collectFromListChain(listChain, ctx, (size_t)_cfg->i("game.max_entities", 256));
    }

    std::vector<Entity> ents;
    if (_reader && !addrs.empty()) {
        ents = _reader->readAll(addrs, _camPos, _skipDead, true);
    }

    [_mutableDrawables removeAllObjects];
    float W = (float)size.width, H = (float)size.height;

    for (const auto &e : ents) {
        if (_teamCheck && _localTeam >= 0 && e.team == _localTeam) continue;
        DSDrawEntity *de = [DSDrawEntity new];
        de.hp = e.hp_pct;
        de.dead = e.dead;
        de.distance = e.dist;
        de.name = e.name.empty() ? @"" : [NSString stringWithUTF8String:e.name.c_str()];
        if (camOk) {
            ds::EspBox b;
            if (ds::computeBox(_vp, e.head, e.pos, W, H, b)) {
                de.box = CGRectMake(b.top.x, b.top.y, b.w, b.h);
                Vec2 hs, fs;
                ds::worldToScreen(_vp, e.head, W, H, hs);
                ds::worldToScreen(_vp, e.pos, W, H, fs);
                de.headPoint = CGPointMake(hs.x, hs.y);
                de.footPoint = CGPointMake(fs.x, fs.y);
            } else {
                de.box = CGRectZero;
            }
        } else {
            de.box = CGRectZero;
        }
        [_mutableDrawables addObject:de];
    }

    // ---- aim ----
    AimConfig ac;
    ac.fov = _aimFov;
    ac.smooth = _aimSmooth;
    ac.max_dist = _aimMaxDist;
    ac.prediction = _aimPrediction;
    ac.silent = _silentAim;
    ac.humanize = _cfg->b("aim.humanize", true);
    ac.humanize_amount = _cfg->f("aim.humanize_amount", 0.35f);
    ac.bullet_speed = _cfg->f("aim.bullet_speed", 900.f);

    _aimResult = AimResult{};
    if (_aimEnabled && camOk && !ents.empty()) {
        Vec2 cross{W * 0.5f, H * 0.5f};
        if (_cfg->has("aim.crosshair_x")) cross.x = _cfg->f("aim.crosshair_x", cross.x);
        if (_cfg->has("aim.crosshair_y")) cross.y = _cfg->f("aim.crosshair_y", cross.y);
        _aimResult = _aimbot->solve(ents, _camPos, _camForward, cross, ac, dt, W, H, &_vp);
        if (_aimResult.active && _aimResult.target) {
            for (DSDrawEntity *d in _mutableDrawables) {
                (void)d;
            }
        }
        if (_silentAim) [self applySilentAim:_aimResult ctx:ctx];
    }
    _hasAim = _aimResult.active;
    _aimScreen = CGPointMake(_aimResult.screen.x, _aimResult.screen.y);
    _aimDeltaYaw = _aimResult.d_yaw;
    _aimDeltaPitch = _aimResult.d_pitch;
}

// silent aim: ghi thang goc ngam vao memory game (chi khi ban biet chain toi goc)
- (void)applySilentAim:(const AimResult &)r ctx:(ds::ChainContext &)ctx {
    std::string yawChain = _cfg->str("aim.yaw_chain", "");
    std::string pitchChain = _cfg->str("aim.pitch_chain", "");
    if (yawChain.empty() || pitchChain.empty()) return;
    uint64_t ya = ds::resolveChain(yawChain, ctx);
    uint64_t pa = ds::resolveChain(pitchChain, ctx);
    if (!ya || !pa) return;
    float yaw = _memory->rdF(ya);
    float pitch = _memory->rdF(pa);
    _memory->wr<float>(ya, ds::normalizeAngle(yaw + r.d_yaw));
    _memory->wr<float>(pa, pitch - r.d_pitch);
}

@end

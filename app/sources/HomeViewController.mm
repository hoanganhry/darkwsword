#import "HomeViewController.h"
#import "HUDHelper.h"
#import "rootless.h"
#import "pid.h"
#import "ESPPrefs.h"
#import "esp.h"
#import "GameOffsets.h"
#import "roothide/varCleanController.h"
#import "AppSections.h"
#import "HubHomeView.h"
#import "MDTheme.h"
#import "../KernelBoot.h"
#import "oxorany/oxorany.h"

#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#import <sys/sysctl.h>
#import <sys/syscall.h>
#import <sys/socket.h>
#import <sys/stat.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/getsect.h>
#import <objc/runtime.h>
#import <unistd.h>

#ifndef oxorany_pchar
  #define oxorany_pchar(s) ((const char *)oxorany(s))
#endif

#define OXR(s)         [NSString stringWithUTF8String:oxorany_pchar(s)]
#define CAT2(a,b)      [NSString stringWithFormat:OXR("%@%@"),    (a),(b)]

#pragma mark - Security / Anti-Debug

static void  HardenAntiDebug(void);
static BOOL  IsBeingTraced(void);
static BOOL  ReparentedByDebugger(void);
static BOOL  DyldHasHookFramework(void);
static BOOL  FridaGadgetActive(void);
static BOOL  JailbreakPathPresent(void);
static void  CanaryCapture(void);
static BOOL  CanarySwizzled(void);
static NSData *ComputeTextSectionSHA256(void);

typedef int (*ptrace_t)(int, pid_t, caddr_t, int);
#define PT_DENY_ATTACH 31

static void HardenAntiDebug(void) {
    char name[8] = { 'p','t','r','a','c','e', 0, 0 };
    void *h = dlopen(NULL, RTLD_NOW);
    if (h) {
        ptrace_t pt = (ptrace_t)dlsym(h, name);
        if (pt) pt(PT_DENY_ATTACH, 0, 0, 0);
    }
    syscall(26, PT_DENY_ATTACH, 0, 0, 0);
}

static BOOL IsBeingTraced(void) {
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid() };
    struct kinfo_proc info; size_t sz = sizeof(info);
    memset(&info, 0, sz);
    if (sysctl(mib, 4, &info, &sz, NULL, 0) != 0) return NO;
    return (info.kp_proc.p_flag & P_TRACED) != 0;
}

static BOOL ReparentedByDebugger(void) {
    pid_t pp = getppid();
    return (pp != 1);
}

static BOOL DyldHasHookFramework(void) {
    static const char *kNeedles[] = {
        "MobileSubstrate", "SubstrateLoader.dylib", "Substitute",
        "libhooker", "frida", "FridaGadget", "cycript", "RevealServer",
        "SSLKillSwitch", "Liberty", "Choicy", "FlyJB", "Shadow",
    };
    uint32_t n = _dyld_image_count();
    for (uint32_t i = 0; i < n; i++) {
        const char *p = _dyld_get_image_name(i);
        if (!p) continue;
        for (size_t j = 0; j < sizeof(kNeedles)/sizeof(kNeedles[0]); j++) {
            if (strcasestr(p, kNeedles[j])) return YES;
        }
    }
    return NO;
}

static BOOL JailbreakPathPresent(void) {
    static const char *kPaths[] = {
        "/Applications/Cydia.app", "/Applications/Sileo.app", "/Applications/Zebra.app",
        "/var/lib/apt", "/etc/apt", "/usr/sbin/sshd", "/bin/bash", "/usr/bin/ssh",
        "/private/var/lib/apt", "/Library/MobileSubstrate/MobileSubstrate.dylib",
        "/usr/libexec/cydia/firmware.sh", "/var/jb",
    };
    struct stat st;
    for (size_t i = 0; i < sizeof(kPaths)/sizeof(kPaths[0]); i++) {
        if (stat(kPaths[i], &st) == 0) return YES;
    }
    return NO;
}

static BOOL HookTcpProbeOpen(uint16_t port) {
    int s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0) return NO;
    struct sockaddr_in a; memset(&a, 0, sizeof(a));
    a.sin_family = AF_INET; a.sin_port = htons(port);
    inet_pton(AF_INET, "127.0.0.1", &a.sin_addr);
    struct timeval tv = { .tv_sec = 0, .tv_usec = 200000 };
    setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
    int r = connect(s, (struct sockaddr *)&a, sizeof(a));
    close(s);
    return r == 0;
}
static BOOL FridaGadgetActive(void) {
    return HookTcpProbeOpen(27042) || HookTcpProbeOpen(27043);
}

static IMP gCanaryIMP = NULL;
static void CanaryCapture(void) {
    Method m = class_getInstanceMethod([NSObject class],
                NSSelectorFromString(OXR("description")));
    if (m) gCanaryIMP = method_getImplementation(m);
}
static BOOL CanarySwizzled(void) {
    if (!gCanaryIMP) return NO;
    Method m = class_getInstanceMethod([NSObject class],
                NSSelectorFromString(OXR("description")));
    if (!m) return YES;
    return method_getImplementation(m) != gCanaryIMP;
}

static NSData *ComputeTextSectionSHA256(void) {
#if defined(__LP64__)
    const struct mach_header_64 *h = (const struct mach_header_64 *)_dyld_get_image_header(0);
    unsigned long size = 0;
    uint8_t *p = getsectiondata((const struct mach_header_64 *)h, "__TEXT", "__text", &size);
#else
    const struct mach_header *h = _dyld_get_image_header(0);
    unsigned long size = 0;
    uint8_t *p = getsectiondata(h, "__TEXT", "__text", &size);
#endif
    if (!p || size == 0) return nil;
    uint8_t out[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(p, (CC_LONG)size, out);
    return [NSData dataWithBytes:out length:CC_SHA256_DIGEST_LENGTH];
}

#pragma mark - Keychain

@interface KC : NSObject
+ (BOOL)set:(NSData *)d forKey:(NSString *)k;
+ (NSData *)get:(NSString *)k;
+ (BOOL)del:(NSString *)k;
@end

@implementation KC
+ (NSDictionary *)q:(NSString *)k {
    return @{
        (__bridge id)kSecClass:          (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService:    OXR("vntool.vault.v3"),
        (__bridge id)kSecAttrAccount:    k,
        (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    };
}
+ (BOOL)set:(NSData *)d forKey:(NSString *)k {
    NSMutableDictionary *q = [[self q:k] mutableCopy];
    SecItemDelete((__bridge CFDictionaryRef)q);
    q[(__bridge id)kSecValueData] = d;
    return SecItemAdd((__bridge CFDictionaryRef)q, NULL) == errSecSuccess;
}
+ (NSData *)get:(NSString *)k {
    NSMutableDictionary *q = [[self q:k] mutableCopy];
    q[(__bridge id)kSecReturnData] = @YES;
    q[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef out = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &out) != errSecSuccess) return nil;
    return (__bridge_transfer NSData *)out;
}
+ (BOOL)del:(NSString *)k {
    return SecItemDelete((__bridge CFDictionaryRef)[self q:k]) == errSecSuccess;
}
@end

static NSString *KC_BASELINE(void)     { return CAT2(OXR("VN_INTG_"), OXR("V3")); }

static void RuntimeHardenOrDie(void) {
    HardenAntiDebug();
    CanaryCapture();

    if (IsBeingTraced())        exit(0);
    if (ReparentedByDebugger()) exit(0);
    if (DyldHasHookFramework()) exit(0);
    if (FridaGadgetActive())    exit(0);
    (void)JailbreakPathPresent();

    NSData *cur = ComputeTextSectionSHA256();
    if (cur) {
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        if (![defaults boolForKey:@"AppHasRunBefore"]) {
            [KC del:KC_BASELINE()];
            [defaults setBool:YES forKey:@"AppHasRunBefore"];
            [defaults synchronize];
        }
        NSData *stored = [KC get:KC_BASELINE()];
        // App updates legitimately change the text section. Refresh the local
        // baseline instead of treating a new build as tampering and exiting.
        if (![stored isEqualToData:cur]) {
            [KC set:cur forKey:KC_BASELINE()];
        }
    }
}

@interface HomeViewController ()
@property (nonatomic, strong) HubHomeView *dashboard;
@property (nonatomic, strong) UIButton *startButton;
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic, assign) NSInteger gameMissingStreak;
@property (nonatomic, assign) CFTimeInterval pendingHubEnableUntil;
@property (nonatomic, assign) NSInteger hudRequestSerial;

@property (nonatomic, assign) BOOL unlocked;
- (void)stopHubAndDisableFeaturesWithActivity:(NSString *)activity;
@end

@implementation HomeViewController

- (UIStatusBarStyle)preferredStatusBarStyle {
    return MDThemeIsLight() ? UIStatusBarStyleDarkContent : UIStatusBarStyleLightContent;
}

- (void)loadView {
    _dashboard = [[HubHomeView alloc] initWithFrame:CGRectZero];
    self.view = _dashboard;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    RuntimeHardenOrDie();
    [KC del:CAT2(OXR("VN_LIC_"), OXR("V3"))];

    GameTargetSetSelectedId(@"ff");

    self.title = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleDisplayName"] ?: @"Tu be bong";
    _startButton = _dashboard.hubButton;
    [_startButton addTarget:self action:@selector(startButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_dashboard.resetButton addTarget:self action:@selector(killAllTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_dashboard.openGameButton addTarget:self action:@selector(openGameTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_dashboard appendActivity:@"Đã mở Trang chủ."];

    _gameMissingStreak = 0;
    _pendingHubEnableUntil = 0;
    _hudRequestSerial = 0;
    _unlocked = YES;

    GameOffsetsReload();
    [self refreshHUDState];
    [self startPollingGameState];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme)
                                                 name:MDThemeDidChangeNotification object:nil];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(appBecameActive)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];
    [self schedulePeriodicHardenCheck];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
    [self applyTheme];
}

- (void)applyTheme {
    [_dashboard applyTheme];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_pollTimer invalidate];
    _pollTimer = nil;
}

- (void)schedulePeriodicHardenCheck {
    __weak __typeof(self) ws = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(30*NSEC_PER_SEC)),
        dispatch_get_global_queue(QOS_CLASS_BACKGROUND, 0), ^{
        __typeof(self) ss = ws; if (!ss) return;
        if (IsBeingTraced() || DyldHasHookFramework() || FridaGadgetActive() || CanarySwizzled()) {
            dispatch_async(dispatch_get_main_queue(), ^{ exit(0); });
            return;
        }
        [ss schedulePeriodicHardenCheck];
    });
}

- (void)appBecameActive {
    if (IsBeingTraced() || DyldHasHookFramework() || FridaGadgetActive() || CanarySwizzled()) exit(0);
    if (!_unlocked) return;
    GameOffsetsReload();
    [self applyTheme];
    [self refreshHUDState];
}

#pragma mark - HUD / game

- (BOOL)isGameRunning {
    return GameTargetIsRunning();
}

- (void)startPollingGameState {
    __weak __typeof(self) weakSelf = self;
    [_pollTimer invalidate];
    _pollTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                   repeats:YES
                                                     block:^(NSTimer *timer) {
        __typeof(self) ss = weakSelf;
        if (!ss || !ss.unlocked) return;
        [ss refreshHUDState];
    }];
}

- (void)startButtonTapped:(UIButton *)sender {
    (void)sender;
    if (!_unlocked) return;
    BOOL hubOn = kernelBootHubActive() || IsHUDEnabled();
    [_dashboard appendActivity:hubOn ? @"Đã chọn Tắt Hub." : @"Đã chọn Bật Hub."];
    if (hubOn) {
        [self stopHubAndDisableFeaturesWithActivity:nil];
        return;
    }

    NSInteger requestSerial = ++_hudRequestSerial;
    _startButton.enabled = NO;
    [self startHUDForRequest:requestSerial];
}

- (void)startHUDForRequest:(NSInteger)requestSerial {
    _pendingHubEnableUntil = CACurrentMediaTime() + 2.5;
    GameOffsetsReload();
    BOOL autoClean = ESPPrefsBool(@"AutoVarCleanBeforeHUD", NO);
    if (!autoClean) {
        kernelBootStart();
        self.startButton.enabled = YES;
        [self refreshHUDState];
        return;
    }

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        [[varCleanController sharedInstance] runVarCleanNowWithCompletion:^(BOOL authorized) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (requestSerial != self.hudRequestSerial || !authorized) {
                    self.pendingHubEnableUntil = 0;
                    [self refreshHUDState];
                    return;
                }
                // kernelBootStart owns the ESP host; spawning the legacy HUD
                // helper here would run a second, independent kernel exploit.
                kernelBootStart();
                self.startButton.enabled = YES;
                [self refreshHUDState];
            });
        }];
    });
}

- (void)killAllTapped:(id)sender {
    (void)sender;
    [self stopHubAndDisableFeaturesWithActivity:@"Đã chọn Tắt hết."];
}

- (void)stopHubAndDisableFeaturesWithActivity:(NSString *)activity {
    ++_hudRequestSerial;
    _pendingHubEnableUntil = 0;
    SetHUDEnabled(NO);

    // Clear persisted feature switches too, so disabled options cannot resume
    // when the ESP host starts again.
    NSArray<NSString *> *activeFeatures = @[
        @"Aimbot", @"AimAssist", @"AimSilent", @"AimRage", @"AimLegit", @"Aim360",
        @"AimBehindWall", @"EnableESP", @"EnableESP2", @"Box", @"Bone", @"Health",
        @"Name", @"Distance", @"Line", @"EspBot", @"Weapon", @"Count",
        @"Alert360", @"AlertNum", @"ShowFovCircle", @"Speed", @"SpeedX50",
        @"Norecoil", @"FastReload", @"CamPC", @"SetName"
    ];
    for (NSString *key in activeFeatures) ESPPrefsSetBoolAllLayoutsLive(key, NO);
    ESPForceSyncFromPrefs();
    ESPPrefsSync();
    kernelBootStop();

    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:HubOptionsDidResetNotification object:nil];
        if (activity.length) [self.dashboard appendActivity:activity];
        [self refreshHUDState];
    });
}
- (void)openGameTapped:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"vn.vng.freefireth://"];
    UIApplication *app = [UIApplication sharedApplication];
    if ([app canOpenURL:url]) {
        [app openURL:url options:@{} completionHandler:nil];
        return;
    }
    NSArray<NSString *> *fallbacks = @[ @"freefireth://", @"freefire://" ];
    for (NSString *scheme in fallbacks) {
        NSURL *u = [NSURL URLWithString:scheme];
        if ([app canOpenURL:u]) {
            [app openURL:u options:@{} completionHandler:nil];
            return;
        }
    }
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"Không mở được game"
                                            message:@"Hãy mở Free Fire thủ công, rồi quay lại nhấn Bật Hub."
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)refreshHUDState {
    if (!self.isViewLoaded) return;
    if (!_unlocked) return;
    GameOffsetsReload();

    BOOL gameIsRunning = [self isGameRunning];
    BOOL hubIsEnabled = kernelBootHubActive() || IsHUDEnabled();
    _gameMissingStreak = gameIsRunning ? 0 : _gameMissingStreak + 1;
    BOOL gameIsAvailable = gameIsRunning || _gameMissingStreak < 8;

    [_dashboard showGameRunning:gameIsRunning];
    _startButton.enabled = YES;
    if (!gameIsAvailable || hubIsEnabled) _pendingHubEnableUntil = 0;

    HubDisplayState state = HubDisplayStateOff;
    if (hubIsEnabled) {
        state = HubDisplayStateOn;
    } else if (CACurrentMediaTime() < _pendingHubEnableUntil) {
        state = HubDisplayStateStarting;
    }
    [_dashboard showHubState:state];
}

@end

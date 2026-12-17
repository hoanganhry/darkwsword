#import "HomeViewController.h"
#import "HUDHelper.h"
#import "rootless.h"
#import "pid.h"
#import "ESPPrefs.h"
#import "esp.h"
#import "GameOffsets.h"
#import "roothide/varCleanController.h"
#import "AppSettingsViewController.h"
#import "../KernelBoot.h"
#import "oxorany/oxorany.h"

#import <QuartzCore/QuartzCore.h>
#import <SafariServices/SafariServices.h>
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

static const CGFloat kMenuButtonSize = 56.0f;

#pragma mark - VN TOOL iOS light theme

static UIColor *VNBg(void)       { return [UIColor colorWithRed:0.949 green:0.949 blue:0.969 alpha:1.0]; }
static UIColor *VNCard(void)     { return [UIColor whiteColor]; }
static UIColor *VNPanel2(void)   { return [UIColor colorWithWhite:0.90 alpha:1.0]; }
static UIColor *VNLine(void)     { return [UIColor colorWithWhite:0.85 alpha:1.0]; }
static UIColor *VNText(void)     { return [UIColor blackColor]; }
static UIColor *VNMuted(void)    { return [UIColor colorWithWhite:0.42 alpha:1.0]; }
static UIColor *VNAccent(void)   { return [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:1.0]; }
static UIColor *VNAccentDim(void){ return [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:0.5]; }
static UIColor *VNBlue(void)     { return VNAccent(); }
static UIColor *VNOrange(void)   { return VNAccent(); }
static UIColor *VNRed(void)      { return [UIColor colorWithRed:1.0 green:0.23 blue:0.19 alpha:1.0]; }

static UIView *VNMakeCard(void) {
    UIView *v = [[UIView alloc] init];
    v.backgroundColor = VNCard();
    v.layer.cornerRadius = 12.0f;
    v.layer.borderWidth = 0.0f;
    v.clipsToBounds = YES;
    return v;
}

static UIFont *VNFont(CGFloat size, UIFontWeight weight) {
    return [UIFont systemFontOfSize:size weight:weight];
}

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

static NSString *UD_LANG(void)         { return CAT2(OXR("vntool_"), OXR("lang")); }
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
        if (!stored) {
            [KC set:cur forKey:KC_BASELINE()];
        } else if (![stored isEqualToData:cur]) {
            exit(0);
        }
    }
}

#pragma mark - HomeViewController

@interface HomeViewController ()
// UI
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIView *contentView;
@property (nonatomic, strong) UIButton *settingsBtn;

@property (nonatomic, strong) UIView *controlCard;
@property (nonatomic, strong) UIImageView *controlIconView;
@property (nonatomic, strong) UILabel *controlTitleLabel;
@property (nonatomic, strong) UILabel *controlSubtitleLabel;
@property (nonatomic, strong) UIButton *startButton;
@property (nonatomic, strong) UIButton *killAllButton;

@property (nonatomic, strong) UIView *togglesCard;
@property (nonatomic, strong) UILabel *aimbotLabel;
@property (nonatomic, strong) UISwitch *aimbotSwitch;
@property (nonatomic, strong) UILabel *aimBehindWallLabel;
@property (nonatomic, strong) UISwitch *aimBehindWallSwitch;
@property (nonatomic, strong) UILabel *silentAimLabel;
@property (nonatomic, strong) UISwitch *silentAimSwitch;
@property (nonatomic, strong) UILabel *camLabel;
@property (nonatomic, strong) UISwitch *camSwitch;
@property (nonatomic, strong) UISlider *camSlider;
@property (nonatomic, strong) UILabel *camValueLabel;

@property (nonatomic, strong) UIView *espCard;
@property (nonatomic, strong) UILabel *espCardTitle;
@property (nonatomic, strong) UILabel *espLabel;
@property (nonatomic, strong) UISwitch *espSwitch;
@property (nonatomic, strong) UILabel *espBoxLabel;
@property (nonatomic, strong) UISwitch *espBoxSwitch;
@property (nonatomic, strong) UILabel *espLineLabel;
@property (nonatomic, strong) UISwitch *espLineSwitch;
@property (nonatomic, strong) UILabel *espBoneLabel;
@property (nonatomic, strong) UISwitch *espBoneSwitch;
@property (nonatomic, strong) UILabel *espHealthLabel;
@property (nonatomic, strong) UISwitch *espHealthSwitch;
@property (nonatomic, strong) UILabel *espCountLabel;
@property (nonatomic, strong) UISwitch *espCountSwitch;
@property (nonatomic, strong) UILabel *espDistanceLimitLabel;
@property (nonatomic, strong) UISlider *espDistanceLimitSlider;
@property (nonatomic, strong) UILabel *espDistanceLimitValueLabel;

@property (nonatomic, strong) UIView *aimCard;
@property (nonatomic, strong) UILabel *fovLabel;
@property (nonatomic, strong) UISlider *fovSlider;
@property (nonatomic, strong) UILabel *fovValueLabel;
@property (nonatomic, strong) UILabel *triggerLabel;
@property (nonatomic, strong) UISegmentedControl *triggerSegment;
@property (nonatomic, strong) UILabel *aimPosLabel;
@property (nonatomic, strong) UISegmentedControl *aimPosSegment;

@property (nonatomic, strong) UILabel *versionSectionLabel;
@property (nonatomic, strong) UIButton *ffCard;
@property (nonatomic, strong) UIImageView *ffIconView;
@property (nonatomic, strong) UILabel *ffNameLabel;

@property (nonatomic, strong) UIView *statusCard;
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *openGameButton;

@property (nonatomic, strong) UIView *licenseCard;
@property (nonatomic, strong) UILabel *licenseTitleLabel;
@property (nonatomic, strong) UILabel *licenseValueLabel;

@property (nonatomic, strong) UIView *authCard;
@property (nonatomic, strong) UILabel *authTitleLabel;
@property (nonatomic, strong) UILabel *authValueLabel;

@property (nonatomic, strong) UIView *supportCard;
@property (nonatomic, strong) UILabel *supportTitleLabel;
@property (nonatomic, strong) UILabel *supportSubtitleLabel;
@property (nonatomic, strong) UIButton *joinButton;
@property (nonatomic, strong) UIButton *dnsAntibanButton;   // ✅ NÚT MỚI

@property (nonatomic, strong) UIView *extraCard;
@property (nonatomic, strong) UILabel *autoCleanLabel;
@property (nonatomic, strong) UISwitch *autoCleanSwitch;
@property (nonatomic, strong) UILabel *authorizationLabel;
@property (nonatomic, strong) UIButton *authorizationButton;

// Polling / HUD state
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic, assign) NSInteger gameMissingStreak;
@property (nonatomic, assign) CFTimeInterval pendingHUDEnableUntil;
@property (nonatomic, assign) NSInteger hudRequestSerial;

@property (nonatomic, assign) BOOL unlocked;
@end

@implementation HomeViewController

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleDarkContent; }

#pragma mark - Lifecycle

- (void)viewDidLoad {
    [super viewDidLoad];

    RuntimeHardenOrDie();
    [KC del:CAT2(OXR("VN_LIC_"), OXR("V3"))];

    GameTargetSetSelectedId(@"ff");

    [self buildUI];

    _gameMissingStreak = 0;
    _pendingHUDEnableUntil = 0;
    _hudRequestSerial = 0;
    _unlocked = YES;

    GameOffsetsReload();
    [self updateVersionSelectionUI];
    [self updateAuthorizationPresentation];
    [self refreshHUDState];
    [self startPollingGameState];
    [self applyTheme];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(appBecameActive)
                                                 name:UIApplicationDidBecomeActiveNotification
                                               object:nil];
    [self schedulePeriodicHardenCheck];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
    if (self.navigationController) {
        self.navigationController.navigationBar.barStyle = UIBarStyleDefault;
        self.navigationController.navigationBar.translucent = NO;
        self.navigationController.navigationBar.barTintColor = VNBg();
        self.navigationController.navigationBar.tintColor = VNAccent();
        self.navigationController.view.backgroundColor = VNBg();
    }
    if (self.tabBarController) {
        self.tabBarController.tabBar.barStyle = UIBarStyleDefault;
        self.tabBarController.tabBar.translucent = NO;
        self.tabBarController.tabBar.barTintColor = VNCard();
        self.tabBarController.tabBar.tintColor = VNAccent();
        self.tabBarController.tabBar.unselectedItemTintColor = VNMuted();
        self.tabBarController.view.backgroundColor = VNBg();
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_pollTimer invalidate];
    _pollTimer = nil;
}

- (BOOL)isVi {
    NSString *l = [[NSUserDefaults standardUserDefaults] stringForKey:UD_LANG()] ?: OXR("vi");
    return [l isEqualToString:OXR("vi")];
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

- (UIColor *)cardBackground { return VNCard(); }
- (UIColor *)accentGreen { return VNAccent(); }
- (UIColor *)accentBlue { return VNBlue(); }
- (UIColor *)accentOrange { return VNOrange(); }

- (void)openSettings {
    AppSettingsViewController *vc = [[AppSettingsViewController alloc] init];
    vc.modalPresentationStyle = UIModalPresentationOverFullScreen;
    vc.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    [self presentViewController:vc animated:YES completion:nil];
}

- (void)applyTheme {
    self.view.backgroundColor = VNBg();

    _controlCard.backgroundColor = VNCard();
    _controlTitleLabel.textColor = VNText();
    _controlSubtitleLabel.textColor = VNMuted();
    _startButton.backgroundColor = VNAccent();
    [_startButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _killAllButton.backgroundColor = VNPanel2();
    [_killAllButton setTitleColor:VNRed() forState:UIControlStateNormal];

    _togglesCard.backgroundColor = VNCard();
    _aimbotLabel.textColor = VNText();
    _aimbotSwitch.onTintColor = VNAccent();
    _aimBehindWallLabel.textColor = VNText();
    _aimBehindWallSwitch.onTintColor = VNAccent();
    _silentAimLabel.textColor = VNText();
    _silentAimSwitch.onTintColor = VNAccent();
    _camLabel.textColor = VNText();
    _camSwitch.onTintColor = VNAccent();
    _camSlider.minimumTrackTintColor = VNAccent();
    _camValueLabel.textColor = VNMuted();

    _espCard.backgroundColor = VNCard();
    _espCardTitle.textColor = VNMuted();
    _espLabel.textColor = VNText();
    _espSwitch.onTintColor = VNAccent();
    for (UILabel *l in @[_espBoxLabel, _espLineLabel, _espBoneLabel,
                          _espHealthLabel, _espCountLabel, _espDistanceLimitLabel]) {
        l.textColor = VNText();
    }
    for (UISwitch *s in @[_espBoxSwitch, _espLineSwitch, _espBoneSwitch,
                           _espHealthSwitch, _espCountSwitch]) {
        s.onTintColor = VNAccent();
    }
    _espDistanceLimitSlider.minimumTrackTintColor = VNAccent();
    _espDistanceLimitValueLabel.textColor = VNMuted();

    _aimCard.backgroundColor = VNCard();
    _fovLabel.textColor = VNText();
    _fovSlider.minimumTrackTintColor = VNAccent();
    _fovValueLabel.textColor = VNMuted();
    _triggerLabel.textColor = VNText();
    _triggerSegment.selectedSegmentTintColor = VNAccent();
    _triggerSegment.backgroundColor = VNPanel2();
    _aimPosLabel.textColor = VNText();
    _aimPosSegment.selectedSegmentTintColor = VNAccent();
    _aimPosSegment.backgroundColor = VNPanel2();

    _versionSectionLabel.textColor = VNMuted();
    _ffCard.backgroundColor = VNCard();
    _ffNameLabel.textColor = VNText();

    _statusCard.backgroundColor = VNCard();
    _statusLabel.textColor = VNText();
    _openGameButton.backgroundColor = VNAccent();
    [_openGameButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];

    _licenseCard.backgroundColor = VNCard();
    _authCard.backgroundColor = VNCard();
    _licenseTitleLabel.textColor = VNMuted();
    _licenseValueLabel.textColor = VNText();
    _authTitleLabel.textColor = VNMuted();
    _authValueLabel.textColor = VNAccent();

    _supportCard.backgroundColor = VNCard();
    _supportTitleLabel.textColor = VNText();
    _supportSubtitleLabel.textColor = VNMuted();
    _joinButton.backgroundColor = VNAccent();
    [_joinButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _dnsAntibanButton.backgroundColor = VNPanel2();   // ✅ style nút mới
    [_dnsAntibanButton setTitleColor:VNAccent() forState:UIControlStateNormal];

    _extraCard.backgroundColor = VNCard();
    _autoCleanLabel.textColor = VNText();
    _autoCleanSwitch.onTintColor = VNAccent();
    _authorizationLabel.textColor = VNText();
    [_authorizationButton setTitleColor:VNAccent() forState:UIControlStateNormal];

    _settingsBtn.backgroundColor = VNPanel2();
    _settingsBtn.tintColor = VNAccent();

    [self updateVersionSelectionUI];
    [self updateAuthorizationPresentation];
    [self refreshHUDState];
}

- (UIImage *)imageNamedWebPOrPNG:(NSString *)baseName {
    UIImage *img = [UIImage imageNamed:baseName];
    if (img) return img;
    NSString *path = [[NSBundle mainBundle] pathForResource:baseName ofType:@"webp"];
    if (path.length) { img = [UIImage imageWithContentsOfFile:path]; if (img) return img; }
    path = [[NSBundle mainBundle] pathForResource:baseName ofType:@"png"];
    if (path.length) img = [UIImage imageWithContentsOfFile:path];
    return img;
}

- (UIView *)makeCard { return VNMakeCard(); }

- (UIButton *)makeIconButton:(NSString *)systemName {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.backgroundColor = VNPanel2();
    b.layer.cornerRadius = 10.0f;
    b.tintColor = VNAccent();
    UIImage *img = [UIImage systemImageNamed:systemName];
    if (img) [b setImage:img forState:UIControlStateNormal];
    return b;
}

- (void)updateAuthorizationPresentation {
    if (!self.isViewLoaded) return;
    BOOL vi = [self isVi];
    _authorizationLabel.text = vi ? @"Không cần key" : @"No key required";
    [_authorizationButton setTitle:vi ? @"Sẵn sàng" : @"Ready" forState:UIControlStateNormal];
    _authorizationButton.enabled = NO;
    _licenseValueLabel.text = vi ? @"Không yêu cầu license" : @"No license required";
    _authValueLabel.text = vi ? @"Sẵn sàng" : @"Ready";
    _authValueLabel.textColor = VNAccent();
    _authorizationLabel.textColor = VNText();
    _autoCleanSwitch.enabled = YES;
    _autoCleanLabel.alpha = 1.0;
    _startButton.alpha = 1.0;
}

#pragma mark - Build UI

- (void)buildUI {
    self.view.backgroundColor = VNBg();

    _scrollView = [[UIScrollView alloc] initWithFrame:CGRectZero];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.backgroundColor = VNBg();
    [self.view addSubview:_scrollView];

    _contentView = [[UIView alloc] initWithFrame:CGRectZero];
    _contentView.backgroundColor = VNBg();
    [_scrollView addSubview:_contentView];

    _settingsBtn = [self makeIconButton:@"gearshape.fill"];
    [_settingsBtn addTarget:self action:@selector(openSettings) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_settingsBtn];

    // Control card
    _controlCard = [self makeCard];
    [_contentView addSubview:_controlCard];
    _controlIconView = [[UIImageView alloc] initWithFrame:CGRectZero];
    _controlIconView.contentMode = UIViewContentModeScaleAspectFill;
    _controlIconView.clipsToBounds = YES;
    _controlIconView.layer.cornerRadius = 12.0f;
    _controlIconView.image = [self imageNamedWebPOrPNG:@"ff"] ?: [UIImage imageNamed:@"logo"];
    _controlIconView.backgroundColor = VNPanel2();
    [_controlCard addSubview:_controlIconView];

    _controlTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _controlTitleLabel.text = @"Điều khiển HUD";
    _controlTitleLabel.font = VNFont(17, UIFontWeightBold);
    _controlTitleLabel.textColor = VNText();
    _controlTitleLabel.adjustsFontSizeToFitWidth = YES;
    _controlTitleLabel.minimumScaleFactor = 0.85f;
    [_controlCard addSubview:_controlTitleLabel];

    _controlSubtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _controlSubtitleLabel.text = @"Nhấn Bắt đầu khi game đã mở";
    _controlSubtitleLabel.font = VNFont(12, UIFontWeightMedium);
    _controlSubtitleLabel.textColor = VNMuted();
    _controlSubtitleLabel.numberOfLines = 2;
    [_controlCard addSubview:_controlSubtitleLabel];

    _startButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _startButton.backgroundColor = VNAccent();
    _startButton.layer.cornerRadius = 12.0f;
    _startButton.titleLabel.font = VNFont(15, UIFontWeightBold);
    [_startButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_startButton setTitle:@"Bắt đầu" forState:UIControlStateNormal];
    [_startButton addTarget:self action:@selector(startButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_controlCard addSubview:_startButton];

    _killAllButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _killAllButton.backgroundColor = VNPanel2();
    _killAllButton.layer.cornerRadius = 12.0f;
    _killAllButton.layer.borderWidth = 1.5f;
    _killAllButton.layer.borderColor = VNRed().CGColor;
    _killAllButton.titleLabel.font = VNFont(14, UIFontWeightBold);
    [_killAllButton setTitleColor:VNRed() forState:UIControlStateNormal];
    [_killAllButton setTitle:@"Tắt hết" forState:UIControlStateNormal];
    [_killAllButton addTarget:self action:@selector(killAllTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_controlCard addSubview:_killAllButton];

    // Toggles card
    _togglesCard = [self makeCard];
    [_contentView addSubview:_togglesCard];

    _aimbotLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _aimbotLabel.text = @"Aimbot";
    _aimbotLabel.font = VNFont(17, UIFontWeightSemibold);
    _aimbotLabel.textColor = VNText();
    [_togglesCard addSubview:_aimbotLabel];
    _aimbotSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _aimbotSwitch.onTintColor = VNAccent();
    _aimbotSwitch.on = ESPPrefsBool(@"Aimbot", NO);
    [_aimbotSwitch addTarget:self action:@selector(aimbotSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_aimbotSwitch];

    _aimBehindWallLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _aimBehindWallLabel.text = @"Aim Behind Wall";
    _aimBehindWallLabel.font = VNFont(17, UIFontWeightSemibold);
    _aimBehindWallLabel.textColor = VNText();
    [_togglesCard addSubview:_aimBehindWallLabel];

    _aimBehindWallSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _aimBehindWallSwitch.onTintColor = VNAccent();
    _aimBehindWallSwitch.on = ESPPrefsBool(@"AimBehindWall", NO);
    [_aimBehindWallSwitch addTarget:self action:@selector(aimBehindWallSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_aimBehindWallSwitch];

    _silentAimLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _silentAimLabel.text = @"Silent Aim";
    _silentAimLabel.font = VNFont(17, UIFontWeightSemibold);
    _silentAimLabel.textColor = VNText();
    [_togglesCard addSubview:_silentAimLabel];
    _silentAimSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _silentAimSwitch.onTintColor = VNAccent();
    _silentAimSwitch.on = ESPPrefsBool(@"AimSilent", NO);
    [_silentAimSwitch addTarget:self action:@selector(silentAimSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_silentAimSwitch];

    _camLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _camLabel.text = @"Camera Xa (CamPC)";
    _camLabel.font = VNFont(17, UIFontWeightSemibold);
    _camLabel.textColor = VNText();
    [_togglesCard addSubview:_camLabel];
    _camSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _camSwitch.onTintColor = VNAccent();
    _camSwitch.on = ESPPrefsBool(@"CamPC", NO);
    [_camSwitch addTarget:self action:@selector(camSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_camSwitch];

    _camSlider = [[UISlider alloc] initWithFrame:CGRectZero];
    _camSlider.minimumValue = 0.0f;
    _camSlider.maximumValue = 150.0f;
    _camSlider.value = ESPPrefsFloat(@"CamPCValue", 30.0f);
    _camSlider.minimumTrackTintColor = VNAccent();
    [_camSlider addTarget:self action:@selector(camSliderChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_camSlider];
    _camValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _camValueLabel.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightSemibold];
    _camValueLabel.textColor = VNMuted();
    _camValueLabel.textAlignment = NSTextAlignmentRight;
    _camValueLabel.text = [NSString stringWithFormat:@"%.0f", _camSlider.value];
    [_togglesCard addSubview:_camValueLabel];

    // ESP card
    _espCard = [self makeCard];
    [_contentView addSubview:_espCard];
    _espCardTitle = [[UILabel alloc] initWithFrame:CGRectZero];
    _espCardTitle.text = @"ESP ELEMENTS";
    _espCardTitle.font = VNFont(13, UIFontWeightBold);
    _espCardTitle.textColor = VNMuted();
    [_espCard addSubview:_espCardTitle];

    _espLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espLabel.text = @"Bật ESP";
    _espLabel.font = VNFont(17, UIFontWeightSemibold);
    _espLabel.textColor = VNText();
    [_espCard addSubview:_espLabel];
    _espSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espSwitch.onTintColor = VNAccent();
    _espSwitch.on = ESPPrefsBool(@"EnableESP", YES);
    [_espSwitch addTarget:self action:@selector(espSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espSwitch];

    _espBoxLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espBoxLabel.text = @"Box";
    _espBoxLabel.font = VNFont(17, UIFontWeightSemibold);
    _espBoxLabel.textColor = VNText();
    [_espCard addSubview:_espBoxLabel];
    _espBoxSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espBoxSwitch.onTintColor = VNAccent();
    _espBoxSwitch.on = ESPPrefsBool(@"Box", YES);
    [_espBoxSwitch addTarget:self action:@selector(espBoxChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espBoxSwitch];

    _espLineLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espLineLabel.text = @"Snapline";
    _espLineLabel.font = VNFont(17, UIFontWeightSemibold);
    _espLineLabel.textColor = VNText();
    [_espCard addSubview:_espLineLabel];
    _espLineSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espLineSwitch.onTintColor = VNAccent();
    _espLineSwitch.on = ESPPrefsBool(@"Line", YES);
    [_espLineSwitch addTarget:self action:@selector(espLineChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espLineSwitch];

    _espBoneLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espBoneLabel.text = @"Bone / Skeleton";
    _espBoneLabel.font = VNFont(17, UIFontWeightSemibold);
    _espBoneLabel.textColor = VNText();
    [_espCard addSubview:_espBoneLabel];
    _espBoneSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espBoneSwitch.onTintColor = VNAccent();
    _espBoneSwitch.on = ESPPrefsBool(@"Bone", YES);
    [_espBoneSwitch addTarget:self action:@selector(espBoneChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espBoneSwitch];

    _espHealthLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espHealthLabel.text = @"Health Bar";
    _espHealthLabel.font = VNFont(17, UIFontWeightSemibold);
    _espHealthLabel.textColor = VNText();
    [_espCard addSubview:_espHealthLabel];
    _espHealthSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espHealthSwitch.onTintColor = VNAccent();
    _espHealthSwitch.on = ESPPrefsBool(@"Health", YES);
    [_espHealthSwitch addTarget:self action:@selector(espHealthChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espHealthSwitch];

    _espCountLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espCountLabel.text = @"Player Count";
    _espCountLabel.font = VNFont(17, UIFontWeightSemibold);
    _espCountLabel.textColor = VNText();
    [_espCard addSubview:_espCountLabel];
    _espCountSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espCountSwitch.onTintColor = VNAccent();
    _espCountSwitch.on = ESPPrefsBool(@"Count", YES);
    [_espCountSwitch addTarget:self action:@selector(espCountChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espCountSwitch];

    _espDistanceLimitLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espDistanceLimitLabel.text = @"Max Distance (m)";
    _espDistanceLimitLabel.font = VNFont(17, UIFontWeightSemibold);
    _espDistanceLimitLabel.textColor = VNText();
    [_espCard addSubview:_espDistanceLimitLabel];
    _espDistanceLimitValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espDistanceLimitValueLabel.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightSemibold];
    _espDistanceLimitValueLabel.textColor = VNMuted();
    _espDistanceLimitValueLabel.textAlignment = NSTextAlignmentRight;
    _espDistanceLimitValueLabel.text = [NSString stringWithFormat:@"%.0f", ESPPrefsFloat(@"EspDistanceLimit", 150.0f)];
    [_espCard addSubview:_espDistanceLimitValueLabel];
    _espDistanceLimitSlider = [[UISlider alloc] initWithFrame:CGRectZero];
    _espDistanceLimitSlider.minimumValue = 20.0f;
    _espDistanceLimitSlider.maximumValue = 300.0f;
    _espDistanceLimitSlider.value = ESPPrefsFloat(@"EspDistanceLimit", 150.0f);
    _espDistanceLimitSlider.minimumTrackTintColor = VNAccent();
    [_espDistanceLimitSlider addTarget:self action:@selector(espDistanceLimitChanged:) forControlEvents:UIControlEventValueChanged];
    [_espDistanceLimitSlider addTarget:self action:@selector(espDistanceLimitCommitted:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
    [_espCard addSubview:_espDistanceLimitSlider];

    // Aimbot card
    _aimCard = [self makeCard];
    [_contentView addSubview:_aimCard];
    _fovLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _fovLabel.text = @"FOV size";
    _fovLabel.font = VNFont(17, UIFontWeightSemibold);
    _fovLabel.textColor = VNText();
    [_aimCard addSubview:_fovLabel];

    _fovSlider = [[UISlider alloc] initWithFrame:CGRectZero];
    _fovSlider.minimumValue = 30.0f;
    _fovSlider.maximumValue = 360.0f;
    _fovSlider.value = ESPPrefsFloat(@"Fov", 150.0f);
    _fovSlider.minimumTrackTintColor = VNAccent();
    [_fovSlider addTarget:self action:@selector(fovSliderChanged:) forControlEvents:UIControlEventValueChanged];
    [_aimCard addSubview:_fovSlider];

    _fovValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _fovValueLabel.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightSemibold];
    _fovValueLabel.textColor = VNMuted();
    _fovValueLabel.textAlignment = NSTextAlignmentRight;
    _fovValueLabel.text = [NSString stringWithFormat:@"%.0f", _fovSlider.value];
    [_aimCard addSubview:_fovValueLabel];

    _triggerLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _triggerLabel.text = @"Trigger";
    _triggerLabel.font = VNFont(17, UIFontWeightSemibold);
    _triggerLabel.textColor = VNText();
    [_aimCard addSubview:_triggerLabel];

    _triggerSegment = [[UISegmentedControl alloc] initWithItems:@[@"Auto", @"Fire", @"Scope", @"Both"]];
    {
        NSInteger idx = (NSInteger)ESPPrefsFloat(@"TriggerMode", 0.0f);
        if (idx < 0) idx = 0;
        if (idx > 3) idx = 3;
        _triggerSegment.selectedSegmentIndex = idx;
    }
    if (@available(iOS 13.0, *)) {
        _triggerSegment.selectedSegmentTintColor = VNAccent();
        _triggerSegment.backgroundColor = VNPanel2();
    }
    [_triggerSegment addTarget:self action:@selector(triggerSegmentChanged:) forControlEvents:UIControlEventValueChanged];
    [_aimCard addSubview:_triggerSegment];

    _aimPosLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _aimPosLabel.text = @"Aim Position (Aimbot + Silent)";
    _aimPosLabel.font = VNFont(17, UIFontWeightSemibold);
    _aimPosLabel.textColor = VNText();
    [_aimCard addSubview:_aimPosLabel];

    _aimPosSegment = [[UISegmentedControl alloc] initWithItems:@[@"Đầu", @"Cổ", @"Thân"]];
    {
        NSInteger idx = (NSInteger)ESPPrefsFloat(@"AimPos", 0.0f);
        if (idx < 0) idx = 0;
        if (idx > 2) idx = 2;
        _aimPosSegment.selectedSegmentIndex = idx;
    }
    if (@available(iOS 13.0, *)) {
        _aimPosSegment.selectedSegmentTintColor = VNAccent();
        _aimPosSegment.backgroundColor = VNPanel2();
    }
    [_aimPosSegment addTarget:self action:@selector(aimPosSegmentChanged:) forControlEvents:UIControlEventValueChanged];
    [_aimCard addSubview:_aimPosSegment];

    // Version section (FF only)
    _versionSectionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _versionSectionLabel.text = @"Phiên bản:";
    _versionSectionLabel.font = VNFont(14, UIFontWeightBold);
    _versionSectionLabel.textColor = VNMuted();
    [_contentView addSubview:_versionSectionLabel];

    _ffCard = [UIButton buttonWithType:UIButtonTypeCustom];
    _ffCard.backgroundColor = VNPanel2();
    _ffCard.layer.cornerRadius = 14.0f;
    _ffCard.clipsToBounds = YES;
    _ffCard.layer.borderWidth = 2.5f;
    _ffCard.layer.borderColor = VNAccent().CGColor;
    _ffCard.adjustsImageWhenHighlighted = NO;
    _ffCard.userInteractionEnabled = NO;
    [_contentView addSubview:_ffCard];

    _ffIconView = [[UIImageView alloc] initWithFrame:CGRectZero];
    _ffIconView.contentMode = UIViewContentModeScaleAspectFill;
    _ffIconView.clipsToBounds = YES;
    _ffIconView.layer.cornerRadius = 10.0f;
    _ffIconView.userInteractionEnabled = NO;
    _ffIconView.image = [self imageNamedWebPOrPNG:@"ff"] ?: [UIImage imageNamed:@"logo"];
    [_ffCard addSubview:_ffIconView];

    _ffNameLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _ffNameLabel.text = @"Free Fire";
    _ffNameLabel.font = VNFont(14, UIFontWeightSemibold);
    _ffNameLabel.textColor = VNText();
    _ffNameLabel.textAlignment = NSTextAlignmentCenter;
    _ffNameLabel.userInteractionEnabled = NO;
    [_ffCard addSubview:_ffNameLabel];

    // Status card
    _statusCard = [self makeCard];
    [_contentView addSubview:_statusCard];
    _statusDot = [[UIView alloc] initWithFrame:CGRectZero];
    _statusDot.layer.cornerRadius = 6.0f;
    _statusDot.backgroundColor = [UIColor colorWithWhite:0.6 alpha:1.0];
    [_statusCard addSubview:_statusDot];
    _statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _statusLabel.font = VNFont(16, UIFontWeightSemibold);
    _statusLabel.textColor = VNText();
    _statusLabel.text = @"Trạng thái · Game chưa chạy";
    [_statusCard addSubview:_statusLabel];
    _openGameButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _openGameButton.backgroundColor = VNAccent();
    _openGameButton.layer.cornerRadius = 12.0f;
    _openGameButton.titleLabel.font = VNFont(14, UIFontWeightBold);
    [_openGameButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_openGameButton setTitle:@"Vào Game" forState:UIControlStateNormal];
    [_openGameButton addTarget:self action:@selector(openGameTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_statusCard addSubview:_openGameButton];

    // Access status
    _licenseCard = [self makeCard];
    [_contentView addSubview:_licenseCard];
    _licenseTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _licenseTitleLabel.text = @"Kích hoạt";
    _licenseTitleLabel.font = VNFont(13, UIFontWeightBold);
    _licenseTitleLabel.textColor = VNMuted();
    [_licenseCard addSubview:_licenseTitleLabel];
    _licenseValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _licenseValueLabel.font = VNFont(17, UIFontWeightBold);
    _licenseValueLabel.textColor = VNText();
    _licenseValueLabel.numberOfLines = 3;
    _licenseValueLabel.text = @"—";
    [_licenseCard addSubview:_licenseValueLabel];

    _authCard = [self makeCard];
    [_contentView addSubview:_authCard];
    _authTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _authTitleLabel.text = @"Trạng thái";
    _authTitleLabel.font = VNFont(13, UIFontWeightBold);
    _authTitleLabel.textColor = VNMuted();
    [_authCard addSubview:_authTitleLabel];
    _authValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _authValueLabel.font = VNFont(18, UIFontWeightBold);
    _authValueLabel.textColor = VNAccent();
    _authValueLabel.numberOfLines = 2;
    _authValueLabel.text = @"—";
    [_authCard addSubview:_authValueLabel];

    // Support
    _supportCard = [self makeCard];
    [_contentView addSubview:_supportCard];
    _supportTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _supportTitleLabel.text = @"Liên hệ hỗ trợ";
    _supportTitleLabel.font = VNFont(17, UIFontWeightSemibold);
    _supportTitleLabel.textColor = VNText();
    [_supportCard addSubview:_supportTitleLabel];
    _supportSubtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _supportSubtitleLabel.text = @"Nhấn Join để nhận hỗ trợ";
    _supportSubtitleLabel.font = VNFont(13, UIFontWeightMedium);
    _supportSubtitleLabel.textColor = VNMuted();
    [_supportCard addSubview:_supportSubtitleLabel];
    _joinButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _joinButton.backgroundColor = VNAccent();
    _joinButton.layer.cornerRadius = 12.0f;
    _joinButton.titleLabel.font = VNFont(15, UIFontWeightBold);
    [_joinButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_joinButton setTitle:@"Join" forState:UIControlStateNormal];
    [_joinButton addTarget:self action:@selector(joinSupportTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_supportCard addSubview:_joinButton];

    // ✅ NÚT DNS ANTIBAN MỚI
    _dnsAntibanButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _dnsAntibanButton.backgroundColor = VNPanel2();
    _dnsAntibanButton.layer.cornerRadius = 12.0f;
    _dnsAntibanButton.layer.borderWidth = 1.5f;
    _dnsAntibanButton.layer.borderColor = VNAccent().CGColor;
    _dnsAntibanButton.titleLabel.font = VNFont(14, UIFontWeightBold);
    [_dnsAntibanButton setTitleColor:VNAccent() forState:UIControlStateNormal];
    [_dnsAntibanButton setTitle:@"DNS AntiBan" forState:UIControlStateNormal];
    [_dnsAntibanButton addTarget:self action:@selector(dnsAntibanTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_supportCard addSubview:_dnsAntibanButton];

    // Extra
    _extraCard = [self makeCard];
    [_contentView addSubview:_extraCard];
    _autoCleanLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _autoCleanLabel.text = @"VarClean before HUD";
    _autoCleanLabel.font = VNFont(16, UIFontWeightSemibold);
    _autoCleanLabel.textColor = VNText();
    [_extraCard addSubview:_autoCleanLabel];
    _autoCleanSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _autoCleanSwitch.onTintColor = VNAccent();
    _autoCleanSwitch.on = ESPPrefsBool(@"AutoVarCleanBeforeHUD", NO);
    [_autoCleanSwitch addTarget:self action:@selector(autoCleanSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_extraCard addSubview:_autoCleanSwitch];
    _authorizationLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _authorizationLabel.font = VNFont(14, UIFontWeightSemibold);
    _authorizationLabel.textColor = VNText();
    [_extraCard addSubview:_authorizationLabel];
    _authorizationButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _authorizationButton.titleLabel.font = VNFont(14, UIFontWeightBold);
    [_authorizationButton setTitleColor:VNAccent() forState:UIControlStateNormal];
    [_extraCard addSubview:_authorizationButton];

    [self applyTheme];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UIEdgeInsets insets = self.view.safeAreaInsets;
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    _scrollView.frame = self.view.bounds;

    CGFloat gear = 44.0f;
    _settingsBtn.frame = CGRectMake(width - insets.right - 16 - gear, insets.top + 8, gear, gear);

    CGFloat contentW = width;
    CGFloat xPad = 16.0f;
    CGFloat cardW = contentW - xPad * 2.0f;
    CGFloat y = insets.top + 62.0f;

    // CONTROL
    CGFloat controlH = 100.0f;
    _controlCard.frame = CGRectMake(xPad, y, cardW, controlH);
    CGFloat iconSize = 64.0f;
    _controlIconView.frame = CGRectMake(14, (controlH - iconSize) * 0.5f, iconSize, iconSize);
    CGFloat btnW = 96;
    _startButton.frame = CGRectMake(cardW - btnW - 16, 18, btnW, 36);
    _killAllButton.frame = CGRectMake(cardW - btnW - 16, 60, btnW, 32);
    CGFloat textX = 14 + iconSize + 12;
    CGFloat textW = cardW - btnW - textX - 10;
    _controlTitleLabel.frame = CGRectMake(textX, 22, textW, 24);
    _controlSubtitleLabel.frame = CGRectMake(textX, 48, textW, 36);
    y = CGRectGetMaxY(_controlCard.frame) + 16;

    // TOGGLES
    CGFloat toggleRowH = 62.0f;
    CGFloat sliderAreaH = 82.0f;
    CGFloat togglesH = toggleRowH * 4 + sliderAreaH;
    _togglesCard.frame = CGRectMake(xPad, y, cardW, togglesH);
    CGFloat rowY = 0;
    _aimbotLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _aimbotSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _aimBehindWallLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _aimBehindWallSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _silentAimLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _silentAimSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _camLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _camSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _camSlider.frame = CGRectMake(20, rowY + 24, cardW - 100, 30);
    _camValueLabel.frame = CGRectMake(cardW - 64, rowY + 26, 48, 26);
    y = CGRectGetMaxY(_togglesCard.frame) + 16;

    // ESP
    CGFloat espTitleH = 40.0f;
    CGFloat espRowH = 60.0f;
    CGFloat espSliderArea = 82.0f;
    CGFloat espH = espTitleH + espRowH * 6 + espSliderArea;
    _espCard.frame = CGRectMake(xPad, y, cardW, espH);
    _espCardTitle.frame = CGRectMake(20, 14, cardW - 40, 20);
    _espLabel.frame = CGRectMake(20, espTitleH, cardW - 110, espRowH);
    _espSwitch.frame = CGRectMake(cardW - 71, espTitleH + (espRowH - 31) * 0.5f, 51, 31);
    NSArray<UILabel *> *espLabelsArr = @[_espBoxLabel, _espLineLabel, _espBoneLabel,
                                          _espHealthLabel, _espCountLabel];
    NSArray<UISwitch *> *espSwitchesArr = @[_espBoxSwitch, _espLineSwitch, _espBoneSwitch,
                                             _espHealthSwitch, _espCountSwitch];
    CGFloat espY = espTitleH + espRowH;
    for (NSUInteger i = 0; i < 5; i++) {
        UILabel *l = espLabelsArr[i];
        UISwitch *s = espSwitchesArr[i];
        l.frame = CGRectMake(20, espY, cardW - 110, espRowH);
        s.frame = CGRectMake(cardW - 71, espY + (espRowH - 31) * 0.5f, 51, 31);
        espY += espRowH;
    }
    _espDistanceLimitLabel.frame = CGRectMake(20, espY, cardW - 110, 30);
    _espDistanceLimitValueLabel.frame = CGRectMake(cardW - 64, espY, 48, 30);
    _espDistanceLimitSlider.frame = CGRectMake(20, espY + 34, cardW - 40, 30);
    y = CGRectGetMaxY(_espCard.frame) + 16;

    // AIM
    CGFloat fovAreaH = 90.0f;
    CGFloat segAreaH = 100.0f;
    CGFloat aimH = fovAreaH + segAreaH * 2;
    _aimCard.frame = CGRectMake(xPad, y, cardW, aimH);
    _fovLabel.frame = CGRectMake(20, 18, 140, 24);
    _fovValueLabel.frame = CGRectMake(cardW - 64, 18, 48, 24);
    _fovSlider.frame = CGRectMake(20, 50, cardW - 40, 30);
    _triggerLabel.frame = CGRectMake(20, fovAreaH + 14, 140, 24);
    _triggerSegment.frame = CGRectMake(20, fovAreaH + 46, cardW - 40, 38);
    _aimPosLabel.frame = CGRectMake(20, fovAreaH + segAreaH + 14, 220, 24);
    _aimPosSegment.frame = CGRectMake(20, fovAreaH + segAreaH + 46, cardW - 40, 38);
    y = CGRectGetMaxY(_aimCard.frame) + 22;

    // VERSION (FF only, full width)
    _versionSectionLabel.frame = CGRectMake(xPad + 4, y, cardW - 8, 22);
    y = CGRectGetMaxY(_versionSectionLabel.frame) + 10;
    CGFloat versionH = 136.0f;
    _ffCard.frame = CGRectMake(xPad, y, cardW, versionH);
    CGFloat iconSide = 68.0f;
    _ffIconView.frame = CGRectMake((cardW - iconSide) * 0.5f, 20, iconSide, iconSide);
    _ffNameLabel.frame = CGRectMake(8, 96, cardW - 16, 24);
    y = CGRectGetMaxY(_ffCard.frame) + 16;

    // STATUS
    CGFloat statusH = 72.0f;
    _statusCard.frame = CGRectMake(xPad, y, cardW, statusH);
    _statusDot.frame = CGRectMake(20, (statusH - 12) * 0.5f, 12, 12);
    _openGameButton.frame = CGRectMake(cardW - 116, (statusH - 38) * 0.5f, 100, 38);
    _statusLabel.frame = CGRectMake(42, 0, cardW - 116 - 50, statusH);
    y = CGRectGetMaxY(_statusCard.frame) + 16;

    // INFO
    CGFloat infoH = 60.0f;
    _licenseCard.frame = CGRectMake(xPad, y, cardW, infoH);
    _licenseTitleLabel.frame = CGRectMake(20, 0, cardW/2, infoH);
    _licenseValueLabel.frame = CGRectMake(cardW/2, 0, cardW/2 - 20, infoH);
    y = CGRectGetMaxY(_licenseCard.frame) + 1;
    _authCard.frame = CGRectMake(xPad, y, cardW, infoH);
    _authTitleLabel.frame = CGRectMake(20, 0, cardW/2, infoH);
    _authValueLabel.frame = CGRectMake(cardW/2, 0, cardW/2 - 20, infoH);
    y = CGRectGetMaxY(_authCard.frame) + 16;

    // SUPPORT (đã cập nhật: 2 nút cạnh nhau)
    CGFloat supportH = 80.0f;
    _supportCard.frame = CGRectMake(xPad, y, cardW, supportH);
    CGFloat dnsBtnW = 100.0f;
    CGFloat joinBtnW = 70.0f;
    CGFloat gap = 8.0f;
    _dnsAntibanButton.frame = CGRectMake(cardW - dnsBtnW - 16, (supportH - 36) * 0.5f, dnsBtnW, 36);
    _joinButton.frame = CGRectMake(CGRectGetMinX(_dnsAntibanButton.frame) - joinBtnW - gap,
                                   (supportH - 36) * 0.5f, joinBtnW, 36);
    _supportTitleLabel.frame = CGRectMake(20, 20, cardW - dnsBtnW - joinBtnW - 50, 26);
    _supportSubtitleLabel.frame = CGRectMake(20, 48, cardW - dnsBtnW - joinBtnW - 50, 20);
    y = CGRectGetMaxY(_supportCard.frame) + 16;

    // EXTRA
    CGFloat extraH = 104.0f;
    _extraCard.frame = CGRectMake(xPad, y, cardW, extraH);
    _autoCleanLabel.frame = CGRectMake(20, 18, cardW - 100, 26);
    CGSize sw = _autoCleanSwitch.intrinsicContentSize;
    _autoCleanSwitch.frame = CGRectMake(cardW - sw.width - 20, 18, sw.width, sw.height);
    _authorizationLabel.frame = CGRectMake(20, 58, cardW - 170, 30);
    _authorizationButton.frame = CGRectMake(cardW - 140, 58, 120, 30);
    y = CGRectGetMaxY(_extraCard.frame) + 24 + insets.bottom;

    _contentView.frame = CGRectMake(0, 0, contentW, MAX(y, height));
    _scrollView.contentSize = _contentView.bounds.size;

}

#pragma mark - Version selection

- (void)updateVersionSelectionUI {
    _ffCard.layer.borderColor = VNAccent().CGColor;
    _ffCard.backgroundColor = VNPanel2();
    UIImage *icon = [self imageNamedWebPOrPNG:@"ff"];
    if (icon) _controlIconView.image = icon;
}

#pragma mark - App lifecycle

- (void)appBecameActive {
    if (IsBeingTraced() || DyldHasHookFramework() || FridaGadgetActive() || CanarySwizzled()) exit(0);
    if (!_unlocked) return;
    GameOffsetsReload();
    [self applyTheme];
    [self updateVersionSelectionUI];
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

- (void)autoCleanSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBool(@"AutoVarCleanBeforeHUD", sender.on);
    [[NSUserDefaults standardUserDefaults] setBool:sender.on forKey:@"AutoVarCleanBeforeHUD"];
}

- (void)aimbotSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Aimbot", sender.on);
    ESPSyncFromPrefs();
}

- (void)silentAimSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"AimSilent", sender.on);
    ESPSyncFromPrefs();
    NSLog(@"[VN] AimSilent=%d (FOV=%.0f, AimPos=%d)",
          (int)sender.on,
          ESPPrefsFloat(@"Fov", 150.0f),
          (int)ESPPrefsFloat(@"AimPos", 0.0f));
}

- (void)espSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"EnableESP", sender.on);
    ESPSyncFromPrefs();
}

- (void)camSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"CamPC", sender.on);
    ESPSyncFromPrefs();
}

- (void)camSliderChanged:(UISlider *)sender {
    float v = sender.value;
    _camValueLabel.text = [NSString stringWithFormat:@"%.0f", v];
    ESPPrefsSetFloatLive(@"CamPCValue", v);
}

- (void)fovSliderChanged:(UISlider *)sender {
    float v = sender.value;
    _fovValueLabel.text = [NSString stringWithFormat:@"%.0f", v];
    ESPPrefsSetFloatLive(@"Fov", v);
}

- (void)espBoxChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Box", sender.on);
    ESPSyncFromPrefs();
}
- (void)espLineChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Line", sender.on);
    ESPSyncFromPrefs();
}
- (void)espBoneChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Bone", sender.on);
    ESPSyncFromPrefs();
}
- (void)espHealthChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Health", sender.on);
    ESPSyncFromPrefs();
}
- (void)espCountChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Count", sender.on);
    ESPSyncFromPrefs();
}

- (void)espDistanceLimitChanged:(UISlider *)sender {
    float v = sender.value;
    _espDistanceLimitValueLabel.text = [NSString stringWithFormat:@"%.0f", v];
    ESPPrefsSetFloatLive(@"EspDistanceLimit", v);
}

- (void)espDistanceLimitCommitted:(UISlider *)sender {
    ESPPrefsSetFloat(@"EspDistanceLimit", sender.value);
    ESPSyncFromPrefs();
}

- (void)triggerSegmentChanged:(UISegmentedControl *)sender {
    float v = (float)sender.selectedSegmentIndex;
    NSUserDefaults *std = [NSUserDefaults standardUserDefaults];
    [std setFloat:v forKey:@"TriggerMode"];
    [std setFloat:v forKey:@"TriggerMode_Lite"];
    [std synchronize];
    ESPPrefsSetFloat(@"TriggerMode", v);
    ESPSyncFromPrefs();
    NSLog(@"[VN] TriggerMode set to %.0f", v);
}

- (void)aimPosSegmentChanged:(UISegmentedControl *)sender {
    float v = (float)sender.selectedSegmentIndex;
    NSUserDefaults *std = [NSUserDefaults standardUserDefaults];
    [std setFloat:v forKey:@"AimPos"];
    [std setFloat:v forKey:@"AimPos_Lite"];
    [std synchronize];
    ESPPrefsSetFloat(@"AimPos", v);
    ESPSyncFromPrefs();
    NSLog(@"[VN] AimPos set to %.0f", v);
}

- (void)aimBehindWallSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"AimBehindWall", sender.on);
    ESPSyncFromPrefs();
}

#pragma mark - Start / Kill All

- (void)startButtonTapped:(UIButton *)sender {
    (void)sender;
    if (!_unlocked) return;
    BOOL hudOn = IsHUDEnabled();
    if (hudOn) {
        ++_hudRequestSerial;
        _pendingHUDEnableUntil = 0;
        SetHUDEnabled(NO);
        [self refreshHUDState];
        return;
    }

    NSInteger requestSerial = ++_hudRequestSerial;
    _startButton.enabled = NO;
    [self startHUDForRequest:requestSerial];
}

- (void)startHUDForRequest:(NSInteger)requestSerial {
    _pendingHUDEnableUntil = CACurrentMediaTime() + 2.5;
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
                    self.pendingHUDEnableUntil = 0;
                    [self refreshHUDState];
                    return;
                }
                SetHUDEnabled(YES);
                self.startButton.enabled = YES;
                [self refreshHUDState];
            });
        }];
    });
}

- (void)killAllTapped:(id)sender {
    (void)sender;

    ++_hudRequestSerial;
    _pendingHUDEnableUntil = 0;

    SetHUDEnabled(NO);

    ESPPrefsSetBoolLive(@"Aimbot", NO);
    ESPPrefsSetBoolLive(@"AimSilent", NO);
    ESPPrefsSetBoolLive(@"EnableESP", NO);
    ESPPrefsSetBoolLive(@"CamPC", NO);
    ESPPrefsSetBoolLive(@"Box", NO);
    ESPPrefsSetBoolLive(@"Line", NO);
    ESPPrefsSetBoolLive(@"Bone", NO);
    ESPPrefsSetBoolLive(@"Health", NO);
    ESPPrefsSetBoolLive(@"Count", NO);
    ESPPrefsSetBoolLive(@"AimBehindWall", NO);

    ESPSyncFromPrefs();

    dispatch_async(dispatch_get_main_queue(), ^{
        [self.aimbotSwitch setOn:NO animated:YES];
        [self.silentAimSwitch setOn:NO animated:YES];
        [self.espSwitch setOn:NO animated:YES];
        [self.camSwitch setOn:NO animated:YES];
        [self.espBoxSwitch setOn:NO animated:YES];
        [self.espLineSwitch setOn:NO animated:YES];
        [self.espBoneSwitch setOn:NO animated:YES];
        [self.espHealthSwitch setOn:NO animated:YES];
        [self.espCountSwitch setOn:NO animated:YES];
        [self.aimBehindWallSwitch setOn:NO animated:YES];

        [self refreshHUDState];
    });
}

#pragma mark - Open game / support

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
                                            message:@"Hãy mở Free Fire thủ công, rồi quay lại nhấn Bắt đầu."
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)joinSupportTapped:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"https://t.me/vntool"];
    if (!url) return;
    if (@available(iOS 9.0, *)) {
        SFSafariViewController *svc = [[SFSafariViewController alloc] initWithURL:url];
        [self presentViewController:svc animated:YES completion:nil];
    } else {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
}

// ✅ METHOD MỚI CHO NÚT DNS ANTIBAN
- (void)dnsAntibanTapped:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"https://tinyurl.com/2cy7c7zk"];
    if (!url) return;
    if (@available(iOS 9.0, *)) {
        SFSafariViewController *svc = [[SFSafariViewController alloc] initWithURL:url];
        [self presentViewController:svc animated:YES completion:nil];
    } else {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
}

- (void)refreshHUDState {
    if (!self.isViewLoaded) return;
    if (!_unlocked) return;
    GameOffsetsReload();

    BOOL gameIsRunning = [self isGameRunning];
    BOOL hudIsEnabled = IsHUDEnabled();
    _gameMissingStreak = gameIsRunning ? 0 : _gameMissingStreak + 1;
    BOOL gameIsAvailable = gameIsRunning || _gameMissingStreak < 8;

    if (gameIsRunning) {
        _statusDot.backgroundColor = VNAccent();
        _statusLabel.text = @"Trạng thái · Free Fire đang chạy";
    } else {
        _statusDot.backgroundColor = VNRed();
        _statusLabel.text = @"Trạng thái · Game chưa chạy";
    }

    if (!gameIsAvailable) {
        [_startButton setTitle:@"Bắt đầu" forState:UIControlStateNormal];
        _startButton.enabled = YES;
        _startButton.alpha = 1.0;
        _controlSubtitleLabel.alpha = 1.0;
        _pendingHUDEnableUntil = 0;
        _startButton.backgroundColor = VNAccent();
        return;
    }

    _startButton.enabled = YES;
    _startButton.alpha = 1.0;
    _controlSubtitleLabel.alpha = 1.0;

    CFTimeInterval now = CACurrentMediaTime();
    BOOL isWithinEnableGracePeriod = _pendingHUDEnableUntil > 0 && now < _pendingHUDEnableUntil;
    if (!hudIsEnabled && isWithinEnableGracePeriod) {
        [_startButton setTitle:@"Đang bật…" forState:UIControlStateNormal];
        _startButton.backgroundColor = VNAccentDim();
        return;
    }

    if (hudIsEnabled) {
        _pendingHUDEnableUntil = 0;
        [_startButton setTitle:@"Tắt HUD" forState:UIControlStateNormal];
        _startButton.backgroundColor = VNPanel2();
    } else {
        [_startButton setTitle:@"Bắt đầu" forState:UIControlStateNormal];
        _startButton.backgroundColor = VNAccent();
    }
}

@end

#import "MainApplicationDelegate.h"
#import "MainApplication.h"
#import "HomeViewController.h"
#import "ModSkinViewController.h"

#import "DevViewController.h"
#import "AppSettingsViewController.h"
#import "MDTheme.h"
#import "HUDHelper.h"
#import "ESPPrefs.h"
#import "KeepAlive.h"
#import "SpringBoardOverlay.h"
#import "../../kexploit/kexploit_opa334.h" // krw_sockets_restore (extern "C")

@interface HomeSettingsTabViewController : UIViewController
@end

@implementation HomeSettingsTabViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectZero];
    title.text = @"Cài đặt";
    title.font = [UIFont systemFontOfSize:34 weight:UIFontWeightBold];
    title.textColor = [UIColor whiteColor];
    [self.view addSubview:title];

    UIButton *appearance = [UIButton buttonWithType:UIButtonTypeSystem];
    appearance.backgroundColor = [UIColor colorWithWhite:0.12 alpha:1.0];
    appearance.layer.cornerRadius = 16;
    [appearance setTitle:@"Giao diện" forState:UIControlStateNormal];
    [appearance setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    appearance.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
    [appearance addTarget:self action:@selector(openAppearance) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:appearance];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    appearance.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [title.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24],
        [title.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:28],
        [appearance.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [appearance.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20],
        [appearance.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:24],
        [appearance.heightAnchor constraintEqualToConstant:62]
    ]];
}

- (void)openAppearance {
    AppSettingsViewController *settings = [[AppSettingsViewController alloc] init];
    settings.modalPresentationStyle = UIModalPresentationOverFullScreen;
    settings.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
    [self presentViewController:settings animated:YES completion:nil];
}
@end

static void ApplyHomeTabBarStyle(UITabBar *bar) {
    if (!bar) return;
    UIColor *black = [UIColor blackColor];
    UIColor *purple = [UIColor colorWithRed:0.40 green:0.35 blue:0.96 alpha:1.0];
    UIColor *gray = [UIColor colorWithWhite:0.58 alpha:1.0];
    bar.barStyle = UIBarStyleBlack;
    bar.translucent = NO;
    bar.barTintColor = black;
    bar.backgroundColor = black;
    bar.tintColor = purple;
    bar.unselectedItemTintColor = gray;
    if (@available(iOS 13.0, *)) {
        UITabBarAppearance *appearance = [[UITabBarAppearance alloc] init];
        [appearance configureWithOpaqueBackground];
        appearance.backgroundColor = black;
        appearance.shadowColor = [UIColor colorWithWhite:0.14 alpha:1.0];
        NSDictionary *normal = @{ NSForegroundColorAttributeName: gray };
        NSDictionary *selected = @{ NSForegroundColorAttributeName: purple };
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = normal;
        appearance.stackedLayoutAppearance.normal.iconColor = gray;
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = selected;
        appearance.stackedLayoutAppearance.selected.iconColor = purple;
        bar.standardAppearance = appearance;
        if (@available(iOS 15.0, *)) bar.scrollEdgeAppearance = appearance;
    }
}

@implementation MainApplicationDelegate {
    HomeViewController *_homeViewController;
    UITabBarController *_tabController;
}

- (instancetype)init {
    self = [super init];
    return self;
}

- (void)themeDidChange {
    MDThemeLoadFromPrefs();
    self.window.backgroundColor = MDThemeBg();
    if (_tabController) {
        MDThemeApplyToTabBar(_tabController.tabBar);
        ApplyHomeTabBarStyle(_tabController.tabBar);
    }
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary<UIApplicationLaunchOptionsKey,id> *)launchOptions {
    MDThemeLoadFromPrefs();

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = MDThemeBg();

    _homeViewController = [[HomeViewController alloc] init];
    ModSkinViewController *skinVC = [[ModSkinViewController alloc] init];
    DevViewController *devVC = [[DevViewController alloc] init];
    HomeSettingsTabViewController *settingsVC = [[HomeSettingsTabViewController alloc] init];

    UINavigationController *homeNav =
        [[UINavigationController alloc] initWithRootViewController:_homeViewController];
    UINavigationController *skinNav =
        [[UINavigationController alloc] initWithRootViewController:skinVC];
    UINavigationController *devNav =
        [[UINavigationController alloc] initWithRootViewController:devVC];
    UINavigationController *settingsNav =
        [[UINavigationController alloc] initWithRootViewController:settingsVC];

    homeNav.navigationBarHidden = YES;
    skinNav.navigationBarHidden = YES;
    devNav.navigationBarHidden = YES;
    settingsNav.navigationBarHidden = YES;

    homeNav.view.userInteractionEnabled = YES;
    skinNav.view.userInteractionEnabled = YES;
    devNav.view.userInteractionEnabled = YES;
    settingsNav.view.userInteractionEnabled = YES;

    if (@available(iOS 13.0, *)) {
        homeNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Trang chủ"
                                                           image:[UIImage systemImageNamed:@"house.fill"]
                                                             tag:0];
        skinNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"ESP"
                                                           image:[UIImage systemImageNamed:@"slider.horizontal.3"]
                                                             tag:1];
        if (!skinNav.tabBarItem.image) {
            skinNav.tabBarItem.image = [UIImage systemImageNamed:@"person.crop.rectangle"];
        }
        devNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Network"
                                                          image:[UIImage systemImageNamed:@"globe"]
                                                            tag:2];
        settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Cài đặt"
                                                               image:[UIImage systemImageNamed:@"gearshape.fill"]
                                                                 tag:3];
    } else {
        homeNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Trang chủ" image:nil tag:0];
        skinNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"ESP" image:nil tag:1];
        devNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Network" image:nil tag:2];
        settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Cài đặt" image:nil tag:3];
    }

    UITabBarController *tab = [[UITabBarController alloc] init];
    tab.viewControllers = @[ homeNav, skinNav, devNav, settingsNav ];
    tab.selectedIndex = 0;
    tab.view.userInteractionEnabled = YES;
    tab.tabBar.userInteractionEnabled = YES;
    MDThemeApplyToTabBar(tab.tabBar);
    ApplyHomeTabBarStyle(tab.tabBar);
    _tabController = tab;

    self.window.rootViewController = tab;
    [self.window makeKeyAndVisible];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(themeDidChange)
                                                 name:MDThemeDidChangeNotification
                                               object:nil];

    return YES;
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    // KeepAlive must survive audio interruptions / media-server resets.
    [[KeepAlive shared] start];
    dispatch_async(dispatch_get_main_queue(), ^{
        ESPPrefsSync();
        MDThemeLoadFromPrefs();
        if (self->_tabController) {
            MDThemeApplyToTabBar(self->_tabController.tabBar);
            ApplyHomeTabBarStyle(self->_tabController.tabBar);
        }
    });
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    // Re-assert silent audio + bg task so process is not jetsammed.
    [[KeepAlive shared] start];
}

- (void)applicationWillTerminate:(UIApplication *)application {
    // Do NOT restore krw sockets — the exploit bumps so_usecount to
    // astronomically high values so sodealloc never fires. Restoring
    // (hacking usecount back) triggers sodealloc on the corrupted
    // socket → kernel panic → device respring. The leak IS the fix.
    //
    // Hide SB overlay so a killed app does not leave a ghost DrawView.
    SBoardStopOverlay();
}

@end

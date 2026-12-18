#import "MainApplicationDelegate.h"
#import "MainApplication.h"
#import "HomeViewController.h"
#import "AppSections.h"
#import "MDTheme.h"
#import "HUDHelper.h"
#import "ESPPrefs.h"
#import "KeepAlive.h"
#import "../KernelBoot.h"
#import "SpringBoardOverlay.h"
#import "../../kexploit/kexploit_opa334.h" // krw_sockets_restore (extern "C")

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
    if (_tabController) MDThemeApplyToTabBar(_tabController.tabBar);
    if (!_tabController) return;
    for (UINavigationController *nav in _tabController.viewControllers) {
        MDThemeApplyToNavigationBar(nav.navigationBar);
    }
    UIViewController *visibleController = [(UINavigationController *)_tabController.selectedViewController topViewController];
    [visibleController setNeedsStatusBarAppearanceUpdate];
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary<UIApplicationLaunchOptionsKey,id> *)launchOptions {
    MDThemeLoadFromPrefs();

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = MDThemeBg();

    _homeViewController = [[HomeViewController alloc] init];
    ESPOptionsViewController *espVC = [[ESPOptionsViewController alloc] init];
    SettingsListViewController *settingsVC = [[SettingsListViewController alloc] initWithStyle:UITableViewStyleInsetGrouped];

    UINavigationController *homeNav =
        [[UINavigationController alloc] initWithRootViewController:_homeViewController];
    UINavigationController *espNav =
        [[UINavigationController alloc] initWithRootViewController:espVC];
    UINavigationController *settingsNav =
        [[UINavigationController alloc] initWithRootViewController:settingsVC];

    homeNav.navigationBarHidden = YES;
    homeNav.view.userInteractionEnabled = YES;
    espNav.view.userInteractionEnabled = YES;
    settingsNav.view.userInteractionEnabled = YES;

    if (@available(iOS 13.0, *)) {
        homeNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Trang chủ"
                                                           image:[UIImage systemImageNamed:@"house.fill"]
                                                             tag:0];
        espNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"ESP"
                                                           image:[UIImage systemImageNamed:@"slider.horizontal.3"]
                                                             tag:1];
        settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Cài đặt"
                                                          image:[UIImage systemImageNamed:@"gearshape.fill"]
                                                            tag:2];
    } else {
        homeNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Trang chủ" image:nil tag:0];
        espNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"ESP" image:nil tag:1];
        settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Cài đặt" image:nil tag:2];
    }

    UITabBarController *tab = [[UITabBarController alloc] init];
    tab.viewControllers = @[ homeNav, espNav, settingsNav ];
    tab.selectedIndex = 0;
    tab.view.userInteractionEnabled = YES;
    tab.tabBar.userInteractionEnabled = YES;
    MDThemeApplyToTabBar(tab.tabBar);
    MDThemeApplyToNavigationBar(homeNav.navigationBar);
    MDThemeApplyToNavigationBar(espNav.navigationBar);
    MDThemeApplyToNavigationBar(settingsNav.navigationBar);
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
    // KeepAlive is only needed while the Hub overlay is active.
    if (kernelBootHubActive()) [[KeepAlive shared] start];
    dispatch_async(dispatch_get_main_queue(), ^{
        ESPPrefsSync();
        MDThemeLoadFromPrefs();
        if (self->_tabController) {
            MDThemeApplyToTabBar(self->_tabController.tabBar);
            for (UINavigationController *nav in self->_tabController.viewControllers) {
                MDThemeApplyToNavigationBar(nav.navigationBar);
            }
            UIViewController *visibleController = [(UINavigationController *)self->_tabController.selectedViewController topViewController];
            [visibleController setNeedsStatusBarAppearanceUpdate];
        }
    });
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    // Re-assert silent audio + bg task while the Hub is active.
    if (kernelBootHubActive()) [[KeepAlive shared] start];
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

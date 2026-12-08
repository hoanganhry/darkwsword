#import "MainApplicationDelegate.h"
#import "MainApplication.h"
#import "HomeViewController.h"
#import "HomeDashboardViewController.h"

#import "DevViewController.h"
#import "MDTheme.h"
#import "HUDHelper.h"
#import "ESPPrefs.h"
#import "KeepAlive.h"
#import "../KernelBoot.h"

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
    HomeDashboardViewController *_homeViewController;
    HomeViewController *_featureViewController;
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

    _featureViewController = [[HomeViewController alloc] init];
    _homeViewController = [[HomeDashboardViewController alloc] initWithFeatureController:_featureViewController];
    DevViewController *devVC = [[DevViewController alloc] init];

    UINavigationController *homeNav =
        [[UINavigationController alloc] initWithRootViewController:_homeViewController];
    UINavigationController *espNav =
        [[UINavigationController alloc] initWithRootViewController:_featureViewController];
    UINavigationController *settingsNav =
        [[UINavigationController alloc] initWithRootViewController:devVC];

    homeNav.navigationBarHidden = YES;
    espNav.navigationBarHidden = YES;
    settingsNav.navigationBarHidden = YES;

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
        if (!espNav.tabBarItem.image) {
            espNav.tabBarItem.image = [UIImage systemImageNamed:@"person.crop.rectangle"];
        }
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
    if (IsHUDEnabled() || kernelBootActive()) [[KeepAlive shared] start];
    else [[KeepAlive shared] stop];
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
    if (IsHUDEnabled() || kernelBootActive()) [[KeepAlive shared] start];
    else [[KeepAlive shared] stop];
}

- (void)applicationWillTerminate:(UIApplication *)application {
    (void)application;
    // Do not perform remote SpringBoard teardown while the process is exiting.
    // The remote call can race process/kernel cleanup after the exploit. The
    // user can turn the HUD off explicitly before closing the app.
}

@end

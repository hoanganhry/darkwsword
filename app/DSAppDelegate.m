// DarkSword app - app delegate
#import "DSAppDelegate.h"
#import "DSControlViewController.h"

@implementation DSAppDelegate

- (BOOL)application:(UIApplication *)app
    didFinishLaunchingWithOptions:(NSDictionary *)opts {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    DSControlViewController *vc = [DSControlViewController new];
    UINavigationController *nav =
        [[UINavigationController alloc] initWithRootViewController:vc];
    nav.navigationBar.barStyle = UIBarStyleBlack;
    nav.navigationBar.translucent = YES;
    self.window.rootViewController = nav;
    [self.window makeKeyAndVisible];

    // man hinh khong tu tat khi dang chinh offset / test
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    return YES;
}

@end

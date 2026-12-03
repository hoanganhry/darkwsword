// DarkSword - overlay host (SpringBoard)
//
// - 1 UIWindow trong suot tren cung, khong chan touch (tru menu)
// - CADisplayLink 60fps: cap nhat ESP + aim
// - menu noi, keo tha duoc, goc phai tren
#import <UIKit/UIKit.h>
#import <SpringBoard/SpringBoard.h>

#import "DSGame.h"
#import "DSMenuView.h"
#import "DSOverlayView.h"

static UIWindow *gWindow = nil;
static DSOverlayView *gOverlay = nil;
static DSMenuView *gMenu = nil;
static CADisplayLink *gLink = nil;
static NSTimeInterval gLast = 0;

@class DSProxy;

@interface DSOverlayWindow : UIWindow
@end

@implementation DSOverlayWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *v = [super hitTest:point withEvent:event];
    if (v == self || v == gOverlay) return nil;  // cho xuyen qua
    return v;
}
@end

@interface DSProxy : NSObject
- (void)tick:(CADisplayLink *)link;
@end

@implementation DSProxy
- (void)tick:(CADisplayLink *)link {
    NSTimeInterval now = CACurrentMediaTime();
    float dt = (float)(now - gLast);
    gLast = now;
    if (dt <= 0.f || dt > 0.5f) dt = 1.f / 60.f;

    if (!gOverlay) return;
    [[DSGameEngine shared] tickWithDelta:dt screenSize:gOverlay.bounds.size];
    [gOverlay setNeedsDisplay];

    static int frame = 0;
    if ((++frame % 30) == 0) [gMenu refresh];
}
@end

static void DSBuildUI(void) {
    if (gWindow) return;
    CGRect screen = [UIScreen mainScreen].bounds;

    gWindow = [[DSOverlayWindow alloc] initWithFrame:screen];
    gWindow.windowLevel = UIWindowLevelAlert + 100;
    gWindow.backgroundColor = [UIColor clearColor];
    gWindow.rootViewController = [UIViewController new];
    gWindow.rootViewController.view.backgroundColor = [UIColor clearColor];

    gOverlay = [[DSOverlayView alloc] initWithFrame:screen];
    [gWindow.rootViewController.view addSubview:gOverlay];

    CGRect mf = CGRectMake(screen.size.width - 236, 64, 224, 470);
    gMenu = [[DSMenuView alloc] initWithFrame:mf];
    [gWindow.rootViewController.view addSubview:gMenu];

    gWindow.hidden = NO;

    [[DSGameEngine shared] loadConfigFromDisk];

    gLast = CACurrentMediaTime();
    static DSProxy *proxy = nil;
    proxy = [DSProxy new];
    gLink = [CADisplayLink displayLinkWithTarget:proxy selector:@selector(tick:)];
    [gLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

%hook SpringBoard
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
                       DSBuildUI();
                   });
}
%end

%hook SBHomeScreenViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (gWindow) {
        gWindow.hidden = NO;
    }
}
%end

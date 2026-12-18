#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, HubDisplayState) {
    HubDisplayStateOff,
    HubDisplayStateStarting,
    HubDisplayStateOn,
};

@interface HubHomeView : UIView
@property (nonatomic, strong, readonly) UIButton *hubButton;
@property (nonatomic, strong, readonly) UIButton *resetButton;
@property (nonatomic, strong, readonly) UIButton *openGameButton;
- (void)showGameRunning:(BOOL)running;
- (void)showHubState:(HubDisplayState)state;
- (void)appendActivity:(NSString *)message;
- (void)applyTheme;
@end

#import <UIKit/UIKit.h>

@interface HomeViewController : UIViewController
- (void)refreshHUDState;
- (void)toggleHubFromHome;
- (void)turnHubOffFromHome;
- (BOOL)isHubActive;
- (BOOL)isGameRunning;
- (NSString *)currentLogText;
- (void)clearLogFromHome;
@end

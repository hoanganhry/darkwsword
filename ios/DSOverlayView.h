// DarkSword - lop ve ESP (CoreGraphics, khong can Unity)
#import <UIKit/UIKit.h>
#import "DSGame.h"

@interface DSOverlayView : UIView
@property(nonatomic, strong) UIColor *boxColor;
@property(nonatomic, strong) UIColor *targetColor;
@property(nonatomic, strong) UIColor *textColor;
@property(nonatomic, assign) BOOL showSkeleton;
@end

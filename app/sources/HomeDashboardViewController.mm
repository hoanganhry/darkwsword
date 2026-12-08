#import "HomeDashboardViewController.h"
#import "HomeViewController.h"

@interface HomeDashboardViewController ()
@property (nonatomic, weak) HomeViewController *featureController;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIView *deviceCard;
@property (nonatomic, strong) UILabel *deviceCaption;
@property (nonatomic, strong) UILabel *deviceLabel;
@property (nonatomic, strong) UIImageView *deviceIcon;
@property (nonatomic, strong) UIView *statusDot;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *actionLabel;
@property (nonatomic, strong) UIButton *hubButton;
@property (nonatomic, strong) UILabel *logLabel;
@property (nonatomic, strong) UIView *logCard;
@property (nonatomic, strong) UITextView *logTextView;
@property (nonatomic, strong) UIButton *logCopyControl;
@property (nonatomic, strong) UIButton *clearButton;
@property (nonatomic, strong) NSTimer *refreshTimer;
@end

@implementation HomeDashboardViewController

- (instancetype)initWithFeatureController:(HomeViewController *)featureController {
    self = [super init];
    if (self) _featureController = featureController;
    return self;
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    [self.featureController loadViewIfNeeded];

    UIColor *cardColor = [UIColor colorWithRed:0.105 green:0.105 blue:0.115 alpha:1.0];
    UIColor *accent = [UIColor colorWithRed:0.40 green:0.35 blue:0.96 alpha:1.0];
    UIColor *muted = [UIColor colorWithWhite:0.58 alpha:1.0];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _titleLabel.text = @"Hoàng Xuân Tú";
    _titleLabel.font = [UIFont systemFontOfSize:36 weight:UIFontWeightHeavy];
    _titleLabel.textColor = UIColor.whiteColor;
    _titleLabel.adjustsFontSizeToFitWidth = YES;
    _titleLabel.minimumScaleFactor = 0.75;
    [self.view addSubview:_titleLabel];

    _deviceCard = [[UIView alloc] initWithFrame:CGRectZero];
    _deviceCard.backgroundColor = cardColor;
    _deviceCard.layer.cornerRadius = 18;
    [self.view addSubview:_deviceCard];

    _deviceCaption = [[UILabel alloc] initWithFrame:CGRectZero];
    _deviceCaption.text = @"Thiết bị của bạn";
    _deviceCaption.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    _deviceCaption.textColor = muted;
    [_deviceCard addSubview:_deviceCaption];

    UIDevice *device = [UIDevice currentDevice];
    _deviceLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _deviceLabel.text = device.model;
    _deviceLabel.font = [UIFont systemFontOfSize:23 weight:UIFontWeightBold];
    _deviceLabel.textColor = UIColor.whiteColor;
    _deviceLabel.adjustsFontSizeToFitWidth = YES;
    _deviceLabel.minimumScaleFactor = 0.7;
    [_deviceCard addSubview:_deviceLabel];

    UIImageSymbolConfiguration *phoneConfig = [UIImageSymbolConfiguration configurationWithPointSize:34 weight:UIImageSymbolWeightRegular];
    _deviceIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"iphone" withConfiguration:phoneConfig]];
    _deviceIcon.tintColor = accent;
    [_deviceCard addSubview:_deviceIcon];

    _statusDot = [[UIView alloc] initWithFrame:CGRectZero];
    _statusDot.layer.cornerRadius = 5;
    [_deviceCard addSubview:_statusDot];

    _statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _statusLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    [_deviceCard addSubview:_statusLabel];

    _actionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _actionLabel.text = @"ACTION";
    _actionLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    _actionLabel.textColor = muted;
    [self.view addSubview:_actionLabel];

    _hubButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _hubButton.backgroundColor = cardColor;
    _hubButton.layer.cornerRadius = 16;
    _hubButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    _hubButton.tintColor = accent;
    _hubButton.titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
    [_hubButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    UIImageSymbolConfiguration *powerConfig = [UIImageSymbolConfiguration configurationWithPointSize:28 weight:UIImageSymbolWeightRegular];
    [_hubButton setImage:[UIImage systemImageNamed:@"power" withConfiguration:powerConfig] forState:UIControlStateNormal];
    _hubButton.imageEdgeInsets = UIEdgeInsetsMake(0, 22, 0, 18);
    _hubButton.titleEdgeInsets = UIEdgeInsetsMake(0, 28, 0, 0);
    [_hubButton addTarget:self action:@selector(toggleHub) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_hubButton];

    _logLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _logLabel.text = @"LOG";
    _logLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    _logLabel.textColor = muted;
    [self.view addSubview:_logLabel];

    _logCopyControl = [UIButton buttonWithType:UIButtonTypeSystem];
    [_logCopyControl setImage:[UIImage systemImageNamed:@"doc.on.doc"] forState:UIControlStateNormal];
    _logCopyControl.tintColor = muted;
    [_logCopyControl addTarget:self action:@selector(copyLog) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_logCopyControl];

    _clearButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_clearButton setImage:[UIImage systemImageNamed:@"trash"] forState:UIControlStateNormal];
    _clearButton.tintColor = muted;
    [_clearButton addTarget:self action:@selector(clearLog) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_clearButton];

    _logCard = [[UIView alloc] initWithFrame:CGRectZero];
    _logCard.backgroundColor = cardColor;
    _logCard.layer.cornerRadius = 18;
    [self.view addSubview:_logCard];

    _logTextView = [[UITextView alloc] initWithFrame:CGRectZero];
    _logTextView.backgroundColor = UIColor.clearColor;
    _logTextView.textColor = muted;
    _logTextView.font = [UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightRegular];
    _logTextView.text = @"Hello World";
    _logTextView.editable = NO;
    _logTextView.selectable = YES;
    _logTextView.textContainerInset = UIEdgeInsetsMake(10, 10, 10, 10);
    [_logCard addSubview:_logTextView];

    [self refreshState];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshState];
    [self.refreshTimer invalidate];
    self.refreshTimer = [NSTimer scheduledTimerWithTimeInterval:0.75
                                                        target:self
                                                      selector:@selector(refreshTimerFired:)
                                                      userInfo:nil
                                                       repeats:YES];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.refreshTimer invalidate];
    self.refreshTimer = nil;
}

- (void)dealloc {
    [_refreshTimer invalidate];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UIEdgeInsets insets = self.view.safeAreaInsets;
    CGFloat width = self.view.bounds.size.width;
    CGFloat height = self.view.bounds.size.height;
    CGFloat pad = 20;
    CGFloat cardWidth = MAX(0, width - pad * 2);
    CGFloat y = insets.top + 16;

    _titleLabel.frame = CGRectMake(pad, y, cardWidth, 44);
    y = CGRectGetMaxY(_titleLabel.frame) + 16;

    CGFloat deviceHeight = 132;
    _deviceCard.frame = CGRectMake(pad, y, cardWidth, deviceHeight);
    _deviceCaption.frame = CGRectMake(20, 16, cardWidth - 82, 24);
    _deviceLabel.frame = CGRectMake(20, 44, cardWidth - 86, 34);
    _deviceIcon.frame = CGRectMake(cardWidth - 54, 22, 34, 44);
    _statusDot.frame = CGRectMake(21, 94, 10, 10);
    _statusLabel.frame = CGRectMake(40, 86, cardWidth - 58, 26);
    y = CGRectGetMaxY(_deviceCard.frame) + 22;

    _actionLabel.frame = CGRectMake(pad + 1, y, cardWidth - 2, 20);
    y = CGRectGetMaxY(_actionLabel.frame) + 10;
    _hubButton.frame = CGRectMake(pad, y, cardWidth, 62);
    y = CGRectGetMaxY(_hubButton.frame) + 24;

    _logLabel.frame = CGRectMake(pad + 1, y, cardWidth - 96, 24);
    _logCopyControl.frame = CGRectMake(width - pad - 86, y - 3, 36, 32);
    _clearButton.frame = CGRectMake(width - pad - 42, y - 3, 36, 32);
    y = CGRectGetMaxY(_logLabel.frame) + 10;
    CGFloat logHeight = MIN(250, MAX(150, height * 0.27));
    _logCard.frame = CGRectMake(pad, y, cardWidth, logHeight);
    _logTextView.frame = CGRectInset(_logCard.bounds, 8, 6);
}

- (void)toggleHub {
    [self.featureController loadViewIfNeeded];
    if ([self.featureController isHubActive]) [self.featureController turnHubOffFromHome];
    else [self.featureController toggleHubFromHome];
    [self refreshState];
}

- (void)refreshTimerFired:(NSTimer *)timer {
    (void)timer;
    [self refreshState];
}

- (void)refreshState {
    if (!self.isViewLoaded || !self.featureController) return;
    BOOL gameRunning = [self.featureController isGameRunning];
    BOOL hubRunning = [self.featureController isHubActive];
    UIColor *accent = [UIColor colorWithRed:0.40 green:0.35 blue:0.96 alpha:1.0];
    UIColor *red = [UIColor colorWithRed:1.0 green:0.23 blue:0.19 alpha:1.0];
    _statusDot.backgroundColor = gameRunning ? accent : red;
    _statusLabel.textColor = gameRunning ? accent : [UIColor colorWithWhite:0.68 alpha:1.0];
    _statusLabel.text = gameRunning ? @"Free Fire đang chạy" : @"Free Fire chưa mở";
    [_hubButton setTitle:hubRunning ? @"Tắt HUD" : @"Open HUD" forState:UIControlStateNormal];
    NSString *latestLog = [self.featureController currentLogText];
    if (![_logTextView.text isEqualToString:latestLog]) {
        _logTextView.text = latestLog;
        [_logTextView scrollRangeToVisible:NSMakeRange(_logTextView.text.length, 0)];
    }
}

- (void)copyLog {
    [UIPasteboard generalPasteboard].string = _logTextView.text ?: @"";
}

- (void)clearLog {
    [self.featureController clearLogFromHome];
    _logTextView.text = @"";
}

@end

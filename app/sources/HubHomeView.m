#import "HubHomeView.h"
#import "MDTheme.h"

static UILabel *HomeLabel(NSString *text, UIFontTextStyle style, CGFloat size, UIFontWeight weight) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.numberOfLines = 0;
    label.font = [[UIFontMetrics metricsForTextStyle:style] scaledFontForFont:MDThemeFont(size, weight)];
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}

static UIStackView *HomeStack(NSArray<UIView *> *views, UILayoutConstraintAxis axis, CGFloat spacing) {
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:views];
    stack.axis = axis;
    stack.spacing = spacing;
    return stack;
}

static UIButton *JournalButton(NSString *symbol, NSString *label, id target, SEL action) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    button.accessibilityLabel = label;
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [button.widthAnchor constraintEqualToConstant:44],
        [button.heightAnchor constraintEqualToConstant:44]
    ]];
    return button;
}

@implementation HubHomeView {
    UILabel *_brandLabel;
    UIView *_deviceCard;
    UIImageView *_deviceIcon;
    UILabel *_deviceCaption;
    UILabel *_deviceName;
    UILabel *_appVersion;
    UIView *_divider;
    UILabel *_gameStatus;
    UILabel *_actionHeading;
    UILabel *_hubStatus;
    UIStackView *_actions;
    UILabel *_journalHeading;
    UIButton *_copyButton;
    UIButton *_clearButton;
    UITextView *_journal;
    NSMutableArray<NSString *> *_entries;
    NSDateFormatter *_time;
    HubDisplayState _state;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _entries = [NSMutableArray array];
    _time = [NSDateFormatter new];
    _time.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    _time.dateFormat = @"HH:mm:ss";

    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    scroll.alwaysBounceVertical = YES;
    [self addSubview:scroll];

    _brandLabel = HomeLabel([NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleDisplayName"] ?: @"Tu be bong",
                            UIFontTextStyleLargeTitle, 32, UIFontWeightBold);
    _brandLabel.accessibilityTraits |= UIAccessibilityTraitHeader;
    [self buildDeviceCard];
    _actionHeading = HomeLabel(@"Điều khiển", UIFontTextStyleHeadline, 19, UIFontWeightSemibold);
    _actionHeading.accessibilityTraits |= UIAccessibilityTraitHeader;
    _hubStatus = HomeLabel(nil, UIFontTextStyleCaption1, 13, UIFontWeightMedium);
    _hubStatus.textAlignment = NSTextAlignmentRight;
    UIStackView *actionHeader = HomeStack(@[_actionHeading, _hubStatus], UILayoutConstraintAxisHorizontal, 12);
    actionHeader.alignment = UIStackViewAlignmentFirstBaseline;

    _hubButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _resetButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *reset = [UIButtonConfiguration tintedButtonConfiguration];
    reset.title = @"Tắt hết";
    reset.cornerStyle = UIButtonConfigurationCornerStyleLarge;
    _resetButton.configuration = reset;
    _actions = HomeStack(@[_hubButton, _resetButton], UILayoutConstraintAxisHorizontal, 10);
    [_resetButton setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [NSLayoutConstraint activateConstraints:@[
        [_hubButton.heightAnchor constraintGreaterThanOrEqualToConstant:54],
        [_resetButton.heightAnchor constraintGreaterThanOrEqualToConstant:44]
    ]];

    _journalHeading = HomeLabel(@"Nhật ký", UIFontTextStyleHeadline, 19, UIFontWeightSemibold);
    _journalHeading.accessibilityTraits |= UIAccessibilityTraitHeader;
    _copyButton = JournalButton(@"doc.on.doc", @"Sao chép nhật ký", self, @selector(copyJournal));
    _clearButton = JournalButton(@"trash", @"Xóa nhật ký", self, @selector(clearJournal));
    UIStackView *journalHeader = HomeStack(@[_journalHeading, _copyButton, _clearButton],
                                           UILayoutConstraintAxisHorizontal, 2);
    journalHeader.alignment = UIStackViewAlignmentCenter;
    _journal = [UITextView new];
    _journal.editable = NO;
    _journal.selectable = YES;
    _journal.accessibilityLabel = @"Nội dung nhật ký";
    _journal.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleFootnote]
        scaledFontForFont:[UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular]];
    _journal.adjustsFontForContentSizeCategory = YES;
    _journal.layer.cornerRadius = 16;
    _journal.layer.cornerCurve = kCACornerCurveContinuous;
    _journal.layer.borderWidth = 1;
    _journal.textContainerInset = UIEdgeInsetsMake(16, 16, 16, 16);
    _journal.textContainer.lineFragmentPadding = 0;

    UIStackView *column = HomeStack(@[_brandLabel, _deviceCard, actionHeader, _actions, journalHeader, _journal],
                                    UILayoutConstraintAxisVertical, 8);
    [column setCustomSpacing:20 afterView:_brandLabel];
    [column setCustomSpacing:24 afterView:_deviceCard];
    [column setCustomSpacing:16 afterView:_actions];
    column.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:column];
    UILayoutGuide *viewport = scroll.frameLayoutGuide;
    UILayoutGuide *content = scroll.contentLayoutGuide;
    UILayoutGuide *safe = self.safeAreaLayoutGuide;
    // Keep the dashboard full-width on phones; intrinsic label sizes must not
    // shrink the entire column and force button/card text into vertical wraps.
    NSLayoutConstraint *preferredWidth = [column.widthAnchor constraintEqualToAnchor:viewport.widthAnchor constant:-36];
    preferredWidth.priority = UILayoutPriorityRequired - 1;
    NSLayoutConstraint *journalHeight = [_journal.heightAnchor constraintEqualToConstant:180];
    journalHeight.priority = UILayoutPriorityFittingSizeLevel;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [content.widthAnchor constraintEqualToAnchor:viewport.widthAnchor],
        [column.centerXAnchor constraintEqualToAnchor:content.centerXAnchor],
        [column.widthAnchor constraintLessThanOrEqualToAnchor:viewport.widthAnchor constant:-36],
        [column.widthAnchor constraintLessThanOrEqualToConstant:620], preferredWidth,
        [column.topAnchor constraintEqualToAnchor:content.topAnchor constant:12],
        [column.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-20],
        [column.heightAnchor constraintGreaterThanOrEqualToAnchor:viewport.heightAnchor constant:-32],
        [_journal.heightAnchor constraintGreaterThanOrEqualToConstant:152], journalHeight
    ]];
    [self updateActionLayout];
    [self showGameRunning:NO];
    [self applyTheme];
    [self updateJournal];
    return self;
}

- (void)buildDeviceCard {
    UIDevice *device = UIDevice.currentDevice;
    BOOL isPad = device.userInterfaceIdiom == UIUserInterfaceIdiomPad;
    _deviceCard = MDThemeMakeCard();
    _deviceCard.layer.cornerCurve = kCACornerCurveContinuous;
    _deviceIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:isPad ? @"ipad" : @"iphone"]];
    _deviceIcon.contentMode = UIViewContentModeCenter;
    _deviceIcon.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:25];
    _deviceIcon.layer.cornerRadius = 13;
    _deviceIcon.clipsToBounds = YES;
    _deviceCaption = HomeLabel(@"Thiết bị của bạn", UIFontTextStyleSubheadline, 14, UIFontWeightMedium);
    NSString *deviceText = [NSString stringWithFormat:@"%@ · %@ %@", device.model, device.systemName, device.systemVersion];
    _deviceName = HomeLabel(deviceText, UIFontTextStyleTitle2, 22, UIFontWeightBold);
    NSString *version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    _appVersion = HomeLabel(version.length ? [@"Bản ứng dụng " stringByAppendingString:version] : nil,
                            UIFontTextStyleCaption1, 13, UIFontWeightRegular);
    _appVersion.hidden = !version.length;
    UIStackView *summary = HomeStack(@[_deviceCaption, _deviceName, _appVersion], UILayoutConstraintAxisVertical, 3);
    UIStackView *deviceRow = HomeStack(@[_deviceIcon, summary], UILayoutConstraintAxisHorizontal, 14);
    deviceRow.alignment = UIStackViewAlignmentCenter;
    _divider = [UIView new];
    _gameStatus = HomeLabel(nil, UIFontTextStyleSubheadline, 14, UIFontWeightMedium);
    _openGameButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [_openGameButton setTitle:@"Mở game" forState:UIControlStateNormal];
    UIStackView *footer = HomeStack(@[_gameStatus, _openGameButton], UILayoutConstraintAxisHorizontal, 10);
    footer.alignment = UIStackViewAlignmentCenter;
    [_openGameButton setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *body = HomeStack(@[deviceRow, _divider, footer], UILayoutConstraintAxisVertical, 4);
    [body setCustomSpacing:16 afterView:deviceRow];
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [_deviceCard addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [_deviceIcon.widthAnchor constraintEqualToConstant:48],
        [_deviceIcon.heightAnchor constraintEqualToConstant:48],
        [_divider.heightAnchor constraintEqualToConstant:1],
        [_openGameButton.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [body.topAnchor constraintEqualToAnchor:_deviceCard.topAnchor constant:18],
        [body.bottomAnchor constraintEqualToAnchor:_deviceCard.bottomAnchor constant:-4],
        [body.leadingAnchor constraintEqualToAnchor:_deviceCard.leadingAnchor constant:16],
        [body.trailingAnchor constraintEqualToAnchor:_deviceCard.trailingAnchor constant:-16]
    ]];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self updateActionLayout];
}

- (void)updateActionLayout {
    _actions.axis = UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory)
        ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
}

- (void)applyTheme {
    self.backgroundColor = MDThemeBg();
    self.tintColor = MDThemeAccent();
    _deviceCard.backgroundColor = _journal.backgroundColor = MDThemePanel();
    _deviceCard.layer.borderColor = _journal.layer.borderColor = MDThemeLine().CGColor;
    _deviceIcon.backgroundColor = MDThemeAccentSoft(0.16);
    _deviceIcon.tintColor = MDThemeAccent();
    _divider.backgroundColor = MDThemeLine();
    _brandLabel.textColor = _deviceName.textColor = _actionHeading.textColor = _journalHeading.textColor = MDThemeText();
    _deviceCaption.textColor = _appVersion.textColor = _gameStatus.textColor = MDThemeMuted();
    _journal.textColor = MDThemeMuted();
    _copyButton.tintColor = _clearButton.tintColor = MDThemeMuted();
    [self styleHubButton];
}

- (void)showGameRunning:(BOOL)running {
    _gameStatus.text = running ? @"Free Fire đang chạy" : @"Game chưa chạy";
}

- (void)showHubState:(HubDisplayState)state {
    if (_state == state) return;
    _state = state;
    [self styleHubButton];
}

- (void)styleHubButton {
    BOOL active = _state == HubDisplayStateOn;
    BOOL pending = _state == HubDisplayStateStarting;
    UIButtonConfiguration *button = [UIButtonConfiguration filledButtonConfiguration];
    button.title = active ? @"Tắt Hub" : (pending ? @"Đang bật…" : @"Bật Hub");
    button.image = [UIImage systemImageNamed:@"power"];
    button.showsActivityIndicator = pending;
    button.imagePadding = 10;
    button.cornerStyle = UIButtonConfigurationCornerStyleLarge;
    button.baseBackgroundColor = active ? MDThemePanel2() : MDThemeAccent();
    button.baseForegroundColor = active ? MDThemeAccent() : [UIColor whiteColor];
    _hubButton.configuration = button;
    _hubButton.titleLabel.numberOfLines = 1;
    _hubButton.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    _hubStatus.text = active ? @"Đang bật" : (pending ? @"Đang khởi tạo" : @"Đang tắt");
    _hubStatus.textColor = active ? MDThemeAccent() : MDThemeMuted();
}

- (void)appendActivity:(NSString *)message {
    if (_entries.count == 100) [_entries removeObjectAtIndex:0];
    [_entries addObject:[NSString stringWithFormat:@"%@  %@", [_time stringFromDate:[NSDate date]], message]];
    [self updateJournal];
    [_journal scrollRangeToVisible:NSMakeRange(_journal.text.length, 0)];
}

- (void)updateJournal {
    BOOL hasEntries = _entries.count != 0;
    _journal.text = hasEntries ? [_entries componentsJoinedByString:@"\n"] : @"Chưa có hoạt động.";
    _copyButton.enabled = _clearButton.enabled = hasEntries;
}

- (void)copyJournal {
    if (!_entries.count) return;
    UIPasteboard.generalPasteboard.string = _journal.text;
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, @"Đã sao chép nhật ký");
}

- (void)clearJournal {
    [_entries removeAllObjects];
    [self updateJournal];
}
@end

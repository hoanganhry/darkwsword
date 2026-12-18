#import "AppSections.h"
#import "MDTheme.h"
#import "ESPPrefs.h"
#import "esp.h"
#import <SafariServices/SafariServices.h>

NSNotificationName const HubOptionsDidResetNotification = @"HubOptionsDidResetNotification";

@interface ESPOptionsViewController ()
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIView *contentView;
@property (nonatomic, strong) UIView *togglesCard;
@property (nonatomic, strong) UILabel *aimbotLabel;
@property (nonatomic, strong) UISwitch *aimbotSwitch;
@property (nonatomic, strong) UILabel *aimBehindWallLabel;
@property (nonatomic, strong) UISwitch *aimBehindWallSwitch;
@property (nonatomic, strong) UILabel *silentAimLabel;
@property (nonatomic, strong) UISwitch *silentAimSwitch;
@property (nonatomic, strong) UILabel *camLabel;
@property (nonatomic, strong) UISwitch *camSwitch;
@property (nonatomic, strong) UISlider *camSlider;
@property (nonatomic, strong) UILabel *camValueLabel;

@property (nonatomic, strong) UIView *espCard;
@property (nonatomic, strong) UILabel *espCardTitle;
@property (nonatomic, strong) UILabel *espLabel;
@property (nonatomic, strong) UISwitch *espSwitch;
@property (nonatomic, strong) UILabel *espBoxLabel;
@property (nonatomic, strong) UISwitch *espBoxSwitch;
@property (nonatomic, strong) UILabel *espLineLabel;
@property (nonatomic, strong) UISwitch *espLineSwitch;
@property (nonatomic, strong) UILabel *espBoneLabel;
@property (nonatomic, strong) UISwitch *espBoneSwitch;
@property (nonatomic, strong) UILabel *espHealthLabel;
@property (nonatomic, strong) UISwitch *espHealthSwitch;
@property (nonatomic, strong) UILabel *espCountLabel;
@property (nonatomic, strong) UISwitch *espCountSwitch;
@property (nonatomic, strong) UILabel *espDistanceLimitLabel;
@property (nonatomic, strong) UISlider *espDistanceLimitSlider;
@property (nonatomic, strong) UILabel *espDistanceLimitValueLabel;

@property (nonatomic, strong) UIView *aimCard;
@property (nonatomic, strong) UILabel *fovLabel;
@property (nonatomic, strong) UISlider *fovSlider;
@property (nonatomic, strong) UILabel *fovValueLabel;
@property (nonatomic, strong) UILabel *triggerLabel;
@property (nonatomic, strong) UISegmentedControl *triggerSegment;
@property (nonatomic, strong) UILabel *aimPosLabel;
@property (nonatomic, strong) UISegmentedControl *aimPosSegment;

@property (nonatomic, strong) UILabel *versionSectionLabel;
@property (nonatomic, strong) UIButton *ffCard;
@property (nonatomic, strong) UIImageView *ffIconView;
@property (nonatomic, strong) UILabel *ffNameLabel;

@property (nonatomic, strong) UIView *licenseCard;
@property (nonatomic, strong) UILabel *licenseTitleLabel;
@property (nonatomic, strong) UILabel *licenseValueLabel;

@property (nonatomic, strong) UIView *authCard;
@property (nonatomic, strong) UILabel *authTitleLabel;
@property (nonatomic, strong) UILabel *authValueLabel;

@property (nonatomic, strong) UIView *supportCard;
@property (nonatomic, strong) UILabel *supportTitleLabel;
@property (nonatomic, strong) UILabel *supportSubtitleLabel;
@property (nonatomic, strong) UIButton *joinButton;
@property (nonatomic, strong) UIButton *dnsAntibanButton;   // ✅ NÚT MỚI

@property (nonatomic, strong) UIView *extraCard;
@property (nonatomic, strong) UILabel *autoCleanLabel;
@property (nonatomic, strong) UISwitch *autoCleanSwitch;
@property (nonatomic, strong) UILabel *authorizationLabel;
@property (nonatomic, strong) UIButton *authorizationButton;

@end

@implementation ESPOptionsViewController

- (UIStatusBarStyle)preferredStatusBarStyle {
    return MDThemeIsLight() ? UIStatusBarStyleDarkContent : UIStatusBarStyleLightContent;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"ESP";
    _scrollView = [UIScrollView new];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:_scrollView];
    _contentView = [UIView new];
    [_scrollView addSubview:_contentView];

    // Toggles card
    _togglesCard = MDThemeMakeCard();
    [_contentView addSubview:_togglesCard];

    _aimbotLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _aimbotLabel.text = @"Aimbot";
    _aimbotLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _aimbotLabel.textColor = MDThemeText();
    [_togglesCard addSubview:_aimbotLabel];
    _aimbotSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _aimbotSwitch.onTintColor = MDThemeAccent();
    _aimbotSwitch.on = ESPPrefsBool(@"Aimbot", NO);
    [_aimbotSwitch addTarget:self action:@selector(aimbotSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_aimbotSwitch];

    _aimBehindWallLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _aimBehindWallLabel.text = @"Aim Behind Wall";
    _aimBehindWallLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _aimBehindWallLabel.textColor = MDThemeText();
    [_togglesCard addSubview:_aimBehindWallLabel];

    _aimBehindWallSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _aimBehindWallSwitch.onTintColor = MDThemeAccent();
    _aimBehindWallSwitch.on = ESPPrefsBool(@"AimBehindWall", NO);
    [_aimBehindWallSwitch addTarget:self action:@selector(aimBehindWallSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_aimBehindWallSwitch];

    _silentAimLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _silentAimLabel.text = @"Silent Aim";
    _silentAimLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _silentAimLabel.textColor = MDThemeText();
    [_togglesCard addSubview:_silentAimLabel];
    _silentAimSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _silentAimSwitch.onTintColor = MDThemeAccent();
    _silentAimSwitch.on = ESPPrefsBool(@"AimSilent", NO);
    [_silentAimSwitch addTarget:self action:@selector(silentAimSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_silentAimSwitch];

    _camLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _camLabel.text = @"Camera Xa (CamPC)";
    _camLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _camLabel.textColor = MDThemeText();
    [_togglesCard addSubview:_camLabel];
    _camSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _camSwitch.onTintColor = MDThemeAccent();
    _camSwitch.on = ESPPrefsBool(@"CamPC", NO);
    [_camSwitch addTarget:self action:@selector(camSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_camSwitch];

    _camSlider = [[UISlider alloc] initWithFrame:CGRectZero];
    _camSlider.minimumValue = 0.0f;
    _camSlider.maximumValue = 150.0f;
    _camSlider.value = ESPPrefsFloat(@"CamPCValue", 30.0f);
    _camSlider.minimumTrackTintColor = MDThemeAccent();
    [_camSlider addTarget:self action:@selector(camSliderChanged:) forControlEvents:UIControlEventValueChanged];
    [_togglesCard addSubview:_camSlider];
    _camValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _camValueLabel.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightSemibold];
    _camValueLabel.textColor = MDThemeMuted();
    _camValueLabel.textAlignment = NSTextAlignmentRight;
    _camValueLabel.text = [NSString stringWithFormat:@"%.0f", _camSlider.value];
    [_togglesCard addSubview:_camValueLabel];

    // ESP card
    _espCard = MDThemeMakeCard();
    [_contentView addSubview:_espCard];
    _espCardTitle = [[UILabel alloc] initWithFrame:CGRectZero];
    _espCardTitle.text = @"ESP ELEMENTS";
    _espCardTitle.font = MDThemeFont(13, UIFontWeightBold);
    _espCardTitle.textColor = MDThemeMuted();
    [_espCard addSubview:_espCardTitle];

    _espLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espLabel.text = @"Bật ESP";
    _espLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _espLabel.textColor = MDThemeText();
    [_espCard addSubview:_espLabel];
    _espSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espSwitch.onTintColor = MDThemeAccent();
    _espSwitch.on = ESPPrefsBool(@"EnableESP", YES);
    [_espSwitch addTarget:self action:@selector(espSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espSwitch];

    _espBoxLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espBoxLabel.text = @"Box";
    _espBoxLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _espBoxLabel.textColor = MDThemeText();
    [_espCard addSubview:_espBoxLabel];
    _espBoxSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espBoxSwitch.onTintColor = MDThemeAccent();
    _espBoxSwitch.on = ESPPrefsBool(@"Box", YES);
    [_espBoxSwitch addTarget:self action:@selector(espBoxChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espBoxSwitch];

    _espLineLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espLineLabel.text = @"Snapline";
    _espLineLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _espLineLabel.textColor = MDThemeText();
    [_espCard addSubview:_espLineLabel];
    _espLineSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espLineSwitch.onTintColor = MDThemeAccent();
    _espLineSwitch.on = ESPPrefsBool(@"Line", YES);
    [_espLineSwitch addTarget:self action:@selector(espLineChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espLineSwitch];

    _espBoneLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espBoneLabel.text = @"Bone / Skeleton";
    _espBoneLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _espBoneLabel.textColor = MDThemeText();
    [_espCard addSubview:_espBoneLabel];
    _espBoneSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espBoneSwitch.onTintColor = MDThemeAccent();
    _espBoneSwitch.on = ESPPrefsBool(@"Bone", YES);
    [_espBoneSwitch addTarget:self action:@selector(espBoneChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espBoneSwitch];

    _espHealthLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espHealthLabel.text = @"Health Bar";
    _espHealthLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _espHealthLabel.textColor = MDThemeText();
    [_espCard addSubview:_espHealthLabel];
    _espHealthSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espHealthSwitch.onTintColor = MDThemeAccent();
    _espHealthSwitch.on = ESPPrefsBool(@"Health", YES);
    [_espHealthSwitch addTarget:self action:@selector(espHealthChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espHealthSwitch];

    _espCountLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espCountLabel.text = @"Player Count";
    _espCountLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _espCountLabel.textColor = MDThemeText();
    [_espCard addSubview:_espCountLabel];
    _espCountSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _espCountSwitch.onTintColor = MDThemeAccent();
    _espCountSwitch.on = ESPPrefsBool(@"Count", YES);
    [_espCountSwitch addTarget:self action:@selector(espCountChanged:) forControlEvents:UIControlEventValueChanged];
    [_espCard addSubview:_espCountSwitch];

    _espDistanceLimitLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espDistanceLimitLabel.text = @"Max Distance (m)";
    _espDistanceLimitLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _espDistanceLimitLabel.textColor = MDThemeText();
    [_espCard addSubview:_espDistanceLimitLabel];
    _espDistanceLimitValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _espDistanceLimitValueLabel.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightSemibold];
    _espDistanceLimitValueLabel.textColor = MDThemeMuted();
    _espDistanceLimitValueLabel.textAlignment = NSTextAlignmentRight;
    _espDistanceLimitValueLabel.text = [NSString stringWithFormat:@"%.0f", ESPPrefsFloat(@"EspDistanceLimit", 150.0f)];
    [_espCard addSubview:_espDistanceLimitValueLabel];
    _espDistanceLimitSlider = [[UISlider alloc] initWithFrame:CGRectZero];
    _espDistanceLimitSlider.minimumValue = 20.0f;
    _espDistanceLimitSlider.maximumValue = 300.0f;
    _espDistanceLimitSlider.value = ESPPrefsFloat(@"EspDistanceLimit", 150.0f);
    _espDistanceLimitSlider.minimumTrackTintColor = MDThemeAccent();
    [_espDistanceLimitSlider addTarget:self action:@selector(espDistanceLimitChanged:) forControlEvents:UIControlEventValueChanged];
    [_espDistanceLimitSlider addTarget:self action:@selector(espDistanceLimitCommitted:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
    [_espCard addSubview:_espDistanceLimitSlider];

    // Aimbot card
    _aimCard = MDThemeMakeCard();
    [_contentView addSubview:_aimCard];
    _fovLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _fovLabel.text = @"FOV size";
    _fovLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _fovLabel.textColor = MDThemeText();
    [_aimCard addSubview:_fovLabel];

    _fovSlider = [[UISlider alloc] initWithFrame:CGRectZero];
    _fovSlider.minimumValue = 30.0f;
    _fovSlider.maximumValue = 360.0f;
    _fovSlider.value = ESPPrefsFloat(@"Fov", 150.0f);
    _fovSlider.minimumTrackTintColor = MDThemeAccent();
    [_fovSlider addTarget:self action:@selector(fovSliderChanged:) forControlEvents:UIControlEventValueChanged];
    [_aimCard addSubview:_fovSlider];

    _fovValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _fovValueLabel.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightSemibold];
    _fovValueLabel.textColor = MDThemeMuted();
    _fovValueLabel.textAlignment = NSTextAlignmentRight;
    _fovValueLabel.text = [NSString stringWithFormat:@"%.0f", _fovSlider.value];
    [_aimCard addSubview:_fovValueLabel];

    _triggerLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _triggerLabel.text = @"Trigger";
    _triggerLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _triggerLabel.textColor = MDThemeText();
    [_aimCard addSubview:_triggerLabel];

    _triggerSegment = [[UISegmentedControl alloc] initWithItems:@[@"Auto", @"Fire", @"Scope", @"Both"]];
    {
        NSInteger idx = (NSInteger)ESPPrefsFloat(@"TriggerMode", 0.0f);
        if (idx < 0) idx = 0;
        if (idx > 3) idx = 3;
        _triggerSegment.selectedSegmentIndex = idx;
    }
    if (@available(iOS 13.0, *)) {
        _triggerSegment.selectedSegmentTintColor = MDThemeAccentSoft(0.35);
        _triggerSegment.backgroundColor = MDThemePanel2();
    }
    [_triggerSegment addTarget:self action:@selector(triggerSegmentChanged:) forControlEvents:UIControlEventValueChanged];
    [_aimCard addSubview:_triggerSegment];

    _aimPosLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _aimPosLabel.text = @"Aim Position (Aimbot + Silent)";
    _aimPosLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _aimPosLabel.textColor = MDThemeText();
    [_aimCard addSubview:_aimPosLabel];

    _aimPosSegment = [[UISegmentedControl alloc] initWithItems:@[@"Đầu", @"Cổ", @"Thân"]];
    {
        NSInteger idx = (NSInteger)ESPPrefsFloat(@"AimPos", 0.0f);
        if (idx < 0) idx = 0;
        if (idx > 2) idx = 2;
        _aimPosSegment.selectedSegmentIndex = idx;
    }
    if (@available(iOS 13.0, *)) {
        _aimPosSegment.selectedSegmentTintColor = MDThemeAccentSoft(0.35);
        _aimPosSegment.backgroundColor = MDThemePanel2();
    }
    [_aimPosSegment addTarget:self action:@selector(aimPosSegmentChanged:) forControlEvents:UIControlEventValueChanged];
    [_aimCard addSubview:_aimPosSegment];

    // Version section (FF only)
    _versionSectionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _versionSectionLabel.text = @"Phiên bản:";
    _versionSectionLabel.font = MDThemeFont(14, UIFontWeightBold);
    _versionSectionLabel.textColor = MDThemeMuted();
    [_contentView addSubview:_versionSectionLabel];

    _ffCard = [UIButton buttonWithType:UIButtonTypeCustom];
    _ffCard.backgroundColor = MDThemePanel2();
    _ffCard.layer.cornerRadius = 14.0f;
    _ffCard.clipsToBounds = YES;
    _ffCard.layer.borderWidth = 2.5f;
    _ffCard.layer.borderColor = MDThemeAccent().CGColor;
    _ffCard.adjustsImageWhenHighlighted = NO;
    _ffCard.userInteractionEnabled = NO;
    [_contentView addSubview:_ffCard];

    _ffIconView = [[UIImageView alloc] initWithFrame:CGRectZero];
    _ffIconView.contentMode = UIViewContentModeScaleAspectFill;
    _ffIconView.clipsToBounds = YES;
    _ffIconView.layer.cornerRadius = 10.0f;
    _ffIconView.userInteractionEnabled = NO;
    _ffIconView.image = [self imageNamedWebPOrPNG:@"ff"] ?: [UIImage imageNamed:@"logo"];
    [_ffCard addSubview:_ffIconView];

    _ffNameLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _ffNameLabel.text = @"Free Fire";
    _ffNameLabel.font = MDThemeFont(14, UIFontWeightSemibold);
    _ffNameLabel.textColor = MDThemeText();
    _ffNameLabel.textAlignment = NSTextAlignmentCenter;
    _ffNameLabel.userInteractionEnabled = NO;
    [_ffCard addSubview:_ffNameLabel];

    // Access status
    _licenseCard = MDThemeMakeCard();
    [_contentView addSubview:_licenseCard];
    _licenseTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _licenseTitleLabel.text = @"Kích hoạt";
    _licenseTitleLabel.font = MDThemeFont(13, UIFontWeightBold);
    _licenseTitleLabel.textColor = MDThemeMuted();
    [_licenseCard addSubview:_licenseTitleLabel];
    _licenseValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _licenseValueLabel.font = MDThemeFont(17, UIFontWeightBold);
    _licenseValueLabel.textColor = MDThemeText();
    _licenseValueLabel.numberOfLines = 3;
    _licenseValueLabel.text = @"—";
    [_licenseCard addSubview:_licenseValueLabel];

    _authCard = MDThemeMakeCard();
    [_contentView addSubview:_authCard];
    _authTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _authTitleLabel.text = @"Trạng thái";
    _authTitleLabel.font = MDThemeFont(13, UIFontWeightBold);
    _authTitleLabel.textColor = MDThemeMuted();
    [_authCard addSubview:_authTitleLabel];
    _authValueLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _authValueLabel.font = MDThemeFont(18, UIFontWeightBold);
    _authValueLabel.textColor = MDThemeAccent();
    _authValueLabel.numberOfLines = 2;
    _authValueLabel.text = @"—";
    [_authCard addSubview:_authValueLabel];

    // Support
    _supportCard = MDThemeMakeCard();
    [_contentView addSubview:_supportCard];
    _supportTitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _supportTitleLabel.text = @"Liên hệ hỗ trợ";
    _supportTitleLabel.font = MDThemeFont(17, UIFontWeightSemibold);
    _supportTitleLabel.textColor = MDThemeText();
    [_supportCard addSubview:_supportTitleLabel];
    _supportSubtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _supportSubtitleLabel.text = @"Nhấn Join để nhận hỗ trợ";
    _supportSubtitleLabel.font = MDThemeFont(13, UIFontWeightMedium);
    _supportSubtitleLabel.textColor = MDThemeMuted();
    [_supportCard addSubview:_supportSubtitleLabel];
    _joinButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _joinButton.backgroundColor = MDThemeAccent();
    _joinButton.layer.cornerRadius = 12.0f;
    _joinButton.titleLabel.font = MDThemeFont(15, UIFontWeightBold);
    [_joinButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_joinButton setTitle:@"Join" forState:UIControlStateNormal];
    [_joinButton addTarget:self action:@selector(joinSupportTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_supportCard addSubview:_joinButton];

    // ✅ NÚT DNS ANTIBAN MỚI
    _dnsAntibanButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _dnsAntibanButton.backgroundColor = MDThemePanel2();
    _dnsAntibanButton.layer.cornerRadius = 12.0f;
    _dnsAntibanButton.layer.borderWidth = 1.5f;
    _dnsAntibanButton.layer.borderColor = MDThemeAccent().CGColor;
    _dnsAntibanButton.titleLabel.font = MDThemeFont(14, UIFontWeightBold);
    [_dnsAntibanButton setTitleColor:MDThemeAccent() forState:UIControlStateNormal];
    [_dnsAntibanButton setTitle:@"DNS AntiBan" forState:UIControlStateNormal];
    [_dnsAntibanButton addTarget:self action:@selector(dnsAntibanTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_supportCard addSubview:_dnsAntibanButton];

    // Extra
    _extraCard = MDThemeMakeCard();
    [_contentView addSubview:_extraCard];
    _autoCleanLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _autoCleanLabel.text = @"VarClean before HUD";
    _autoCleanLabel.font = MDThemeFont(16, UIFontWeightSemibold);
    _autoCleanLabel.textColor = MDThemeText();
    [_extraCard addSubview:_autoCleanLabel];
    _autoCleanSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    _autoCleanSwitch.onTintColor = MDThemeAccent();
    _autoCleanSwitch.on = ESPPrefsBool(@"AutoVarCleanBeforeHUD", NO);
    [_autoCleanSwitch addTarget:self action:@selector(autoCleanSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [_extraCard addSubview:_autoCleanSwitch];
    _authorizationLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _authorizationLabel.font = MDThemeFont(14, UIFontWeightSemibold);
    _authorizationLabel.textColor = MDThemeText();
    [_extraCard addSubview:_authorizationLabel];
    _authorizationButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _authorizationButton.titleLabel.font = MDThemeFont(14, UIFontWeightBold);
    [_authorizationButton setTitleColor:MDThemeAccent() forState:UIControlStateNormal];
    [_extraCard addSubview:_authorizationButton];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme)
                                                 name:MDThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(showClearedOptions)
                                                 name:HubOptionsDidResetNotification object:nil];
    [self applyTheme];
}

- (void)applyTheme {
    self.view.backgroundColor = _scrollView.backgroundColor = MDThemeBg();
    MDThemeApplyToNavigationBar(self.navigationController.navigationBar);
    _togglesCard.backgroundColor = MDThemePanel();
    _aimbotLabel.textColor = MDThemeText();
    _aimbotSwitch.onTintColor = MDThemeAccent();
    _aimBehindWallLabel.textColor = MDThemeText();
    _aimBehindWallSwitch.onTintColor = MDThemeAccent();
    _silentAimLabel.textColor = MDThemeText();
    _silentAimSwitch.onTintColor = MDThemeAccent();
    _camLabel.textColor = MDThemeText();
    _camSwitch.onTintColor = MDThemeAccent();
    _camSlider.minimumTrackTintColor = MDThemeAccent();
    _camValueLabel.textColor = MDThemeMuted();

    _espCard.backgroundColor = MDThemePanel();
    _espCardTitle.textColor = MDThemeMuted();
    _espLabel.textColor = MDThemeText();
    _espSwitch.onTintColor = MDThemeAccent();
    for (UILabel *l in @[_espBoxLabel, _espLineLabel, _espBoneLabel,
                          _espHealthLabel, _espCountLabel, _espDistanceLimitLabel]) {
        l.textColor = MDThemeText();
    }
    for (UISwitch *s in @[_espBoxSwitch, _espLineSwitch, _espBoneSwitch,
                           _espHealthSwitch, _espCountSwitch]) {
        s.onTintColor = MDThemeAccent();
    }
    _espDistanceLimitSlider.minimumTrackTintColor = MDThemeAccent();
    _espDistanceLimitValueLabel.textColor = MDThemeMuted();

    _aimCard.backgroundColor = MDThemePanel();
    _fovLabel.textColor = MDThemeText();
    _fovSlider.minimumTrackTintColor = MDThemeAccent();
    _fovValueLabel.textColor = MDThemeMuted();
    _triggerLabel.textColor = MDThemeText();
    _triggerSegment.selectedSegmentTintColor = MDThemeAccentSoft(0.35);
    _triggerSegment.backgroundColor = MDThemePanel2();
    _aimPosLabel.textColor = MDThemeText();
    _aimPosSegment.selectedSegmentTintColor = MDThemeAccentSoft(0.35);
    _aimPosSegment.backgroundColor = MDThemePanel2();

    _versionSectionLabel.textColor = MDThemeMuted();
    _ffCard.backgroundColor = MDThemePanel2();
    _ffNameLabel.textColor = MDThemeText();

    _licenseCard.backgroundColor = MDThemePanel();
    _authCard.backgroundColor = MDThemePanel();
    _licenseTitleLabel.textColor = MDThemeMuted();
    _licenseValueLabel.textColor = MDThemeText();
    _authTitleLabel.textColor = MDThemeMuted();
    _authValueLabel.textColor = MDThemeAccent();

    _supportCard.backgroundColor = MDThemePanel();
    _supportTitleLabel.textColor = MDThemeText();
    _supportSubtitleLabel.textColor = MDThemeMuted();
    _joinButton.backgroundColor = MDThemeAccent();
    [_joinButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _dnsAntibanButton.backgroundColor = MDThemePanel2();   // ✅ style nút mới
    [_dnsAntibanButton setTitleColor:MDThemeAccent() forState:UIControlStateNormal];

    _extraCard.backgroundColor = MDThemePanel();
    _autoCleanLabel.textColor = MDThemeText();
    _autoCleanSwitch.onTintColor = MDThemeAccent();
    _authorizationLabel.textColor = MDThemeText();
    [_authorizationButton setTitleColor:MDThemeAccent() forState:UIControlStateNormal];

    _ffCard.layer.borderColor = MDThemeAccent().CGColor;
    _dnsAntibanButton.layer.borderColor = MDThemeAccent().CGColor;
    [self updateAuthorizationPresentation];
}

- (void)updateAuthorizationPresentation {
    if (!self.isViewLoaded) return;
    NSString *language = [[NSUserDefaults standardUserDefaults] stringForKey:@"vntool_lang"];
    BOOL vi = !language || [language isEqualToString:@"vi"];
    _authorizationLabel.text = vi ? @"Không cần key" : @"No key required";
    [_authorizationButton setTitle:vi ? @"Sẵn sàng" : @"Ready" forState:UIControlStateNormal];
    _authorizationButton.enabled = NO;
    _licenseValueLabel.text = vi ? @"Không yêu cầu license" : @"No license required";
    _authValueLabel.text = vi ? @"Sẵn sàng" : @"Ready";
    _authValueLabel.textColor = MDThemeAccent();
    _authorizationLabel.textColor = MDThemeText();
    _autoCleanSwitch.enabled = YES;
    _autoCleanLabel.alpha = 1.0;
}

- (UIImage *)imageNamedWebPOrPNG:(NSString *)baseName {
    UIImage *img = [UIImage imageNamed:baseName];
    if (img) return img;
    NSString *path = [[NSBundle mainBundle] pathForResource:baseName ofType:@"webp"];
    if (path.length) { img = [UIImage imageWithContentsOfFile:path]; if (img) return img; }
    path = [[NSBundle mainBundle] pathForResource:baseName ofType:@"png"];
    if (path.length) img = [UIImage imageWithContentsOfFile:path];
    return img;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    _scrollView.frame = UIEdgeInsetsInsetRect(self.view.bounds, self.view.safeAreaInsets);
    CGFloat contentW = CGRectGetWidth(_scrollView.bounds);
    CGFloat xPad = MAX(16, (contentW - 620) * 0.5);
    CGFloat cardW = contentW - xPad * 2;
    CGFloat y = 12;

    // TOGGLES
    CGFloat toggleRowH = 62.0f;
    CGFloat sliderAreaH = 82.0f;
    CGFloat togglesH = toggleRowH * 4 + sliderAreaH;
    _togglesCard.frame = CGRectMake(xPad, y, cardW, togglesH);
    CGFloat rowY = 0;
    _aimbotLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _aimbotSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _aimBehindWallLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _aimBehindWallSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _silentAimLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _silentAimSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _camLabel.frame = CGRectMake(20, rowY, cardW - 110, toggleRowH);
    _camSwitch.frame = CGRectMake(cardW - 71, rowY + (toggleRowH - 31) * 0.5f, 51, 31);
    rowY += toggleRowH;
    _camSlider.frame = CGRectMake(20, rowY + 24, cardW - 100, 30);
    _camValueLabel.frame = CGRectMake(cardW - 64, rowY + 26, 48, 26);
    y = CGRectGetMaxY(_togglesCard.frame) + 16;

    // ESP
    CGFloat espTitleH = 40.0f;
    CGFloat espRowH = 60.0f;
    CGFloat espSliderArea = 82.0f;
    CGFloat espH = espTitleH + espRowH * 6 + espSliderArea;
    _espCard.frame = CGRectMake(xPad, y, cardW, espH);
    _espCardTitle.frame = CGRectMake(20, 14, cardW - 40, 20);
    _espLabel.frame = CGRectMake(20, espTitleH, cardW - 110, espRowH);
    _espSwitch.frame = CGRectMake(cardW - 71, espTitleH + (espRowH - 31) * 0.5f, 51, 31);
    NSArray<UILabel *> *espLabelsArr = @[_espBoxLabel, _espLineLabel, _espBoneLabel,
                                          _espHealthLabel, _espCountLabel];
    NSArray<UISwitch *> *espSwitchesArr = @[_espBoxSwitch, _espLineSwitch, _espBoneSwitch,
                                             _espHealthSwitch, _espCountSwitch];
    CGFloat espY = espTitleH + espRowH;
    for (NSUInteger i = 0; i < 5; i++) {
        UILabel *l = espLabelsArr[i];
        UISwitch *s = espSwitchesArr[i];
        l.frame = CGRectMake(20, espY, cardW - 110, espRowH);
        s.frame = CGRectMake(cardW - 71, espY + (espRowH - 31) * 0.5f, 51, 31);
        espY += espRowH;
    }
    _espDistanceLimitLabel.frame = CGRectMake(20, espY, cardW - 110, 30);
    _espDistanceLimitValueLabel.frame = CGRectMake(cardW - 64, espY, 48, 30);
    _espDistanceLimitSlider.frame = CGRectMake(20, espY + 34, cardW - 40, 30);
    y = CGRectGetMaxY(_espCard.frame) + 16;

    // AIM
    CGFloat fovAreaH = 90.0f;
    CGFloat segAreaH = 100.0f;
    CGFloat aimH = fovAreaH + segAreaH * 2;
    _aimCard.frame = CGRectMake(xPad, y, cardW, aimH);
    _fovLabel.frame = CGRectMake(20, 18, 140, 24);
    _fovValueLabel.frame = CGRectMake(cardW - 64, 18, 48, 24);
    _fovSlider.frame = CGRectMake(20, 50, cardW - 40, 30);
    _triggerLabel.frame = CGRectMake(20, fovAreaH + 14, 140, 24);
    _triggerSegment.frame = CGRectMake(20, fovAreaH + 46, cardW - 40, 38);
    _aimPosLabel.frame = CGRectMake(20, fovAreaH + segAreaH + 14, 220, 24);
    _aimPosSegment.frame = CGRectMake(20, fovAreaH + segAreaH + 46, cardW - 40, 38);
    y = CGRectGetMaxY(_aimCard.frame) + 22;

    // VERSION (FF only, full width)
    _versionSectionLabel.frame = CGRectMake(xPad + 4, y, cardW - 8, 22);
    y = CGRectGetMaxY(_versionSectionLabel.frame) + 10;
    CGFloat versionH = 136.0f;
    _ffCard.frame = CGRectMake(xPad, y, cardW, versionH);
    CGFloat iconSide = 68.0f;
    _ffIconView.frame = CGRectMake((cardW - iconSide) * 0.5f, 20, iconSide, iconSide);
    _ffNameLabel.frame = CGRectMake(8, 96, cardW - 16, 24);
    y = CGRectGetMaxY(_ffCard.frame) + 16;

    // INFO
    CGFloat infoH = 60.0f;
    _licenseCard.frame = CGRectMake(xPad, y, cardW, infoH);
    _licenseTitleLabel.frame = CGRectMake(20, 0, cardW/2, infoH);
    _licenseValueLabel.frame = CGRectMake(cardW/2, 0, cardW/2 - 20, infoH);
    y = CGRectGetMaxY(_licenseCard.frame) + 1;
    _authCard.frame = CGRectMake(xPad, y, cardW, infoH);
    _authTitleLabel.frame = CGRectMake(20, 0, cardW/2, infoH);
    _authValueLabel.frame = CGRectMake(cardW/2, 0, cardW/2 - 20, infoH);
    y = CGRectGetMaxY(_authCard.frame) + 16;

    // SUPPORT (đã cập nhật: 2 nút cạnh nhau)
    CGFloat supportH = 80.0f;
    _supportCard.frame = CGRectMake(xPad, y, cardW, supportH);
    CGFloat dnsBtnW = 100.0f;
    CGFloat joinBtnW = 70.0f;
    CGFloat gap = 8.0f;
    _dnsAntibanButton.frame = CGRectMake(cardW - dnsBtnW - 16, (supportH - 36) * 0.5f, dnsBtnW, 36);
    _joinButton.frame = CGRectMake(CGRectGetMinX(_dnsAntibanButton.frame) - joinBtnW - gap,
                                   (supportH - 36) * 0.5f, joinBtnW, 36);
    _supportTitleLabel.frame = CGRectMake(20, 20, cardW - dnsBtnW - joinBtnW - 50, 26);
    _supportSubtitleLabel.frame = CGRectMake(20, 48, cardW - dnsBtnW - joinBtnW - 50, 20);
    y = CGRectGetMaxY(_supportCard.frame) + 16;

    // EXTRA
    CGFloat extraH = 104.0f;
    _extraCard.frame = CGRectMake(xPad, y, cardW, extraH);
    _autoCleanLabel.frame = CGRectMake(20, 18, cardW - 100, 26);
    CGSize sw = _autoCleanSwitch.intrinsicContentSize;
    _autoCleanSwitch.frame = CGRectMake(cardW - sw.width - 20, 18, sw.width, sw.height);
    _authorizationLabel.frame = CGRectMake(20, 58, cardW - 170, 30);
    _authorizationButton.frame = CGRectMake(cardW - 140, 58, 120, 30);
    y = CGRectGetMaxY(_extraCard.frame) + 24;

    _contentView.frame = CGRectMake(0, 0, contentW, y);
    _scrollView.contentSize = _contentView.bounds.size;
}

- (void)showClearedOptions {
    for (UISwitch *toggle in @[_aimbotSwitch, _silentAimSwitch, _espSwitch, _camSwitch,
                               _espBoxSwitch, _espLineSwitch, _espBoneSwitch, _espHealthSwitch,
                               _espCountSwitch, _aimBehindWallSwitch]) {
        [toggle setOn:NO animated:NO];
    }
}

- (void)autoCleanSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBool(@"AutoVarCleanBeforeHUD", sender.on);
    [[NSUserDefaults standardUserDefaults] setBool:sender.on forKey:@"AutoVarCleanBeforeHUD"];
}

- (void)aimbotSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Aimbot", sender.on);
    ESPSyncFromPrefs();
}

- (void)silentAimSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"AimSilent", sender.on);
    ESPSyncFromPrefs();
    NSLog(@"[VN] AimSilent=%d (FOV=%.0f, AimPos=%d)",
          (int)sender.on,
          ESPPrefsFloat(@"Fov", 150.0f),
          (int)ESPPrefsFloat(@"AimPos", 0.0f));
}

- (void)espSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"EnableESP", sender.on);
    ESPSyncFromPrefs();
}

- (void)camSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"CamPC", sender.on);
    ESPSyncFromPrefs();
}

- (void)camSliderChanged:(UISlider *)sender {
    float v = sender.value;
    _camValueLabel.text = [NSString stringWithFormat:@"%.0f", v];
    ESPPrefsSetFloatLive(@"CamPCValue", v);
}

- (void)fovSliderChanged:(UISlider *)sender {
    float v = sender.value;
    _fovValueLabel.text = [NSString stringWithFormat:@"%.0f", v];
    ESPPrefsSetFloatLive(@"Fov", v);
}

- (void)espBoxChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Box", sender.on);
    ESPSyncFromPrefs();
}
- (void)espLineChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Line", sender.on);
    ESPSyncFromPrefs();
}
- (void)espBoneChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Bone", sender.on);
    ESPSyncFromPrefs();
}
- (void)espHealthChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Health", sender.on);
    ESPSyncFromPrefs();
}
- (void)espCountChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"Count", sender.on);
    ESPSyncFromPrefs();
}

- (void)espDistanceLimitChanged:(UISlider *)sender {
    float v = sender.value;
    _espDistanceLimitValueLabel.text = [NSString stringWithFormat:@"%.0f", v];
    ESPPrefsSetFloatLive(@"EspDistanceLimit", v);
}

- (void)espDistanceLimitCommitted:(UISlider *)sender {
    ESPPrefsSetFloat(@"EspDistanceLimit", sender.value);
    ESPSyncFromPrefs();
}

- (void)triggerSegmentChanged:(UISegmentedControl *)sender {
    float v = (float)sender.selectedSegmentIndex;
    NSUserDefaults *std = [NSUserDefaults standardUserDefaults];
    [std setFloat:v forKey:@"TriggerMode"];
    [std setFloat:v forKey:@"TriggerMode_Lite"];
    [std synchronize];
    ESPPrefsSetFloat(@"TriggerMode", v);
    ESPSyncFromPrefs();
    NSLog(@"[VN] TriggerMode set to %.0f", v);
}

- (void)aimPosSegmentChanged:(UISegmentedControl *)sender {
    float v = (float)sender.selectedSegmentIndex;
    NSUserDefaults *std = [NSUserDefaults standardUserDefaults];
    [std setFloat:v forKey:@"AimPos"];
    [std setFloat:v forKey:@"AimPos_Lite"];
    [std synchronize];
    ESPPrefsSetFloat(@"AimPos", v);
    ESPSyncFromPrefs();
    NSLog(@"[VN] AimPos set to %.0f", v);
}

- (void)aimBehindWallSwitchChanged:(UISwitch *)sender {
    ESPPrefsSetBoolLive(@"AimBehindWall", sender.on);
    ESPSyncFromPrefs();
}

- (void)joinSupportTapped:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"https://t.me/vntool"];
    if (!url) return;
    if (@available(iOS 9.0, *)) {
        SFSafariViewController *svc = [[SFSafariViewController alloc] initWithURL:url];
        [self presentViewController:svc animated:YES completion:nil];
    } else {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
}

// ✅ METHOD MỚI CHO NÚT DNS ANTIBAN
- (void)dnsAntibanTapped:(id)sender {
    (void)sender;
    NSURL *url = [NSURL URLWithString:@"https://tinyurl.com/2cy7c7zk"];
    if (!url) return;
    if (@available(iOS 9.0, *)) {
        SFSafariViewController *svc = [[SFSafariViewController alloc] initWithURL:url];
        [self presentViewController:svc animated:YES completion:nil];
    } else {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }
}

@end

// DarkSword app - control panel
//
// App mode = control panel + attach + config editor.
// (Ve ESP de len game thi phai chay trong process game: xem docs/BUILD_APP.md
//  muc "cach 1 - inject dylib vao IPA cua game".)
#import "DSControlViewController.h"
#import "DSGame.h"
#import "DSOverlayView.h"
#import <objc/runtime.h>
#import <math.h>

// ---------------------------------------------------------------------------
// vong tron FOV de chinh bang mat
@interface DSFovPreview : UIView
@property(nonatomic, strong) DSGameEngine *engine;
@end

@implementation DSFovPreview

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithWhite:0.10 alpha:1];
        self.layer.cornerRadius = 10;
        self.clipsToBounds = YES;
        self.engine = [DSGameEngine shared];
    }
    return self;
}

- (void)drawRect:(CGRect)r {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGPoint mid = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
    float fov = self.engine.aimFov;

    // crosshair
    CGContextSetStrokeColorWithColor(c, [UIColor colorWithWhite:1 alpha:0.35].CGColor);
    CGContextSetLineWidth(c, 1);
    CGContextMoveToPoint(c, mid.x - 12, mid.y);
    CGContextAddLineToPoint(c, mid.x + 12, mid.y);
    CGContextMoveToPoint(c, mid.x, mid.y - 12);
    CGContextAddLineToPoint(c, mid.x, mid.y + 12);
    CGContextStrokePath(c);

    // FOV circle: ban kinh theo goc (tan) de thay ro khi chinh
    float half = 30.f;  // 30 deg = vong trong cung man hinh
    float scale = MIN(r.size.width, r.size.height) * 0.46f / tanf(half * M_PI / 180.f);
    float rad = tanf(fov * 0.5f * M_PI / 180.f) * scale;
    CGContextSetStrokeColorWithColor(c, [UIColor colorWithRed:0.2 green:0.9 blue:0.5 alpha:0.9].CGColor);
    CGContextSetLineWidth(c, 1.5);
    CGContextStrokeEllipseInRect(c, CGRectMake(mid.x - rad, mid.y - rad, rad * 2, rad * 2));

    NSString *txt = [NSString stringWithFormat:@"FOV %.1f°", fov];
    NSDictionary *attrs = @{NSFontAttributeName: [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular],
                            NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.6]};
    [txt drawAtPoint:CGPointMake(8, r.size.height - 18) withAttributes:attrs];
}

@end

// ---------------------------------------------------------------------------
static char kKeyKey;
static char kLabelKey;
static char kTitleKey;

@interface DSControlViewController ()
@property(nonatomic, strong) DSGameEngine *engine;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) UILabel *toastLabel;
@property(nonatomic, strong) DSFovPreview *preview;
@property(nonatomic, strong) NSTimer *timer;
@end

@implementation DSControlViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"DarkSword";
    self.engine = [DSGameEngine shared];
    [self.engine loadConfigFromDisk];

    self.view.backgroundColor = [UIColor colorWithWhite:0.06 alpha:1];

    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:scroll];

    UIStackView *stack = [UIStackView new];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.alignment = UIStackViewAlignmentFill;
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-16],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-40],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32],
    ]];

    [stack addArrangedSubview:[self statusCard]];
    [stack addArrangedSubview:[self sectionTitle:@"ESP"]];
    [stack addArrangedSubview:[self row:@"Bật ESP" key:@"espEnabled"]];
    [stack addArrangedSubview:[self row:@"Đường kẻ tới target" key:@"showLine"]];
    [stack addArrangedSubview:[self row:@"Tên" key:@"showName"]];
    [stack addArrangedSubview:[self row:@"Thanh HP" key:@"showHp"]];
    [stack addArrangedSubview:[self row:@"Khoảng cách" key:@"showDistance"]];
    [stack addArrangedSubview:[self row:@"Bỏ qua xác chết" key:@"skipDead"]];
    [stack addArrangedSubview:[self row:@"Team check" key:@"teamCheck"]];

    [stack addArrangedSubview:[self sectionTitle:@"AIM"]];
    [stack addArrangedSubview:[self row:@"Bật aimbot" key:@"aimEnabled"]];
    [stack addArrangedSubview:[self row:@"Silent aim (ghi góc ngắm)" key:@"silentAim"]];
    self.preview = [[DSFovPreview alloc] initWithFrame:CGRectMake(0, 0, 320, 150)];
    self.preview.translatesAutoresizingMaskIntoConstraints = NO;
    [self.preview.heightAnchor constraintEqualToConstant:150].active = YES;
    [stack addArrangedSubview:self.preview];
    [stack addArrangedSubview:[self sliderRow:@"FOV" key:@"aimFov" min:1 max:60]];
    [stack addArrangedSubview:[self sliderRow:@"Smooth" key:@"aimSmooth" min:1 max:20]];
    [stack addArrangedSubview:[self sliderRow:@"Max dist" key:@"aimMaxDist" min:30 max:600]];

    [stack addArrangedSubview:[self sectionTitle:@"CONFIG"]];
    UILabel *path = [self small:[NSString stringWithFormat:@"File: %@", [self.engine configPath]]];
    path.numberOfLines = 2;
    [stack addArrangedSubview:path];
    [stack addArrangedSubview:[self button:@"Lưu config" action:@selector(onSave)]];

    UILabel *hint = [self small:@"Sửa offset (list_chain, hp_off, camera) trong file .cfg bằng Files app, "
                                @"hoặc dùng menu nổi bản tweak. Xem docs/calibration.md."];
    hint.numberOfLines = 0;
    [stack addArrangedSubview:hint];

    self.toastLabel = [self small:@""];
    [stack addArrangedSubview:self.toastLabel];

    [self startTimer];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self startTimer];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.timer invalidate];
    self.timer = nil;
}

- (void)startTimer {
    [self.timer invalidate];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                  target:self
                                                selector:@selector(onTick)
                                                userInfo:nil
                                                 repeats:YES];
    [self onTick];
}

- (void)onTick {
    NSString *s = [self.engine statusText];
    NSUInteger n = self.engine.drawables.count;
    self.statusLabel.text = [NSString stringWithFormat:@"%@\nentity: %lu  |  aim: %@",
                                                       s, (unsigned long)n,
                                                       self.engine.hasAim ? @"ON" : @"-"];
    [self.preview setNeedsDisplay];
}

// ---------------------------------------------------------------- ui helpers
- (UILabel *)small:(NSString *)t {
    UILabel *l = [UILabel new];
    l.text = t;
    l.font = [UIFont systemFontOfSize:12];
    l.textColor = [UIColor colorWithWhite:1 alpha:0.55];
    return l;
}

- (UILabel *)sectionTitle:(NSString *)t {
    UILabel *l = [UILabel new];
    l.text = t;
    l.font = [UIFont boldSystemFontOfSize:13];
    l.textColor = [UIColor colorWithRed:0.2 green:0.9 blue:0.5 alpha:1];
    return l;
}

- (UIView *)statusCard {
    UIView *card = [UIView new];
    card.backgroundColor = [UIColor colorWithWhite:0.12 alpha:1];
    card.layer.cornerRadius = 12;
    [card.heightAnchor constraintGreaterThanOrEqualToConstant:110].active = YES;

    self.statusLabel = [UILabel new];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    self.statusLabel.textColor = [UIColor colorWithWhite:0.95 alpha:1];
    [card addSubview:self.statusLabel];

    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setTitle:@"Attach" forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    btn.backgroundColor = [UIColor colorWithRed:0.2 green:0.75 blue:0.45 alpha:1];
    [btn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    btn.layer.cornerRadius = 8;
    [btn addTarget:self action:@selector(onAttach) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:btn];

    [NSLayoutConstraint activateConstraints:@[
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
        [self.statusLabel.topAnchor constraintEqualToAnchor:card.topAnchor constant:10],
        [btn.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12],
        [btn.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
        [btn.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:8],
        [btn.heightAnchor constraintEqualToConstant:36],
        [btn.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-10],
    ]];
    return card;
}

- (UIView *)row:(NSString *)title key:(NSString *)key {
    UIView *row = [UIView new];
    [row.heightAnchor constraintEqualToConstant:38].active = YES;

    UILabel *l = [UILabel new];
    l.text = title;
    l.font = [UIFont systemFontOfSize:14];
    l.textColor = [UIColor colorWithWhite:0.92 alpha:1];
    [row addSubview:l];
    [l sizeToFit];
    l.frame = CGRectMake(0, 10, 220, 20);

    UISwitch *sw = [UISwitch new];
    sw.onTintColor = [UIColor colorWithRed:0.2 green:0.75 blue:0.45 alpha:1];
    sw.on = [[self.engine valueForKey:key] boolValue];
    sw.tag = [[self keyTags] indexOfObject:key];
    [sw addTarget:self action:@selector(onSwitch:) forControlEvents:UIControlEventValueChanged];
    sw.frame = CGRectMake(0, 4, 51, 31);
    sw.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;  // dinh mep phai
    objc_setAssociatedObject(sw, &kKeyKey, key, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [row addSubview:sw];
    return row;
}

- (UIView *)sliderRow:(NSString *)title key:(NSString *)key min:(float)mn max:(float)mx {
    UIView *row = [UIView new];
    [row.heightAnchor constraintEqualToConstant:58].active = YES;

    UILabel *l = [UILabel new];
    l.font = [UIFont systemFontOfSize:13];
    l.textColor = [UIColor colorWithWhite:0.9 alpha:1];
    float val = [[self.engine valueForKey:key] floatValue];
    l.text = [NSString stringWithFormat:@"%@  %.1f", title, val];
    l.frame = CGRectMake(0, 0, 320, 18);
    l.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [row addSubview:l];

    UISlider *s = [UISlider new];
    s.minimumValue = mn;
    s.maximumValue = mx;
    s.value = val;
    s.tag = [[self keyTags] indexOfObject:key];
    s.frame = CGRectMake(0, 24, 320, 30);
    s.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [s addTarget:self action:@selector(onSlider:) forControlEvents:UIControlEventValueChanged];
    objc_setAssociatedObject(s, &kLabelKey, l, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(s, &kKeyKey, key, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(s, &kTitleKey, title, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [row addSubview:s];
    return row;
}

- (UIButton *)button:(NSString *)title action:(SEL)sel {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:15];
    b.backgroundColor = [UIColor colorWithWhite:0.18 alpha:1];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.layer.cornerRadius = 8;
    [b.heightAnchor constraintEqualToConstant:40].active = YES;
    [b addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (NSArray *)keyTags {
    return @[@"espEnabled", @"showLine", @"showName", @"showHp", @"showDistance",
             @"skipDead", @"teamCheck", @"aimEnabled", @"silentAim",
             @"aimFov", @"aimSmooth", @"aimMaxDist"];
}

- (void)onSwitch:(UISwitch *)sw {
    NSArray *keys = [self keyTags];
    if (sw.tag < 0 || sw.tag >= (NSInteger)keys.count) return;
    [self.engine setValue:@(sw.on) forKey:keys[sw.tag]];
}

- (void)onSlider:(UISlider *)s {
    NSArray *keys = [self keyTags];
    if (s.tag < 0 || s.tag >= (NSInteger)keys.count) return;
    NSString *key = keys[s.tag];
    [self.engine setValue:@(s.value) forKey:key];
    UILabel *l = objc_getAssociatedObject(s, &kLabelKey);
    NSString *title = objc_getAssociatedObject(s, &kTitleKey);
    l.text = [NSString stringWithFormat:@"%@  %.1f", title, s.value];
    [self.preview setNeedsDisplay];
}

- (void)onAttach {
    BOOL ok = [self.engine attach];
    [self onTick];
    [self toast:ok ? @"Đã attach" : @"Không attach được (xem status)"];
}

- (void)onSave {
    [self.engine saveConfigToDisk];
    [self toast:@"Đã lưu config"];
}

- (void)toast:(NSString *)t {
    self.toastLabel.text = t;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
                       self.toastLabel.text = @"";
                   });
}

@end

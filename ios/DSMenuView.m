#import "DSMenuView.h"
#import "DSGame.h"

@interface DSMenuView ()
- (UILabel *)label:(NSString *)text size:(CGFloat)size bold:(BOOL)bold;
- (UISwitch *)sw:(SEL)sel on:(BOOL)on;
- (UISlider *)slider:(SEL)sel min:(float)mn max:(float)mx;
- (void)build;
- (void)toggleCollapse;
- (void)onPan:(UIPanGestureRecognizer *)g;
- (void)onAttach;
- (void)onSave;
@property(nonatomic, strong) UILabel *status;
@property(nonatomic, strong) UISwitch *espSw;
@property(nonatomic, strong) UISwitch *aimSw;
@property(nonatomic, strong) UISwitch *teamSw;
@property(nonatomic, strong) UISwitch *nameSw;
@property(nonatomic, strong) UISwitch *hpSw;
@property(nonatomic, strong) UISwitch *distSw;
@property(nonatomic, strong) UISwitch *silentSw;
@property(nonatomic, strong) UISlider *fovS;
@property(nonatomic, strong) UISlider *smoothS;
@property(nonatomic, strong) UISlider *distS;
@property(nonatomic, strong) UILabel *fovL;
@property(nonatomic, strong) UILabel *smoothL;
@property(nonatomic, strong) UILabel *distL;
@property(nonatomic, assign) BOOL collapsed;
@end

@implementation DSMenuView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithWhite:0.07 alpha:0.92];
        self.layer.cornerRadius = 14;
        self.layer.borderWidth = 1;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.12].CGColor;
        self.clipsToBounds = YES;
        [self build];
        [self refresh];
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self
                                                                           action:@selector(onPan:)];
        [self addGestureRecognizer:pan];
    }
    return self;
}

- (UILabel *)label:(NSString *)text size:(CGFloat)size bold:(BOOL)bold {
    UILabel *l = [UILabel new];
    l.text = text;
    l.textColor = [UIColor colorWithWhite:0.92 alpha:1];
    l.font = bold ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
    return l;
}

- (UISwitch *)sw:(SEL)sel on:(BOOL)on {
    UISwitch *s = [UISwitch new];
    s.on = on;
    s.transform = CGAffineTransformMakeScale(0.72, 0.72);
    [s addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    return s;
}

- (void)build {
    CGFloat y = 10, w = self.bounds.size.width;
    UILabel *title = [self label:@"DarkSword 1.0" size:16 bold:YES];
    title.frame = CGRectMake(14, y, 200, 20);
    title.textColor = [UIColor colorWithRed:0.35 green:1 blue:0.6 alpha:1];
    [self addSubview:title];

    UIButton *min = [UIButton buttonWithType:UIButtonTypeSystem];
    min.frame = CGRectMake(w - 44, y - 4, 34, 28);
    [min setTitle:@"–" forState:UIControlStateNormal];
    [min addTarget:self action:@selector(toggleCollapse) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:min];
    y += 26;

    _status = [self label:@"...", size:10 bold:NO];
    _status.textColor = [UIColor colorWithWhite:0.6 alpha:1];
    _status.numberOfLines = 2;
    _status.frame = CGRectMake(14, y, w - 28, 26);
    [self addSubview:_status];
    y += 30;

    NSArray *rows = @[@[@"ESP", NSStringFromSelector(@selector(onEsp:))],
                      @[@"Aimbot", NSStringFromSelector(@selector(onAim:))],
                      @[@"Team check", NSStringFromSelector(@selector(onTeam:))],
                      @[@"Ten", NSStringFromSelector(@selector(onName:))],
                      @[@"Thanh HP", NSStringFromSelector(@selector(onHp:))],
                      @[@"Khoang cach", NSStringFromSelector(@selector(onDistShow:))],
                      @[@"Silent aim", NSStringFromSelector(@selector(onSilent:))]];
    NSMutableArray *sws = [NSMutableArray array];
    for (NSArray *r in rows) {
        UILabel *l = [self label:r[0] size:12 bold:NO];
        l.frame = CGRectMake(14, y + 4, w - 90, 18);
        [self addSubview:l];
        UISwitch *s = [self sw:NSSelectorFromString(r[1]) on:NO];
        s.frame = CGRectMake(w - 62, y, 52, 30);
        [self addSubview:s];
        [sws addObject:s];
        y += 32;
    }
    _espSw = sws[0];
    _aimSw = sws[1];
    _teamSw = sws[2];
    _nameSw = sws[3];
    _hpSw = sws[4];
    _distSw = sws[5];
    _silentSw = sws[6];

    y += 4;
    _fovL = [self label:@"FOV 10°", size:11 bold:NO];
    _fovL.frame = CGRectMake(14, y, w - 28, 16);
    [self addSubview:_fovL];
    y += 18;
    _fovS = [self slider:@selector(onFov:) min:1 max:90];
    _fovS.frame = CGRectMake(14, y, w - 28, 24);
    [self addSubview:_fovS];
    y += 28;

    _smoothL = [self label:@"Smooth 5", size:11 bold:NO];
    _smoothL.frame = CGRectMake(14, y, w - 28, 16);
    [self addSubview:_smoothL];
    y += 18;
    _smoothS = [self slider:@selector(onSmooth:) min:1 max:20];
    _smoothS.frame = CGRectMake(14, y, w - 28, 24);
    [self addSubview:_smoothS];
    y += 28;

    _distL = [self label:@"Max dist 300m", size:11 bold:NO];
    _distL.frame = CGRectMake(14, y, w - 28, 16);
    [self addSubview:_distL];
    y += 18;
    _distS = [self slider:@selector(onDist:) min:20 max:600];
    _distS.frame = CGRectMake(14, y, w - 28, 24);
    [self addSubview:_distS];
    y += 30;

    UIButton *attach = [UIButton buttonWithType:UIButtonTypeSystem];
    attach.frame = CGRectMake(14, y, (w - 40) / 2, 32);
    [attach setTitle:@"Attach" forState:UIControlStateNormal];
    attach.backgroundColor = [UIColor colorWithWhite:1 alpha:0.10];
    attach.layer.cornerRadius = 8;
    [attach addTarget:self action:@selector(onAttach) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:attach];

    UIButton *save = [UIButton buttonWithType:UIButtonTypeSystem];
    save.frame = CGRectMake(26 + (w - 40) / 2, y, (w - 40) / 2, 32);
    [save setTitle:@"Luu" forState:UIControlStateNormal];
    save.backgroundColor = [UIColor colorWithWhite:1 alpha:0.10];
    save.layer.cornerRadius = 8;
    [save addTarget:self action:@selector(onSave) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:save];

    self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, self.frame.size.width, y + 44);
}

- (UISlider *)slider:(SEL)sel min:(float)mn max:(float)mx {
    UISlider *s = [UISlider new];
    s.minimumValue = mn;
    s.maximumValue = mx;
    [s addTarget:self action:sel forControlEvents:UIControlEventValueChanged];
    return s;
}

- (void)refresh {
    DSGameEngine *e = [DSGameEngine shared];
    _status.text = [NSString stringWithFormat:@"%@ | %lu muc tieu",
                                              [e statusText], (unsigned long)e.drawables.count];
    _espSw.on = e.espEnabled;
    _aimSw.on = e.aimEnabled;
    _teamSw.on = e.teamCheck;
    _nameSw.on = e.showName;
    _hpSw.on = e.showHp;
    _distSw.on = e.showDistance;
    _silentSw.on = e.silentAim;
    _fovS.value = e.aimFov;
    _smoothS.value = e.aimSmooth;
    _distS.value = e.aimMaxDist;
    _fovL.text = [NSString stringWithFormat:@"FOV %.0f°", e.aimFov];
    _smoothL.text = [NSString stringWithFormat:@"Smooth %.0f", e.aimSmooth];
    _distL.text = [NSString stringWithFormat:@"Max dist %.0fm", e.aimMaxDist];
}

- (void)onEsp:(UISwitch *)s { [DSGameEngine shared].espEnabled = s.on; }
- (void)onAim:(UISwitch *)s { [DSGameEngine shared].aimEnabled = s.on; }
- (void)onTeam:(UISwitch *)s { [DSGameEngine shared].teamCheck = s.on; }
- (void)onName:(UISwitch *)s { [DSGameEngine shared].showName = s.on; }
- (void)onHp:(UISwitch *)s { [DSGameEngine shared].showHp = s.on; }
- (void)onDistShow:(UISwitch *)s { [DSGameEngine shared].showDistance = s.on; }
- (void)onSilent:(UISwitch *)s { [DSGameEngine shared].silentAim = s.on; }
- (void)onFov:(UISlider *)s {
    [DSGameEngine shared].aimFov = s.value;
    _fovL.text = [NSString stringWithFormat:@"FOV %.0f°", s.value];
}
- (void)onSmooth:(UISlider *)s {
    [DSGameEngine shared].aimSmooth = s.value;
    _smoothL.text = [NSString stringWithFormat:@"Smooth %.0f", s.value];
}
- (void)onDist:(UISlider *)s {
    [DSGameEngine shared].aimMaxDist = s.value;
    _distL.text = [NSString stringWithFormat:@"Max dist %.0fm", s.value];
}
- (void)onAttach { [[DSGameEngine shared] attach]; [self refresh]; }
- (void)onSave { [[DSGameEngine shared] saveConfigToDisk]; }

- (void)toggleCollapse {
    _collapsed = !_collapsed;
    CGFloat h = 44;
    for (UIView *v in self.subviews) {
        if (v == _status) continue;
        v.hidden = _collapsed && v.frame.origin.y > 40;
    }
    self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, self.frame.size.width,
                            _collapsed ? h : self.frame.size.height);
}

- (void)onPan:(UIPanGestureRecognizer *)g {
    CGPoint d = [g translationInView:self.superview];
    CGPoint c = self.center;
    self.center = CGPointMake(c.x + d.x, c.y + d.y);
    [g setTranslation:CGPointZero inView:self.superview];
}

@end

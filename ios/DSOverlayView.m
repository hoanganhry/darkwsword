#import "DSOverlayView.h"

@implementation DSOverlayView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = NO;
        self.opaque = NO;
        _boxColor = [UIColor colorWithRed:0.20 green:0.95 blue:0.55 alpha:0.95];
        _targetColor = [UIColor colorWithRed:1.0 green:0.30 blue:0.35 alpha:1.0];
        _textColor = [UIColor whiteColor];
    }
    return self;
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    DSGameEngine *eng = [DSGameEngine shared];
    if (!eng.espEnabled) return;

    CGContextSetLineWidth(ctx, 1.4);
    UIFont *font = [UIFont boldSystemFontOfSize:11];

    for (DSDrawEntity *e in eng.drawables) {
        if (CGRectIsEmpty(e.box)) continue;
        CGRect b = e.box;
        if (b.size.height < 4) continue;

        UIColor *col = e.isTarget ? self.targetColor : self.boxColor;
        if (e.dead) col = [col colorWithAlphaComponent:0.35];

        CGContextSetStrokeColorWithColor(ctx, col.CGColor);
        CGContextStrokeRect(ctx, b);
        // goc box (4 goc ngan cho dep)
        CGFloat c = MAX(4.0, b.size.width * 0.22);
        CGContextMoveToPoint(ctx, CGRectGetMinX(b), CGRectGetMinY(b) + c);
        CGContextAddLineToPoint(ctx, CGRectGetMinX(b), CGRectGetMinY(b));
        CGContextAddLineToPoint(ctx, CGRectGetMinX(b) + c, CGRectGetMinY(b));
        CGContextMoveToPoint(ctx, CGRectGetMaxX(b) - c, CGRectGetMinY(b));
        CGContextAddLineToPoint(ctx, CGRectGetMaxX(b), CGRectGetMinY(b));
        CGContextAddLineToPoint(ctx, CGRectGetMaxX(b), CGRectGetMinY(b) + c);
        CGContextStrokePath(ctx);

        // thanh mau
        if (eng.showHp && e.hp >= 0) {
            CGFloat barW = 3.0;
            CGFloat h = b.size.height;
            CGRect bg = CGRectMake(CGRectGetMinX(b) - barW - 2, CGRectGetMinY(b), barW, h);
            CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0 alpha:0.45].CGColor);
            CGContextFillRect(ctx, bg);
            CGFloat hp = MAX(0.f, MIN(1.f, e.hp));
            CGRect fg = CGRectMake(bg.origin.x, bg.origin.y + h * (1 - hp), barW, h * hp);
            UIColor *hpCol = hp > 0.6 ? [UIColor colorWithRed:0.25 green:1 blue:0.35 alpha:1]
                                      : (hp > 0.3 ? [UIColor yellowColor] : [UIColor redColor]);
            CGContextSetFillColorWithColor(ctx, hpCol.CGColor);
            CGContextFillRect(ctx, fg);
        }

        // duong noi tu tam man hinh toi chan muc tieu
        if (eng.showLine) {
            CGPoint center = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMaxY(self.bounds));
            CGContextSetStrokeColorWithColor(ctx, [col colorWithAlphaComponent:0.25].CGColor);
            CGContextSetLineWidth(ctx, 1.0);
            CGContextMoveToPoint(ctx, center.x, center.y);
            CGContextAddLineToPoint(ctx, CGRectGetMidX(b), CGRectGetMaxY(b));
            CGContextStrokePath(ctx);
            CGContextSetLineWidth(ctx, 1.4);
        }

        // text
        CGFloat ty = CGRectGetMinY(b) - 13;
        [col set];
        if (eng.showName && e.name.length) {
            [e.name drawAtPoint:CGPointMake(CGRectGetMinX(b), ty)
                       withAttributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: col}];
            ty += 13;
        }
        if (eng.showDistance) {
            NSString *d = [NSString stringWithFormat:@"%.0fm", e.distance];
            [d drawAtPoint:CGPointMake(CGRectGetMinX(b), ty)
                withAttributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: self.textColor}];
        }
    }

    // danh dau diem ngam hien tai khi aim dang hoat dong
    if (eng.hasAim) {
        CGPoint p = eng.aimScreen;
        CGContextSetStrokeColorWithColor(ctx, self.targetColor.CGColor);
        CGContextSetLineWidth(ctx, 1.2);
        CGContextStrokeEllipseInRect(ctx, CGRectMake(p.x - 7, p.y - 7, 14, 14));
        CGContextMoveToPoint(ctx, p.x - 12, p.y);
        CGContextAddLineToPoint(ctx, p.x - 3, p.y);
        CGContextMoveToPoint(ctx, p.x + 3, p.y);
        CGContextAddLineToPoint(ctx, p.x + 12, p.y);
        CGContextMoveToPoint(ctx, p.x, p.y - 12);
        CGContextAddLineToPoint(ctx, p.x, p.y - 3);
        CGContextMoveToPoint(ctx, p.x, p.y + 3);
        CGContextAddLineToPoint(ctx, p.x, p.y + 12);
        CGContextStrokePath(ctx);
    }
}

@end

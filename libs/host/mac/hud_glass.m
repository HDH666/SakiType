#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>
static inline NSColor *hg_rgba(uint32_t hex, CGFloat a) {
    return [NSColor colorWithSRGBRed:((hex >> 16) & 255u) / 255.0 green:((hex >> 8) & 255u) / 255.0
                                blue:(hex & 255u) / 255.0 alpha:a];
}
static inline id hg_still(CALayer *l) {
    static NSDictionary<NSString *, id<CAAction>> *none;
    if (!none) {
        NSMutableDictionary *d = [NSMutableDictionary dictionary];
        for (NSString *k in @[ @"bounds", @"position", @"transform", @"opacity", @"hidden", @"contents", @"contentsScale", @"sublayers", @"mask", @"path",
                               @"backgroundColor", @"borderColor", @"borderWidth", @"cornerRadius", @"shadowPath", @"shadowOpacity", @"zPosition",
                               @"colors", @"locations", @"strokeEnd", @"fillColor", @"strokeColor", @"lineWidth", @"shadowRadius", @"shadowOffset", @"shadowColor", @"onOrderIn", @"onOrderOut" ]) d[k] = NSNull.null;
        none = d;
    }
    l.actions = none;
    return l;
}
static inline void hg_set(NSView *v, NSString *key, id value) { // properties newer than the SDK floor
    NSString *set = [NSString stringWithFormat:@"set%@%@:", [key substringToIndex:1].uppercaseString, [key substringFromIndex:1]];
    if (![v respondsToSelector:NSSelectorFromString(set)]) return;
    @try { [v setValue:value forKey:key]; } @catch (NSException *e) { (void)e; }
}
static inline float saki_glass_radius(float r, float h) {
    return (isfinite(r) && r > 0.0f) ? r : h * 0.5f;
}

static void saki_apply_glass_pill(NSView *gv, NSView *rim, CGFloat root_h, BOOL flipped,
                                 float x, float y, float w, float h, float r, float a, bool cr_changed) {
    if (!gv) return;
    CGFloat ny = flipped ? (CGFloat)y : (root_h - (CGFloat)(y + h));
    NSRect target = NSMakeRect((CGFloat)x, ny, (CGFloat)w, (CGFloat)h);
    if (gv.hidden) gv.hidden = NO;
    NSRect cur = gv.frame;
    BOOL frame_moved = cur.origin.x != target.origin.x || cur.origin.y != target.origin.y ||
                       cur.size.width != target.size.width || cur.size.height != target.size.height;
    if (frame_moved) gv.frame = target;
    CGFloat cr = (CGFloat)saki_glass_radius(r, h);
    if (cr_changed) hg_set(gv, @"cornerRadius", @(cr));
    if (rim && rim.layer) {
        NSRect rf = rim.frame;
        if (frame_moved || rf.size.width != (CGFloat)w || rf.size.height != (CGFloat)h)
            rim.frame = NSMakeRect(0, 0, (CGFloat)w, (CGFloat)h);
        if (cr_changed && rim.layer.cornerRadius != cr) rim.layer.cornerRadius = cr;
    }
    CGFloat ca = (a > 1.0f) ? 1.0 : (a < 0.0f ? 0.0 : (CGFloat)a);
    if (gv.alphaValue != ca) gv.alphaValue = ca;
}
static NSWindow *hud_window(void) {
    static __weak NSWindow *cached;
    NSWindow *w = cached;
    if (w) return w;
    for (NSWindow *candidate in NSApp.windows) {
        if ([candidate.title isEqualToString:@"SakiType HUD"]) {
            cached = candidate;
            return candidate;
        }
    }
    return nil;
}

// The Blood render loop runs on the AppKit main thread. Return 2 to
// present Metal in the same transaction as a native geometry change.
static uint64_t updateGlass(float x, float y, float w, float h, float alpha) {
    static NSView *glass, *rim;
    if (alpha <= 0 || w <= 0 || h <= 0) {
        if (!glass || glass.hidden) return 1;
        glass.hidden = YES;
        return 2;
    }
    NSView *root = hud_window().contentView;
    if (!root) return 0;
    BOOL created = glass.superview != root;
    if (created) {
        NSView *metal = root.subviews.lastObject;
        Class cls = NSClassFromString(@"NSGlassEffectView");
        if (!metal || ![cls isSubclassOfClass:NSView.class]) return 0;
        NSRect frame = NSMakeRect(0, 0, w, h);
        glass = [[cls alloc] initWithFrame:frame];
        glass.appearance = [NSAppearance appearanceNamed:NSAppearanceNameVibrantDark];
        rim = [[NSView alloc] initWithFrame:frame];
        rim.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        rim.wantsLayer = YES;
        hg_set(glass, @"style", @1);
        hg_set(glass, @"tintColor", hg_rgba(0x103467, 0.78));
        hg_set(glass, @"contentView", rim);
        if (!rim.superview) return 0;
        rim.layer.cornerCurve = kCACornerCurveContinuous;
        hg_still(rim.layer);
        glass.hidden = YES;
        [root addSubview:glass positioned:NSWindowBelow relativeTo:metal];
    }
    float radius = fminf(w, h) * 0.5f;
    NSRect target = NSMakeRect(x, root.isFlipped ? y : root.bounds.size.height - (y+h), w, h);
    // Suppress subpixel spring jitter that would otherwise trigger another
    // AppKit glass layout and a synchronous Metal presentation.
    CGFloat epsilon = 0.5 / MAX(1.0,root.window.backingScaleFactor);
    NSRect old = glass.frame;
    if (!glass.hidden && fabs(NSMinX(old)-NSMinX(target)) < epsilon &&
        fabs(NSMinY(old)-NSMinY(target)) < epsilon &&
        fabs(NSMaxX(old)-NSMaxX(target)) < epsilon &&
        fabs(NSMaxY(old)-NSMaxY(target)) < epsilon &&
        fabs(glass.alphaValue-alpha)<0.001) return 1;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    saki_apply_glass_pill(glass, rim, root.bounds.size.height, root.isFlipped, x,y,w,h,radius,alpha,created || rim.layer.cornerRadius != radius);
    [CATransaction commit];
    return 2;
}
uint64_t cloud_glass(float x, float y, float w, float h, float alpha) {
    @autoreleasepool { return updateGlass(x,y,w,h,alpha); }
}
static void hud_on_main(dispatch_block_t block) {
    if ([NSThread isMainThread]) block();
    else dispatch_sync(dispatch_get_main_queue(), block);
}
uint64_t saki_mac_hud_set_alpha(float alpha) {
    __block uint64_t ok = 0;
    float clamped = (alpha != alpha || alpha > 1.0f) ? 1.0f : (alpha < 0.0f ? 0.0f : alpha);
    hud_on_main(^{
        @autoreleasepool {
            NSWindow *w = hud_window();
            if (w) {
                CGFloat cur = w.alphaValue;
                CGFloat dst = (CGFloat)clamped;
                if ((dst <= 0.0) != (cur <= 0.0) || (dst >= 1.0) != (cur >= 1.0) || fabs(cur - dst) > 0.0005)
                    w.alphaValue = dst;
                ok = 1u;
            }
        }
    });
    return ok;
}

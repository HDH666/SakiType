#import "controller.h"

NSStackView *stack(BOOL vertical, CGFloat space) {
    NSStackView *v = [NSStackView stackViewWithViews:@[]];
    v.orientation = vertical ? NSUserInterfaceLayoutOrientationVertical : NSUserInterfaceLayoutOrientationHorizontal;
    v.spacing = space;
    v.alignment = vertical ? NSLayoutAttributeLeading : NSLayoutAttributeCenterY;
    return v;
}

NSTextField *label(NSString *s, CGFloat size, BOOL strong) {
    NSTextField *v = [NSTextField labelWithString:s];
    v.font = [NSFont systemFontOfSize:size weight:strong ? NSFontWeightSemibold : NSFontWeightRegular];
    v.textColor = strong ? NSColor.labelColor : NSColor.secondaryLabelColor;
    return v;
}
void addRow(NSStackView *container, NSString *title, NSView *control) {
    NSStackView *row = stack(NO,8);
    [row addArrangedSubview:label(title,13,YES)];
    [row addArrangedSubview:[NSView new]];
    [row addArrangedSubview:control];
    [row.widthAnchor constraintEqualToConstant:456].active = YES;
    [container addArrangedSubview:row];
}

@implementation CloudController (Components)
- (NSButton *)button:(NSString *)title selector:(SEL)sel {
    return [NSButton buttonWithTitle:title target:self action:sel];
}
- (void)option:(NSString *)name key:(NSString *)key {
    NSSwitch *v = [NSSwitch new];
    v.identifier = key;
    v.state = [self.defaults boolForKey:key] ? NSControlStateValueOn : NSControlStateValueOff;
    v.target = self;
    v.action = @selector(change:);
    addRow(self.body,name,v);
}
- (void)pick:(NSString *)name key:(NSString *)key values:(NSArray *)values {
    NSPopUpButton *pop = [NSPopUpButton new];
    pop.identifier = key;
    [pop addItemsWithTitles:values];
    NSInteger idx = [self.defaults integerForKey:key];
    if (idx>=0 && idx<pop.numberOfItems) [pop selectItemAtIndex:idx];
    pop.target=self;
    pop.action=@selector(change:);
    addRow(self.body,name,pop);
}
@end

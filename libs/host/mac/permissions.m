#import "controller.h"

@implementation CloudController (Permissions)
- (void)permissionSection {
    NSBox *line=[NSBox new];
    line.boxType=NSBoxSeparator;
    [line.widthAnchor constraintEqualToConstant:456].active=YES;
    [self.body setCustomSpacing:20 afterView:self.body.arrangedSubviews.lastObject];
    [self.body addArrangedSubview:line];
    [self.body setCustomSpacing:16 afterView:line];
    [self.body addArrangedSubview:label(tr(@"系统权限",@"System permissions"),13,YES)];
    NSArray *names=@[tr(@"麦克风",@"Microphone"),tr(@"辅助功能",@"Accessibility")];
    NSArray *uses=@[tr(@"听写时录入你的声音",@"Capture your voice for dictation"),
        tr(@"监听快捷键，把文字粘贴到光标处",@"Listen for shortcuts and paste text")];
    for (int i=0;i<Accessibility;i++) {
        NSStackView *row=stack(NO,10);
        [row.widthAnchor constraintEqualToConstant:456].active=YES;
        NSTextField *name=label(names[i],13,NO);
        name.textColor=NSColor.labelColor;
        [name.widthAnchor constraintEqualToConstant:88].active=YES;
        [row addArrangedSubview:name];
        [row addArrangedSubview:label(uses[i],12,NO)];
        [row addArrangedSubview:[NSView new]];
        NSTextField *status=label(tr(@"✓ 已授权",@"✓ Granted"),12,NO);
        status.textColor=NSColor.systemGreenColor;
        _accessStatus[i]=status;
        [row addArrangedSubview:status];
        NSButton *button=[self button:tr(@"去授权…",@"Allow…") selector:@selector(permissions:)];
        button.controlSize=NSControlSizeSmall;
        button.tag=i+1;
        button.accessibilityLabel=[NSString stringWithFormat:@"%@ %@",button.title,names[i]];
        _accessButtons[i]=button;
        [row addArrangedSubview:button];
        [self.body addArrangedSubview:row];
    }
    self.inputHelp=[self button:tr(@"开启输入监控以恢复快捷键…",@"Enable Input Monitoring for shortcuts…") selector:@selector(openInputMonitoring:)];
    self.inputHelp.hidden=YES;
    [self.body addArrangedSubview:self.inputHelp];
}
- (void)detachPermissions {
    for (int i=0;i<Accessibility;i++) {
        _accessButtons[i]=nil;
        _accessStatus[i]=nil;
    }
}
@end

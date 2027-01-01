#import "controller.h"

@implementation CloudController (Window)
- (void)show:(id)sender {
    self.page = sender ? [sender tag] : 0;
    [self refresh];
    [NSApp activateIgnoringOtherApps:YES];
    [self.window makeKeyAndOrderFront:nil];
}
- (void)tab:(NSSegmentedControl *)sender {
    self.page = sender.selectedSegment;
    [self refresh];
}
- (void)detachControls {
    self.search.delegate=nil;
    self.entries.delegate=nil;
    self.entries.dataSource=nil;
    self.search=nil;
    self.entries=nil;
    self.matches=nil;
    self.notice=nil;
    self.shortcutHint=nil;
    self.tapStatus=nil;
    self.inputHelp=nil;
    self.mediaValue=nil;
    [self detachPermissions];
    self.body=nil;
}
- (void)windowWillClose:(NSNotification *)notification {
    [self detachControls];
    self.window.contentView=[NSView new];
}
- (void)refresh {
    [self detachControls];
    NSView *root=[NSView new];
    self.window.contentView=root;
    self.body=stack(YES,11);
    self.body.translatesAutoresizingMaskIntoConstraints=NO;
    [root addSubview:self.body];
    [self.body.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:28].active=YES;
    [self.body.topAnchor constraintEqualToAnchor:root.topAnchor constant:18].active=YES;
    [self.body.widthAnchor constraintEqualToConstant:456].active=YES;
    NSStackView *header=stack(NO,12);
    NSImageView *icon=[NSImageView imageViewWithImage:NSApp.applicationIconImage];
    [icon.widthAnchor constraintEqualToConstant:44].active=YES;
    [icon.heightAnchor constraintEqualToConstant:44].active=YES;
    [header addArrangedSubview:icon];
    [header addArrangedSubview:label(@"SakiType",23,YES)];
    NSBundle *bundle=NSBundle.mainBundle;
    NSString *version=[bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    NSString *build=[bundle objectForInfoDictionaryKey:@"CFBundleVersion"];
    if (version.length && build.length) {
        NSString *format=tr(@"v%@ · 构建 %@",@"v%@ · Build %@");
        [header addArrangedSubview:label([NSString stringWithFormat:format,version,build],12,NO)];
    }
    [self.body addArrangedSubview:header];
    NSSegmentedControl *tabs=[NSSegmentedControl segmentedControlWithLabels:@[
        tr(@"通用",@"General"),tr(@"输出",@"Output"),tr(@"历史记录",@"History")]
        trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(tab:)];
    tabs.selectedSegment=self.page;
    tabs.segmentDistribution=NSSegmentDistributionFillEqually;
    [tabs.widthAnchor constraintEqualToConstant:456].active=YES;
    [self.body addArrangedSubview:tabs];
    self.notice=label(self.configured ? tr(@"云端识别已配置",@"Cloud recognition configured") : tr(@"请先启用云端识别",@"Enable cloud recognition to begin"),13,NO);
    if (self.configBroken) self.notice.stringValue=(tr(@"本地配置无效，请重新启用或导入",@"Invalid local configuration. Enable or import again."));
    [self.body addArrangedSubview:self.notice];
    if (self.page==0) [self buildGeneral];
    else if (self.page==1) [self buildOutput];
    else [self buildHistory];
}
@end

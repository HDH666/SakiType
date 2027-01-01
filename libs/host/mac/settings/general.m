#import "controller.h"

@implementation CloudController (General)
- (void)mediaSlider:(NSSlider *)slider {
    NSInteger percent=lround(slider.doubleValue);
    [self.defaults setInteger:percent forKey:@"mediaVolume"];
    self.mediaValue.stringValue=[NSString stringWithFormat:@"%ld%%",(long)percent];
}
- (void)mediaControls {
    NSInteger percent=[self.defaults integerForKey:@"mediaVolume"];
    NSSlider *slider=[NSSlider sliderWithValue:percent minValue:0 maxValue:100
        target:self action:@selector(mediaSlider:)];
    slider.identifier=@"mediaVolume";
    slider.continuous=YES;
    slider.accessibilityLabel=tr(@"保留原音量的百分比",@"Percentage of original volume");
    [slider.widthAnchor constraintEqualToConstant:210].active=YES;
    self.mediaValue=label([NSString stringWithFormat:@"%ld%%",(long)percent],13,YES);
    self.mediaValue.alignment=NSTextAlignmentRight;
    [self.mediaValue.widthAnchor constraintEqualToConstant:45].active=YES;
    NSStackView *controls=stack(NO,6);
    [controls addArrangedSubview:slider];
    [controls addArrangedSubview:self.mediaValue];
    addRow(self.body,tr(@"听写时保留音量",@"Volume while dictating"),controls);
}
- (void)microphones {
    NSPopUpButton *pop=[NSPopUpButton new];
    pop.identifier=@"mic";
    pop.target=self;
    pop.action=@selector(change:);
    [pop addItemWithTitle:tr(@"系统默认",@"System default")];
    pop.lastItem.representedObject=@"";
    uint8_t buf[32768];
    size_t n=saki_mac_audio_list_inputs(buf,sizeof buf);
    NSString *items = [[NSString alloc] initWithBytes:buf length:n encoding:NSUTF8StringEncoding];
    for (NSString *line in [items componentsSeparatedByString:@"\n"]) {
        NSArray *cols = [line componentsSeparatedByString:@"\t"];
        if (cols.count<2) continue;
        NSMenuItem *mi = [[NSMenuItem alloc] initWithTitle:cols[1] action:nil keyEquivalent:@""];
        mi.representedObject=cols[0];
        [pop.menu addItem:mi];
        if ([cols[0] isEqual:[self.defaults stringForKey:@"mic"]]) [pop selectItem:mi];
    }
    [pop.widthAnchor constraintLessThanOrEqualToConstant:274].active=YES;
    addRow(self.body,tr(@"麦克风",@"Microphone"),pop);
}
- (void)buildGeneral {
    [self.body addArrangedSubview:label(tr(@"启用后，听写音频将发送至第三方云端服务进行识别。",@"Dictation audio is sent to a third-party cloud service."),13,NO)];
    NSStackView *buttons=stack(NO,5);
    NSArray *titles=@[tr(@"启用",@"Enable"),tr(@"导入配置",@"Import"),tr(@"测试连接",@"Test"),tr(@"清除配置",@"Forget")];
    for (NSInteger i=0;i<4;i++) {
        if ((!self.configured && i>=2) || (self.configured && i==0)) continue;
        NSButton *b=[self button:titles[i] selector:@selector(setup:)];
        b.tag=i;
        [buttons addArrangedSubview:b];
    }
    [self.body addArrangedSubview:buttons];
    [self pick:tr(@"界面语言",@"Language") key:@"language" values:@[tr(@"跟随系统",@"System"),@"简体中文",@"繁體中文",@"English"]];
    self.shortcutHint=label(@"",13,YES);
    self.tapStatus=label(@"",12,NO);
    NSStackView *hint=stack(NO,12);
    [hint addArrangedSubview:self.shortcutHint];
    [hint addArrangedSubview:self.tapStatus];
    [self.body addArrangedSubview:hint];
    [self shortcutPicker];
    [self option:tr(@"按一次开始，再按一次结束",@"Tap to start and stop") key:@"toggle"];
    [self microphones];
    [self option:tr(@"保持麦克风常开",@"Keep the mic ready") key:@"warm"];
    [self.body addArrangedSubview:label(tr(@"常开时，听写包含按键前最多 240 毫秒的声音。按 Esc 取消。",@"When on, include up to 240 ms before pressing. Esc cancels."),12,NO)];
    [self mediaControls];
    [self permissionSection];
    [self updateAccess];
}
@end

#import "controller.h"
#import "output_regex.h"

@interface OutputFilterView : NSStackView <NSTextFieldDelegate>
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
@end

@implementation OutputFilterView {
    NSUserDefaults *_defaults;
    NSTextField *_field, *_preview;
}
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    if (!(self=[super initWithFrame:NSZeroRect])) return nil;
    _defaults=defaults;
    self.orientation=NSUserInterfaceLayoutOrientationVertical;
    self.alignment=NSLayoutAttributeLeading;
    self.spacing=7;
    NSStackView *heading=stack(NO,8);
    [heading addArrangedSubview:label(tr(@"正则处理",@"Regular expression"),13,YES)];
    NSTextField *off=label(tr(@"清空即关闭",@"Clear to disable"),12,NO);
    off.textColor=NSColor.secondaryLabelColor;
    [heading addArrangedSubview:off];
    [heading addArrangedSubview:[NSView new]];
    NSButton *reset=[NSButton buttonWithTitle:tr(@"恢复默认",@"Restore Default") target:self action:@selector(resetRule:)];
    reset.controlSize=NSControlSizeSmall;
    [heading addArrangedSubview:reset];
    [self addArrangedSubview:heading];
    _field=[NSTextField textFieldWithString:outputRuleSource(outputRule(defaults))];
    _field.font=[NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightRegular];
    _field.placeholderString=tr(@"留空关闭",@"Empty disables the rule");
    _field.accessibilityLabel=tr(@"正则表达式",@"Regular expression");
    _field.delegate=self;
    _field.usesSingleLineMode=YES;
    [self addArrangedSubview:_field];
    [self addArrangedSubview:[self example:defaultPattern
        title:tr(@"删除",@"Delete") detail:tr(@"删掉末尾的句号",@"Remove the final Chinese period")]];
    [self addArrangedSubview:[self example:tr(@"s/今天/明天/",@"s/today/tomorrow/")
        title:tr(@"替换",@"Replace") detail:tr(@"把「今天」换成「明天」",@"Change “today” to “tomorrow”")]];
    NSTextField *hint=label(tr(@"点击示例填入规则。替换时，只改两段文字，保留 s 和三个斜杠。",
        @"Click an example to fill it in. Edit the words and keep the s and slashes."),12,NO);
    hint.textColor=NSColor.secondaryLabelColor;
    [self addArrangedSubview:hint];
    _preview=label(@"",13,NO);
    _preview.lineBreakMode=NSLineBreakByTruncatingTail;
    [self addArrangedSubview:_preview];
    for (NSView *view in self.arrangedSubviews) [view.widthAnchor constraintEqualToConstant:456].active=YES;
    [self preview:outputRule(defaults)];
    return self;
}
- (NSStackView *)example:(NSString *)source title:(NSString *)title detail:(NSString *)detail {
    NSStackView *row=stack(NO,10);
    NSTextField *name=label(title,13,NO);
    [name.widthAnchor constraintEqualToConstant:54].active=YES;
    [row addArrangedSubview:name];
    NSButton *button=[NSButton buttonWithTitle:source target:self action:@selector(useExample:)];
    button.font=[NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular];
    [button.widthAnchor constraintEqualToConstant:150].active=YES;
    button.accessibilityLabel=[NSString stringWithFormat:@"%@ %@",detail,source];
    [row addArrangedSubview:button];
    [row addArrangedSubview:label(detail,13,NO)];
    return row;
}
- (void)useExample:(NSButton *)sender {
    [self.window makeFirstResponder:_field];
    NSTextView *editor=(NSTextView *)_field.currentEditor;
    if (!editor) return;
    [editor insertText:sender.title replacementRange:NSMakeRange(0,editor.string.length)];
    if ([sender.title hasPrefix:@"s/"]) {
        NSRange part=[sender.title rangeOfString:@"/" options:0 range:NSMakeRange(2,sender.title.length-2)];
        editor.selectedRange=NSMakeRange(part.location+1,sender.title.length-part.location-2);
    }
}
- (BOOL)preview:(NSDictionary *)rule {
    NSString *sample=tr(@"你好，今天见。",@"Hello, see you today。");
    NSString *result=rule ? sample : nil;
    if ([rule[@"enabled"] boolValue]) result=replaceOutput(sample,rule[@"pattern"],rule[@"replacement"]);
    _preview.textColor=result ? NSColor.labelColor : NSColor.systemRedColor;
    if (!result) {
        _preview.stringValue=tr(@"规则无效或匹配超时，未保存。",@"Invalid rule or match timed out. Not saved.");
        return NO;
    }
    _preview.stringValue=[NSString stringWithFormat:@"%@    %@  →  %@",tr(@"预览",@"Preview"),sample,
        result.length ? result : tr(@"（空）",@"(Empty)")];
    return YES;
}
- (void)controlTextDidChange:(NSNotification *)note {
    [self preview:parseOutputRule(_field.stringValue)];
}
- (void)controlTextDidEndEditing:(NSNotification *)note {
    if ([_field.stringValue isEqual:outputRuleSource(outputRule(_defaults))]) return;
    NSDictionary *rule=parseOutputRule(_field.stringValue);
    if ([self preview:rule]) [_defaults setObject:rule forKey:@"outputRegex"];
}
- (void)resetRule:(id)sender {
    _field.stringValue=defaultPattern;
    [_defaults removeObjectForKey:@"outputRegex"];
    [self preview:outputRule(_defaults)];
}
@end

@implementation CloudController (Output)
- (void)buildOutput {
    [self option:tr(@"流式字幕（关闭后显示音频点阵）",@"Live captions (off shows audio dots)") key:@"livePreview"];
    [self option:tr(@"智能润色",@"Polish text") key:@"polish"];
    [self option:tr(@"自动分段",@"Automatic paragraphs") key:@"paragraph"];
    [self option:tr(@"去除冗余表达",@"Reduce repetition") key:@"reduce"];
    [self option:tr(@"繁体中文输出",@"Traditional Chinese output") key:@"traditional"];
    [self option:tr(@"中英文之间加空格",@"Space between Chinese and English") key:@"spacing"];
    [self option:tr(@"保存最近 100 条文字记录",@"Keep last 100 transcripts") key:@"historyEnabled"];
    NSBox *line=[NSBox new];
    line.boxType=NSBoxSeparator;
    [line.widthAnchor constraintEqualToConstant:456].active=YES;
    [self.body addArrangedSubview:line];
    [self.body addArrangedSubview:[[OutputFilterView alloc] initWithDefaults:self.defaults]];
}
@end

// Included after the desktop preferences and translation helpers.
static NSString *const defaultPattern = @"。$";

static NSDictionary *outputRule(void) {
    return [prefs dictionaryForKey:@"outputRegex"] ?:
        @{@"enabled":@YES, @"pattern":defaultPattern, @"replacement":@""};
}

// Keep expensive user patterns from holding up dictation or a live preview.
// Return nil on failure so the caller can retain the unmodified transcript.
static NSString *replaceOutput(NSString *text, NSString *pattern, NSString *replacement) {
    if (!pattern.length || !replacement) return nil;
    NSRegularExpression *regex=[NSRegularExpression regularExpressionWithPattern:pattern options:0 error:NULL];
    if (!regex) return nil;
    NSMutableString *result=[NSMutableString string];
    __block NSUInteger start=0;
    __block BOOL aborted=NO;
    double deadline=NSProcessInfo.processInfo.systemUptime+0.05;
    [regex enumerateMatchesInString:text options:NSMatchingReportProgress range:NSMakeRange(0,text.length)
        usingBlock:^(NSTextCheckingResult *match, NSMatchingFlags flags, BOOL *stop) {
            if ((flags & NSMatchingInternalError) || NSProcessInfo.processInfo.systemUptime>deadline ||
                result.length>1024*1024) {
                aborted=YES;
                *stop=YES;
                return;
            }
            if (!match) return;
            [result appendString:[text substringWithRange:NSMakeRange(start,match.range.location-start)]];
            [result appendString:[regex replacementStringForResult:match inString:text offset:0 template:replacement]];
            start=NSMaxRange(match.range);
        }];
    if (aborted) return nil;
    [result appendString:[text substringFromIndex:start]];
    return result;
}

@interface OutputRuleEditor : NSObject <NSTextFieldDelegate>
- (void)present:(NSWindow *)parent;
@end

@implementation OutputRuleEditor {
    NSButton *enabled, *save;
    NSTextField *pattern, *replacement, *example, *preview;
}
- (void)update:(id)sender {
    BOOL on=enabled.state==NSControlStateValueOn;
    NSString *value=replaceOutput(example.stringValue,pattern.stringValue,replacement.stringValue);
    if (!on && value) value=example.stringValue;
    save.enabled=value!=nil;
    preview.textColor=value ? NSColor.labelColor : NSColor.systemRedColor;
    preview.stringValue=value ? (value.length ? value : tr(@"（空）",@"(Empty)")) :
        tr(@"请检查正则表达式，匹配无效或超时。",@"Invalid pattern or match timed out.");
}
- (void)controlTextDidChange:(NSNotification *)note { [self update:nil]; }
- (void)resetRule:(id)sender {
    enabled.state=NSControlStateValueOn;
    pattern.stringValue=defaultPattern;
    replacement.stringValue=@"";
    [self update:nil];
}
- (NSTextField *)field:(NSString *)value {
    NSTextField *field=[NSTextField textFieldWithString:value];
    field.delegate=self;
    field.font=[NSFont monospacedSystemFontOfSize:13 weight:NSFontWeightRegular];
    [field.widthAnchor constraintEqualToConstant:266].active=YES;
    return field;
}
- (void)present:(NSWindow *)parent {
    NSDictionary *rule=outputRule();
    NSAlert *alert=[NSAlert new];
    alert.messageText=tr(@"正则后处理",@"Regex post-processing");
    alert.informativeText=tr(@"只处理最终听写结果。替换留空可删除匹配内容。",@"Applies only to final text. Leave the replacement empty to delete matches.");
    save=[alert addButtonWithTitle:tr(@"保存",@"Save")];
    [alert addButtonWithTitle:tr(@"取消",@"Cancel")];
    enabled=[NSButton checkboxWithTitle:tr(@"启用规则",@"Enable rule") target:self action:@selector(update:)];
    enabled.state=[rule[@"enabled"] boolValue];
    pattern=[self field:rule[@"pattern"]];
    replacement=[self field:rule[@"replacement"]];
    replacement.placeholderString=tr(@"留空删除，$1 引用第一组",@"Empty deletes, $1 inserts group 1");
    example=[self field:tr(@"第一句。第二句。",@"First。Second。")];
    preview=[NSTextField labelWithString:@""];
    preview.lineBreakMode=NSLineBreakByTruncatingTail;
    [preview.widthAnchor constraintEqualToConstant:266].active=YES;
    NSButton *reset=[NSButton buttonWithTitle:tr(@"恢复默认",@"Restore Default") target:self action:@selector(resetRule:)];
    NSGridView *grid=[NSGridView gridViewWithViews:@[
        @[enabled,reset],
        @[[NSTextField labelWithString:tr(@"匹配",@"Pattern")],pattern],
        @[[NSTextField labelWithString:tr(@"替换为",@"Replace with")],replacement],
        @[[NSTextField labelWithString:tr(@"测试文字",@"Sample")],example],
        @[[NSTextField labelWithString:tr(@"预览",@"Preview")],preview]
    ]];
    grid.rowSpacing=10;
    grid.columnSpacing=12;
    grid.xPlacement=NSGridCellPlacementLeading;
    grid.yPlacement=NSGridCellPlacementCenter;
    [grid layoutSubtreeIfNeeded];
    [grid setFrameSize:grid.fittingSize];
    alert.accessoryView=grid;
    alert.window.initialFirstResponder=pattern;
    [self update:nil];
    [alert beginSheetModalForWindow:parent completionHandler:^(NSModalResponse response) {
        if (response==NSAlertFirstButtonReturn && self->save.enabled) {
            [prefs setObject:@{@"enabled":@(self->enabled.state==NSControlStateValueOn),
                @"pattern":self->pattern.stringValue,@"replacement":self->replacement.stringValue}
                forKey:@"outputRegex"];
        }
    }];
}
@end

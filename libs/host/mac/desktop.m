#import "desktop.h"
#import "access.h"
#import <stdatomic.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static atomic_bool wakePending;
uint64_t saki_mac_now_ns(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW); }
void saki_mac_wake_ui(void) {
    if (atomic_exchange(&wakePending,true)) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        atomic_store(&wakePending,false);
        if (!NSApp) return;
        NSEvent *e = [NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
            modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0];
        if (e) [NSApp postEvent:e atStart:YES];
    });
}

static NSData *identity, *candidate;
static uint64_t setupAction;
static NSStatusItem *item;
static NSWindow *window;
static NSTextField *notice, *mediaValue;
static NSMenuItem *retryItem, *discardItem;
static NSData *caption;
static BOOL captionChanged, audioDots;
static int64_t target;
static int hudMode;
static uint16_t hudGeneration;
static float level;
static double hideTime, nextMicAttempt;
static BOOL settingUp, running, canRetry, configBroken;
static uint64_t action;
static NSInteger page;
static NSArray<NSDictionary *> *history;
static NSStackView *body;
static NSTableView *entries;
static NSArray<NSNumber *> *matches;
static NSSearchField *search;
static NSString *lastResult, *failedDraft;
static BOOL polishing;
static int64_t restoreRevision;
static uint64_t preferenceFlags;

static void banner(NSString *s) { notice.stringValue = s ?: @""; }
static void recovery(BOOL enabled) {
    canRetry = enabled;
    retryItem.hidden = discardItem.hidden = !enabled;
}
// Trim on a composed character boundary and encode once per service update.
static void setCaption(NSString *s) {
    if (s.length>256) s=[s substringFromIndex:[s rangeOfComposedCharacterSequenceAtIndex:s.length-256].location];
    caption=[s dataUsingEncoding:NSUTF8StringEncoding];
    captionChanged=YES;
}
static void showToast(NSString *s) {
    setCaption(s);
    hudMode = 3;
    hideTime = NSProcessInfo.processInfo.systemUptime + 3;
    banner(s);
}

static NSStackView *stack(BOOL vertical, CGFloat space) {
    NSStackView *v = [NSStackView stackViewWithViews:@[]];
    v.orientation = vertical ? NSUserInterfaceLayoutOrientationVertical : NSUserInterfaceLayoutOrientationHorizontal;
    v.spacing = space;
    v.alignment = vertical ? NSLayoutAttributeLeading : NSLayoutAttributeCenterY;
    return v;
}

static NSTextField *label(NSString *s, CGFloat size, BOOL strong) {
    NSTextField *v = [NSTextField labelWithString:s];
    v.font = [NSFont systemFontOfSize:size weight:strong ? NSFontWeightSemibold : NSFontWeightRegular];
    v.textColor = strong ? NSColor.labelColor : NSColor.secondaryLabelColor;
    return v;
}
static void addRow(NSString *title, NSView *control) {
    NSStackView *row = stack(NO,8);
    [row addArrangedSubview:label(title,13,YES)];
    [row addArrangedSubview:[NSView new]];
    [row addArrangedSubview:control];
    [row.widthAnchor constraintEqualToConstant:456].active = YES;
    [body addArrangedSubview:row];
}

@interface CloudController : NSObject <NSSearchFieldDelegate, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate>
- (void)refresh;
- (void)show:(id)sender;
- (void)menu;
- (void)list;
@end
static CloudController *controller;

#import "access_ui.h"

@implementation CloudController
- (NSButton *)button:(NSString *)title selector:(SEL)sel {
    return [NSButton buttonWithTitle:title target:self action:sel];
}
- (void)editOutputRule:(id)sender {
    [[OutputRuleEditor new] present:window];
}
- (void)command:(id)sender {
    action = [sender tag];
    saki_mac_wake_ui();
}
- (void)menu {
    NSMenu *menu = [NSMenu new];
    NSArray *names = @[tr(@"设置…",@"Settings…"),tr(@"历史记录",@"History"),
        tr(@"重试上次听写",@"Retry last dictation"),tr(@"丢弃录音",@"Discard recording"),tr(@"退出 SakiType",@"Quit SakiType")];
    for (NSUInteger i=0;i<names.count;i++) {
        if (i==4) [menu addItem:NSMenuItem.separatorItem];
        NSMenuItem *mi = [menu addItemWithTitle:names[i] action:i<2 ? @selector(show:) : @selector(command:) keyEquivalent:i==4 ? @"q" : @""];
        mi.target = self;
        mi.tag = ((NSInteger[]){0,2,1,2,9})[i];
        if (i==2) retryItem=mi;
        if (i==3) discardItem=mi;
    }
    if (failedDraft.length) {
        NSMenuItem *draft=[menu addItemWithTitle:tr(@"复制听写草稿",@"Copy dictation draft") action:@selector(copyDraft:) keyEquivalent:@""];
        draft.target=self;
    }
    if (lastResult.length) {
        NSMenuItem *copy=[[NSMenuItem alloc] initWithTitle:tr(@"复制未输入的文字",@"Copy unpasted text") action:@selector(copyLast:) keyEquivalent:@""];
        copy.target=self;
        [menu insertItem:copy atIndex:1];
    }
    item.menu = menu;
    recovery(canRetry);
}
- (void)show:(id)sender {
    page = sender ? [sender tag] : 0;
    [self refresh];
    [NSApp activateIgnoringOtherApps:YES];
    [window makeKeyAndOrderFront:nil];
}
- (void)tab:(NSSegmentedControl *)sender {
    page = sender.selectedSegment;
    [self refresh];
}
- (void)change:(NSControl *)c {
    if ([c isKindOfClass:NSPopUpButton.class]) {
        NSPopUpButton *p = (NSPopUpButton *)c;
        if ([c.identifier isEqual:@"mic"]) [prefs setObject:p.selectedItem.representedObject forKey:@"mic"];
        else [prefs setInteger:p.indexOfSelectedItem forKey:c.identifier];
    } else [prefs setBool:((NSSwitch *)c).state==NSControlStateValueOn forKey:c.identifier];
    if ([c.identifier isEqual:@"mic"] || [c.identifier isEqual:@"shortcut"] || [c.identifier isEqual:@"toggle"]) action=3;
    if ([c.identifier isEqual:@"livePreview"]) audioDots=![prefs boolForKey:@"livePreview"];
    showShortcut();
    if ([c.identifier isEqual:@"language"]) { [self menu]; [self refresh]; }
}
- (void)option:(NSString *)name key:(NSString *)key {
    NSSwitch *v = [NSSwitch new];
    v.identifier = key;
    v.state = [prefs boolForKey:key] ? NSControlStateValueOn : NSControlStateValueOff;
    v.target = self;
    v.action = @selector(change:);
    addRow(name,v);
}
- (void)pick:(NSString *)name key:(NSString *)key values:(NSArray *)values {
    NSPopUpButton *pop = [NSPopUpButton new];
    pop.identifier = key;
    [pop addItemsWithTitles:values];
    NSInteger idx = [prefs integerForKey:key];
    if (idx>=0 && idx<pop.numberOfItems) [pop selectItemAtIndex:idx];
    pop.target=self;
    pop.action=@selector(change:);
    addRow(name,pop);
}
- (void)mediaSlider:(NSSlider *)slider {
    NSInteger percent=lround(slider.doubleValue);
    [prefs setInteger:percent forKey:@"mediaVolume"];
    mediaValue.stringValue=[NSString stringWithFormat:@"%ld%%",(long)percent];
}
- (void)mediaControls {
    NSInteger percent=[prefs integerForKey:@"mediaVolume"];
    NSSlider *slider=[NSSlider sliderWithValue:percent minValue:0 maxValue:100
        target:self action:@selector(mediaSlider:)];
    slider.identifier=@"mediaVolume";
    slider.continuous=YES;
    slider.accessibilityLabel=tr(@"保留原音量的百分比",@"Percentage of original volume");
    [slider.widthAnchor constraintEqualToConstant:210].active=YES;
    mediaValue=label([NSString stringWithFormat:@"%ld%%",(long)percent],13,YES);
    mediaValue.alignment=NSTextAlignmentRight;
    [mediaValue.widthAnchor constraintEqualToConstant:45].active=YES;
    NSStackView *controls=stack(NO,6);
    [controls addArrangedSubview:slider];
    [controls addArrangedSubview:mediaValue];
    addRow(tr(@"听写时保留音量",@"Volume while dictating"),controls);
}
- (void)permissionSection {
    NSBox *line=[NSBox new];
    line.boxType=NSBoxSeparator;
    [line.widthAnchor constraintEqualToConstant:456].active=YES;
    [body setCustomSpacing:20 afterView:body.arrangedSubviews.lastObject];
    [body addArrangedSubview:line];
    [body setCustomSpacing:16 afterView:line];
    [body addArrangedSubview:label(tr(@"系统权限",@"System permissions"),13,YES)];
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
        accessStatus[i]=status;
        [row addArrangedSubview:status];
        NSButton *button=[self button:tr(@"去授权…",@"Allow…") selector:@selector(permissions:)];
        button.controlSize=NSControlSizeSmall;
        button.tag=i+1;
        button.accessibilityLabel=[NSString stringWithFormat:@"%@ %@",button.title,names[i]];
        accessButtons[i]=button;
        [row addArrangedSubview:button];
        [body addArrangedSubview:row];
    }
    inputHelp=[self button:tr(@"开启输入监控以恢复快捷键…",@"Enable Input Monitoring for shortcuts…") selector:@selector(openInputMonitoring:)];
    inputHelp.hidden=YES;
    [body addArrangedSubview:inputHelp];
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
        if ([cols[0] isEqual:[prefs stringForKey:@"mic"]]) [pop selectItem:mi];
    }
    [pop.widthAnchor constraintLessThanOrEqualToConstant:274].active=YES;
    addRow(tr(@"麦克风",@"Microphone"),pop);
}
// Only an explicit click on the recovery button can request Input Monitoring.
- (void)openInputMonitoring:(NSButton *)sender {
    if (sender!=inputHelp || sender.hidden || !strippedKeys || saki_mac_hotkey_secure_input_active() ||
        !saki_mac_ax_trusted() || CGPreflightListenEventAccess()) return;
    if (!CGRequestListenEventAccess()) {
        NSString *url=@"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent";
        [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:url]];
    }
    nextProbe=0;
}
- (void)permissions:(NSButton *)sender {
    requestPermission((enum CloudPermission)sender.tag,YES);
    nextProbe=0;
}
- (void)setup:(NSButton *)sender {
    if (settingUp || running) return;
    NSInteger kind=sender.tag;
    if (kind==3) {
        if (!clearVoiceConfig(voiceDirectory())) { banner(tr(@"无法清除本地配置",@"Could not remove local configuration")); return; }
        identity=nil;
        action=3;
        [self refresh];
        return;
    }
    NSData *input=identity;
    if (kind==1) {
        NSOpenPanel *p=[NSOpenPanel openPanel];
        p.allowedContentTypes=@[UTTypeJSON];
        if ([p runModal]!=NSModalResponseOK) return;
        NSNumber *size;
        if (![p.URL getResourceValue:&size forKey:NSURLFileSizeKey error:nil] || size.unsignedLongLongValue>1048576) {
            banner(tr(@"配置文件过大",@"Configuration too large")); return;
        }
        input=[NSData dataWithContentsOfURL:p.URL];
    }
    settingUp=YES;
    banner(tr(@"正在检查云端连接…",@"Checking connection…"));
    candidate=input;
    setupAction=20+kind;
}
- (void)controlTextDidChange:(NSNotification *)note {
    if (note.object==search) [self list];
}
- (void)copyDraft:(id)sender {
    (void)sender;
    NSData *d=[failedDraft dataUsingEncoding:NSUTF8StringEncoding];
    if (d.length) saki_mac_pb_write_user_text(d.bytes,d.length);
}
- (void)copyLast:(id)sender {
    (void)sender;
    NSData *data=[lastResult dataUsingEncoding:NSUTF8StringEncoding];
    if (saki_mac_pb_write_user_text(data.bytes,data.length)) {
        lastResult=nil;
        [self menu];
    }
}
- (void)copyText:(NSButton *)sender {
    NSData *d=[sender.toolTip dataUsingEncoding:NSUTF8StringEncoding];
    saki_mac_pb_write_user_text(d.bytes,d.length);
}
- (void)remove:(NSButton *)sender {
    if (sender.tag<0 || sender.tag>=(NSInteger)history.count) return;
    NSMutableArray *updated=history.mutableCopy;
    [updated removeObjectAtIndex:sender.tag];
    history=updated;
    [prefs setObject:history forKey:@"history"];
    [self list];
}
- (void)list {
    if (!entries) return;
    NSString *query=search.stringValue;
    NSMutableArray<NSNumber *> *rows=[NSMutableArray array];
    [history enumerateObjectsUsingBlock:^(NSDictionary *entry, NSUInteger i, BOOL *stop) {
        (void)stop;
        if (!query.length || [entry[@"text"] localizedCaseInsensitiveContainsString:query])
            [rows addObject:@(i)];
    }];
    matches=rows;
    [entries reloadData];
    [entries scrollRowToVisible:0];
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)table {
    return MAX(1,(NSInteger)matches.count);
}
- (BOOL)tableView:(NSTableView *)table shouldSelectRow:(NSInteger)row {
    return NO;
}
- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    if (!matches.count) return label(tr(@"没有匹配的听写记录",@"No matching dictations"),13,NO);
    if (row<0 || row>=(NSInteger)matches.count) return nil;
    NSUInteger index=matches[row].unsignedIntegerValue;
    if (index>=history.count) return nil;
    NSStackView *cell=[table makeViewWithIdentifier:@"historyRow" owner:nil];
    if (!cell) {
        cell=stack(NO,6);
        cell.identifier=@"historyRow";
        NSTextField *title=label(@"",13,YES);
        title.lineBreakMode=NSLineBreakByTruncatingTail;
        [title.widthAnchor constraintEqualToConstant:265].active=YES;
        [cell addArrangedSubview:title];
        [cell addArrangedSubview:[self button:tr(@"复制",@"Copy") selector:@selector(copyText:)]];
        [cell addArrangedSubview:[self button:tr(@"删除",@"Delete") selector:@selector(remove:)]];
    }
    NSString *text=history[index][@"text"];
    NSTextField *title=(NSTextField *)cell.arrangedSubviews[0];
    title.stringValue=text;
    title.toolTip=text;
    cell.arrangedSubviews[1].toolTip=text;
    ((NSButton *)cell.arrangedSubviews[2]).tag=index;
    return cell;
}
- (void)detachControls {
    search.delegate=nil;
    entries.delegate=nil;
    entries.dataSource=nil;
    search=nil;
    entries=nil;
    matches=nil;
    notice=nil;
    shortcutHint=nil;
    tapStatus=nil;
    inputHelp=nil;
    mediaValue=nil;
    for (int i=0;i<Accessibility;i++) {
        accessButtons[i]=nil;
        accessStatus[i]=nil;
    }
    body=nil;
}
- (void)windowWillClose:(NSNotification *)notification {
    [self detachControls];
    window.contentView=[NSView new];
}
- (void)refresh {
    [self detachControls];
    NSView *root=[NSView new];
    window.contentView=root;
    body=stack(YES,11);
    body.translatesAutoresizingMaskIntoConstraints=NO;
    [root addSubview:body];
    [body.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:28].active=YES;
    [body.topAnchor constraintEqualToAnchor:root.topAnchor constant:18].active=YES;
    [body.widthAnchor constraintEqualToConstant:456].active=YES;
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
    [body addArrangedSubview:header];
    NSSegmentedControl *tabs=[NSSegmentedControl segmentedControlWithLabels:@[
        tr(@"通用",@"General"),tr(@"输出",@"Output"),tr(@"历史记录",@"History")]
        trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(tab:)];
    tabs.selectedSegment=page;
    tabs.segmentDistribution=NSSegmentDistributionFillEqually;
    [tabs.widthAnchor constraintEqualToConstant:456].active=YES;
    [body addArrangedSubview:tabs];
    notice=label(identity ? tr(@"云端识别已配置",@"Cloud recognition configured") : tr(@"请先启用云端识别",@"Enable cloud recognition to begin"),13,NO);
    if (configBroken) banner(tr(@"本地配置无效，请重新启用或导入",@"Invalid local configuration. Enable or import again."));
    [body addArrangedSubview:notice];
    if (page==0) {
        [body addArrangedSubview:label(tr(@"启用后，听写音频将发送至第三方云端服务进行识别。",@"Dictation audio is sent to a third-party cloud service."),13,NO)];
        NSStackView *buttons=stack(NO,5);
        NSArray *titles=@[tr(@"启用",@"Enable"),tr(@"导入配置",@"Import"),tr(@"测试连接",@"Test"),tr(@"清除配置",@"Forget")];
        for (NSInteger i=0;i<4;i++) {
            if ((!identity && i>=2) || (identity && i==0)) continue;
            NSButton *b=[self button:titles[i] selector:@selector(setup:)];
            b.tag=i;
            [buttons addArrangedSubview:b];
        }
        [body addArrangedSubview:buttons];
        [self pick:tr(@"界面语言",@"Language") key:@"language" values:@[tr(@"跟随系统",@"System"),@"简体中文",@"繁體中文",@"English"]];
        shortcutHint=label(@"",13,YES);
        tapStatus=label(@"",12,NO);
        NSStackView *hint=stack(NO,12);
        [hint addArrangedSubview:shortcutHint];
        [hint addArrangedSubview:tapStatus];
        [body addArrangedSubview:hint];
        [self pick:tr(@"听写快捷键",@"Shortcut") key:@"shortcut" values:@[shortcutNames(0),shortcutNames(1),shortcutNames(2),shortcutNames(3)]];
        [self option:tr(@"按一次开始，再按一次结束",@"Tap to start and stop") key:@"toggle"];
        [self microphones];
        [self option:tr(@"保持麦克风常开",@"Keep the mic ready") key:@"warm"];
        [body addArrangedSubview:label(tr(@"常开时，听写包含按键前最多 240 毫秒的声音。按 Esc 取消。",@"When on, include up to 240 ms before pressing. Esc cancels."),12,NO)];
        [self mediaControls];
        [self permissionSection];
        checkAccess(NO);
    } else if (page==1) {
        [self option:tr(@"流式字幕（关闭后显示音频点阵）",@"Live captions (off shows audio dots)") key:@"livePreview"];
        [self option:tr(@"智能润色",@"Polish text") key:@"polish"];
        [self option:tr(@"自动分段",@"Automatic paragraphs") key:@"paragraph"];
        [self option:tr(@"去除冗余表达",@"Reduce repetition") key:@"reduce"];
        [self option:tr(@"繁体中文输出",@"Traditional Chinese output") key:@"traditional"];
        [self option:tr(@"中英文之间加空格",@"Space between Chinese and English") key:@"spacing"];
        [body addArrangedSubview:[self button:tr(@"正则后处理…",@"Regex post-processing…") selector:@selector(editOutputRule:)]];
        [self option:tr(@"保存最近 100 条文字记录",@"Keep last 100 transcripts") key:@"historyEnabled"];
    } else {
        search=[NSSearchField new];
        search.delegate=self;
        search.placeholderString=tr(@"搜索听写记录",@"Search dictations");
        [search.widthAnchor constraintEqualToConstant:456].active=YES;
        [body addArrangedSubview:search];
        NSScrollView *scroll=[NSScrollView new];
        scroll.hasVerticalScroller=YES;
        [scroll.widthAnchor constraintEqualToConstant:456].active=YES;
        [scroll.heightAnchor constraintEqualToConstant:350].active=YES;
        entries=[[NSTableView alloc] initWithFrame:NSMakeRect(0,0,430,350)];
        entries.headerView=nil;
        entries.rowHeight=32;
        entries.intercellSpacing=NSMakeSize(0,0);
        entries.backgroundColor=NSColor.clearColor;
        entries.style=NSTableViewStylePlain;
        NSTableColumn *column=[[NSTableColumn alloc] initWithIdentifier:@"text"];
        column.width=430;
        column.resizingMask=NSTableColumnAutoresizingMask;
        [entries addTableColumn:column];
        entries.dataSource=self;
        entries.delegate=self;
        scroll.documentView=entries;
        [self list];
        [body addArrangedSubview:scroll];
    }
}
@end

static NSImage *dictationIcon(void) {
    NSImage *image=[NSImage imageWithSize:NSMakeSize(20,18) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        (void)rect;
        // A speech bubble with an open tail and five rounded waveform bars.
        NSBezierPath *bubble=[NSBezierPath bezierPath];
        [bubble moveToPoint:NSMakePoint(5,4)];
        [bubble curveToPoint:NSMakePoint(1,8) controlPoint1:NSMakePoint(2.5,4) controlPoint2:NSMakePoint(1,5.5)];
        [bubble lineToPoint:NSMakePoint(1,12.5)];
        [bubble curveToPoint:NSMakePoint(5,16.5) controlPoint1:NSMakePoint(1,15) controlPoint2:NSMakePoint(2.5,16.5)];
        [bubble lineToPoint:NSMakePoint(15,16.5)];
        [bubble curveToPoint:NSMakePoint(19,12.5) controlPoint1:NSMakePoint(17.5,16.5) controlPoint2:NSMakePoint(19,15)];
        [bubble lineToPoint:NSMakePoint(19,8)];
        [bubble curveToPoint:NSMakePoint(15,4) controlPoint1:NSMakePoint(19,5.5) controlPoint2:NSMakePoint(17.5,4)];
        [bubble lineToPoint:NSMakePoint(9,4)];
        [bubble lineToPoint:NSMakePoint(5,1)];
        [bubble closePath];
        bubble.lineWidth=1.5;
        bubble.lineJoinStyle=NSLineJoinStyleRound;
        [NSColor.blackColor set];
        [bubble stroke];
        const CGFloat heights[]={2.5,5.5,8,4.5,2.5};
        for (int i=0;i<5;i++) {
            NSRect bar=NSMakeRect(3.75+i*2.75,10.25-heights[i]/2,1.5,heights[i]);
            [[NSBezierPath bezierPathWithRoundedRect:bar xRadius:0.75 yRadius:0.75] fill];
        }
        return YES;
    }];
    image.template=YES;
    return image;
}

static void updateDictationLabel(NSButton *button, BOOL active) {
    button.accessibilityLabel=active ? tr(@"SakiType 正在录音",@"SakiType recording") : @"SakiType";
}

static void loadPreferences(void) {
    [prefs registerDefaults:@{@"shortcut":@(shortcutIndex(-1)),@"spacing":@YES,@"historyEnabled":@YES,@"paragraph":@YES,@"reduce":@YES,@"warm":@NO,@"livePreview":@NO,
        @"mediaVolume":@20}];
    audioDots=![prefs boolForKey:@"livePreview"];
}

void cloud_init(void) {
    @autoreleasepool {
        prefs=NSUserDefaults.standardUserDefaults;
        loadPreferences();
        history=[prefs arrayForKey:@"history"] ?: @[];
        BOOL missing=NO;
        NSData *saved=loadVoiceConfig(voiceDirectory(),&missing);
        identity=saved;
        configBroken=!missing && !identity;
        fprintf(stderr,"[SakiType] build=%s\n", [[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"] UTF8String]);
        controller=[CloudController new];
        item=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
        item.button.image=dictationIcon();
        updateDictationLabel(item.button,NO);
        [controller menu];
        window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,512,610)
            styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable
            backing:NSBackingStoreBuffered defer:NO];
        window.title=@"SakiType";
        window.releasedWhenClosed=NO;
        window.delegate=controller;
        [window center];
        if (!identity || !saki_mac_ax_trusted() || saki_mac_mic_auth_status()!=3)
            [controller show:nil];
        else checkAccess(NO);
        nextProbe=NSProcessInfo.processInfo.systemUptime+0.45;
    }
}

uint64_t cloud_next(uint64_t event) {
    @autoreleasepool {
        if (event==9) return 9;
        checkAccess(YES);
        if (event==5) [controller show:nil];
        if (hideTime && NSProcessInfo.processInfo.systemUptime>=hideTime) {
            hideTime=0;
            setCaption(nil);
            hudMode=0;
        }
        if (setupAction) {
            uint64_t setup=setupAction;
            setupAction=0;
            return setup;
        }
        uint64_t cmd=action;
        action=0;
        return cmd;
    }
}
uint64_t cloud_setting(uint64_t key) {
    switch(key) {
        case 0: return [prefs boolForKey:@"warm"];
        case 1: {
            NSInteger i=[prefs integerForKey:@"shortcut"];
            return shortcutMask(i);
        }
        case 2: return [prefs boolForKey:@"toggle"];
        case 3: return identity.length && !settingUp;
        case 4: return MAX(0,MIN(100,[prefs integerForKey:@"mediaVolume"]));
        default: return 0;
    }
}
uint64_t cloud_mic(void) {
    @autoreleasepool {
        if (saki_mac_mic_auth_status()!=3) return 0;
        double now=NSProcessInfo.processInfo.systemUptime;
        if (now<nextMicAttempt) return 0;
        NSData *uid=[[prefs stringForKey:@"mic"] dataUsingEncoding:NSUTF8StringEncoding];
        uint64_t handle=saki_mac_audio_open_device(uid.bytes,uid.length);
        if (!handle) nextMicAttempt=now+1;
        return handle;
    }
}
uint64_t cloud_config(uint8_t *out,size_t cap) {
    NSData *data=settingUp ? candidate : identity;
    if (!data.length || data.length>cap) return 0;
    [data getBytes:out length:data.length];
    return data.length;
}
void cloud_configured(uint64_t kind,uint64_t rc,const uint8_t *bytes,size_t n) {
    @autoreleasepool {
        if (kind==0) {
            if (rc && identity) {
                identity=nil;
                configBroken=YES;
                [controller show:nil];
                [controller refresh];
            }
            return;
        }
        NSData *data=kind==20 ? [NSData dataWithBytes:bytes length:n] : candidate;
        if (!rc && kind!=22 && !saveVoiceConfig(voiceDirectory(),data)) rc=7;
        settingUp=NO;
        candidate=nil;
        if (!rc) { identity=data; configBroken=NO; }
        if (window.visible) [controller refresh];
        banner(!rc ? tr(@"连接成功",@"Connected") : rc==7 ? tr(@"本地配置保存失败",@"Could not save local configuration") :
            rc==5 ? tr(@"请检查配置或重新启用",@"Check configuration or enable again") : tr(@"连接失败，请检查网络或稍后重试",@"Connection failed. Check network and retry."));
    }
}
uint64_t cloud_start(uint64_t retry) {
    @autoreleasepool {
        if (!identity || running || settingUp) return 0;
        if (!retry) {
            target=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
            preferenceFlags=([prefs boolForKey:@"polish"] ? 1:0) | ([prefs boolForKey:@"traditional"] ? 2:0)
                | ([prefs boolForKey:@"paragraph"] ? 4:0) | ([prefs boolForKey:@"reduce"] ? 8:0);
        }
        return preferenceFlags+1;
    }
}
void cloud_meter(float db) { level=fmaxf(0,fminf(1,(db+60)/48)); }
uint64_t cloud_hud(float *info, uint64_t count, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        if (count<3) return 0;
        info[0]=hudMode;
        info[1]=level;
        info[2]=hudGeneration;
        BOOL dots=audioDots && (hudMode==1 || hudMode==2);
        if (count>4) info[4]=dots;
        if (count>3) info[3]=captionChanged && !dots;
        captionChanged=NO;
        if (dots || !hudMode || !caption.length || caption.length>cap) return 0;
        memcpy(out,caption.bytes,caption.length);
        return caption.length;
    }
}
static void deliver(NSString *s) {
    if (!s.length) { showToast(tr(@"未听清，请重试",@"No speech detected")); return; }
    if ([prefs boolForKey:@"historyEnabled"]) {
        NSMutableArray *rows=history.mutableCopy;
        [rows insertObject:@{@"text":s,@"time":NSDate.date} atIndex:0];
        while (rows.count>100) [rows removeLastObject];
        history=rows;
        [prefs setObject:rows forKey:@"history"];
        if (page==2 && window.visible) [controller list];
    }
    NSData *d=[s dataUsingEncoding:NSUTF8StringEncoding];
    BOOL focused=target>0 && target==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    if (focused && saki_mac_ax_trusted() && !saki_mac_hotkey_secure_input_active()) {
        uint64_t snap=saki_mac_pb_snapshot();
        if (saki_mac_pb_write_text(d.bytes,d.length) && saki_mac_send_cmd_v()) {
            int64_t revision=++restoreRevision;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                if (revision==restoreRevision) saki_mac_pb_restore(snap);
                else saki_mac_pb_drop(snap);
            });
            return;
        }
        saki_mac_pb_drop(snap);
    }
    lastResult=s;
    showToast(tr(@"未自动输入，请从菜单复制",@"Paste skipped. Copy from the menu."));
    [controller menu];
}
void cloud_display(uint64_t code,const uint8_t *text,uint64_t cap) {
    @autoreleasepool {
        NSString *s=[[NSString alloc] initWithBytes:text length:strnlen((const char *)text,cap) encoding:NSUTF8StringEncoding];
        // Re-press during release tail stays in the same HUD generation.
        if (code==12) { hudMode=1; return; }
        if (code==1 || code==2) {
            if (code==2) polishing=YES;
            if (s.length) setCaption(s);
            return;
        }
        // Recognition updates are provisional. A failed polish must never paste
        // an unconfirmed draft or add it to history.
        BOOL hadDraft=failedDraft.length>0;
        failedDraft=polishing && (code==4 || code==6) && s.length ? s : nil;
        polishing=NO;
        if (hadDraft || failedDraft.length) [controller menu];
        running=(code==10 || code==11);
        recovery(code>=4 && code<=6);
        updateDictationLabel(item.button,running);
        hideTime=0;
        if (code==11 && hudMode!=1 && hudMode!=2) {
            hudGeneration++;
            setCaption(nil);
        }
        if (code!=11) setCaption(nil);
        hudMode=0;
        level=0;
        switch(code) {
            case 10: hudGeneration++; hudMode=1; break;
            case 11: hudMode=2; break;
            case 3: deliver(formatOutput(s)); break;
            case 4: case 6:
                showToast(failedDraft.length ? tr(@"润色失败，可从菜单复制草稿或重试",@"Polish failed. Copy draft or retry from the menu.") :
                    tr(@"识别失败，可从菜单重试",@"Failed. Retry from the menu."));
                break;
            case 5: showToast(tr(@"配置失效，请重新启用",@"Invalid configuration. Enable again.")); break;
            case 7:
                showToast(settingUp ? tr(@"正在验证连接…",@"Checking connection…") :
                    tr(@"请先启用云端识别",@"Enable cloud recognition in Settings"));
                break;
            case 8: showToast(tr(@"请检查麦克风与权限",@"Check microphone and permissions")); break;
        }
    }
}

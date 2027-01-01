#import "controller.h"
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
static int64_t target;
static struct {
    NSData *caption;
    BOOL captionChanged, audioDots;
    int mode;
    uint16_t generation;
    float level;
    double hideTime;
} hud;
static double nextMicAttempt;
static BOOL settingUp, running, configBroken;
static uint64_t action;
static BOOL polishing;
static int64_t restoreRevision;
static uint64_t preferenceFlags;

static CloudController *controller;

static void banner(NSString *s) { controller.notice.stringValue = s ?: @""; }
static void recovery(BOOL enabled) {
    controller.canRetry = enabled;
    controller.retryItem.hidden = controller.discardItem.hidden = !enabled;
}
// Trim on a composed character boundary and encode once per service update.
static void setCaption(NSString *s) {
    if (s.length>256) s=[s substringFromIndex:[s rangeOfComposedCharacterSequenceAtIndex:s.length-256].location];
    hud.caption=[s dataUsingEncoding:NSUTF8StringEncoding];
    hud.captionChanged=YES;
}
static void showToast(NSString *s) {
    setCaption(s);
    hud.mode = 3;
    hud.hideTime = NSProcessInfo.processInfo.systemUptime + 3;
    banner(s);
}

#import "access_ui.h"

@implementation CloudController
- (NSUserDefaults *)defaults { return prefs; }
- (BOOL)configured { return identity!=nil; }
- (BOOL)configBroken { return configBroken; }
@end

@implementation CloudController (Actions)
- (void)updateAccess { checkAccess(NO); }
- (void)shortcutPicker {
    [self pick:tr(@"听写快捷键",@"Shortcut") key:@"shortcut" values:@[shortcutNames(0),shortcutNames(1),shortcutNames(2),shortcutNames(3)]];
}
- (void)editOutputRule:(id)sender {
    [[OutputRuleEditor new] present:self.window];
}
- (void)command:(id)sender {
    action = [sender tag];
    saki_mac_wake_ui();
}
- (void)change:(NSControl *)c {
    if ([c isKindOfClass:NSPopUpButton.class]) {
        NSPopUpButton *p = (NSPopUpButton *)c;
        if ([c.identifier isEqual:@"mic"]) [prefs setObject:p.selectedItem.representedObject forKey:@"mic"];
        else [prefs setInteger:p.indexOfSelectedItem forKey:c.identifier];
    } else [prefs setBool:((NSSwitch *)c).state==NSControlStateValueOn forKey:c.identifier];
    if ([c.identifier isEqual:@"mic"] || [c.identifier isEqual:@"shortcut"] || [c.identifier isEqual:@"toggle"]) action=3;
    if ([c.identifier isEqual:@"livePreview"]) hud.audioDots=![prefs boolForKey:@"livePreview"];
    showShortcut();
    if ([c.identifier isEqual:@"language"]) { [self menu]; [self refresh]; }
}
// Only an explicit click on the recovery button can request Input Monitoring.
- (void)openInputMonitoring:(NSButton *)sender {
    if (sender!=self.inputHelp || sender.hidden || !strippedKeys || saki_mac_hotkey_secure_input_active() ||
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
    hud.audioDots=![prefs boolForKey:@"livePreview"];
}

void cloud_init(void) {
    @autoreleasepool {
        prefs=NSUserDefaults.standardUserDefaults;
        loadPreferences();
        controller=[CloudController new];
        controller.history=[prefs arrayForKey:@"history"] ?: @[];
        BOOL missing=NO;
        NSData *saved=loadVoiceConfig(voiceDirectory(),&missing);
        identity=saved;
        configBroken=!missing && !identity;
        fprintf(stderr,"[SakiType] build=%s\n", [[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"] UTF8String]);
        controller.item=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
        controller.item.button.image=dictationIcon();
        updateDictationLabel(controller.item.button,NO);
        [controller menu];
        controller.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,512,610)
            styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable
            backing:NSBackingStoreBuffered defer:NO];
        controller.window.title=@"SakiType";
        controller.window.releasedWhenClosed=NO;
        controller.window.delegate=controller;
        [controller.window center];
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
        if (hud.hideTime && NSProcessInfo.processInfo.systemUptime>=hud.hideTime) {
            hud.hideTime=0;
            setCaption(nil);
            hud.mode=0;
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
uint64_t cloud_warm_mic(void) { return [prefs boolForKey:@"warm"]; }
uint64_t cloud_shortcut_mask(void) { return shortcutMask([prefs integerForKey:@"shortcut"]); }
uint64_t cloud_toggle_mode(void) { return [prefs boolForKey:@"toggle"]; }
uint64_t cloud_can_dictate(void) { return identity.length && !settingUp; }
uint64_t cloud_media_percent(void) { return MAX(0,MIN(100,[prefs integerForKey:@"mediaVolume"])); }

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
        if (controller.window.visible) [controller refresh];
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
void cloud_meter(float db) { hud.level=fmaxf(0,fminf(1,(db+60)/48)); }
uint64_t cloud_hud(float *info, uint64_t count, uint8_t *out, uint64_t cap) {
    @autoreleasepool {
        if (count<3) return 0;
        info[0]=hud.mode;
        info[1]=hud.level;
        info[2]=hud.generation;
        BOOL dots=hud.audioDots && (hud.mode==1 || hud.mode==2);
        if (count>4) info[4]=dots;
        if (count>3) info[3]=hud.captionChanged && !dots;
        hud.captionChanged=NO;
        if (dots || !hud.mode || !hud.caption.length || hud.caption.length>cap) return 0;
        memcpy(out,hud.caption.bytes,hud.caption.length);
        return hud.caption.length;
    }
}
static void deliver(NSString *s) {
    if (!s.length) { showToast(tr(@"未听清，请重试",@"No speech detected")); return; }
    if ([prefs boolForKey:@"historyEnabled"]) {
        NSMutableArray *rows=controller.history.mutableCopy;
        [rows insertObject:@{@"text":s,@"time":NSDate.date} atIndex:0];
        while (rows.count>100) [rows removeLastObject];
        controller=[CloudController new];
        controller.history=rows;
        [prefs setObject:rows forKey:@"history"];
        if (controller.page==2 && controller.window.visible) [controller list];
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
    controller.lastResult=s;
    showToast(tr(@"未自动输入，请从菜单复制",@"Paste skipped. Copy from the menu."));
    [controller menu];
}
void cloud_display(uint64_t code,const uint8_t *text,uint64_t cap) {
    @autoreleasepool {
        NSString *s=[[NSString alloc] initWithBytes:text length:strnlen((const char *)text,cap) encoding:NSUTF8StringEncoding];
        // Re-press during release tail stays in the same HUD generation.
        if (code==12) { hud.mode=1; return; }
        if (code==1 || code==2) {
            if (code==2) polishing=YES;
            if (s.length) setCaption(s);
            return;
        }
        // Recognition updates are provisional. A failed polish must never paste
        // an unconfirmed draft or add it to history.
        BOOL hadDraft=controller.failedDraft.length>0;
        controller.failedDraft=polishing && (code==4 || code==6) && s.length ? s : nil;
        polishing=NO;
        if (hadDraft || controller.failedDraft.length) [controller menu];
        running=(code==10 || code==11);
        recovery(code>=4 && code<=6);
        updateDictationLabel(controller.item.button,running);
        hud.hideTime=0;
        if (code==11 && hud.mode!=1 && hud.mode!=2) {
            hud.generation++;
            setCaption(nil);
        }
        if (code!=11) setCaption(nil);
        hud.mode=0;
        hud.level=0;
        switch(code) {
            case 10: hud.generation++; hud.mode=1; break;
            case 11: hud.mode=2; break;
            case 3: deliver(formatOutput(s)); break;
            case 4: case 6:
                showToast(controller.failedDraft.length ? tr(@"润色失败，可从菜单复制草稿或重试",@"Polish failed. Copy draft or retry from the menu.") :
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

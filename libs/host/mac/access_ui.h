// Called on the AppKit thread. Never request a second permission while the first
// is outstanding, and never continuously reopen a denied prompt.
static NSTextField *shortcutHint, *tapStatus;
static NSString *listenerStatus;
static NSButton *accessButtons[Accessibility];
static NSTextField *accessStatus[Accessibility];
static NSButton *inputHelp;
static bool strippedKeys, inputWarned;
static BOOL asked[Accessibility+1], listening, secure;
static double nextProbe;
static NSInteger lastAccess=-1;
static NSString *shortcutNames(NSInteger index) {
    return @[tr(@"右 Option",@"Right Option"),tr(@"左 Option",@"Left Option"),
        tr(@"右 Control",@"Right Control"),@"Fn"][shortcutIndex(index)];
}

static void showShortcut(void) {
    NSString *key=shortcutNames([prefs integerForKey:@"shortcut"]);
    NSString *fmt=[prefs boolForKey:@"toggle"] ? tr(@"按 %@ 开始听写，再按一次结束",@"Tap %@ to start, tap again to stop") :
        tr(@"按住 %@ 说话，松开上屏",@"Hold %@ to dictate, release to paste");
    NSString *hint=[NSString stringWithFormat:fmt,key];
    shortcutHint.stringValue=hint;
    item.button.toolTip=[NSString stringWithFormat:@"%@ · %@",hint,listenerStatus ?: @""];
}

static void requestPermission(enum CloudPermission permission, BOOL manual) {
    if (!permission) return;
    BOOL prompt=!asked[permission];
    asked[permission]=YES;
    if (prompt && permission==Microphone && saki_mac_mic_auth_status()==0) {
        saki_mac_mic_request_auth();
        return;
    }
    if (prompt && permission==Accessibility) {
        AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)@{(__bridge id)kAXTrustedCheckOptionPrompt:@YES});
        return;
    }
    if (manual) {
        NSString *pane=@[@"",@"Microphone",@"Accessibility"][permission];
        NSString *url=[@"x-apple.systempreferences:com.apple.preference.security?Privacy_" stringByAppendingString:pane];
        [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:url]];
    }
}

static void displayPermissions(BOOL mic, BOOL ax, BOOL offer) {
    BOOL granted[]={mic,ax};
    for (int i=0;i<Accessibility;i++) {
        accessButtons[i].hidden=granted[i];
        accessStatus[i].hidden=!granted[i];
    }
    inputHelp.hidden=!offer;
}

static void checkAccess(BOOL automatic) {
    double now=NSProcessInfo.processInfo.systemUptime;
    if (automatic && now<nextProbe) return;
    nextProbe=now+0.6;
    int mic=(int)saki_mac_mic_auth_status();
    BOOL ax=saki_mac_ax_trusted()!=0;
    BOOL blocked=saki_mac_hotkey_secure_input_active()!=0;
    BOOL offer=offerInputMonitoring(nextPermission(mic,ax)==Ready, strippedKeys, blocked,
        strippedKeys && CGPreflightListenEventAccess());
    if (automatic && warnInputMonitoring(offer, running || settingUp || hudMode!=0, &inputWarned)) {
        showToast(tr(@"快捷键监听异常，请在设置中开启输入监控",@"Shortcut unavailable. Enable Input Monitoring in Settings."));
    }
    NSInteger state=mic+4*ax+8*offer+16*listening+32*blocked+64*(identity!=nil);
    if (state!=lastAccess || !automatic) {
        if (state!=lastAccess) {
            fprintf(stderr,"[SakiType] mic=%d accessibility=%d listener=%d secure=%d configured=%d\n",
                mic,ax,listening,blocked,identity!=nil);
        }
        lastAccess=state;
        secure=blocked;
        displayPermissions(mic==3,ax,offer);
        listenerStatus=secure ? tr(@"安全输入中，快捷键暂停",@"Secure input active") :
            listening ? tr(@"快捷键监听中",@"Listening") :
            offer ? tr(@"需要输入监控",@"Input Monitoring needed") :
            !ax ? tr(@"等待系统授权",@"Permission needed") :
            tr(@"监听未就绪",@"Not listening");
        tapStatus.stringValue=listenerStatus;
        tapStatus.textColor=listening && !secure ? NSColor.systemGreenColor : NSColor.secondaryLabelColor;
        showShortcut();
    }
    if (automatic) {
        enum CloudPermission need=nextPermission(mic,ax);
        if (need && !asked[need]) requestPermission(need,NO);
    }
}

void cloud_listener(uint64_t ready) {
    if (ready) inputWarned=false;
    if (listening!=(ready!=0)) {
        listening=ready!=0;
        nextProbe=0;
    }
}

// A successful CGEventTapCreate alone does not guarantee keyboard events.
uint64_t saki_mac_hotkey_has_key_events(uint64_t handle) {
    strippedKeys=false;
    if (!handle) return 0;
    CGEventTapInformation taps[256];
    uint32_t count=0;
    if (CGGetEventTapList(256,taps,&count)!=kCGErrorSuccess) return 1;
    const CGEventMask required=CGEventMaskBit(kCGEventFlagsChanged)|CGEventMaskBit(kCGEventKeyDown)|CGEventMaskBit(kCGEventKeyUp);
    for (uint32_t i=0;i<count && i<256;i++) {
        if (taps[i].tappingProcess!=getpid() || taps[i].tapPoint!=kCGSessionEventTap || !taps[i].enabled) continue;
        if ((taps[i].eventsOfInterest & required)==required) {
            strippedKeys=false;
            return 1;
        }
        strippedKeys=true;
    }
    return 0;
}

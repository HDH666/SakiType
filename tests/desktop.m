// Isolated AppKit state. No app defaults, clipboard, hotkey or audio session.
#import "../libs/hex_host/mac/desktop.m"
#include <assert.h>

// macOS may put a second gray tile behind translucent small icons.
static void checkApplicationIcon(void) {
    NSImage *appIcon=[[NSImage alloc] initWithContentsOfFile:@"resources/SakiType.icns"];
    NSUInteger sizes=0;
    for (NSImageRep *rep in appIcon.representations) {
        NSInteger n=rep.pixelsWide;
        if (n>128) continue;
        assert([rep isKindOfClass:NSBitmapImageRep.class]);
        NSBitmapImageRep *bitmap=(NSBitmapImageRep *)rep;
        NSInteger start=n<=32 ? 0 : n/8;
        for (NSInteger x=start;x<n-start;x++) {
            assert([bitmap colorAtX:x y:n/2].alphaComponent==1);
        }
        sizes|=(NSUInteger)n;
    }
    assert(sizes==(16|32|64|128));
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        checkApplicationIcon();
        NSButton *button=[NSButton new];
        button.image=dictationIcon();
        NSImage *icon=button.image;
        assert(icon.isTemplate && icon.size.height<=18 && icon.TIFFRepresentation.length);
        updateDictationLabel(button,YES);
        assert(button.image==icon && button.image.isTemplate && !button.contentTintColor);
        assert(button.accessibilityLabel.length>@"SakiType".length);
        updateDictationLabel(button,NO);
        assert(button.image==icon && [button.accessibilityLabel isEqual:@"SakiType"]);
        controller=[CloudController new];
        window=[[NSWindow alloc] initWithContentRect:NSMakeRect(-3000,-3000,512,610)
            styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable
            backing:NSBackingStoreBuffered defer:NO];
        window.releasedWhenClosed=NO;
        window.delegate=controller;
        NSMutableArray *rows=[NSMutableArray array];
        for (int i=0;i<100;i++) [rows addObject:@{@"text":[NSString stringWithFormat:@"记录%02d",i]}];
        history=rows;
        page=2;
        [controller refresh];
        [window layoutIfNeeded];
        assert(entries.numberOfRows==100);
        assert([entries viewAtColumn:0 row:99 makeIfNecessary:NO]==nil);
        search.stringValue=@"记录78";
        [controller list];
        assert(entries.numberOfRows==1);
        NSStackView *row=(NSStackView *)[entries viewAtColumn:0 row:0 makeIfNecessary:YES];
        assert([row.arrangedSubviews[1].toolTip isEqual:@"记录78"]);
        NSButton *del=(NSButton *)row.arrangedSubviews[2];
        assert(del.tag==78);
        [controller remove:del];
        assert(matches.count==0 && entries.numberOfRows==1);
        assert([history[78][@"text"] isEqual:@"记录79"]);
        [window close];
        assert(!entries && !search && !body && !matches);
        [controller refresh];
        assert(entries.numberOfRows==99);
        [window close];

        float info[5]={0};
        uint8_t buf[1024];
        hudMode=1;
        setCaption(@"你好");
        assert(cloud_hud(info,5,buf,sizeof(buf))==6 && info[3]==1);
        assert(cloud_hud(info,5,buf,sizeof(buf))==6 && info[3]==0);
        setCaption(@"您好");
        assert(cloud_hud(info,5,buf,sizeof(buf))==6 && info[3]==1);
        assert(memcmp(buf,"您好",6)==0);
        NSString *suite=NSUUID.UUID.UUIDString;
        prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        loadPreferences();
        assert(audioDots && ![prefs boolForKey:@"livePreview"]);
        assert(cloud_setting(4)==20);
        body=stack(YES,11);
        [controller mediaControls];
        NSStackView *mediaRow=(NSStackView *)body.arrangedSubviews.lastObject;
        NSStackView *controls=(NSStackView *)mediaRow.arrangedSubviews.lastObject;
        assert(controls.arrangedSubviews.count==2);
        NSSlider *slider=(NSSlider *)controls.arrangedSubviews.firstObject;
        assert(slider.minValue==0 && slider.maxValue==100 && slider.integerValue==20);
        assert([mediaValue.stringValue isEqual:@"20%"]);
        for (NSNumber *value in @[@0,@100,@37]) {
            slider.integerValue=value.integerValue;
            [slider sendAction:slider.action to:slider.target];
            assert(cloud_setting(4)==value.unsignedLongLongValue);
            assert([mediaValue.stringValue isEqual:[value.stringValue stringByAppendingString:@"%"]]);
        }
        prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        loadPreferences();
        assert(cloud_setting(4)==37);
        [controller permissionSection];
        assert([body.arrangedSubviews[1] isKindOfClass:NSBox.class]);
        displayPermissions(YES,NO,NO);
        assert(accessButtons[0].hidden && !accessStatus[0].hidden);
        assert(!accessButtons[1].hidden && accessStatus[1].hidden && inputHelp.hidden);
        displayPermissions(YES,YES,YES);
        assert(accessButtons[1].hidden && !accessStatus[1].hidden && !inputHelp.hidden);
        displayPermissions(NO,NO,NO);
        assert(!accessButtons[0].hidden && !accessButtons[1].hidden && inputHelp.hidden);
        assert(accessButtons[0].tag==Microphone && accessButtons[1].tag==Accessibility);
        assert([formatOutput(@"  第一句。第二句。 \n") isEqual:@"第一句。第二句"]);
        assert([formatOutput(@"问号？") isEqual:@"问号？"]);
        assert([formatOutput(@"Hello.") isEqual:@"Hello."]);
        assert([formatOutput(@"你好。。") isEqual:@"你好。"]);
        assert([formatOutput(@"甲。\n乙。") isEqual:@"甲。\n乙"]);
        assert([formatOutput(@"🎧。") isEqual:@"🎧"]);
        assert(!replaceOutput(@"原文",@"[",@""));
        assert([replaceOutput(@"一二一",@"(一)",@"<$1>") isEqual:@"<一>二<一>"]);
        [prefs setObject:@{@"enabled":@NO,@"pattern":@"。$",@"replacement":@""} forKey:@"outputRegex"];
        assert([formatOutput(@"保留。") isEqual:@"保留。"]);
        [prefs setObject:@{@"enabled":@YES,@"pattern":@"[",@"replacement":@""} forKey:@"outputRegex"];
        assert([formatOutput(@"保留。") isEqual:@"保留。"]);
        [prefs removeObjectForKey:@"outputRegex"];
        [prefs setBool:YES forKey:@"spacing"];
        assert([formatOutput(@"使用SakiType。") isEqual:@"使用 SakiType"]);
        [prefs setBool:YES forKey:@"historyEnabled"];
        target=0;
        const char *sample="听写。";
        cloud_display(1,(const uint8_t *)sample,strlen(sample));
        assert([caption isEqual:[@"听写。" dataUsingEncoding:NSUTF8StringEncoding]]);
        cloud_display(3,(const uint8_t *)sample,strlen(sample));
        assert([history.firstObject[@"text"] isEqual:@"听写"] && [lastResult isEqual:@"听写"]);
        hudMode=1;
        page=1;
        [controller refresh];
        NSStackView *rowPreview=(NSStackView *)body.arrangedSubviews[3];
        NSSwitch *toggle=(NSSwitch *)rowPreview.arrangedSubviews.lastObject;
        assert([toggle.identifier isEqual:@"livePreview"] && toggle.state==NSControlStateValueOff);
        setCaption(@"隐藏的草稿");
        assert(cloud_hud(info,5,buf,sizeof(buf))==0 && info[4]==1 && info[3]==0);
        hudMode=2;
        assert(cloud_hud(info,5,buf,sizeof(buf))==0 && info[4]==1);
        [controller refresh];
        rowPreview=(NSStackView *)body.arrangedSubviews[3];
        toggle=(NSSwitch *)rowPreview.arrangedSubviews.lastObject;
        assert(toggle.state==NSControlStateValueOff);
        toggle.state=NSControlStateValueOn;
        [controller change:toggle];
        prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        loadPreferences();
        assert([prefs boolForKey:@"livePreview"] && !audioDots && !action);
        assert(cloud_hud(info,5,buf,sizeof(buf))==15 && info[4]==0);
        toggle.state=NSControlStateValueOff;
        [controller change:toggle];
        assert(![prefs boolForKey:@"livePreview"] && audioDots && !action);
        showToast(@"错误提示");
        assert(cloud_hud(info,5,buf,sizeof(buf))==12 && info[4]==0 && info[0]==3);
        [prefs removePersistentDomainForName:suite];
        [window close];
    }
    return 0;
}

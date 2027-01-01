// Isolated AppKit state. No app defaults, clipboard, hotkey or audio session.
#import "../libs/host/mac/app.m"
#include <assert.h>
void testUpdateMenu(CloudController *owner);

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
        testUpdateMenu(controller);
        controller.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(-3000,-3000,512,610)
            styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable
            backing:NSBackingStoreBuffered defer:NO];
        controller.window.releasedWhenClosed=NO;
        controller.window.delegate=controller;
        NSMutableArray *rows=[NSMutableArray array];
        for (int i=0;i<100;i++) [rows addObject:@{@"text":[NSString stringWithFormat:@"记录%02d",i]}];
        controller.history=rows;
        controller.page=2;
        [controller refresh];
        [controller.window layoutIfNeeded];
        assert(controller.entries.numberOfRows==100);
        assert([controller.entries viewAtColumn:0 row:99 makeIfNecessary:NO]==nil);
        controller.search.stringValue=@"记录78";
        [controller list];
        assert(controller.entries.numberOfRows==1);
        NSStackView *row=(NSStackView *)[controller.entries viewAtColumn:0 row:0 makeIfNecessary:YES];
        assert([row.arrangedSubviews[1].toolTip isEqual:@"记录78"]);
        NSButton *del=(NSButton *)row.arrangedSubviews[2];
        assert(del.tag==78);
        [controller remove:del];
        assert(controller.matches.count==0 && controller.entries.numberOfRows==1);
        assert([controller.history[78][@"text"] isEqual:@"记录79"]);
        [controller.window close];
        assert(!controller.entries && !controller.search && !controller.body && !controller.matches);
        [controller refresh];
        assert(controller.entries.numberOfRows==99);
        [controller.window close];

        float info[5]={0};
        uint8_t buf[1024];
        hud.mode=1;
        setCaption(@"你好");
        assert(cloud_hud(info,5,buf,sizeof(buf))==6 && info[3]==1);
        assert(cloud_hud(info,5,buf,sizeof(buf))==6 && info[3]==0);
        setCaption(@"您好");
        assert(cloud_hud(info,5,buf,sizeof(buf))==6 && info[3]==1);
        assert(memcmp(buf,"您好",6)==0);
        NSString *suite=NSUUID.UUID.UUIDString;
        prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        loadPreferences();
        assert(hud.audioDots && ![prefs boolForKey:@"livePreview"]);
        assert(cloud_media_percent()==20);
        assert(!cloud_warm_mic() && !cloud_toggle_mode() && !cloud_can_dictate());
        assert(cloud_shortcut_mask()==4);
        [prefs setInteger:3 forKey:@"shortcut"];
        [prefs setBool:YES forKey:@"toggle"];
        [prefs setBool:YES forKey:@"warm"];
        assert(cloud_shortcut_mask()==256 && cloud_toggle_mode() && cloud_warm_mic());
        for (NSString *key in @[@"shortcut",@"toggle",@"warm"]) [prefs removeObjectForKey:key];
        assert(cloud_shortcut_mask()==4 && !cloud_toggle_mode() && !cloud_warm_mic());
        [controller menu];
        assert(controller.retryItem.tag==1 && controller.discardItem.tag==2);
        assert(controller.retryItem.hidden && controller.discardItem.hidden);
        recovery(YES);
        [controller menu];
        assert(!controller.retryItem.hidden && !controller.discardItem.hidden);
        recovery(NO);
        controller.body=stack(YES,11);
        [controller mediaControls];
        NSStackView *mediaRow=(NSStackView *)controller.body.arrangedSubviews.lastObject;
        NSStackView *controls=(NSStackView *)mediaRow.arrangedSubviews.lastObject;
        assert(controls.arrangedSubviews.count==2);
        NSSlider *slider=(NSSlider *)controls.arrangedSubviews.firstObject;
        assert(slider.minValue==0 && slider.maxValue==100 && slider.integerValue==20);
        assert([controller.mediaValue.stringValue isEqual:@"20%"]);
        for (NSNumber *value in @[@0,@100,@37]) {
            slider.integerValue=value.integerValue;
            [slider sendAction:slider.action to:slider.target];
            assert(cloud_media_percent()==value.unsignedLongLongValue);
            assert([controller.mediaValue.stringValue isEqual:[value.stringValue stringByAppendingString:@"%"]]);
        }
        prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        loadPreferences();
        assert(cloud_media_percent()==37);
        [controller permissionSection];
        assert([controller.body.arrangedSubviews[1] isKindOfClass:NSBox.class]);
        displayPermissions(YES,NO,NO);
        assert(controller->_accessButtons[0].hidden && !controller->_accessStatus[0].hidden);
        assert(!controller->_accessButtons[1].hidden && controller->_accessStatus[1].hidden && controller.inputHelp.hidden);
        displayPermissions(YES,YES,YES);
        assert(controller->_accessButtons[1].hidden && !controller->_accessStatus[1].hidden && !controller.inputHelp.hidden);
        displayPermissions(NO,NO,NO);
        assert(!controller->_accessButtons[0].hidden && !controller->_accessButtons[1].hidden && controller.inputHelp.hidden);
        assert(controller->_accessButtons[0].tag==Microphone && controller->_accessButtons[1].tag==Accessibility);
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
        assert([hud.caption isEqual:[@"听写。" dataUsingEncoding:NSUTF8StringEncoding]]);
        CloudController *originalController=controller;
        cloud_display(3,(const uint8_t *)sample,strlen(sample));
        assert(controller==originalController && controller.window.delegate==controller);
        assert([controller.history.firstObject[@"text"] isEqual:@"听写"] && [controller.lastResult isEqual:@"听写"]);
        hud.mode=1;
        controller.page=1;
        [controller refresh];
        // Output rules are edited in the page, using a private preferences suite.
        [prefs setInteger:1 forKey:@"language"];
        NSStackView *filter=(NSStackView *)controller.body.arrangedSubviews.lastObject;
        NSTextField *field=(NSTextField *)filter.arrangedSubviews[1];
        NSTextField *preview=(NSTextField *)filter.arrangedSubviews.lastObject;
        assert(filter.arrangedSubviews.count==3 && field.editable);
        for (NSTextField *view in filter.arrangedSubviews) {
            assert([view isKindOfClass:NSTextField.class] && view.editable==(view==field));
        }
        assert(!controller.window.attachedSheet && [field.stringValue isEqual:@"。$"]);
        NSNotification *change=[NSNotification notificationWithName:NSControlTextDidChangeNotification object:field];
        field.stringValue=@"s/。$/！/";
        [field.delegate controlTextDidChange:change];
        assert([preview.stringValue hasSuffix:@"！"]);
        assert([formatOutput(@"你好。") isEqual:@"你好"]);
        controller.window.alphaValue=0;
        [controller.window orderFront:nil];
        [controller.window layoutIfNeeded];
        assert([controller.window makeFirstResponder:field]);
        [(NSTextView *)field.currentEditor doCommandBySelector:@selector(insertNewline:)];
        assert([formatOutput(@"你好。") isEqual:@"你好！"]);
        field.stringValue=@"[";
        [field.delegate controlTextDidChange:change];
        [field.delegate controlTextDidEndEditing:change];
        assert([preview.textColor isEqual:NSColor.systemRedColor]);
        assert([formatOutput(@"你好。") isEqual:@"你好！"]);
        [controller refresh];
        filter=(NSStackView *)controller.body.arrangedSubviews.lastObject;
        field=(NSTextField *)filter.arrangedSubviews[1];
        assert([field.stringValue isEqual:@"s/。$/！/"]);
        [controller.window layoutIfNeeded];
        assert([controller.window makeFirstResponder:field]);
        assert(field.currentEditor);
        [(NSTextView *)field.currentEditor insertText:@"" replacementRange:NSMakeRange(0,field.stringValue.length)];
        controller.page=2;
        [controller refresh];
        assert([formatOutput(@"你好。") isEqual:@"你好。"]);
        controller.page=1;
        [controller refresh];
        filter=(NSStackView *)controller.body.arrangedSubviews.lastObject;
        field=(NSTextField *)filter.arrangedSubviews[1];
        assert(!field.stringValue.length);
        field.stringValue=@"。$";
        [field.delegate controlTextDidEndEditing:[NSNotification notificationWithName:NSControlTextDidEndEditingNotification object:field]];
        assert([formatOutput(@"你好。") isEqual:@"你好"]);
        assert(!parseOutputRule(@"s/abc/") && !parseOutputRule(@"s//x/"));
        NSDictionary *rule=parseOutputRule(@"s/(a\\/b)/$1🎧/");
        assert([replaceOutput(@"a/b",rule[@"pattern"],rule[@"replacement"]) isEqual:@"a/b🎧"]);
        assert([parseOutputRule(outputRuleSource(rule)) isEqual:rule]);
        NSStackView *rowPreview=(NSStackView *)controller.body.arrangedSubviews[3];
        NSSwitch *toggle=(NSSwitch *)rowPreview.arrangedSubviews.lastObject;
        assert([toggle.identifier isEqual:@"livePreview"] && toggle.state==NSControlStateValueOff);
        setCaption(@"隐藏的草稿");
        assert(cloud_hud(info,5,buf,sizeof(buf))==0 && info[4]==1 && info[3]==0);
        hud.mode=2;
        assert(cloud_hud(info,5,buf,sizeof(buf))==0 && info[4]==1);
        [controller refresh];
        rowPreview=(NSStackView *)controller.body.arrangedSubviews[3];
        toggle=(NSSwitch *)rowPreview.arrangedSubviews.lastObject;
        assert(toggle.state==NSControlStateValueOff);
        toggle.state=NSControlStateValueOn;
        [controller change:toggle];
        prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        loadPreferences();
        assert([prefs boolForKey:@"livePreview"] && !hud.audioDots && !action);
        assert(cloud_hud(info,5,buf,sizeof(buf))==15 && info[4]==0);
        toggle.state=NSControlStateValueOff;
        [controller change:toggle];
        assert(![prefs boolForKey:@"livePreview"] && hud.audioDots && !action);
        showToast(@"错误提示");
        assert(cloud_hud(info,5,buf,sizeof(buf))==12 && info[4]==0 && info[0]==3);
        [prefs removePersistentDomainForName:suite];
        [controller.window close];
    }
    return 0;
}

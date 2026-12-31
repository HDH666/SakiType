// Isolated AppKit state. No app defaults, clipboard, hotkey or audio session.
#import "../libs/hex_host/mac/desktop.m"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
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
        [prefs registerDefaults:@{@"livePreview":@YES}];
        page=1;
        [controller refresh];
        NSStackView *rowPreview=(NSStackView *)body.arrangedSubviews[3];
        NSSwitch *toggle=(NSSwitch *)rowPreview.arrangedSubviews.lastObject;
        assert([toggle.identifier isEqual:@"livePreview"] && toggle.state==NSControlStateValueOn);
        toggle.state=NSControlStateValueOff;
        [controller change:toggle];
        assert(![prefs boolForKey:@"livePreview"] && !action);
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
        assert(cloud_hud(info,5,buf,sizeof(buf))==15 && info[4]==0);
        toggle.state=NSControlStateValueOff;
        [controller change:toggle];
        showToast(@"错误提示");
        assert(cloud_hud(info,5,buf,sizeof(buf))==12 && info[4]==0 && info[0]==3);
        [prefs removePersistentDomainForName:suite];
        [window close];
    }
    return 0;
}

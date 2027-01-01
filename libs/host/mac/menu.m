#import "controller.h"

@implementation CloudController (Menu)
- (void)menu {
    NSMenu *menu = [NSMenu new];
    NSArray *names = @[tr(@"设置…",@"Settings…"),tr(@"历史记录",@"History"),
        tr(@"重试上次听写",@"Retry last dictation"),tr(@"丢弃录音",@"Discard recording"),tr(@"退出 SakiType",@"Quit SakiType")];
    for (NSUInteger i=0;i<names.count;i++) {
        if (i==4) { [menu addItem:NSMenuItem.separatorItem]; [self addUpdateItem:menu]; }
        NSMenuItem *mi = [menu addItemWithTitle:names[i] action:i<2 ? @selector(show:) : @selector(command:) keyEquivalent:i==4 ? @"q" : @""];
        mi.target = self;
        mi.tag = ((NSInteger[]){0,2,1,2,9})[i];
        if (i==2) self.retryItem=mi;
        if (i==3) self.discardItem=mi;
    }
    if (self.failedDraft.length) {
        NSMenuItem *draft=[menu addItemWithTitle:tr(@"复制听写草稿",@"Copy dictation draft") action:@selector(copyDraft:) keyEquivalent:@""];
        draft.target=self;
    }
    if (self.lastResult.length) {
        NSMenuItem *copy=[[NSMenuItem alloc] initWithTitle:tr(@"复制未输入的文字",@"Copy unpasted text") action:@selector(copyLast:) keyEquivalent:@""];
        copy.target=self;
        [menu insertItem:copy atIndex:1];
    }
    self.item.menu = menu;
    self.retryItem.hidden=self.discardItem.hidden=!self.canRetry;
}
- (void)copyDraft:(id)sender {
    (void)sender;
    NSData *d=[self.failedDraft dataUsingEncoding:NSUTF8StringEncoding];
    if (d.length) saki_mac_pb_write_user_text(d.bytes,d.length);
}
- (void)copyLast:(id)sender {
    (void)sender;
    NSData *data=[self.lastResult dataUsingEncoding:NSUTF8StringEncoding];
    if (saki_mac_pb_write_user_text(data.bytes,data.length)) {
        self.lastResult=nil;
        [self menu];
    }
}
@end

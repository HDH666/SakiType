#import "controller.h"

@implementation CloudController (History)
- (void)controlTextDidChange:(NSNotification *)note {
    if (note.object==self.search) [self list];
}
- (void)copyText:(NSButton *)sender {
    NSData *d=[sender.toolTip dataUsingEncoding:NSUTF8StringEncoding];
    saki_mac_pb_write_user_text(d.bytes,d.length);
}
- (void)remove:(NSButton *)sender {
    if (sender.tag<0 || sender.tag>=(NSInteger)self.history.count) return;
    NSMutableArray *updated=self.history.mutableCopy;
    [updated removeObjectAtIndex:sender.tag];
    self.history=updated;
    [self.defaults setObject:self.history forKey:@"history"];
    [self list];
}
- (void)list {
    if (!self.entries) return;
    NSString *query=self.search.stringValue;
    NSMutableArray<NSNumber *> *rows=[NSMutableArray array];
    [self.history enumerateObjectsUsingBlock:^(NSDictionary *entry, NSUInteger i, BOOL *stop) {
        (void)stop;
        if (!query.length || [entry[@"text"] localizedCaseInsensitiveContainsString:query])
            [rows addObject:@(i)];
    }];
    self.matches=rows;
    [self.entries reloadData];
    [self.entries scrollRowToVisible:0];
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)table {
    return MAX(1,(NSInteger)self.matches.count);
}
- (BOOL)tableView:(NSTableView *)table shouldSelectRow:(NSInteger)row {
    return NO;
}
- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row {
    if (!self.matches.count) return label(tr(@"没有匹配的听写记录",@"No matching dictations"),13,NO);
    if (row<0 || row>=(NSInteger)self.matches.count) return nil;
    NSUInteger index=self.matches[row].unsignedIntegerValue;
    if (index>=self.history.count) return nil;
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
    NSString *text=self.history[index][@"text"];
    NSTextField *title=(NSTextField *)cell.arrangedSubviews[0];
    title.stringValue=text;
    title.toolTip=text;
    cell.arrangedSubviews[1].toolTip=text;
    ((NSButton *)cell.arrangedSubviews[2]).tag=index;
    return cell;
}
- (void)buildHistory {
    self.search=[NSSearchField new];
    self.search.delegate=self;
    self.search.placeholderString=tr(@"搜索听写记录",@"Search dictations");
    [self.search.widthAnchor constraintEqualToConstant:456].active=YES;
    [self.body addArrangedSubview:self.search];
    NSScrollView *scroll=[NSScrollView new];
    scroll.hasVerticalScroller=YES;
    [scroll.widthAnchor constraintEqualToConstant:456].active=YES;
    [scroll.heightAnchor constraintEqualToConstant:350].active=YES;
    self.entries=[[NSTableView alloc] initWithFrame:NSMakeRect(0,0,430,350)];
    self.entries.headerView=nil;
    self.entries.rowHeight=32;
    self.entries.intercellSpacing=NSMakeSize(0,0);
    self.entries.backgroundColor=NSColor.clearColor;
    self.entries.style=NSTableViewStylePlain;
    NSTableColumn *column=[[NSTableColumn alloc] initWithIdentifier:@"text"];
    column.width=430;
    column.resizingMask=NSTableColumnAutoresizingMask;
    [self.entries addTableColumn:column];
    self.entries.dataSource=self;
    self.entries.delegate=self;
    scroll.documentView=self.entries;
    [self list];
    [self.body addArrangedSubview:scroll];
}
@end

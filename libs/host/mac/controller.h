#import <AppKit/AppKit.h>
#import "host.h"
#import "access.h"

NSString *tr(NSString *zh, NSString *en);
NSStackView *stack(BOOL vertical, CGFloat space);
NSTextField *label(NSString *s, CGFloat size, BOOL strong);
void addRow(NSStackView *container, NSString *title, NSView *control);

@interface CloudController : NSObject {
@public
    NSButton *_accessButtons[Accessibility];
    NSTextField *_accessStatus[Accessibility];
}
@property(nonatomic, readonly) NSUserDefaults *defaults;
@property(nonatomic, readonly) BOOL configured, configBroken;
@property(nonatomic) BOOL canRetry;
@property(nonatomic) NSInteger page;
@property(nonatomic, strong) NSStatusItem *item;
@property(nonatomic, strong) NSWindow *window;
@property(nonatomic, strong) NSTextField *notice, *mediaValue, *shortcutHint, *tapStatus;
@property(nonatomic, strong) NSButton *inputHelp;
@property(nonatomic, strong) NSMenuItem *retryItem, *discardItem;
@property(nonatomic, strong) NSArray<NSDictionary *> *history;
@property(nonatomic, strong) NSStackView *body;
@property(nonatomic, strong) NSTableView *entries;
@property(nonatomic, strong) NSArray<NSNumber *> *matches;
@property(nonatomic, strong) NSSearchField *search;
@property(nonatomic, strong) NSString *lastResult, *failedDraft;
@end

@interface CloudController (Actions)
- (void)command:(id)sender;
- (void)change:(NSControl *)c;
- (void)setup:(NSButton *)sender;
- (void)shortcutPicker;
- (void)updateAccess;
- (void)openInputMonitoring:(NSButton *)sender;
- (void)permissions:(NSButton *)sender;
@end

@interface CloudController (Components)
- (NSButton *)button:(NSString *)title selector:(SEL)sel;
- (void)option:(NSString *)name key:(NSString *)key;
- (void)pick:(NSString *)name key:(NSString *)key values:(NSArray *)values;
@end

@interface CloudController (General)
- (void)mediaSlider:(NSSlider *)slider;
- (void)mediaControls;
- (void)microphones;
- (void)buildGeneral;
@end

@interface CloudController (Output)
- (void)buildOutput;
@end

@interface CloudController (History) <NSSearchFieldDelegate, NSTableViewDataSource, NSTableViewDelegate>
- (void)controlTextDidChange:(NSNotification *)note;
- (void)copyText:(NSButton *)sender;
- (void)remove:(NSButton *)sender;
- (void)list;
- (NSInteger)numberOfRowsInTableView:(NSTableView *)table;
- (BOOL)tableView:(NSTableView *)table shouldSelectRow:(NSInteger)row;
- (NSView *)tableView:(NSTableView *)table viewForTableColumn:(NSTableColumn *)column row:(NSInteger)row;
- (void)buildHistory;
@end

@interface CloudController (Updates)
- (void)addUpdateItem:(NSMenu *)menu;
- (void)checkUpdate:(id)sender;
@end

@interface CloudController (Menu)
- (void)menu;
- (void)copyDraft:(id)sender;
- (void)copyLast:(id)sender;
@end

@interface CloudController (Permissions)
- (void)permissionSection;
- (void)detachPermissions;
@end

@interface CloudController (Window) <NSWindowDelegate>
- (void)show:(id)sender;
- (void)tab:(NSSegmentedControl *)sender;
- (void)detachControls;
- (void)windowWillClose:(NSNotification *)notification;
- (void)refresh;
@end

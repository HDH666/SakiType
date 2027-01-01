#import "controller.h"
#import "update_install.h"

static NSString *const latestURL=@"https://api.github.com/repos/HDH666/SakiType/releases/latest";
static NSString *const releaseBase=@"https://github.com/HDH666/SakiType/releases/download/";
static NSString *const lastKey=@"lastUpdateCheck";
static const NSUInteger maxImage=128*1024*1024;

// Only the main thread mutates the mailbox shared with the Blood event loop.
typedef NS_ENUM(uint64_t, UpdatePhase) { Idle, Busy, Metadata, Staged, Failed };
static UpdatePhase phase;
static BOOL manual, accepted;
static NSString *version,*pin;
static NSDictionary *asset;
static NSURL *staged;
static __weak NSMenuItem *updateItem;

static NSDictionary *releaseAsset(NSDictionary *release) {
    if (![release isKindOfClass:NSDictionary.class] ||
        ![release[@"draft"] isEqual:@NO] || ![release[@"prerelease"] isEqual:@NO] ||
        ![release[@"assets"] isKindOfClass:NSArray.class]) return nil;
    NSString *tag=release[@"tag_name"];
    if (![tag isKindOfClass:NSString.class] || ![tag hasPrefix:@"v"] || tag.length<4 || tag.length>24 ||
        [[tag substringFromIndex:1] rangeOfCharacterFromSet:
            [NSCharacterSet characterSetWithCharactersInString:@"0123456789."].invertedSet].location!=NSNotFound) return nil;
    NSString *name=[NSString stringWithFormat:@"SakiType-%@-arm64.dmg",[tag substringFromIndex:1]];
    NSString *url=[NSString stringWithFormat:@"%@%@/%@",releaseBase,tag,name];
    for (NSDictionary *entry in release[@"assets"]) {
        if (![entry isKindOfClass:NSDictionary.class] || ![entry[@"name"] isEqual:name] ||
            ![entry[@"browser_download_url"] isEqual:url]) continue;
        NSString *digest=entry[@"digest"];
        if ([digest isKindOfClass:NSString.class] && [digest hasPrefix:@"sha256:"] && digest.length==71 &&
            [entry[@"size"] isKindOfClass:NSNumber.class] && [entry[@"size"] unsignedLongLongValue]>0 &&
            [entry[@"size"] unsignedLongLongValue]<=maxImage) return entry;
    }
    return nil;
}

static void refreshMenu(void) {
    BOOL pending=phase!=Idle || manual;
    updateItem.title=accepted ? tr(@"正在更新…",@"Updating…") :
        pending ? tr(@"正在检查更新…",@"Checking for Updates…") : tr(@"检查更新…",@"Check for Updates…");
    updateItem.action=pending ? NULL : @selector(checkUpdate:);
    updateItem.enabled=!pending;
}

@implementation CloudController (Updates)
- (void)addUpdateItem:(NSMenu *)menu {
    NSMenuItem *entry=[menu addItemWithTitle:@"" action:@selector(checkUpdate:) keyEquivalent:@""];
    entry.target=self;
    updateItem=entry;
    refreshMenu();
}
- (void)checkUpdate:(id)sender {
    (void)sender;
    if (phase!=Idle || manual) return;
    manual=YES;
    refreshMenu();
    saki_mac_wake_ui();
}
@end

static NSAlert *alert(NSString *title,NSString *detail) {
    NSAlert *a=[NSAlert new];
    a.messageText=title;
    a.informativeText=detail;
    [NSApp activateIgnoringOtherApps:YES];
    return a;
}

static NSString *installedVersion(void) {
    return [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
}

// No shared cookies, cache, credentials or dictation traffic.
static NSURLSession *session(NSTimeInterval timeout) {
    NSURLSessionConfiguration *cfg=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    cfg.URLCredentialStorage=nil;
    cfg.HTTPCookieStorage=nil;
    cfg.URLCache=nil;
    cfg.timeoutIntervalForResource=timeout;
    cfg.HTTPAdditionalHeaders=@{@"User-Agent":@"SakiType-Updater"};
    return [NSURLSession sessionWithConfiguration:cfg];
}

uint64_t saki_mac_update_requested(void) { return manual; }
uint64_t saki_mac_update_state(void) { return phase; }
uint64_t saki_mac_update_last(void) {
    @autoreleasepool { return [NSUserDefaults.standardUserDefaults integerForKey:lastKey]; }
}

void saki_mac_update_check(void) {
    @autoreleasepool {
        if (phase!=Idle) return;
        phase=Busy;
        refreshMenu();
        [NSUserDefaults.standardUserDefaults setInteger:(NSInteger)NSDate.date.timeIntervalSince1970 forKey:lastKey];
        NSURLSession *client=session(20);
        [[client dataTaskWithURL:[NSURL URLWithString:latestURL] completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            NSDictionary *release=nil;
            if (!error && [(NSHTTPURLResponse *)response statusCode]==200 && data.length && data.length<=1024*1024)
                release=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSDictionary *entry=releaseAsset(release);
            dispatch_async(dispatch_get_main_queue(), ^{
                asset=entry;
                version=entry ? [release[@"tag_name"] substringFromIndex:1] : nil;
                phase=entry ? Metadata : Failed;
            });
        }] resume];
        [client finishTasksAndInvalidate];
    }
}

void saki_mac_update_versions(uint8_t *local,uint64_t n,uint8_t *remote,uint64_t m) {
    @autoreleasepool {
        if (![installedVersion() getCString:(char *)local maxLength:n encoding:NSASCIIStringEncoding] && n) local[0]=0;
        if (![version getCString:(char *)remote maxLength:m encoding:NSASCIIStringEncoding] && m) remote[0]=0;
    }
}

uint64_t saki_mac_update_confirm(void) {
    @autoreleasepool {
        NSString *title=[NSString stringWithFormat:tr(@"发现新版本 SakiType %@",@"SakiType %@ is available"),version];
        NSAlert *a=alert(title,[NSString stringWithFormat:tr(@"当前版本 %@。更新后会自动重启，保留设置和历史记录。",
            @"Current version %@. SakiType will restart and keep your settings and history."),installedVersion()]);
        [a addButtonWithTitle:tr(@"更新并重启",@"Update and Restart")];
        [a addButtonWithTitle:tr(@"稍后",@"Later")].keyEquivalent=@"\033";
        return [a runModal]==NSAlertFirstButtonReturn;
    }
}

static NSURL *installLocation(void) {
    NSURL *app=NSBundle.mainBundle.bundleURL;
    NSString *path=app.path;
    if (![path isEqual:@"/Applications/SakiType.app"] &&
        ![path isEqual:[NSHomeDirectory() stringByAppendingPathComponent:@"Applications/SakiType.app"]]) return nil;
    return app;
}

void saki_mac_update_download(void) {
    @autoreleasepool {
        if (phase!=Metadata || !asset) return;
        accepted=YES;
        phase=Busy;
        refreshMenu();
        NSURL *app=installLocation();
        NSURL *resource=[NSBundle.mainBundle URLForResource:@"ci-signing" withExtension:@"sha1"];
        NSString *hash=resource ? [NSString stringWithContentsOfURL:resource encoding:NSASCIIStringEncoding error:nil] : nil;
        pin=[hash stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!app || !pin.length) { phase=Failed; return; }
        NSURLSession *client=session(180);
        NSURL *url=[NSURL URLWithString:asset[@"browser_download_url"]];
        NSDictionary *download=asset;
        NSString *target=version, *fingerprint=pin;
        [[client downloadTaskWithURL:url completionHandler:^(NSURL *file, NSURLResponse *response, NSError *error) {
            NSFileManager *fm=NSFileManager.defaultManager;
            NSNumber *length=nil;
            NSURL *candidate=nil;
            if (!error && [(NSHTTPURLResponse *)response statusCode]==200 && [response.URL.scheme isEqual:@"https"] &&
                [file getResourceValue:&length forKey:NSURLFileSizeKey error:nil] && [length isEqual:download[@"size"]]) {
                NSURL *dir=[fm.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
                NSURL *image=[dir URLByAppendingPathComponent:@"update.dmg"];
                if ([fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]) {
                    if ([fm moveItemAtURL:file toURL:image error:nil])
                        candidate=SakiStageUpdate(image,download[@"digest"],target,app,fingerprint);
                    [fm removeItemAtURL:image error:nil];
                    // Never recurse into a mount point that failed to detach.
                    rmdir([dir URLByAppendingPathComponent:@"mount"].fileSystemRepresentation);
                    rmdir(dir.fileSystemRepresentation);
                }
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                staged=candidate;
                phase=staged ? Staged : Failed;
            });
        }] resume];
        [client finishTasksAndInvalidate];
    }
}

void saki_mac_update_finish(uint64_t result) {
    @autoreleasepool {
        if (result==1 && (manual || accepted)) {
            NSString *detail=accepted ? tr(@"请确认应用位于应用程序文件夹且有写入权限。也可以从发布页手动更新。",
                @"Check the Applications folder and write access, or update from the release page.") :
                tr(@"无法获取版本信息，请稍后重试。",@"Could not retrieve the release. Try again later.");
            NSAlert *a=alert(tr(@"更新未完成",@"Update unavailable"),detail);
            [a addButtonWithTitle:tr(@"关闭",@"Close")];
            [a addButtonWithTitle:tr(@"发布页",@"Releases")];
            if ([a runModal]==NSAlertSecondButtonReturn)
                [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"https://github.com/HDH666/SakiType/releases/latest"]];
        } else if (result==0 && manual) {
            [alert(tr(@"已是最新版本",@"Up to date"),[NSString stringWithFormat:@"SakiType %@",installedVersion()]) runModal];
        }
        phase=Idle;
        accepted=NO; manual=NO;
        pin=nil; asset=nil; version=nil; staged=nil;
        refreshMenu();
    }
}

uint64_t saki_mac_update_install(void) {
    @autoreleasepool {
        if (phase!=Staged || !staged) return 0;
        NSURL *current=installLocation();
        if (!current || !SakiVerifyBundle(current,installedVersion(),pin)) return 0;
        return SakiSwapUpdate(current,staged,version,pin,^BOOL(NSURL *app){
            NSTask *open=[NSTask new];
            open.executableURL=[NSURL fileURLWithPath:@"/usr/bin/open"];
            open.arguments=@[@"-n",app.path];
            if (![open launchAndReturnError:nil]) return NO;
            [open waitUntilExit];
            return open.terminationStatus==0;
        });
    }
}

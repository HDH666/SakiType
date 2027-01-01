#import "update_install.h"
#import <CommonCrypto/CommonDigest.h>
#include <stdio.h>

static BOOL runTool(NSString *path, NSArray<NSString *> *arguments) {
    NSTask *task=[NSTask new];
    task.executableURL=[NSURL fileURLWithPath:path];
    task.arguments=arguments;
    task.standardInput=NSFileHandle.fileHandleWithNullDevice;
    task.standardOutput=NSFileHandle.fileHandleWithNullDevice;
    task.standardError=NSFileHandle.fileHandleWithNullDevice;
    if (![task launchAndReturnError:nil]) return NO;
    [task waitUntilExit];
    return task.terminationStatus==0;
}

static BOOL plainDirectory(NSURL *url) {
    NSNumber *link=nil,*directory=nil;
    return [url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] && !link.boolValue &&
        [url getResourceValue:&directory forKey:NSURLIsDirectoryKey error:nil] && directory.boolValue;
}

BOOL SakiVerifyBundle(NSURL *app, NSString *version, NSString *pin) {
    if (!plainDirectory(app) || pin.length!=40 ||
        [pin rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEF"].invertedSet].location!=NSNotFound)
        return NO;
    NSString *requirement=[NSString stringWithFormat:
        @"-R=identifier \"app.sakitype.dictation\" and certificate leaf = H\"%@\"",pin];
    if (!runTool(@"/usr/bin/codesign",@[@"--verify",@"--deep",@"--strict",requirement,app.path])) return NO;
    NSDictionary *info=[NSDictionary dictionaryWithContentsOfURL:[app URLByAppendingPathComponent:@"Contents/Info.plist"] error:nil];
    NSString *minimum=info[@"LSMinimumSystemVersion"];
    if (minimum) {
        if (![minimum isKindOfClass:NSString.class]) return NO;
        NSArray<NSString *> *parts=[minimum componentsSeparatedByString:@"."];
        NSOperatingSystemVersion needed={parts.firstObject.integerValue,
            parts.count>1 ? parts[1].integerValue : 0,parts.count>2 ? parts[2].integerValue : 0};
        if (![NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:needed]) return NO;
    }
    return [info[@"CFBundleIdentifier"] isEqual:@"app.sakitype.dictation"] &&
        [info[@"CFBundleExecutable"] isEqual:@"SakiType"] &&
        [info[@"CFBundleShortVersionString"] isEqual:version] &&
        [[NSBundle bundleWithURL:app].executableArchitectures containsObject:@(NSBundleExecutableArchitectureARM64)];
}

static BOOL matchesDigest(NSURL *image, NSString *digest) {
    NSData *bytes=[NSData dataWithContentsOfURL:image options:NSDataReadingMappedIfSafe error:nil];
    if (!bytes.length || bytes.length>128*1024*1024) return NO;
    unsigned char hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,hash);
    NSMutableString *actual=[NSMutableString stringWithString:@"sha256:"];
    for (size_t i=0;i<sizeof(hash);i++) [actual appendFormat:@"%02x",hash[i]];
    return [actual isEqual:digest];
}

// Mounted content stays read-only. Stage on the destination volume before touching the installed app.
NSURL *SakiStageUpdate(NSURL *image, NSString *digest, NSString *version, NSURL *installed, NSString *pin) {
    if (!matchesDigest(image,digest)) return nil;
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *dir=[fm URLForDirectory:NSItemReplacementDirectory inDomain:NSUserDomainMask
                    appropriateForURL:installed create:YES error:nil];
    if (!dir) return nil;
    NSURL *mount=[image.URLByDeletingLastPathComponent URLByAppendingPathComponent:@"mount"];
    NSURL *candidate=[dir URLByAppendingPathComponent:@"SakiType.app"];
    BOOL copied=NO;
    if ([fm createDirectoryAtURL:mount withIntermediateDirectories:NO attributes:nil error:nil] &&
        runTool(@"/usr/bin/hdiutil",@[@"attach",@"-readonly",@"-nobrowse",@"-noautoopen",@"-mountpoint",mount.path,image.path])) {
        NSURL *source=[mount URLByAppendingPathComponent:@"SakiType.app"];
        copied=plainDirectory(source) && [fm copyItemAtURL:source toURL:candidate error:nil];
        if (!runTool(@"/usr/bin/hdiutil",@[@"detach",mount.path]))
            runTool(@"/usr/bin/hdiutil",@[@"detach",@"-force",mount.path]);
    }
    if (copied && SakiVerifyBundle(candidate,version,pin)) return candidate;
    [fm removeItemAtURL:dir error:nil];
    return nil;
}

BOOL SakiSwapUpdate(NSURL *installed, NSURL *candidate, NSString *version, NSString *pin,
                    BOOL (^launch)(NSURL *)) {
    if (!plainDirectory(installed) || ![installed.lastPathComponent isEqual:@"SakiType.app"] ||
        !SakiVerifyBundle(candidate,version,pin)) return NO;
    const char *a=installed.fileSystemRepresentation, *b=candidate.fileSystemRepresentation;
    if (renamex_np(a,b,RENAME_SWAP)!=0) return NO;
    if (launch(installed)) return YES;
    // Keep both copies even if the filesystem refuses the rollback.
    renamex_np(a,b,RENAME_SWAP);
    return NO;
}

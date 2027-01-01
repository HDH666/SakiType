// Integration test for a locally packaged CI-signed DMG. Never replace or launch a user's app.
#import "update_install.h"
#include <assert.h>

int main(int argc,const char **argv) {
    @autoreleasepool {
        assert(argc==5);
        NSFileManager *fm=NSFileManager.defaultManager;
        NSURL *scratch=[fm.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
        assert([fm createDirectoryAtURL:scratch withIntermediateDirectories:NO attributes:nil error:nil]);
        NSURL *installed=[scratch URLByAppendingPathComponent:@"SakiType.app"];
        NSURL *image=[scratch URLByAppendingPathComponent:@"test.dmg"];
        NSString *digest=@(argv[2]), *version=@(argv[3]), *pin=@(argv[4]);
        assert([fm copyItemAtURL:[NSURL fileURLWithPath:@(argv[1])] toURL:image error:nil]);
        assert([fm createDirectoryAtURL:installed withIntermediateDirectories:NO attributes:nil error:nil]);
        NSURL *marker=[installed URLByAppendingPathComponent:@"original"];
        assert([@"old" writeToURL:marker atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        assert(!SakiStageUpdate(image,@"sha256:wrong",version,installed,pin));
        NSURL *next=SakiStageUpdate(image,digest,version,installed,pin);
        assert(next);
        assert(!SakiVerifyBundle(next,@"99.0.0",pin));
        assert(!SakiVerifyBundle(next,version,@"0000000000000000000000000000000000000000"));
        __block int launches=0;
        assert(!SakiSwapUpdate(installed,next,version,pin,^BOOL(NSURL *app) {
            launches++;
            assert(SakiVerifyBundle(app,version,pin));
            return NO;
        }));
        assert(launches==1 && [fm fileExistsAtPath:marker.path]);
        assert(SakiSwapUpdate(installed,next,version,pin,^BOOL(NSURL *app) {
            launches++;
            return SakiVerifyBundle(app,version,pin);
        }));
        assert(launches==2 && ![fm fileExistsAtPath:marker.path]);
        assert([fm fileExistsAtPath:[next URLByAppendingPathComponent:@"original"].path]);
        NSURL *icon=[installed URLByAppendingPathComponent:@"Contents/Resources/SakiType.icns"];
        assert([fm removeItemAtURL:icon error:nil]);
        assert(!SakiVerifyBundle(installed,version,pin));
        assert([fm removeItemAtURL:next.URLByDeletingLastPathComponent error:nil]);
        assert([fm removeItemAtURL:scratch error:nil]);
        puts("Signed DMG validation, rejection, swap and simulated launch rollback passed");
    }
    return 0;
}

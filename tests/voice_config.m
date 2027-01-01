#import "../libs/hex_host/mac/voice_config.h"
#include <assert.h>

int main(void) { @autoreleasepool {
    assert([voiceDirectory().lastPathComponent isEqualToString:@"SakiType"]);
    NSString *dir=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    NSString *path=[dir stringByAppendingPathComponent:@"voice-buddy.json"];
    NSData *first=[@"{\"test\":1}" dataUsingEncoding:NSUTF8StringEncoding];
    NSData *next=[@"{\"test\":2}" dataUsingEncoding:NSUTF8StringEncoding];
    BOOL missing=NO;
    assert(!loadVoiceConfig(dir,&missing) && missing);
    assert(saveVoiceConfig(dir,first));
    struct stat st;
    assert(stat(dir.fileSystemRepresentation,&st)==0 && (st.st_mode&0777)==0700);
    assert(stat(path.fileSystemRepresentation,&st)==0 && (st.st_mode&0777)==0600);
    assert(saveVoiceConfig(dir,next));
    assert(!saveVoiceConfig(dir,[NSMutableData dataWithLength:voiceLimit+1]));
    assert([loadVoiceConfig(dir,&missing) isEqualToData:next] && !missing);
    assert(clearVoiceConfig(dir) && clearVoiceConfig(dir));
    assert(symlink("missing",path.fileSystemRepresentation)==0);
    assert(!loadVoiceConfig(dir,&missing) && !missing);
    assert(!saveVoiceConfig(dir,first));
    assert(clearVoiceConfig(dir));
    assert(rmdir(dir.fileSystemRepresentation)==0);
    assert(symlink(NSTemporaryDirectory().fileSystemRepresentation,dir.fileSystemRepresentation)==0);
    assert(!saveVoiceConfig(dir,first));
    assert(unlink(dir.fileSystemRepresentation)==0);
}}

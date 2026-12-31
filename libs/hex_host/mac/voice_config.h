#pragma once
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>

static const char voiceFile[]="voice-buddy.json";
static const NSUInteger voiceLimit=1024*1024;

static inline NSString *voiceDirectory(void) {
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                      inDomains:NSUserDomainMask].firstObject;
    return [support.path stringByAppendingPathComponent:@"Hex Cloud"];
}

static inline int openVoiceDir(NSString *directory) {
    const char *path=directory.fileSystemRepresentation;
    if (!path || (mkdir(path,0700)<0 && errno!=EEXIST)) return -1;
    int dir=open(path,O_RDONLY|O_DIRECTORY|O_CLOEXEC|O_NOFOLLOW);
    if (dir<0) return -1;
    struct stat st;
    if (fstat(dir,&st)<0 || st.st_uid!=geteuid() || fchmod(dir,0700)<0) {
        close(dir);
        return -1;
    }
    return dir;
}

static inline BOOL regularVoiceFile(struct stat st) {
    return S_ISREG(st.st_mode) && st.st_uid==geteuid() && st.st_nlink==1;
}

static inline NSData *loadVoiceConfig(NSString *directory, BOOL *missing) {
    *missing=NO;
    int dir=openVoiceDir(directory);
    if (dir<0) return nil;
    int fd=openat(dir,voiceFile,O_RDONLY|O_NOFOLLOW|O_NONBLOCK|O_CLOEXEC);
    *missing=fd<0 && errno==ENOENT;
    close(dir);
    if (fd<0) return nil;
    struct stat st;
    if (fstat(fd,&st)<0 || !regularVoiceFile(st) || st.st_size<=0 ||
        st.st_size>(off_t)voiceLimit || fchmod(fd,0600)<0) {
        close(fd);
        return nil;
    }
    NSFileHandle *file=[[NSFileHandle alloc] initWithFileDescriptor:fd closeOnDealloc:YES];
    NSData *data=[file readDataUpToLength:voiceLimit+1 error:nil];
    [file closeAndReturnError:nil];
    return data.length==(NSUInteger)st.st_size ? data : nil;
}

static inline BOOL saveVoiceConfig(NSString *directory, NSData *data) {
    if (!data.length || data.length>voiceLimit) return NO;
    int dir=openVoiceDir(directory);
    if (dir<0) return NO;
    struct stat st;
    BOOL safe=fstatat(dir,voiceFile,&st,AT_SYMLINK_NOFOLLOW)==0 ? regularVoiceFile(st) : errno==ENOENT;
    NSString *tmp=[@".voice-" stringByAppendingString:NSUUID.UUID.UUIDString];
    const char *name=tmp.fileSystemRepresentation;
    int fd=safe ? openat(dir,name,O_CREAT|O_EXCL|O_WRONLY|O_NOFOLLOW|O_CLOEXEC,0600) : -1;
    BOOL ok=NO;
    if (fd>=0) {
        NSFileHandle *file=[[NSFileHandle alloc] initWithFileDescriptor:fd closeOnDealloc:YES];
        ok=[file writeData:data error:nil] && [file synchronizeAndReturnError:nil];
        ok=[file closeAndReturnError:nil] && ok && renameat(dir,name,dir,voiceFile)==0;
        if (!ok) unlinkat(dir,name,0);
    }
    close(dir);
    return ok;
}

static inline BOOL clearVoiceConfig(NSString *directory) {
    int dir=openVoiceDir(directory);
    if (dir<0) return NO;
    BOOL ok=unlinkat(dir,voiceFile,0)==0 || errno==ENOENT;
    close(dir);
    return ok;
}

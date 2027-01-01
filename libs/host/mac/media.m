// CoreAudio output controls adapted from Blood Hex playback_mac.m
// (anomalyco/hex d387191, MIT).
#import <AudioToolbox/AudioToolbox.h>
#include <stdlib.h>
#include <unistd.h>

static const AudioObjectPropertyAddress kVolume = {
    kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
    kAudioDevicePropertyScopeOutput, kAudioObjectPropertyElementMain
};

uint64_t cloud_output_device(void) {
    AudioObjectPropertyAddress addr = { kAudioHardwarePropertyDefaultOutputDevice,
        kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain };
    AudioDeviceID dev=0;
    UInt32 size=sizeof(dev);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject,&addr,0,NULL,&size,&dev)!=noErr) return 0;
    Boolean writable=false;
    if (!dev || AudioObjectIsPropertySettable(dev,&kVolume,&writable)!=noErr || !writable) return 0;
    return dev;
}

float cloud_output_read(uint64_t device) {
    float value=0;
    UInt32 size=sizeof(value);
    if (!device || AudioObjectGetPropertyData((AudioDeviceID)device,&kVolume,0,NULL,&size,&value)!=noErr ||
        !isfinite(value) || value<0 || value>1) return -1;
    return value;
}

uint64_t cloud_output_write(uint64_t device,float value) {
    return device && value>=0 && value<=1 &&
        AudioObjectSetPropertyData((AudioDeviceID)device,&kVolume,0,NULL,sizeof(value),&value)==noErr;
}

// A player routed to another interface must not lower the default speakers.
static bool uses_output(AudioObjectID process, AudioDeviceID device) {
    const AudioObjectPropertyAddress addr={kAudioProcessPropertyDevices,
        kAudioObjectPropertyScopeOutput,kAudioObjectPropertyElementMain};
    AudioDeviceID outputs[32];
    UInt32 bytes=sizeof(outputs);
    if (AudioObjectGetPropertyData(process,&addr,0,NULL,&bytes,outputs)!=noErr) return false;
    for (size_t i=0;i<bytes/sizeof(*outputs);i++) {
        if (outputs[i]==device) return true;
    }
    return false;
}

uint64_t cloud_output_playing(uint64_t device) {
    AudioObjectPropertyAddress addr={kAudioHardwarePropertyProcessObjectList,
        kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    UInt32 size=0;
    if (AudioObjectGetPropertyDataSize(kAudioObjectSystemObject,&addr,0,NULL,&size)!=noErr || !size) return 0;
    AudioObjectID *ids=malloc(size);
    if (!ids) return 0;
    bool playing=false;
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject,&addr,0,NULL,&size,ids)==noErr) {
        for (size_t i=0;i<size/sizeof(*ids);i++) {
            UInt32 running=0,bytes=sizeof(running);
            addr.mSelector=kAudioProcessPropertyIsRunningOutput;
            if (AudioObjectGetPropertyData(ids[i],&addr,0,NULL,&bytes,&running)!=noErr || !running) continue;
            pid_t pid=0;
            bytes=sizeof(pid);
            addr.mSelector=kAudioProcessPropertyPID;
            if (AudioObjectGetPropertyData(ids[i],&addr,0,NULL,&bytes,&pid)==noErr && pid>0 && pid!=getpid() &&
                uses_output(ids[i],(AudioDeviceID)device)) {
                playing=true;
                break;
            }
        }
    }
    free(ids);
    return playing;
}

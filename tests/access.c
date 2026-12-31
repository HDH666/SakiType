#include "../libs/hex_host/mac/access.h"
#include <assert.h>

int main(void) {
    assert(shortcutMask(-1)==4);
    assert(shortcutMask(1)==4);
    assert(shortcutMask(0)==8);
    assert(shortcutMask(2)==32);
    assert(shortcutMask(3)==256);
    assert(nextPermission(0,false)==Microphone);
    assert(nextPermission(2,true)==Microphone);
    assert(nextPermission(3,false)==Accessibility);
    assert(nextPermission(3,true)==Ready);
    assert(!offerInputMonitoring(true,false,false,false));
    assert(!offerInputMonitoring(false,true,false,false));
    assert(!offerInputMonitoring(true,true,true,false));
    assert(!offerInputMonitoring(true,true,false,true));
    assert(offerInputMonitoring(true,true,false,false));
    bool warned=false;
    assert(!warnInputMonitoring(true,true,&warned) && !warned);
    assert(warnInputMonitoring(true,false,&warned));
    assert(!warnInputMonitoring(true,false,&warned));
    assert(!warnInputMonitoring(false,false,&warned));
}

#pragma once
#include <stdbool.h>
#include <stdint.h>

enum CloudPermission { Ready, Microphone, Accessibility };

static inline enum CloudPermission nextPermission(int mic, bool ax) {
    if (mic != 3) return Microphone;
    if (!ax) return Accessibility;
    return Ready;
}

// An enabled tap with a stripped keyboard mask is the actionable failure.
// Disabled taps, startup and secure input are handled by the normal retry loop.
static inline bool offerInputMonitoring(bool ready, bool stripped, bool secure, bool granted) {
    return ready && stripped && !secure && !granted;
}

static inline bool warnInputMonitoring(bool offer, bool busy, bool *warned) {
    if (!offer || busy || *warned) return false;
    *warned = true;
    return true;
}

// Existing explicit choices use stable persisted indices. Missing values use left Option.
static inline unsigned shortcutIndex(int64_t stored) {
    return stored >= 0 && stored < 4 ? (unsigned)stored : 1;
}
static inline uint64_t shortcutMask(int64_t stored) {
    return ((uint64_t[]){8,4,32,256})[shortcutIndex(stored)];
}

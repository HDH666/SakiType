#ifndef SAKI_HOST_H
#define SAKI_HOST_H

#include <stdint.h>

// Magic kCGEventSourceUserData marker stamped on every synthetic event posted by Blood Hex
// (Cmd+V paste, Return, Cmd+Z undo, paced typing, and 0x44 chord-breaker) so the CGEventTap
// ignores our own synthetic input. Keystrokes (Cmd+V, Return, Cmd+Z, paced typing) are posted at
// kCGSessionEventTap so they reach keyboard-focused nonactivating NSPanels (#4583) without
// entering the global HID stream and leaking Command into a simultaneous click (#4849); only the
// 0x44 chord-breaker stays at kCGHIDEventTap.
#define SAKI_SYNTHETIC_EVENT_TAG 0x42484558LL

// Truncates `len` to `<= cap` without splitting a UTF-8 multibyte codepoint sequence.
static inline uint64_t saki_utf8_safe_prefix(const char *s, uint64_t len, uint64_t cap) {
    if (!s || len == 0 || cap == 0) return 0;
    if (len <= cap) return len;
    uint64_t n = cap;
    while (n > 0 && ((uint8_t)s[n] & 0xC0u) == 0x80u) {
        n--;
    }
    return n;
}

// ---- CoreAudio capture (AUHAL -> mono downmix + finite scrub -> lock-free SPSC ring) ----
uint64_t saki_mac_mic_auth_status(void);
uint64_t saki_mac_mic_request_auth(void);
uint64_t saki_mac_audio_open(void);
uint64_t saki_mac_audio_open_device(const uint8_t *uid, uint64_t uid_len);
uint64_t saki_mac_audio_list_inputs(uint8_t *out, uint64_t out_cap);
uint64_t saki_mac_audio_close(uint64_t handle);
uint64_t saki_mac_audio_sample_rate(uint64_t handle);
uint64_t saki_mac_audio_channels(uint64_t handle);
uint64_t saki_mac_audio_drain(uint64_t handle, float *out, uint64_t out_cap);
uint64_t saki_mac_audio_dropped(uint64_t handle);
uint64_t saki_mac_audio_route_dirty(uint64_t handle);
uint64_t saki_mac_audio_route_gen(void);
// ---- CGEventTap hotkey listener (active w/ listen-only fallback) ----
// Packed into 4 u64 words per event: [kind, key_code, mod_bits, t_ns].
// kind: 1=KeyDown, 2=KeyUp, 3=FlagsChanged, 4=KeyDown(repeat), 5=PointerDown, 6=Drag, 7=Click, 8=CapsLock, 9=MiddleMouse, 10=Reset
uint64_t saki_mac_hotkey_trusted(void);
uint64_t saki_mac_hotkey_listen_access(void);
uint64_t saki_mac_hotkey_is_active(uint64_t handle);
uint64_t saki_mac_hotkey_has_key_events(uint64_t handle);
uint64_t saki_mac_hotkey_start(void);
uint64_t saki_mac_hotkey_stop(uint64_t handle);
uint64_t saki_mac_hotkey_set_active(uint64_t handle, uint64_t active);
uint64_t saki_mac_hotkey_set_aux_triggers(uint64_t handle, uint64_t caps_on, uint64_t middle_on);
uint64_t saki_mac_hotkey_set_wake_filter(
    uint64_t handle, uint64_t wake_all,
    uint64_t mod_keys_lo, uint64_t mod_keys_hi,
    uint64_t plain_keys_lo, uint64_t plain_keys_hi,
    uint64_t bare_mod_spec
);
uint64_t saki_mac_hotkey_set_swallow_chords(
    uint64_t handle,
    uint64_t c0, uint64_t c1, uint64_t c2, uint64_t c3, uint64_t c4, uint64_t c5, uint64_t c6, uint64_t c7,
    uint64_t c8, uint64_t c9, uint64_t c10, uint64_t c11, uint64_t c12, uint64_t c13, uint64_t c14
);
uint64_t saki_mac_hotkey_reset_caps_lock(uint64_t handle);
uint64_t saki_mac_hotkey_post_chord_breaker(uint64_t mod_bits);
uint64_t saki_mac_hotkey_poll(uint64_t handle, uint64_t *out_words, uint64_t word_cap);
uint64_t saki_mac_hotkey_secure_input_active(void);
typedef uint64_t (*saki_mac_key_intercept_fn)(uint64_t kind, uint64_t key_code, uint64_t mods, uint64_t active_tap);
void saki_mac_hotkey_set_picker_intercept(saki_mac_key_intercept_fn fn);

// ---- Multi-type NSPasteboard snapshot/restore + layout-aware Cmd+V + frontmost app ----
uint64_t saki_mac_ax_trusted(void);
int64_t  saki_mac_pb_change_count(void);
uint64_t saki_mac_pb_snapshot(void);
uint64_t saki_mac_pb_restore(uint64_t snap_handle);
uint64_t saki_mac_pb_drop(uint64_t snap_handle);
uint64_t saki_mac_pb_write_text(const uint8_t *utf8, uint64_t len);
uint64_t saki_mac_pb_write_user_text(const uint8_t *utf8, uint64_t len);
uint64_t saki_mac_send_cmd_v(void);
uint64_t saki_mac_send_undo(void);
uint64_t saki_mac_send_return(void);
uint64_t saki_mac_frontmost_app(uint8_t *bundle_out, uint64_t bundle_cap, int64_t *pid_out, uint64_t pid_cap);
uint64_t saki_mac_frontmost_app_name(uint8_t *out, uint64_t out_cap);
uint64_t saki_mac_activate_bundle(const uint8_t *bundle, uint64_t bundle_len);
uint64_t saki_mac_now_ns(void);
void saki_mac_wake_ui(void);
#endif

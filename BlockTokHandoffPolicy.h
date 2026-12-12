#ifndef BLOCKTOK_HANDOFF_POLICY_H
#define BLOCKTOK_HANDOFF_POLICY_H
#include <stdint.h>
#include <string.h>

// Exact image identity and call sites observed in issues #41 and #43.
// Offsets alone must never match another TikTok build or another loaded image.
static inline int QBKnownForcedBrowserSite(const char *uuid, uint64_t offset) {
    return uuid && strcmp(uuid,"31F1C5BD-F942-3750-A602-05A0939DFD4F")==0 &&
        (offset==UINT64_C(0x1d834770) || offset==UINT64_C(0x1bfb5398));
}

// Keep prevention independent of diagnostic collection and playback visibility.
static inline int QBPreventExternalHandoff(int forcedSafari, int web,
                                          int injectedCaller, int userDispatch) {
    return !userDispatch && (forcedSafari || (web && injectedCaller));
}
static inline int QBPreventVerificationPresentation(int verification, int userDispatch) {
    return verification && !userDispatch;
}
#endif

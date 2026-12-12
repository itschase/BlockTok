#ifndef BLOCKTOK_EFFICIENCY_POLICY_H
#define BLOCKTOK_EFFICIENCY_POLICY_H
#include <stdint.h>
#include <string.h>
static inline int QBKnownForcedBrowserSite(const char *uuid, uint64_t offset) {
    return uuid && strcmp(uuid,"31F1C5BD-F942-3750-A602-05A0939DFD4F")==0 &&
        (offset==UINT64_C(0x1d834770) || offset==UINT64_C(0x1bfb5398));
}
static inline int QBPreventExternalHandoff(int forcedSafari, int web,
                                          int injectedCaller, int userDispatch) {
    return !userDispatch && (forcedSafari || (web && injectedCaller));
}
static inline int QBEfficiencyPresentationPacing(int presentationSignal, int userDispatch) {
    return presentationSignal && !userDispatch;
}
#endif
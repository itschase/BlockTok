#ifndef BLOCKTOK_HANDOFF_POLICY_H
#define BLOCKTOK_HANDOFF_POLICY_H

// Keep prevention independent of diagnostic collection and playback visibility.
static inline int QBPreventExternalHandoff(int forcedSafari, int web,
                                          int injectedCaller, int userDispatch) {
    return !userDispatch && (forcedSafari || (web && injectedCaller));
}
static inline int QBPreventVerificationPresentation(int verification, int userDispatch) {
    return verification && !userDispatch;
}
#endif

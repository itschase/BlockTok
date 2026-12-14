#ifndef BLOCKTOK_FEEDBACK_OBSERVATION_H
#define BLOCKTOK_FEEDBACK_OBSERVATION_H

typedef enum {
    QBFeedbackRoomUnknown=0, QBFeedbackRoomSame, QBFeedbackRoomChanged
} QBFeedbackRoomObservation;

// Navigation is independent of action acceptance, even when the room changed.
static inline QBFeedbackRoomObservation QBFeedbackCompareRoom(int knownBefore,int knownAfter,int same) {
    if(!knownBefore||!knownAfter)return QBFeedbackRoomUnknown;
    return same?QBFeedbackRoomSame:QBFeedbackRoomChanged;
}
// Timing alone cannot attribute a native call to an earlier menu touch.
static inline int QBFeedbackCouldLinkNativeStage(int exactChoice,double elapsed,int liveActive,int sameRoom) {
    return exactChoice&&elapsed>=0&&elapsed<=2.0&&liveActive&&sameRoom;
}
#endif

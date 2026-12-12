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
#endif

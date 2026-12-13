#ifndef BLOCKTOK_UPLOAD_INDICATOR_H
#define BLOCKTOK_UPLOAD_INDICATOR_H

// Main-thread presentation state only. Does not control dispatch, receipts or retention.
typedef enum {
    QBUploadIdle = 0,
    QBUploadSending,
    QBUploadReceived,
    QBUploadFailed
} QBUploadPhase;

typedef struct {
    unsigned pending;
    double sendingUntil;
    double receivedUntil;
    double failedUntil;
    int acknowledged;
} QBUploadIndicator;

static const double QBUploadMinimumSeconds = 5.0;
static const double QBUploadCheckmarkSeconds = 7.0;
static const double QBUploadFailureSeconds = 5.0;

static inline void QBUploadBegin(QBUploadIndicator *status, double now) {
    if (!status->pending) {
        status->acknowledged = 0;
        status->receivedUntil = 0;
        status->failedUntil = 0;
        status->sendingUntil = now + QBUploadMinimumSeconds;
    }
    ++status->pending;
}

static inline void QBUploadFinish(QBUploadIndicator *status, double now, int acknowledged) {
    if (!status->pending) return;
    status->acknowledged |= !!acknowledged;
    if (--status->pending == 0) {
        if (status->acknowledged) {
            double starts = now > status->sendingUntil ? now : status->sendingUntil;
            status->receivedUntil = starts + QBUploadCheckmarkSeconds;
        } else {
            // A definitive failure is visible immediately, not a false spinner.
            status->sendingUntil = now;
            status->failedUntil = now + QBUploadFailureSeconds;
        }
    }
}

static inline QBUploadPhase QBUploadCurrentPhase(QBUploadIndicator status, double now) {
    if (status.pending || now < status.sendingUntil) return QBUploadSending;
    if (now < status.receivedUntil) return QBUploadReceived;
    if (now < status.failedUntil) return QBUploadFailed;
    return QBUploadIdle;
}

static inline double QBUploadNextChange(QBUploadIndicator status, double now) {
    if (status.pending) return 0;
    if (now < status.sendingUntil) return status.sendingUntil;
    if (now < status.receivedUntil) return status.receivedUntil;
    if (now < status.failedUntil) return status.failedUntil;
    return 0;
}

#endif

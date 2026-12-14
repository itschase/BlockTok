#ifndef BLOCKTOK_SESSION_POLICY_H
#define BLOCKTOK_SESSION_POLICY_H
#include <stdbool.h>
#include <stddef.h>
enum { QBSessionUploadIntervalSeconds = 300 };
enum { QBSessionGrantWindowSeconds = 30 * 60 };
typedef enum {
    QBSessionGrantUnavailable,
    QBSessionGrantConfirmed,
    QBSessionGrantDenied
} QBSessionGrantResult;

// Only an explicit server grant starts or extends the window. A failed check
// neither extends nor clears a known grant; the receiver checks each upload.
static inline double QBSessionGrantDeadline(double previous, double now, QBSessionGrantResult result) {
    if (result == QBSessionGrantConfirmed) return now + QBSessionGrantWindowSeconds;
    if (result == QBSessionGrantDenied) return 0;
    return previous;
}

static inline bool QBSessionGrantAllows(bool deep, bool optedIn, double grantUntil, double now) {
    return deep && optedIn && grantUntil > now;
}

enum { QBSessionFirstUploadSeconds = 15, QBSessionIncidentUploadSeconds = 30 };
static inline bool QBSessionBatchDue(double now, double nextAt, bool busy) {
    return !busy&&nextAt>0&&now>=nextAt;
}
static inline bool QBSessionUploadDue(double now, double nextAt, bool busy,
                                     bool incident, double lastAttempt) {
    return !busy && (QBSessionBatchDue(now,nextAt,false) ||
                    (incident && (lastAttempt<=0 || now-lastAttempt>=QBSessionIncidentUploadSeconds)));
}
enum { QBSessionEarlyUploadRows = 3000 };
static inline bool QBSessionStartFlush(double now,double nextAt,double lastAttempt,bool opened,
                                       bool manual,size_t unsent) {
    return QBSessionBatchDue(now,nextAt,false) ||
        (opened && (manual || unsent>=QBSessionEarlyUploadRows) &&
         now-lastAttempt>=QBSessionIncidentUploadSeconds);
}
enum { QBFlagControlMask=1, QBQuickSendControlMask=2 };
static inline unsigned QBDiagnosticControlsVisible(bool deep, bool flag, bool quick) {
    return deep ? ((flag?QBFlagControlMask:0) | (quick?QBQuickSendControlMask:0)) : 0;
}
static inline bool QBSessionReceiptAcknowledges(bool opening, long status, bool hasIssue) {
    return hasIssue&&status==(opening?201:200);
}
#endif

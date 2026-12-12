#ifndef BLOCKTOK_SESSION_POLICY_H
#define BLOCKTOK_SESSION_POLICY_H
#include <stdbool.h>
enum { QBSessionUploadIntervalSeconds = 120 };
enum { QBSessionFirstUploadSeconds = 15, QBSessionIncidentUploadSeconds = 30 };
static inline bool QBSessionBatchDue(double now, double nextAt, bool busy) {
    return !busy&&nextAt>0&&now>=nextAt;
}
static inline bool QBSessionUploadDue(double now, double nextAt, bool busy,
                                     bool incident, double lastAttempt) {
    return !busy && (QBSessionBatchDue(now,nextAt,false) ||
                    (incident && (lastAttempt<=0 || now-lastAttempt>=QBSessionIncidentUploadSeconds)));
}
enum { QBFlagControlMask=1, QBQuickSendControlMask=2 };
static inline unsigned QBDiagnosticControlsVisible(bool deep, bool flag, bool quick, bool live) {
    return deep ? ((flag&&!live?QBFlagControlMask:0) | (quick?QBQuickSendControlMask:0)) : 0;
}
static inline bool QBSessionReceiptAcknowledges(bool opening, long status, bool hasIssue) {
    return hasIssue&&status==(opening?201:200);
}
#endif

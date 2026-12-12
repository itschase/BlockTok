#ifndef BLOCKTOK_SESSION_POLICY_H
#define BLOCKTOK_SESSION_POLICY_H
#include <stdbool.h>
enum { QBSessionUploadIntervalSeconds = 300 };
static inline bool QBSessionBatchDue(double now, double nextAt, bool busy) {
    return !busy&&nextAt>0&&now>=nextAt;
}
static inline bool QBSessionReceiptAcknowledges(bool opening, long status, bool hasIssue) {
    return hasIssue&&status==(opening?201:200);
}
#endif

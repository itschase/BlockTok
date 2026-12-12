#ifndef BLOCKTOK_SESSION_POLICY_H
#define BLOCKTOK_SESSION_POLICY_H
#include <stdbool.h>
#include <stddef.h>
enum { QBSessionUploadIntervalSeconds = 300, QBSessionPressureSpacingSeconds = 60 };
static inline bool QBSessionHasPressure(size_t rows, size_t bytes) {
    return rows>=220||bytes>=96*1024;
}
static inline bool QBSessionBatchDue(double now, double nextAt, bool busy) {
    return !busy&&nextAt>0&&now>=nextAt;
}
static inline bool QBSessionReceiptAcknowledges(bool opening, long status, bool hasIssue) {
    return hasIssue&&status==(opening?201:200);
}
#endif

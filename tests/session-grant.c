#include <assert.h>
#include "../BlockTokSessionPolicy.h"

int main(void) {
    double grant = QBSessionGrantDeadline(0, 100, QBSessionGrantConfirmed);
    assert(grant == 1900);
    assert(QBSessionGrantDeadline(0, 100, QBSessionGrantUnavailable) == 0);
    assert(!QBSessionGrantAllows(true, true, 0, 100));

    unsigned batches = 0;
    double next = 100 + QBSessionFirstUploadSeconds;
    for (double now = 100; now < 1900; now += 1) {
        if (((int)now - 100) % 30 == 0)
            grant = QBSessionGrantDeadline(grant, now, QBSessionGrantUnavailable);
        assert(QBSessionGrantAllows(true, true, grant, now));
        if (QBSessionUploadDue(now, next, false, false, 0)) {
            ++batches;
            next = now + QBSessionUploadIntervalSeconds;
        }
    }
    assert(batches == 6);
    assert(!QBSessionStartFlush(114,115,0,false,false,1200));
    assert(QBSessionStartFlush(115,115,0,false,false,1200));
    assert(!QBSessionStartFlush(145,415,115,true,false,1000));
    assert(QBSessionStartFlush(145,415,115,true,false,1001));
    assert(!QBSessionStartFlush(144,415,115,true,false,1001));
    assert(QBSessionStartFlush(415,415,115,true,false,3));
    assert(!QBSessionGrantAllows(true, true, grant, 1900));
    assert(QBSessionGrantDeadline(grant, 1899, QBSessionGrantConfirmed) == 3699);
    assert(!QBSessionGrantAllows(false, true, grant, 150));
    assert(!QBSessionGrantAllows(true, false, grant, 150));
    assert(!QBSessionGrantAllows(true, true, QBSessionGrantDeadline(grant, 150, QBSessionGrantDenied), 150));

    double renewed = grant;
    for (double now = 220; now <= 3700; now += 120)
        renewed = QBSessionGrantDeadline(renewed, now, QBSessionGrantConfirmed);
    assert(QBSessionGrantAllows(true, true, renewed, 3700));
    assert(!QBSessionUploadDue(140, 110, true, false, 0));
    return 0;
}

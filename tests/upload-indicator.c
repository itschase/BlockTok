#include <assert.h>
#include "../BlockTokUploadIndicator.h"

int main(void) {
    QBUploadIndicator status = {0};
    assert(QBUploadCurrentPhase(status, 100) == QBUploadIdle);
    QBUploadBegin(&status, 100);
    assert(QBUploadNextChange(status, 100) == 0);
    QBUploadFinish(&status, 101, 1);
    assert(QBUploadCurrentPhase(status, 114.999) == QBUploadSending);
    assert(QBUploadNextChange(status, 101) == 115);
    assert(QBUploadCurrentPhase(status, 115) == QBUploadReceived);
    assert(QBUploadNextChange(status, 115) == 122);
    assert(QBUploadCurrentPhase(status, 122) == QBUploadIdle);

    QBUploadBegin(&status, 150);
    assert(QBUploadCurrentPhase(status, 170) == QBUploadSending);
    QBUploadFinish(&status, 171, 1);
    assert(QBUploadCurrentPhase(status, 171) == QBUploadReceived);
    assert(QBUploadNextChange(status, 171) == 178);

    QBUploadBegin(&status, 180);
    QBUploadFinish(&status, 181, 0);
    assert(QBUploadCurrentPhase(status, 194) == QBUploadSending);
    assert(QBUploadCurrentPhase(status, 195) == QBUploadIdle);
    assert(QBUploadNextChange(status, 195) == 0);

    QBUploadBegin(&status, 200);
    QBUploadBegin(&status, 204);
    QBUploadFinish(&status, 205, 0);
    assert(QBUploadCurrentPhase(status, 213) == QBUploadSending);
    QBUploadFinish(&status, 213, 1);
    assert(QBUploadCurrentPhase(status, 219) == QBUploadReceived);
    assert(QBUploadCurrentPhase(status, 226) == QBUploadIdle);

    QBUploadBegin(&status, 230);
    QBUploadFinish(&status, 250, 0);
    assert(QBUploadCurrentPhase(status, 250) == QBUploadIdle);
    QBUploadFinish(&status, 251, 1);
    assert(QBUploadCurrentPhase(status, 251) == QBUploadIdle);
    return 0;
}

#include "../BlockTokFeedbackObservation.h"
#include "../BlockTokOverlayStyle.h"
#include "../BlockTokUploadIndicator.h"
#include <assert.h>

int main(void) {
    assert(QBFeedbackCompareRoom(1,1,1)==QBFeedbackRoomSame);
    assert(QBFeedbackCompareRoom(1,1,0)==QBFeedbackRoomChanged);
    assert(QBFeedbackCompareRoom(1,0,1)==QBFeedbackRoomUnknown);
    assert(QBFeedbackCompareRoom(0,1,0)==QBFeedbackRoomUnknown);
    assert(QBFeedbackCouldLinkNativeStage(1,0.1,1,1));
    assert(QBFeedbackCouldLinkNativeStage(1,2.0,1,1));
    assert(!QBFeedbackCouldLinkNativeStage(1,2.001,1,1));
    assert(!QBFeedbackCouldLinkNativeStage(1,-0.01,1,1));
    assert(!QBFeedbackCouldLinkNativeStage(0,0.1,1,1));
    assert(!QBFeedbackCouldLinkNativeStage(1,0.1,0,1));
    assert(!QBFeedbackCouldLinkNativeStage(1,0.1,1,0));
    assert(QBClampGlyphOpacityPercent(0)==30);
    assert(QBClampGlyphOpacityPercent(NAN)==50);
    for(int i=30;i<=70;i+=20)assert(QBClampGlyphOpacityPercent(i)==i);
    assert(QBClampGlyphOpacityPercent(100)==70);
    QBUploadIndicator upload={0};
    QBUploadBegin(&upload,10);
    assert(QBUploadCurrentPhase(upload,11)==QBUploadSending);
    // Reading presentation state after reappearance cannot restage the upload.
    assert(QBUploadCurrentPhase(upload,14)==QBUploadSending);
    assert(upload.pending==1 && upload.sendingUntil==15);
    QBUploadFinish(&upload,14,1);
    assert(QBUploadCurrentPhase(upload,15)==QBUploadReceived);
    assert(QBUploadCurrentPhase(upload,22)==QBUploadIdle);
    return 0;
}

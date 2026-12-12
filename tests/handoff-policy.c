#include <assert.h>
#include "../BlockTokHandoffPolicy.h"
int main(void) {
    assert(QBKnownForcedBrowserSite("31F1C5BD-F942-3750-A602-05A0939DFD4F",0x1d834770));
    assert(QBKnownForcedBrowserSite("31F1C5BD-F942-3750-A602-05A0939DFD4F",0x1bfb5398));
    assert(!QBKnownForcedBrowserSite("different-build",0x1d834770));
    assert(!QBKnownForcedBrowserSite("31F1C5BD-F942-3750-A602-05A0939DFD4F",0x1234));
    assert(!QBKnownForcedBrowserSite(0,0x1d834770));
    // Issue #41: queued Safari opens with ASJTok in the stack and no user dispatch.
    assert(QBPreventExternalHandoff(1,1,1,0));
    assert(QBPreventExternalHandoff(1,1,0,0));
    assert(QBPreventExternalHandoff(0,1,1,0));
    assert(!QBPreventExternalHandoff(1,1,1,1));
    assert(!QBPreventExternalHandoff(0,1,0,0)); // BlockTok update links.
    assert(!QBPreventExternalHandoff(0,0,1,0)); // Unrelated app schemes.
    assert(QBPreventVerificationPresentation(1,0));
    assert(!QBPreventVerificationPresentation(1,1));
    assert(!QBPreventVerificationPresentation(0,0));
    return 0;
}

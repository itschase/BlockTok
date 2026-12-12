#include <assert.h>
#include "../BlockTokHandoffPolicy.h"
int main(void) {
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

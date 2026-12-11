#include "../BlockTokPlacement.h"
#include <assert.h>
#include <stdio.h>

static void near(CGFloat a, CGFloat b) { assert(fabs(a-b) < 0.0001); }

int main(void) {
    assert(QBSettingsHoldIsCurrent(7,7,true,true));
    assert(!QBSettingsHoldIsCurrent(7,8,true,true));
    assert(!QBSettingsHoldIsCurrent(7,7,true,false));
    assert(!QBSettingsHoldIsCurrent(7,7,false,true));
    CGRect travel = QBPlacementBounds(CGRectMake(0,59,390,720),CGSizeMake(36,36));
    CGPoint edge = QBClampOrigin(CGPointMake(-100,10000),travel);
    near(edge.x,6); near(edge.y,737);
    CGPoint fraction = QBPositionFraction(edge,travel);
    near(fraction.x,0); near(fraction.y,1);
    CGRect rotated = QBPlacementBounds(CGRectMake(44,0,756,364),CGSizeMake(36,36));
    CGPoint rotatedEdge = QBOriginForFraction(fraction,rotated);
    near(rotatedEdge.x,50); near(rotatedEdge.y,322);
    CGPoint midpoint = QBOriginForFraction(CGPointMake(.5,.5),travel);
    CGPoint restored = QBPositionFraction(midpoint,travel);
    near(restored.x,.5); near(restored.y,.5);
    CGRect narrow = QBPlacementBounds(CGRectMake(20,40,40,40),CGSizeMake(36,36));
    CGPoint narrowPoint = QBOriginForFraction(CGPointMake(1,1),narrow);
    near(narrowPoint.x,22); near(narrowPoint.y,42);
    CGPoint degenerate = QBPositionFraction(narrowPoint,narrow);
    near(degenerate.x,0); near(degenerate.y,0);
    CGPoint above = QBOriginAboveAvatar(CGRectMake(302.5,301,43,43),36,6,travel);
    near(above.x+18,324);
    near(above.y+36+6,301);
    CGPoint inward = QBOriginAboveAvatar(CGRectMake(274,310,45,45),36,6,travel);
    near(inward.x+18,296.5);
    near(inward.y+36+6,310);
    CGPoint clipped = QBOriginAboveAvatar(CGRectMake(362,40,46,46),36,6,travel);
    near(clipped.x,348);
    near(clipped.y,65);
    CGPoint rotatedDefault = QBOriginAboveAvatar(CGRectMake(712,200,42,42),36,6,rotated);
    near(rotatedDefault.x+18,733);
    near(rotatedDefault.y,158);
    CGFloat gap = QBVisibleAvatarGap(6,36,26);
    near(gap,1);
    near(QBVisibleAvatarGap(2,36,26),0);
    CGPoint compact = QBOriginAboveAvatar(CGRectMake(274,310,45,45),36,gap,travel);
    near(compact.x+18,296.5);
    near(compact.y+18+13+6,310);
    CGPoint block, feedback;
    QBDefaultButtonStack(compact,40,travel,&block,&feedback);
    near(block.x,feedback.x);
    near(feedback.y,compact.y);
    near(feedback.y-block.y,40);
    QBDefaultButtonStack(edge,40,travel,&block,&feedback);
    near(feedback.y,737); near(block.y,697);
    QBDefaultButtonStack(CGPointMake(130,65),40,travel,&block,&feedback);
    near(block.y,65); near(feedback.y,105);
    QBDefaultButtonStack(narrowPoint,40,narrow,&block,&feedback);
    near(block.y,feedback.y);
    CGPoint underSaved=QBDefaultBelowSavedButton(CGPointMake(330,170),40,travel);
    near(underSaved.x,330); near(underSaved.y,210);
    CGPoint aboveBottom=QBDefaultBelowSavedButton(CGPointMake(330,732),40,travel);
    near(aboveBottom.x,330); near(aboveBottom.y,692);
    CGRect page=CGRectMake(0,800,390,800);
    CGRect below=CGRectMake(0,1600,390,800);
    assert(QBSearchAdvanceGeometry(page,page,below));
    assert(!QBSearchAdvanceGeometry(page,CGRectOffset(page,0,160),below));
    assert(!QBSearchAdvanceGeometry(page,page,CGRectMake(0,1600,390,60)));
    assert(!QBSearchAdvanceGeometry(page,page,CGRectOffset(below,0,-1600)));
    puts("40 BlockTok placement and paging checks passed.");
    return 0;
}

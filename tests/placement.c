#include "../BlockTokPlacement.h"
#include <assert.h>
#include <stdio.h>

static void near(CGFloat a, CGFloat b) { assert(fabs(a-b) < 0.0001); }

int main(void) {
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
    puts("12 BlockTok placement checks passed.");
    return 0;
}


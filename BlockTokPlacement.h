#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>

static inline bool QBSettingsHoldIsCurrent(size_t armed, size_t current, bool feedbackDrag, bool activeTouch) {
    return armed == current && feedbackDrag && activeTouch;
}
static inline bool QBSearchAdvanceGeometry(CGRect viewport, CGRect current, CGRect next) {
    CGFloat height=CGRectGetHeight(viewport), width=CGRectGetWidth(viewport);
    return height>0&&width>0&&CGRectGetHeight(current)>=height*0.70&&CGRectGetHeight(next)>=height*0.70&&
        CGRectGetWidth(current)>=width*0.65&&CGRectGetWidth(next)>=width*0.65&&
        fabs(CGRectGetMidY(current)-CGRectGetMidY(viewport))<=height*0.15&&
        CGRectGetMidY(next)>CGRectGetMidY(current);
}

static inline CGFloat QBClamp(CGFloat value, CGFloat lower, CGFloat upper) {
    return fmin(upper, fmax(lower, value));
}

// Coordinates are based on the full tappable button, including its safe-area margin.
static inline CGRect QBPlacementBounds(CGRect safe, CGSize buttonSize) {
    CGFloat x = fmin(6.0, fmax(0.0, (safe.size.width - buttonSize.width) / 2.0));
    CGFloat y = fmin(6.0, fmax(0.0, (safe.size.height - buttonSize.height) / 2.0));
    return CGRectMake(CGRectGetMinX(safe) + x, CGRectGetMinY(safe) + y,
                      fmax(0, safe.size.width - buttonSize.width - 2 * x),
                      fmax(0, safe.size.height - buttonSize.height - 2 * y));
}

static inline CGPoint QBClampOrigin(CGPoint origin, CGRect movement) {
    return CGPointMake(QBClamp(origin.x, CGRectGetMinX(movement), CGRectGetMaxX(movement)),
                       QBClamp(origin.y, CGRectGetMinY(movement), CGRectGetMaxY(movement)));
}

static inline CGPoint QBPositionFraction(CGPoint origin, CGRect movement) {
    return CGPointMake(movement.size.width > 0 ? QBClamp((origin.x - movement.origin.x) / movement.size.width, 0, 1) : 0,
                       movement.size.height > 0 ? QBClamp((origin.y - movement.origin.y) / movement.size.height, 0, 1) : 0);
}

static inline CGPoint QBOriginForFraction(CGPoint fraction, CGRect movement) {
    return CGPointMake(movement.origin.x + movement.size.width * QBClamp(fraction.x, 0, 1),
                       movement.origin.y + movement.size.height * QBClamp(fraction.y, 0, 1));
}

/* The plate is centered inside the full touch target. */
static inline CGFloat QBVisibleAvatarGap(CGFloat gap, CGFloat targetSize, CGFloat faceSize) {
    return fmax(0, gap - fmax(0, (targetSize - faceSize) / 2));
}

static inline CGPoint QBOriginAboveAvatar(CGRect avatar, CGFloat buttonSize, CGFloat gap, CGRect movement) {
    CGPoint centered = CGPointMake(CGRectGetMidX(avatar) - buttonSize / 2,
                                  CGRectGetMinY(avatar) - buttonSize - gap);
    return QBClampOrigin(centered, movement);
}

// Keep the two default touch targets vertically separated when room permits.
static inline void QBDefaultButtonStack(CGPoint lowerAnchor, CGFloat pitch, CGRect movement,
                                        CGPoint *upper, CGPoint *lower) {
    CGFloat gap = fmin(fmax(0, pitch), movement.size.height);
    CGPoint bottom = QBClampOrigin(lowerAnchor, movement);
    bottom.y = fmax(bottom.y, CGRectGetMinY(movement) + gap);
    *lower = bottom;
    *upper = CGPointMake(bottom.x, bottom.y - gap);
}

// Start under an existing saved Block position. Flip only if the safe area
// would otherwise cover the existing touch target at the bottom edge.
static inline CGPoint QBDefaultBelowSavedButton(CGPoint origin, CGFloat pitch, CGRect movement) {
    CGPoint below = CGPointMake(origin.x,origin.y+pitch);
    if(below.y>CGRectGetMaxY(movement)&&origin.y-pitch>=CGRectGetMinY(movement))below.y=origin.y-pitch;
    return QBClampOrigin(below,movement);
}

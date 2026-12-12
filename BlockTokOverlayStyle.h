#ifndef BLOCKTOK_OVERLAY_STYLE_H
#define BLOCKTOK_OVERLAY_STYLE_H
#include <math.h>

typedef enum {
    QBOpacityBlock=0, QBOpacityFeedback, QBOpacityFlag, QBOpacityQuickSend, QBOpacityKindCount
} QBOpacityKind;

enum { QBOpacityMinPercent=40, QBOpacityMaxPercent=90 };
static inline int QBClampOpacityPercent(double percent, int fallback) {
    if(!isfinite(percent))return fallback;
    if(percent<QBOpacityMinPercent)return QBOpacityMinPercent;
    if(percent>QBOpacityMaxPercent)return QBOpacityMaxPercent;
    return (int)(percent+0.5);
}
#endif

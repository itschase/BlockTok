#ifndef BLOCKTOK_OVERLAY_STYLE_H
#define BLOCKTOK_OVERLAY_STYLE_H
#include <math.h>

typedef enum {
    QBOpacityBlock=0, QBOpacityFeedback, QBOpacityFlag, QBOpacityQuickSend, QBOpacityKindCount
} QBOpacityKind;

enum { QBOpacityMinPercent=40, QBOpacityMaxPercent=90, QBGlyphOpacityMin=30, QBGlyphOpacityMax=70, QBGlyphOpacityDefault=50 };
static inline int QBClampGlyphOpacityPercent(double percent) {
    if(!isfinite(percent))return QBGlyphOpacityDefault;
    if(percent<QBGlyphOpacityMin)return QBGlyphOpacityMin;
    if(percent>QBGlyphOpacityMax)return QBGlyphOpacityMax;
    return (int)(percent+0.5);
}
static inline int QBClampOpacityPercent(double percent, int fallback) {
    if(!isfinite(percent))return fallback;
    if(percent<QBOpacityMinPercent)return QBOpacityMinPercent;
    if(percent>QBOpacityMaxPercent)return QBOpacityMaxPercent;
    return (int)(percent+0.5);
}
#endif

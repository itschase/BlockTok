#ifndef BLOCKTOK_EFFICIENCY_HANDLER_H
#define BLOCKTOK_EFFICIENCY_HANDLER_H
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdint.h>
#import <string.h>
#import "BlockTokEfficiencyPolicy.h"
extern _Thread_local unsigned QBEfficiencyDepth;
typedef void (^QBEfficiencyDiagnosticBlock)(NSString *context);
void QBInstallEfficiencyDiagnostics(QBEfficiencyDiagnosticBlock block);
BOOL QBPacingSurfaceClass(id object);
BOOL QBCoordinatePresentationFilter(id object, SEL selector, NSUInteger *sequenceCounter);
void QBPacingWindowHandlers(void);
void QBTrackUserCadence(void);
#endif
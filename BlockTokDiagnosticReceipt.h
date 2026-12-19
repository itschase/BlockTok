#ifndef BLOCKTOK_DIAGNOSTIC_RECEIPT_H
#define BLOCKTOK_DIAGNOSTIC_RECEIPT_H
#import <Foundation/Foundation.h>

// A queued receipt proves durable intake. A legacy publication receipt also
// proves intake, but only that receipt can carry a confirmed GitHub issue.
static NSDictionary *QBDiagnosticReceipt(NSDictionary *batch, NSInteger status, NSData *data) {
    if((status!=200&&status!=201&&status!=202)||!data.length||data.length>1024)return nil;
    id result=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if(![result isKindOfClass:NSDictionary.class])return nil;
    id sequence=result[@"sequence"],rows=result[@"rows"],digest=result[@"digest"];
    if(![sequence isKindOfClass:NSNumber.class]||![rows isKindOfClass:NSNumber.class]||
       CFGetTypeID((__bridge CFTypeRef)sequence)==CFBooleanGetTypeID()||
       CFGetTypeID((__bridge CFTypeRef)rows)==CFBooleanGetTypeID()||
       ![digest isKindOfClass:NSString.class]||![sequence isEqual:batch[@"sequence"]]||
       ![rows isEqual:batch[@"rows"]]||![digest isEqual:batch[@"digest"]])return nil;
    id accepted=result[status==202?@"accepted":@"published"];
    if(![accepted isKindOfClass:NSNumber.class]||
       CFGetTypeID((__bridge CFTypeRef)accepted)!=CFBooleanGetTypeID()||![accepted boolValue])return nil;
    if(status==202)return result[@"issue"]||result[@"published"]?nil:result;
    id issue=result[@"issue"];
    if(![issue isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)issue)==CFBooleanGetTypeID()||
       [issue integerValue]<1||[issue doubleValue]!=(double)[issue integerValue])return nil;
    return result;
}
#endif

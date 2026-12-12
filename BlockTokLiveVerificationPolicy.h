#pragma once
#import <Foundation/Foundation.h>

// Classify only the observed Shop verification redirect family. Do not read
// or store any query parameters, fragments, session IDs or challenge data.
static inline BOOL QBIsLiveShopVerificationRoute(NSURL *url) {
    if(![url isKindOfClass:NSURL.class])return NO;
    NSString *scheme=url.scheme.lowercaseString;
    if(![scheme isEqualToString:@"https"]&&![scheme isEqualToString:@"x-safari-https"])return NO;
    NSString *host=url.host.lowercaseString;
    if(![host hasSuffix:@".tiktokcdn-us.com"]||url.user||url.password)return NO;
    NSString *path=url.path;
    return [path hasPrefix:@"/obj/static-tx/oec-captcha-ttweb/captcha/"]&&
        [path.lastPathComponent isEqualToString:@"index.html"];
}

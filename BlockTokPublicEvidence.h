#pragma once
#import <Foundation/Foundation.h>

static BOOL QBFlagMatches(NSString *capturedPost, NSDictionary *capturedCreator,
                          NSString *visiblePost, NSDictionary *visibleCreator) {
    return capturedPost.length && [capturedPost isEqualToString:visiblePost] &&
        capturedCreator.count && [capturedCreator isEqual:visibleCreator];
}

static NSString *QBPrivacyKey(NSString *value) {
    NSCharacterSet *separator=NSCharacterSet.alphanumericCharacterSet.invertedSet;
    return [[value.lowercaseString componentsSeparatedByCharactersInSet:separator] componentsJoinedByString:@""];
}

static BOOL QBPublicFieldMatches(NSString *value,NSString *pattern) {
    return [value rangeOfString:pattern options:NSRegularExpressionSearch|NSCaseInsensitiveSearch].location!=NSNotFound;
}

// This runs only for a user Flag. No text is retained unless it passes the
// publication filter in full. In particular, do not truncate a secret.
static NSDictionary *QBPublicField(NSString *value, BOOL handle, NSUInteger limit, NSArray<NSString *> *localExclusions) {
    if(!value.length)return @{@"status":@"not_visible"};
    if(value.length>limit)return @{@"status":@"too_long"};
    NSString *allowed=handle?@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.":
        @"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 '’.,!?&()#-";
    NSCharacterSet *invalid=[[NSCharacterSet characterSetWithCharactersInString:allowed] invertedSet];
    if([value rangeOfCharacterFromSet:invalid].location!=NSNotFound)return @{@"status":@"withheld"};
    NSString *comparison=QBPrivacyKey(value);
    for(NSString *excluded in localExclusions){
        NSString *key=QBPrivacyKey(excluded);
        if(key.length&&[comparison containsString:key])return @{@"status":@"withheld"};
    }
    NSString *sensitive=@"\\b(?:bearer|password|passcode|passwd|otp|captcha|verification|verify|security|token|secret|credentials?|api[ -]?key|recovery|login|log in|sign in|e-?mail|phone|whatsapp|telegram|discord|address|call me|text me|contact|private|inbox|direct message|dm(?:s| me)?|code)\\b";
    if(handle){
        NSString *words=[[value stringByReplacingOccurrencesOfString:@"_" withString:@" "] stringByReplacingOccurrencesOfString:@"." withString:@" "];
        if(!QBPublicFieldMatches(value,@"\\A[A-Za-z0-9][A-Za-z0-9_.]*\\z")||
           QBPublicFieldMatches(value,@"\\.{2}|[0-9]{5}|\\A(?:gh[opsu]_|github_pat_|sk_|xox[baprs]-|AKIA|eyJ)")||
           QBPublicFieldMatches(words,sensitive))return @{@"status":@"withheld"};
    }else{
        if(!QBPublicFieldMatches(value,@"\\A[A-Za-z0-9][A-Za-z0-9 '’.,!?&()#-]*\\z")||
           ![value isEqualToString:[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]]||
           QBPublicFieldMatches(value,@" {2}|\\.(?! |\\z)|[0-9]{3}|[A-Za-z0-9]{24}|(?:[0-9].*){5}")||
           QBPublicFieldMatches(value,sensitive))return @{@"status":@"withheld"};
    }
    if(!QBPublicFieldMatches(value,@"[A-Za-z]"))return @{@"status":@"withheld"};
    return @{@"status":@"visible",@"value":value};
}

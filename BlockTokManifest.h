#ifndef BLOCKTOK_MANIFEST_H
#define BLOCKTOK_MANIFEST_H
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

#ifndef BLOCKTOK_MANIFEST_ENABLED
#define BLOCKTOK_MANIFEST_ENABLED 0
#endif
#ifndef BLOCKTOK_MANIFEST_P256_PUBLIC_KEY
#define BLOCKTOK_MANIFEST_P256_PUBLIC_KEY ""
#endif
#ifndef BLOCKTOK_PREVIEW_BUILD
#define BLOCKTOK_PREVIEW_BUILD 0
#endif

static NSString *const QBManifestReceiver=@"https://apps.itschase.workers.dev/api/blocktok/v1/manifest/parts";
static NSString *const QBManifestContext=@"BlockTok manifest policy v1\n";
enum { QBManifestPartRecords=256, QBManifestPartLimit=128*1024, QBManifestReplyLimit=2048 };

static BOOL QBManifestText(id value, NSUInteger limit, NSString *alphabet) {
    return [value isKindOfClass:NSString.class]&&[value length]>0&&[value length]<=limit&&
        [value rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:alphabet].invertedSet].location==NSNotFound;
}
static NSString *QBManifestSHA256(NSData *data) {
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes,(CC_LONG)data.length,digest);
    NSMutableString *hex=[NSMutableString stringWithCapacity:64];
    for(NSUInteger i=0;i<sizeof(digest);i++)[hex appendFormat:@"%02x",(unsigned int)digest[i]];
    return hex;
}
static BOOL QBManifestNumber(id n) {
    return [n isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)n)!=CFBooleanGetTypeID();
}
static NSDictionary *QBManifestRecord(id handle, BOOL shop, BOOL series, BOOL automatic, NSDate *seen) {
    if(![handle isKindOfClass:NSString.class]||shop==series||!seen)return nil;
    NSString *name=[handle hasPrefix:@"@"]?[handle substringFromIndex:1]:handle;
    if(!QBManifestText(name,64,@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_."))return nil;
    NSISO8601DateFormatter *iso=[NSISO8601DateFormatter new];
    iso.formatOptions=NSISO8601DateFormatWithInternetDateTime|NSISO8601DateFormatWithFractionalSeconds;
    iso.timeZone=[NSTimeZone timeZoneForSecondsFromGMT:0];
    NSString *date=[iso stringFromDate:seen];
    if(!date.length)return nil;
    return @{@"username":[name lowercaseStringWithLocale:[[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"]],
             @"type":shop?@"shop":@"series",@"source":automatic?@"auto":@"manual",
             @"reasonCode":shop?@"native_shop_binding":@"native_series_binding",@"discoveredAt":date};
}

static NSDictionary *QBManifestValidateSignedPolicy(id wrapper, NSData *pinned, NSString *version,
                                                     NSUInteger preview, NSTimeInterval now) {
    if(![wrapper isKindOfClass:NSDictionary.class]||pinned.length!=65||
       ![wrapper[@"payload"] isKindOfClass:NSString.class]||[wrapper[@"payload"] length]>8192||
       ![wrapper[@"signature"] isKindOfClass:NSString.class]||[wrapper[@"signature"] length]>128)return nil;
    NSData *payload=[[NSData alloc] initWithBase64EncodedString:wrapper[@"payload"] options:0];
    NSData *signature=[[NSData alloc] initWithBase64EncodedString:wrapper[@"signature"] options:0];
    if(!payload.length||!signature.length)return nil;
    NSDictionary *attrs=@{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeECSECPrimeRandom,
        (__bridge id)kSecAttrKeyClass:(__bridge id)kSecAttrKeyClassPublic,(__bridge id)kSecAttrKeySizeInBits:@256};
    SecKeyRef key=SecKeyCreateWithData((__bridge CFDataRef)pinned,(__bridge CFDictionaryRef)attrs,NULL);
    if(!key)return nil;
    NSMutableData *message=[[QBManifestContext dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    [message appendData:payload];
    BOOL verified=SecKeyVerifySignature(key,kSecKeyAlgorithmECDSASignatureMessageX962SHA256,
        (__bridge CFDataRef)message,(__bridge CFDataRef)signature,NULL);
    CFRelease(key);
    if(!verified)return nil;
    id p=[NSJSONSerialization JSONObjectWithData:payload options:0 error:NULL];
    if(![p isKindOfClass:NSDictionary.class]||![p[@"version"] isEqual:version]||
       !QBManifestNumber(p[@"preview"])||[p[@"preview"] doubleValue]!=(double)preview||
       !QBManifestNumber(p[@"schemaVersion"])||[p[@"schemaVersion"] doubleValue]!=1||
       !QBManifestNumber(p[@"policyVersion"])||[p[@"policyVersion"] doubleValue]!=1||
       !QBManifestNumber(p[@"issuedAt"])||!QBManifestNumber(p[@"expiresAt"])||
       ![QBManifestReceiver isEqual:p[@"receiver"]]||
       ![p[@"enabled"] isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)p[@"enabled"])!=CFBooleanGetTypeID())
        return nil;
    double start=[p[@"issuedAt"] doubleValue],end=[p[@"expiresAt"] doubleValue];
    if(!(start<=now+30&&now<end&&end>start&&end-start<=900))return nil;
    if(![p[@"enabled"] boolValue])return @{};
    if(!QBManifestText(p[@"capability"],1024,@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"))return nil;
    return p;
}

static NSData *QBManifestWire(NSArray<NSDictionary *> *records,NSString *batchID) {
    if(!records.count||records.count>QBManifestPartRecords||
       ![batchID isKindOfClass:NSString.class]||![[NSUUID alloc] initWithUUIDString:batchID])return nil;
    NSDictionary *envelope=@{@"schemaVersion":@1,@"policyVersion":@1,@"batchId":batchID,
        @"part":@1,@"parts":@1,@"records":records};
    NSData *body=[NSJSONSerialization dataWithJSONObject:envelope options:NSJSONWritingSortedKeys error:NULL];
    return body.length&&body.length<=QBManifestPartLimit?body:nil;
}
static BOOL QBManifestReceiptMatches(id receipt, NSInteger status, NSString *batchID, NSString *digest) {
    return (status==200||status==201)&&[receipt isKindOfClass:NSDictionary.class]&&
      [receipt[@"stored"] isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)receipt[@"stored"])==CFBooleanGetTypeID()&&
      [receipt[@"stored"] boolValue]&&[receipt[@"batchId"] isEqual:batchID]&&
      QBManifestNumber(receipt[@"part"])&&[receipt[@"part"] doubleValue]==1&&[receipt[@"digest"] isEqual:digest];
}

static BOOL QBManifestLaunchEligible(double start,double now,BOOL active,BOOL consumed) {
    return active&&!consumed&&now>=start+45.0;
}
#ifndef QB_MANIFEST_UNIT_TEST
static BOOL QBManifestAvailableInBuild(void) {
    return BLOCKTOK_MANIFEST_ENABLED && sizeof(BLOCKTOK_MANIFEST_P256_PUBLIC_KEY)>1;
}
static dispatch_queue_t QBManifestQueue(void) {
    static dispatch_queue_t queue; static dispatch_once_t once;
    dispatch_once(&once,^{queue=dispatch_queue_create("com.itschase.blocktok.manifest",DISPATCH_QUEUE_SERIAL);});
    return queue;
}
static NSURL *QBManifestDirectory(void) {
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    return [support URLByAppendingPathComponent:@"BlockTokManifest-v1" isDirectory:YES];
}
static BOOL QBManifestMakeDirectory(NSURL *dir) {
    if(!dir || ![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES
        attributes:@{NSFileProtectionKey:NSFileProtectionCompleteUntilFirstUserAuthentication} error:NULL])return NO;
    return [dir setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:NULL];
}
static BOOL QBManifestWrite(NSData *data, NSURL *url) {
    return data.length&&url&&[data writeToURL:url options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:NULL];
}
static BOOL QBManifestSave(id value,NSURL *url) {
    return QBManifestWrite([NSJSONSerialization dataWithJSONObject:value options:NSJSONWritingSortedKeys error:NULL],url);
}

static void QBManifestEnqueue(NSDictionary *record) {
    if(!QBManifestAvailableInBuild()||!record)return;
    dispatch_async(QBManifestQueue(),^{
        NSURL *dir=QBManifestDirectory();
        if(!QBManifestMakeDirectory(dir))return;
        NSString *name=[NSString stringWithFormat:@"entry-%013.0f-%@.json",NSDate.date.timeIntervalSince1970*1000,NSUUID.UUID.UUIDString];
        QBManifestSave(record,[dir URLByAppendingPathComponent:name]);
    });
}

@interface QBManifestRequest : NSObject <NSURLSessionDataDelegate>
@property(nonatomic,strong) NSMutableData *body;
@property(nonatomic,copy) void (^finish)(NSHTTPURLResponse *,NSData *);
@end
@implementation QBManifestRequest
- (void)URLSession:(__unused NSURLSession *)session task:(__unused NSURLSessionTask *)task
    willPerformHTTPRedirection:(__unused NSHTTPURLResponse *)response newRequest:(__unused NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completion {completion(nil);}
- (void)URLSession:(__unused NSURLSession *)session dataTask:(__unused NSURLSessionDataTask *)task
    didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completion {
    completion(response.expectedContentLength>QBManifestReplyLimit?NSURLSessionResponseCancel:NSURLSessionResponseAllow);
}
- (void)URLSession:(__unused NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
    if(data.length>QBManifestReplyLimit-self.body.length){[task cancel];return;}
    [self.body appendData:data];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    self.finish([task.response isKindOfClass:NSHTTPURLResponse.class]?(NSHTTPURLResponse *)task.response:nil,
        !error?[self.body copy]:nil);
    [session finishTasksAndInvalidate];
}
@end

static NSDictionary *QBManifestLivePolicy; // serial queue only; never persisted with records
static BOOL QBManifestLaunchConsumed;
static NSArray<NSString *> *QBManifestSnapshot;
static NSUInteger QBManifestCursor;
static void QBManifestDrain(BOOL permitted);

static void QBManifestAcceptPolicy(id wrapper) {
    if(!QBManifestAvailableInBuild())return;
    NSData *pin=[[NSData alloc] initWithBase64EncodedString:@BLOCKTOK_MANIFEST_P256_PUBLIC_KEY options:0];
    NSDictionary *candidate=QBManifestValidateSignedPolicy(wrapper,pin,@BLOCKTOK_VERSION,
        BLOCKTOK_PREVIEW_BUILD,NSDate.date.timeIntervalSince1970);
    dispatch_async(QBManifestQueue(),^{
        if(candidate)QBManifestLivePolicy=candidate.count?candidate:nil;
    });
}
static BOOL QBManifestSafeEntry(NSString *name) {
    return QBManifestText(name,90,@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.-")&&
      [name hasPrefix:@"entry-"]&&[name hasSuffix:@".json"];
}
static NSDictionary *QBManifestReadState(NSURL *url) {
    NSData *data=[NSData dataWithContentsOfURL:url options:0 error:NULL];
    if(!data.length||data.length>2*QBManifestPartLimit)return nil;
    id state=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if(![state isKindOfClass:NSDictionary.class]||![state[@"files"] isKindOfClass:NSArray.class]||
       ![state[@"files"] count]||[state[@"files"] count]>QBManifestPartRecords||
       ![state[@"body"] isKindOfClass:NSString.class]||
       !QBManifestText(state[@"digest"],64,@"0123456789abcdef")||[state[@"digest"] length]!=64||
       ![state[@"acked"] isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)state[@"acked"])!=CFBooleanGetTypeID()||
       ![state[@"batchId"] isKindOfClass:NSString.class]||![[NSUUID alloc] initWithUUIDString:state[@"batchId"]])return nil;
    for(id file in state[@"files"])if(!QBManifestSafeEntry(file))return nil;
    return state;
}
static BOOL QBManifestRemoveAcked(NSDictionary *state, NSURL *dir, NSURL *stateURL) {
    NSFileManager *fs=NSFileManager.defaultManager;
    for(NSString *file in state[@"files"]){
        NSURL *path=[dir URLByAppendingPathComponent:file];
        if([fs fileExistsAtPath:path.path]&&![fs removeItemAtURL:path error:NULL])return NO;
    }
    return [fs removeItemAtURL:stateURL error:NULL];
}

static void QBManifestDrain(BOOL permitted) {
    if(!permitted||!QBManifestLivePolicy||NSDate.date.timeIntervalSince1970>=[QBManifestLivePolicy[@"expiresAt"] doubleValue])return;
    NSURL *dir=QBManifestDirectory();
    if(!QBManifestMakeDirectory(dir))return;
    NSURL *url=[dir URLByAppendingPathComponent:@"pending-part.json"];
    NSDictionary *state=QBManifestReadState(url);
    if([NSFileManager.defaultManager fileExistsAtPath:url.path]&&!state)return; // never overwrite a damaged pending part
    if([state[@"acked"] boolValue]){
        if(!QBManifestRemoveAcked(state,dir,url))return;
        state=nil;
    }
    if(!state){
        NSMutableArray *records=[NSMutableArray array],*files=[NSMutableArray array];
        while(QBManifestCursor<QBManifestSnapshot.count&&records.count<QBManifestPartRecords){
            NSString *name=QBManifestSnapshot[QBManifestCursor++];
            if(!QBManifestSafeEntry(name))continue;
            NSURL *recordURL=[dir URLByAppendingPathComponent:name];
            NSData *data=[NSData dataWithContentsOfURL:recordURL options:0 error:NULL];
            if(!data.length||data.length>1024)continue;
            id record=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            if(![record isKindOfClass:NSDictionary.class])continue;
            NSString *type=record[@"type"];
            BOOL shop=[type isEqual:@"shop"],series=[type isEqual:@"series"];
            id source=record[@"source"],seen=record[@"discoveredAt"];
            NSISO8601DateFormatter *iso=[NSISO8601DateFormatter new];
            iso.formatOptions=NSISO8601DateFormatWithInternetDateTime|NSISO8601DateFormatWithFractionalSeconds;
            NSDate *date=[seen isKindOfClass:NSString.class]?[iso dateFromString:seen]:nil;
            if(![source isEqual:@"auto"]&&![source isEqual:@"manual"])continue;
            NSDictionary *sanitized=QBManifestRecord(record[@"username"],shop,series,[source isEqual:@"auto"],date);
            if(!sanitized||![sanitized isEqual:record])continue;
            [records addObject:sanitized];[files addObject:name];
        }
        if(!records.count)return;
        NSString *idString=NSUUID.UUID.UUIDString.lowercaseString;
        NSData *body=QBManifestWire(records,idString);
        if(!body.length||body.length>QBManifestPartLimit)return;
        state=@{@"batchId":idString,@"body":[body base64EncodedStringWithOptions:0],@"files":files,@"digest":QBManifestSHA256(body),@"acked":@NO};
        if(!QBManifestSave(state,url))return;
    }
    NSData *body=[[NSData alloc] initWithBase64EncodedString:state[@"body"] options:0];
    if(!body.length||body.length>QBManifestPartLimit)return;
    NSString *digest=QBManifestSHA256(body),*batchID=state[@"batchId"];
    if(![state[@"digest"] isEqual:digest])return;
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:QBManifestReceiver]];
    request.HTTPMethod=@"POST";request.HTTPBody=body;request.HTTPShouldHandleCookies=NO;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:digest forHTTPHeaderField:@"X-BlockTok-Part-SHA256"];
    [request setValue:[@"Bearer " stringByAppendingString:QBManifestLivePolicy[@"capability"]] forHTTPHeaderField:@"Authorization"];
    [request setValue:@"BlockTokManifest/1" forHTTPHeaderField:@"User-Agent"];
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPShouldSetCookies=NO;config.HTTPCookieStorage=nil;config.URLCredentialStorage=nil;config.URLCache=nil;
    config.timeoutIntervalForRequest=10;config.timeoutIntervalForResource=20;
    QBManifestRequest *delegate=[QBManifestRequest new];delegate.body=[NSMutableData data];
    NSDictionary *sentState=state;
    delegate.finish=^(NSHTTPURLResponse *reply, NSData *bytes){
        dispatch_async(QBManifestQueue(),^{
            id result=bytes.length?[NSJSONSerialization JSONObjectWithData:bytes options:0 error:NULL]:nil;
            if(!QBManifestReceiptMatches(result,reply.statusCode,batchID,digest))return;
            NSMutableDictionary *acked=[sentState mutableCopy];acked[@"acked"]=@YES;
            if(!QBManifestSave(acked,url)||!QBManifestRemoveAcked(acked,dir,url))return;
            dispatch_async(dispatch_get_main_queue(),^{
                BOOL active=UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
                dispatch_async(QBManifestQueue(),^{QBManifestDrain(active);});
            });
        });
    };
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:delegate delegateQueue:nil];
    [[session dataTaskWithRequest:request] resume];
}
static void QBManifestLaunchCheck(NSTimeInterval start) {
    if(!QBManifestAvailableInBuild()||!QBManifestLaunchEligible(start,CACurrentMediaTime(),
        UIApplication.sharedApplication.applicationState==UIApplicationStateActive,NO))return;
    dispatch_async(QBManifestQueue(),^{
        if(QBManifestLaunchConsumed)return;
        QBManifestLaunchConsumed=YES;
        NSURL *dir=QBManifestDirectory();
        if(!dir)return;
        NSArray *entries=[NSFileManager.defaultManager contentsOfDirectoryAtPath:dir.path error:NULL];
        QBManifestSnapshot=[entries sortedArrayUsingSelector:@selector(compare:)];
        QBManifestCursor=0;
        QBManifestDrain(YES);
    });
}
static void QBInstallManifestObserver(void) {
    if(!QBManifestAvailableInBuild())return;
    NSTimeInterval start=CACurrentMediaTime();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,45*NSEC_PER_SEC),dispatch_get_main_queue(),^{QBManifestLaunchCheck(start);});
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note){QBManifestLaunchCheck(start);}];
}

#endif
#endif

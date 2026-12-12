#import "BlockTokUpdatePolicy.h"

#ifndef BLOCKTOK_PREVIEW_BUILD
#define BLOCKTOK_PREVIEW_BUILD 0
#endif

static NSUInteger QBNetworkTraceSequence;
typedef void (^QBUpdateReply)(NSHTTPURLResponse *response, NSData *data);

@interface QBUpdateRequest : NSObject <NSURLSessionDataDelegate>
@property(nonatomic) NSUInteger limit;
@property(nonatomic) NSUInteger redirects;
@property(nonatomic,strong) NSMutableData *data;
@property(nonatomic,copy) QBUpdateReply reply;
@property(nonatomic) NSUInteger traceOperation;
@property(nonatomic) CFTimeInterval traceStarted;
@property(nonatomic,copy) NSString *traceLane;
- (void)beginTrace:(NSString *)lane;
@end

@implementation QBUpdateRequest
- (void)beginTrace:(NSString *)lane {
    if(!QBDeepDiagnostics()||!NSThread.isMainThread)return;
    self.traceLane=lane;
    self.traceStarted=CACurrentMediaTime();
    self.traceOperation=++QBNetworkTraceSequence;
    QBTraceEvent(@"BlockTok network",[NSString stringWithFormat:@"#%lu request started | Diag: %@",
        (unsigned long)self.traceOperation,lane],nil);
}
- (void)tracePhase:(NSString *)stage {
    if(!self.traceOperation||!QBDeepDiagnostics())return;
    QBTraceEvent(@"BlockTok network",[NSString stringWithFormat:@"#%lu | Diag: %@ | Diag: %@",
        (unsigned long)self.traceOperation,self.traceLane,stage],nil);
}
- (void)URLSession:(__unused NSURLSession *)session task:(__unused NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completion {
    BOOL allowed=QBUpdateRedirectAllowed(response.URL,request.URL,self.redirects);
    if(allowed)self.redirects++;
    [self tracePhase:allowed?@"HTTPS redirect followed":@"HTTPS redirect blocked"];
    completion(allowed?request:nil);
}
- (void)URLSession:(__unused NSURLSession *)session dataTask:(__unused NSURLSessionDataTask *)task
    didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completion {
    long long length=response.expectedContentLength;
    BOOL allow=length<0||length<=(long long)self.limit;
    if(!allow)[self tracePhase:@"Network response body capped"];
    completion(allow?NSURLSessionResponseAllow:NSURLSessionResponseCancel);
}
- (void)URLSession:(__unused NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
    if(data.length>self.limit-self.data.length){[self tracePhase:@"Network response body capped"];[task cancel];return;}
    [self.data appendData:data];
}
- (void)URLSession:(__unused NSURLSession *)session task:(__unused NSURLSessionTask *)task
    didFinishCollectingMetrics:(NSURLSessionTaskMetrics *)metrics {
    if(!self.traceOperation||!QBDeepDiagnostics())return;
    BOOL dns=NO,tls=NO;
    for(NSURLSessionTaskTransactionMetrics *entry in metrics.transactionMetrics){
        dns|=entry.domainLookupStartDate!=nil&&entry.domainLookupEndDate!=nil;
        tls|=entry.secureConnectionStartDate!=nil&&entry.secureConnectionEndDate!=nil;
    }
    if(dns)[self tracePhase:@"DNS phase observed"];
    if(tls)[self tracePhase:@"TLS phase observed"];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    NSHTTPURLResponse *response=[task.response isKindOfClass:NSHTTPURLResponse.class]?(id)task.response:nil;
    if(self.traceOperation&&QBDeepDiagnostics()){
        NSInteger status=response.statusCode;
        NSString *category=status>=500&&status<600?@"HTTP 5xx response":
            (status>=400?@"HTTP 4xx response":(status>=300?@"HTTP 3xx response":
            (status>=200?@"HTTP 2xx response":@"No HTTP response")));
        NSString *outcome=error?@"transport error":(status>=400?@"HTTP failure response":@"HTTP response completed");
        QBTraceEvent(@"BlockTok network",[NSString stringWithFormat:@"#%lu %@ after %.0f ms; status=%ld; bytes=%lu | Diag: %@ | Diag: %@",
            (unsigned long)self.traceOperation,outcome,
            1000*(CACurrentMediaTime()-self.traceStarted),(long)status,(unsigned long)self.data.length,self.traceLane,category],nil);
    }
    self.reply(response,error?nil:[self.data copy]);
    [session finishTasksAndInvalidate];
}
@end

static void QBUpdateGet(NSString *url, NSString *etag, NSUInteger limit, QBUpdateReply reply) {
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPShouldSetCookies=NO;
    config.HTTPCookieStorage=nil;
    config.URLCredentialStorage=nil;
    config.URLCache=nil;
    config.timeoutIntervalForRequest=10;
    config.timeoutIntervalForResource=20;
    QBUpdateRequest *request=[QBUpdateRequest new];
    request.limit=limit;
    request.data=[NSMutableData data];
    request.reply=reply;
    [request beginTrace:([url isEqual:QBUpdateEndpoint]||[url isEqual:QBPreviewEndpoint]||[url isEqual:QBGitHubPreviewEndpoint])?
        @"Update metadata request":@"Update asset request"];
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:request delegateQueue:NSOperationQueue.mainQueue];
    NSMutableURLRequest *http=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    [http setValue:[@"BlockTok/" stringByAppendingString:@BLOCKTOK_VERSION] forHTTPHeaderField:@"User-Agent"];
    if([url isEqual:QBUpdateEndpoint]||[url isEqual:QBGitHubPreviewEndpoint])[http setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
    if(etag.length)[http setValue:etag forHTTPHeaderField:@"If-None-Match"];
    [[session dataTaskWithRequest:http] resume];
}

static NSString *const QBUpdateOptIn=@"com.itschase.blocktok.update-opt-in";
static BOOL QBUpdateNoticesEnabled(NSUserDefaults *defaults) {
    // Default on for new installs. Keep an explicit user opt-out.
    return ![defaults objectForKey:QBUpdateOptIn]||[defaults boolForKey:QBUpdateOptIn];
}
static NSString *const QBUpdateLastNotice=@"com.itschase.blocktok.update-last-notice";
static void QBMaybeShowUpdateNotice(void);
static NSString *const QBUpdateLastAuto=@"com.itschase.blocktok.update-last-auto";
static NSString *const QBUpdateRetry=@"com.itschase.blocktok.update-retry";
static NSString *const QBUpdateFailures=@"com.itschase.blocktok.update-failures";
static NSDictionary *QBAvailableUpdate;
static NSString *QBUpdateETag;
static NSString *QBUpdateMessage;
static BOOL QBUpdateBusy;
static NSTimeInterval QBLastUpdateCheck;
static NSArray<NSURL *> *QBVerifiedUpdateFiles;

static void QBUpdateCheck(BOOL manual, void (^done)(void)) {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    NSTimeInterval now=NSDate.date.timeIntervalSince1970;
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    NSTimeInterval interval=BLOCKTOK_PREVIEW_BUILD>0?1800:21600;
    if(!manual&&(!QBUpdateNoticesEnabled(defaults)||now-[defaults doubleForKey:QBUpdateLastAuto]<interval))return;
    if(QBUpdateBusy||now<[defaults doubleForKey:QBUpdateRetry]||
       (QBLastUpdateCheck>0&&now-QBLastUpdateCheck<60)){
        if(manual&&done)done();
        return;
    }
    QBLastUpdateCheck=now;
    QBUpdateBusy=YES;
    QBUpdateMessage=@"Checking for updates…";
    NSString *endpoint=BLOCKTOK_PREVIEW_BUILD>0?QBPreviewEndpoint:QBUpdateEndpoint;
    void (^finish)(NSHTTPURLResponse *,NSDictionary *,BOOL)=^(NSHTTPURLResponse *response,NSDictionary *candidate,BOOL cacheTag){
        if(candidate){
            [defaults setDouble:NSDate.date.timeIntervalSince1970 forKey:QBUpdateLastAuto];
            if(cacheTag&&response.statusCode==200){
                NSString *etag=[response valueForHTTPHeaderField:@"ETag"];
                QBUpdateETag=etag.length<=256&&[etag rangeOfCharacterFromSet:NSCharacterSet.newlineCharacterSet].location==NSNotFound?etag:nil;
            }
            if(!cacheTag)QBUpdateETag=nil;
            QBAvailableUpdate=candidate;
            [defaults removeObjectForKey:QBUpdateRetry];
            [defaults removeObjectForKey:QBUpdateFailures];
            QBUpdateMessage=candidate.count?[NSString stringWithFormat:@"BlockTok %@ is available",candidate[@"version"]]:
                (BLOCKTOK_PREVIEW_BUILD>0?@"No newer BlockTok preview.":@"No newer stable BlockTok release.");
        }else{
            NSInteger failures=MAX(0,MIN(6,[defaults integerForKey:QBUpdateFailures]));
            NSTimeInterval delay=60*(1<<failures);
            if(response.statusCode==403||response.statusCode==429){
                delay=MAX(3600,delay);
                double retry=[[response valueForHTTPHeaderField:@"Retry-After"] doubleValue];
                if(retry>0)delay=MAX(delay,MIN(86400,retry));
            }
            [defaults setInteger:MIN(6,failures+1) forKey:QBUpdateFailures];
            [defaults setDouble:NSDate.date.timeIntervalSince1970+delay forKey:QBUpdateRetry];
            QBAvailableUpdate=nil;
            QBUpdateETag=nil;
            QBUpdateMessage=response.statusCode==429||response.statusCode==403?@"Update service is limiting requests. Check GitHub Releases or try again later.":
                response.statusCode==404?@"This update feed is unavailable. Check GitHub Releases.":
                response.statusCode==200?@"The update response could not be verified. Check GitHub Releases.":
                @"Could not reach the update service. Check your connection or open GitHub Releases.";
        }
        QBUpdateBusy=NO;
        if(!manual&&candidate.count)QBMaybeShowUpdateNotice();
        if(done)done();
    };
    QBUpdateGet(endpoint,QBUpdateETag,QBUpdateMetadataLimit,^(NSHTTPURLResponse *response, NSData *bytes){
        NSDictionary *candidate=nil;
        if(bytes&&response.statusCode==304)candidate=QBAvailableUpdate;
        else if(bytes&&response.statusCode==200&&bytes.length)
            candidate=QBUpdateCandidateForBuild([NSJSONSerialization JSONObjectWithData:bytes options:0 error:NULL],@BLOCKTOK_VERSION,BLOCKTOK_PREVIEW_BUILD);
        if(BLOCKTOK_PREVIEW_BUILD>0&&!candidate.count){
            QBUpdateGet(QBGitHubPreviewEndpoint,nil,256*1024,^(NSHTTPURLResponse *mirror,NSData *body){
                NSDictionary *fallback=nil;
                if(mirror.statusCode==200&&body.length)
                    fallback=QBPreviewCandidateFromGitHub([NSJSONSerialization JSONObjectWithData:body options:0 error:NULL],@BLOCKTOK_VERSION,BLOCKTOK_PREVIEW_BUILD);
                if(fallback)finish(mirror,fallback,NO);
                else finish(candidate?response:mirror,candidate,YES);
            });
            return;
        }
        finish(response,candidate,YES);
    });
}

static NSArray<NSURL *> *QBStoreVerifiedUpdate(NSData *binary, NSData *manifest, NSString *version) {
    NSURL *cache=[NSFileManager.defaultManager URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask].firstObject;
    NSString *folder=[NSString stringWithFormat:@"BlockTokUpdates/%@/%@",version,NSUUID.UUID.UUIDString];
    NSURL *directory=[cache URLByAppendingPathComponent:folder isDirectory:YES];
    NSFileManager *files=NSFileManager.defaultManager;
    if(!directory||![files createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:nil error:NULL])return nil;
    NSURL *dylib=[directory URLByAppendingPathComponent:QBUpdateBinary];
    NSURL *checksum=[directory URLByAppendingPathComponent:QBUpdateChecksum];
    if([binary writeToURL:dylib options:NSDataWritingAtomic error:NULL]&&
       [manifest writeToURL:checksum options:NSDataWritingAtomic error:NULL])return @[dylib,checksum];
    [files removeItemAtURL:directory error:NULL];
    return nil;
}

static void QBUpdateDownload(void (^done)(void)) {
    if(QBUpdateBusy||!QBAvailableUpdate.count||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    NSDictionary *release=QBAvailableUpdate;
    NSDictionary *checksum=release[QBUpdateChecksum], *dylib=release[QBUpdateBinary];
    QBUpdateBusy=YES;
    QBUpdateMessage=@"Retrieving update…";
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,QBUpdateMessage);
    void (^finish)(NSArray<NSURL *> *)=^(NSArray<NSURL *> *files){
        QBUpdateBusy=NO;
        if(files)QBVerifiedUpdateFiles=files;
        QBUpdateMessage=files?[NSString stringWithFormat:@"BlockTok %@ verified and ready to export.",release[@"version"]]:
            @"Could not verify or save the update.";
        if(done)done();
    };
    NSUInteger checksumSize=[checksum[@"size"] unsignedIntegerValue];
    NSUInteger binarySize=[dylib[@"size"] unsignedIntegerValue];
    QBUpdateGet(checksum[@"url"],nil,checksumSize,^(NSHTTPURLResponse *response, NSData *manifest){
        if(response.statusCode!=200||manifest.length!=checksumSize){finish(nil);return;}
        NSString *pinnedHash=release[@"sha256"];
        if(pinnedHash){
            NSString *line=[[NSString alloc] initWithData:manifest encoding:NSASCIIStringEncoding];
            if(![line.lowercaseString hasPrefix:pinnedHash]){finish(nil);return;}
        }
        QBUpdateGet(dylib[@"url"],nil,binarySize,^(NSHTTPURLResponse *asset, NSData *binary){
            if(asset.statusCode!=200||binary.length!=binarySize||!QBUpdateChecksumMatches(binary,manifest)){
                finish(nil);
                return;
            }
            finish(QBStoreVerifiedUpdate(binary,manifest,release[@"version"]));
        });
    });
}

static void QBInstallUpdateObserver(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note){QBUpdateCheck(NO,nil);}];
    QBUpdateCheck(NO,nil);
}

static BOOL QBUpdateCanPresent(UIWindow *window, UIViewController *presenter, UIView *root) {
    return UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&window.isKeyWindow&&
        presenter&&QBPresenter(window)==presenter&&presenter.viewIfLoaded.window==window&&
        root.window==window&&QBVisible(root)&&!presenter.isBeingDismissed;
}

static void QBShowUpdates(UIWindow *window, UIViewController *presenter, UIView *root) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if(!QBUpdateCanPresent(window,presenter,root))return;
        NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
        BOOL automatic=QBUpdateNoticesEnabled(defaults);
        NSString *installed=BLOCKTOK_PREVIEW_BUILD>0?[NSString stringWithFormat:@"%s-preview.%u",BLOCKTOK_VERSION,(unsigned)BLOCKTOK_PREVIEW_BUILD]:@BLOCKTOK_VERSION;
        NSString *message=[NSString stringWithFormat:@"Installed BlockTok %@\nForeground checks: %@%@%@",
            installed,automatic?@"On":@"Off",QBUpdateMessage?@"\n":@"",QBUpdateMessage?:@""];
        UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"BlockTok updates"
            message:message preferredStyle:UIAlertControllerStyleAlert];
        void (^refresh)(void)=^{QBShowUpdates(window,presenter,root);};
        UIAlertAction *check=[UIAlertAction actionWithTitle:@"Check for updates" style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action){QBUpdateCheck(YES,refresh);}];
        check.enabled=!QBUpdateBusy;
        [menu addAction:check];
        [menu addAction:[UIAlertAction actionWithTitle:automatic?@"Turn off foreground checks":@"Turn on foreground checks"
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){
                [defaults setBool:!automatic forKey:QBUpdateOptIn];
                if(!automatic)QBUpdateCheck(NO,nil);
                refresh();
            }]];
        [menu addAction:[UIAlertAction actionWithTitle:@"Open GitHub Releases" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){
            NSURL *releases=[NSURL URLWithString:QBUpdateReleaseRoot];
            [UIApplication.sharedApplication openURL:releases options:@{} completionHandler:nil];
        }]];
        if(QBAvailableUpdate.count&&!QBUpdateBusy){
            NSString *title=[NSString stringWithFormat:@"Download BlockTok %@",QBAvailableUpdate[@"version"]];
            [menu addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault
                handler:^(__unused UIAlertAction *action){QBUpdateDownload(refresh);}]];
        }
        if(QBVerifiedUpdateFiles.count){
            NSArray *files=QBVerifiedUpdateFiles;
            [menu addAction:[UIAlertAction actionWithTitle:@"Export verified files" style:UIAlertActionStyleDefault
                handler:^(__unused UIAlertAction *action){
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                        if(!QBUpdateCanPresent(window,presenter,root))return;
                        UIActivityViewController *share=[[UIActivityViewController alloc] initWithActivityItems:files applicationActivities:nil];
                        share.popoverPresentationController.sourceView=root;
                        share.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(root.bounds),CGRectGetMidY(root.bounds),1,1);
                        objc_setAssociatedObject(share,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                        [presenter presentViewController:share animated:YES completion:nil];
                    });
                }]];
        }
        [menu addAction:[UIAlertAction actionWithTitle:@"Official signing instructions" style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action){
                NSURL *guide=[NSURL URLWithString:@"https://github.com/itschase/BlockTok#install-with-sideloadly"];
                [UIApplication.sharedApplication openURL:guide options:@{} completionHandler:nil];
            }]];
        [menu addAction:[UIAlertAction actionWithTitle:@"Done" style:UIAlertActionStyleCancel handler:nil]];
        objc_setAssociatedObject(menu,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [presenter presentViewController:menu animated:YES completion:nil];
    });
}

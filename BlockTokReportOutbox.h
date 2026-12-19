
#ifndef BLOCKTOK_REPORT_OUTBOX_H
#define BLOCKTOK_REPORT_OUTBOX_H

// Queue only report-schema rows, never the local trace or its private fields.
static NSMutableArray<NSMutableDictionary *> *QBOutbox;
static NSMutableDictionary *QBOutboxCurrent;
static NSMutableArray<NSArray *> *QBOutboxStaged;
static BOOL QBOutboxLoaded,QBOutboxCheckpointQueued,QBOutboxDirty;
static CFTimeInterval QBOutboxNextWake;
enum { QBOutboxMaxSessions=8, QBOutboxMaxRows=4200, QBOutboxMaxBytes=20*1024*1024 };

static NSURL *QBOutboxURL(void) {
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
        inDomains:NSUserDomainMask].firstObject;
    return [support URLByAppendingPathComponent:@"BlockTokDiagnosticsOutbox-v1.json" isDirectory:NO];
}
static NSString *QBOutboxBuild(void) {
    return [NSString stringWithFormat:@"%@:%lu",@BLOCKTOK_VERSION,(unsigned long)BLOCKTOK_PREVIEW_BUILD];
}
static BOOL QBOutboxSave(void) {
    if(!QBOutboxDirty)return YES;
    NSURL *path=QBOutboxURL();
    if(!path)return NO;
    if(!QBOutbox.count){
        if([NSFileManager.defaultManager fileExistsAtPath:path.path]&&
           ![NSFileManager.defaultManager removeItemAtURL:path error:NULL])return NO;
        QBOutboxDirty=NO;return YES;
    }
    NSData *data=[NSJSONSerialization dataWithJSONObject:QBOutbox options:0 error:NULL];
    if(!data.length||data.length>QBOutboxMaxBytes||
       ![NSFileManager.defaultManager createDirectoryAtURL:path.URLByDeletingLastPathComponent
          withIntermediateDirectories:YES attributes:nil error:NULL]||
       ![data writeToURL:path options:NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:NULL])return NO;
    [path setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:NULL];
    QBOutboxDirty=NO;return YES;
}
static void QBOutboxLoad(void) {
    if(QBOutboxLoaded)return;
    QBOutboxLoaded=YES;
    QBOutbox=[NSMutableArray array];
    NSURL *path=QBOutboxURL();
    NSDictionary *attributes=path?[NSFileManager.defaultManager attributesOfItemAtPath:path.path error:NULL]:nil;
    unsigned long long size=[attributes fileSize];
    NSData *data=(size>0&&size<=QBOutboxMaxBytes)?[NSData dataWithContentsOfURL:path]:nil;
    id saved=data?[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:NULL]:nil;
    if([saved isKindOfClass:NSArray.class]){
        for(id item in saved){
            if(![item isKindOfClass:NSMutableDictionary.class]||![item[@"build"] isEqual:QBOutboxBuild()]||
               ![item[@"rows"] isKindOfClass:NSMutableArray.class]||![item[@"rows"] count]||
               [item[@"rows"] count]>QBOutboxMaxRows||![item[@"token"] isKindOfClass:NSString.class]||
               ![[NSUUID alloc] initWithUUIDString:item[@"token"]]||![item[@"seq"] isKindOfClass:NSNumber.class]||
               [item[@"seq"] unsignedIntegerValue]<1||![item[@"created"] isKindOfClass:NSNumber.class]||
               (NSDate.date.timeIntervalSince1970-[item[@"created"] doubleValue]>7*86400))continue;
            if(QBOutbox.count>=QBOutboxMaxSessions-1)break;
            [QBOutbox addObject:item];
        }
    }
    if(size&&(![saved isKindOfClass:NSArray.class]||[saved count]!=QBOutbox.count))QBOutboxDirty=YES;
}
static void QBOutboxErase(void) {
    // Opt-out or an explicit clear cancels future delivery, including replay.
    QBReportRevision++;
    QBOutboxLoaded=YES;
    QBOutbox=[NSMutableArray array];QBOutboxCurrent=nil;QBOutboxStaged=nil;
    QBOutboxDirty=YES;QBOutboxNextWake=0;
    QBSessionPendingBatch=nil;QBSessionLastRejectedReport=nil;QBSessionLastUploadStatus=nil;
    QBSessionReportNextAt=0;QBSessionReportLastAttemptAt=0;QBSessionReportRetryAfterAt=0;
    QBQuickAppendRequested=NO;
    [QBSessionReportTask cancel];
    QBOutboxSave();
}
static void QBResetDiagnosticBuffers(void) {
    QBOutboxErase();
    [QBFlagRows removeAllObjects];[QBFlagScreenRows removeAllObjects];[QBFlagEvidence removeAllObjects];
    [QBImportantReportRows removeAllObjects];
    QBManualFlagTimeline=nil;[QBManualAcknowledged removeAllObjects];QBManualPendingBatch=nil;
    QBReportSkipped=0;QBReportCoalesced=0;
    if(QBMayAutoReport())QBUpdateSessionReporting();
}
static void QBOutboxNewSession(void) {
    if(QBOutboxCurrent)return;
    QBOutboxCurrent=[@{@"build":QBOutboxBuild(),@"token":NSUUID.UUID.UUIDString.lowercaseString,
        @"created":@(NSDate.date.timeIntervalSince1970),@"seq":@1,@"rows":[NSMutableArray array],
        @"githubInlineV1":@(QBGitHubInlineEnabled()),
        @"tiktok":[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"",
        @"ios":UIDevice.currentDevice.systemVersion?:@""} mutableCopy];
    [QBOutbox addObject:QBOutboxCurrent];QBOutboxDirty=YES;
    QBSessionReportNextAt=CACurrentMediaTime()+QBSessionFirstUploadSeconds;
    QBTraceRecordAt(@"Interruption",@"Became active | Type: foreground | Diag: Became active",nil,0,nil,CACurrentMediaTime());
}
static void QBOutboxCheckpoint(void) {
    if(QBOutboxStaged.count&&QBOutboxCurrent&&QBAutoReportEnabled()&&QBDeepDiagnostics()){
        NSDictionary *packet=QBRedactedReportWithSources(QBOutboxStaged,@[],@BLOCKTOK_VERSION,
            QBOutboxCurrent[@"tiktok"],QBOutboxCurrent[@"ios"],nil,nil,NULL);
        NSMutableArray *rows=QBOutboxCurrent[@"rows"];
        NSArray *events=packet[@"events"];
        NSUInteger space=rows.count<QBOutboxMaxRows?QBOutboxMaxRows-rows.count:0;
        NSUInteger take=MIN(space,events.count);
        if(take)[rows addObjectsFromArray:[events subarrayWithRange:NSMakeRange(0,take)]];
        NSUInteger lost=events.count-take+[packet[@"counts"][@"trimmed"] unsignedIntegerValue]+
            [packet[@"counts"][@"skipped"] unsignedIntegerValue];
        if(lost)QBOutboxCurrent[@"lost"]=@(MIN(1000000,[QBOutboxCurrent[@"lost"] unsignedIntegerValue]+lost));
        QBOutboxDirty=YES;
    }
    [QBOutboxStaged removeAllObjects];
    if(!QBOutboxSave())QBSessionLastUploadStatus=@"Could not save the diagnostic queue on this device.";
}
static void QBOutboxStartPublicSession(CFTimeInterval next) {
    if(!QBOutboxCurrent||[QBOutboxCurrent[@"githubInlineV1"] isEqual:@YES])return;
    if(![QBOutboxCurrent[@"rows"] count])[QBOutbox removeObjectIdenticalTo:QBOutboxCurrent];
    QBOutboxCurrent=nil;
    QBOutboxNewSession();
    if(next>0)QBSessionReportNextAt=next;
}
static void QBStageAutomaticDiagnosticRow(NSArray *row, CFTimeInterval now) {
    if(!QBOutboxCurrent||QBAutoReportShareFrom<=0||now<QBAutoReportShareFrom||
       !QBMayAutoReport()||([row[1] isEqual:@"BlockTok network"]&&
          [row[2] containsString:@"Diag: Diagnostic upload request"]))return;
    if(!QBOutboxStaged)QBOutboxStaged=[NSMutableArray array];
    [QBOutboxStaged addObject:row];
    if(QBOutboxStaged.count>=28)QBOutboxCheckpoint();
    if(QBOutboxCheckpointQueued)return;
    QBOutboxCheckpointQueued=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        QBOutboxCheckpointQueued=NO;
        if(!QBAutoReportEnabled()||!QBDeepDiagnostics())return;
        QBOutboxCheckpoint();
        QBUpdateSessionReporting();
    });
}
static NSMutableDictionary *QBOutboxDue(CFTimeInterval now) {
    if(QBSessionReportBusy||now<QBSessionReportRetryAfterAt)return nil;
    BOOL opened=[QBOutboxCurrent[@"seq"] unsignedIntegerValue]>1;
    if([QBOutboxCurrent[@"rows"] count]&&([QBOutboxCurrent[@"drain"] unsignedIntegerValue]||
       QBSessionStartFlush(now,QBSessionReportNextAt,QBSessionReportLastAttemptAt,opened,
           QBQuickAppendRequested,[QBOutboxCurrent[@"rows"] count])))return QBOutboxCurrent;
    // Give a newly opened session its own first issue before replaying a backlog.
    if(QBOutboxCurrent&&now<QBSessionReportNextAt&&!opened)return nil;
    for(NSMutableDictionary *session in QBOutbox)
        if(session!=QBOutboxCurrent&&[session[@"rows"] count])return session;
    return nil;
}
static NSDictionary *QBOutboxBatch(NSMutableDictionary *session) {
    NSArray *rows=session[@"rows"];
    if(!rows.count)return nil;
    if(![session[@"drain"] unsignedIntegerValue])session[@"drain"]=@(rows.count);
    NSDictionary *report=nil;
    NSData *body=nil;
    if([session[@"body"] isKindOfClass:NSString.class]){
        body=[[NSData alloc] initWithBase64EncodedString:session[@"body"] options:0];
        report=body.length&&body.length<=147456?[NSJSONSerialization JSONObjectWithData:body options:0 error:NULL]:nil;
        if(![report isKindOfClass:NSDictionary.class]||![report[@"blocktok"] isEqual:@BLOCKTOK_VERSION]||
           ![report[@"events"] isKindOfClass:NSArray.class]||![session[@"prefix"] unsignedIntegerValue]||
           [session[@"prefix"] unsignedIntegerValue]>rows.count)return nil;
    }else{
        NSUInteger n=MIN(MIN(rows.count,[session[@"drain"] unsignedIntegerValue]),600);
        NSUInteger lost=[session[@"lost"] unsignedIntegerValue];
        while(n>0){
            report=@{@"schema":@3,@"blocktok":@BLOCKTOK_VERSION,@"tiktok":session[@"tiktok"]?:@"",
                @"ios":session[@"ios"]?:@"",@"events":[rows subarrayWithRange:NSMakeRange(0,n)],
                @"counts":@{@"skipped":@(MIN(1000000,lost)),@"trimmed":@0,@"coalesced":@0}};
            body=[NSJSONSerialization dataWithJSONObject:report options:0 error:NULL];
            if(body.length&&body.length<=143360)break;
            n/=2;
        }
        if(!n)return nil;
        session[@"prefix"]=@(n);
        session[@"countedLoss"]=@(lost);
        session[@"body"]=[body base64EncodedStringWithOptions:0];
    }
    NSDictionary *packed=QBMakePublicationBatch(report,@[],session[@"token"],[session[@"seq"] unsignedIntegerValue]);
    if(!packed)return nil;
    NSMutableDictionary *batch=[packed mutableCopy];
    // JSON serialization key order need not survive process relaunch.
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(body.bytes,(CC_LONG)body.length,digest);
    NSMutableString *hex=[NSMutableString string];
    for(NSUInteger i=0;i<CC_SHA256_DIGEST_LENGTH;i++)[hex appendFormat:@"%02x",(unsigned int)digest[i]];
    batch[@"body"]=body;batch[@"digest"]=hex;batch[@"repaired"]=session[@"repaired"]?:@NO;
    batch[@"githubInlineV1"]=session[@"githubInlineV1"]?:@NO;
    QBOutboxDirty=YES;
    return QBOutboxSave()?batch:nil;
}
static void QBOutboxAcknowledge(NSMutableDictionary *session, NSNumber *issue) {
    if(issue)session[@"issue"]=issue;
    NSUInteger n=[session[@"prefix"] unsignedIntegerValue];
    [session[@"rows"] removeObjectsInRange:NSMakeRange(0,n)];
    NSUInteger remaining=[session[@"drain"] unsignedIntegerValue];
    session[@"drain"]=@(remaining>n?remaining-n:0);
    session[@"seq"]=@([session[@"seq"] unsignedIntegerValue]+1);
    NSUInteger lost=[session[@"lost"] unsignedIntegerValue],counted=[session[@"countedLoss"] unsignedIntegerValue];
    session[@"lost"]=@(lost>counted?lost-counted:0);
    [session removeObjectsForKeys:@[@"body",@"prefix",@"repaired",@"countedLoss"]];
}
static BOOL QBSessionUploadDenied(NSHTTPURLResponse *response, NSData *data) {
    if(response.statusCode!=403||!data.length)return NO;
    id result=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    return [result isKindOfClass:NSDictionary.class]&&[@"automatic_logging_disabled" isEqual:result[@"error"]];
}
static void QBFlushSessionReport(BOOL handoff) {
    if(!QBMayAutoReport())return;
    if(handoff)QBOutboxCheckpoint();
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    if(QBOutboxStaged.count)QBOutboxCheckpoint();
    CFTimeInterval now=CACurrentMediaTime();
    NSMutableDictionary *session=QBOutboxDue(now);
    if(!session)return;
    NSDictionary *batch=QBOutboxBatch(session);
    if(!batch){
        QBSessionReportRetryAfterAt=now+QBSessionIncidentUploadSeconds;
        QBSessionLastUploadStatus=@"Could not prepare a saved diagnostic batch.";
        return;
    }
    if(session==QBOutboxCurrent){
        QBSessionReportNextAt=now+QBSessionUploadIntervalSeconds;
        QBSessionReportLastAttemptAt=now;QBQuickAppendRequested=NO;
    }
    QBSessionReportBusy=YES;QBSessionPendingBatch=batch;
    NSUInteger revision=QBReportRevision;
    QBStartDiagnosticUpload();
    QBSessionReportTask=QBMakePublicationTask(batch,YES,^(NSHTTPURLResponse *response,NSData *data){
        QBSessionReportTask=nil;QBSessionReportBusy=NO;QBSessionPendingBatch=nil;
        BOOL current=revision==QBReportRevision&&QBAutoReportEnabled()&&QBDeepDiagnostics()&&[QBOutbox containsObject:session];
        NSDictionary *receipt=current?QBDiagnosticReceipt(batch,response.statusCode,data):nil;
        NSNumber *issue=receipt[@"issue"];
        BOOL received=receipt&&(!issue||!session[@"issue"]||[issue isEqual:session[@"issue"]]);
        CFTimeInterval time=CACurrentMediaTime();
        if(current&&received){
            QBOutboxAcknowledge(session,issue);
            if(session!=QBOutboxCurrent&&![session[@"rows"] count])[QBOutbox removeObjectIdenticalTo:session];
            QBSessionReportRetryAfterAt=0;QBOutboxNextWake=time+1;
            QBSessionLastUploadStatus=issue?[NSString stringWithFormat:@"Last upload posted in GitHub issue #%ld.",(long)issue.integerValue]:
                @"Last automatic upload received. GitHub posting is queued separately.";
        }else if(current){
            NSDictionary *rejection=QBInvalidPublication(response,data);
            NSDictionary *repair=QBRepairPublication(batch,rejection);
            if(rejection)QBSessionLastRejectedReport=batch[@"body"];
            if(repair){
                session[@"body"]=[repair[@"body"] base64EncodedStringWithOptions:0];
                session[@"repaired"]=@YES;
            }else if(rejection){
                NSUInteger n=[session[@"prefix"] unsignedIntegerValue];
                [session[@"rows"] removeObjectsInRange:NSMakeRange(0,n)];
                NSUInteger remaining=[session[@"drain"] unsignedIntegerValue];
                session[@"drain"]=@(remaining>n?remaining-n:0);
                session[@"lost"]=@(MIN(1000000,[session[@"lost"] unsignedIntegerValue]+n));
                [session removeObjectsForKeys:@[@"body",@"prefix",@"repaired",@"countedLoss"]];
            }
            QBSessionLastUploadStatus=rejection&&!repair?@"The receiver rejected a batch. Copy the last rejected upload in Settings.":
                @"Last automatic upload was not confirmed. The redacted batch remains saved.";
            QBSessionReportRetryAfterAt=time+MAX(repair?5:QBSessionIncidentUploadSeconds,QBPublicationRetry(response));
        }
        if(current){
            QBOutboxDirty=YES;
            if(!QBOutboxSave())QBSessionReportRetryAfterAt=time+QBSessionIncidentUploadSeconds;
            [NSNotificationCenter.defaultCenter postNotificationName:@"BlockTok.SettingsPolicyChanged" object:nil];
        }
        QBFinishDiagnosticUpload(received);
        if(current&&QBSessionUploadDenied(response,data))QBInvalidateUploadGrant();
        else QBUpdateSessionReporting();
    });
    [QBSessionReportTask resume];
}
static void QBUpdateSessionReporting(void) {
    [QBSessionReportTimer invalidate];QBSessionReportTimer=nil;
    if(!QBAutoReportEnabled()||!QBDeepDiagnostics()){
        NSURL *path=QBOutboxURL();
        if(QBOutbox.count||QBOutboxStaged.count||QBSessionReportTask||
           (path&&[NSFileManager.defaultManager fileExistsAtPath:path.path]))QBOutboxErase();
        QBAutoReportShareFrom=0;QBAutoReportLastGrantUntil=0;return;
    }
    QBOutboxCheckpoint();
    if(!QBMayAutoReport()){
        QBAutoReportShareFrom=0;QBAutoReportLastGrantUntil=0;
        [QBSessionReportTask cancel];return;
    }
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    CFTimeInterval now=CACurrentMediaTime();
    QBOutboxLoad();
    if(QBAutoReportShareFrom<=0||QBAutoReportLastGrantUntil<=now)QBAutoReportShareFrom=now;
    QBAutoReportLastGrantUntil=QBPolicyGrantUntil;
    QBOutboxNewSession();
    CFTimeInterval due=QBSessionReportNextAt;
    if(![QBOutboxCurrent[@"rows"] count]&&due<=now)due=now+QBSessionUploadIntervalSeconds;
    BOOL backlog=NO;
    for(NSDictionary *session in QBOutbox){
        if(session!=QBOutboxCurrent&&[session[@"rows"] count]){backlog=YES;break;}
    }
    if(QBOutboxDue(now)||(backlog&&[QBOutboxCurrent[@"seq"] unsignedIntegerValue]>1))due=now;
    else if([QBOutboxCurrent[@"seq"] unsignedIntegerValue]>1&&
            (QBQuickAppendRequested||[QBOutboxCurrent[@"rows"] count]>=QBSessionEarlyUploadRows))
        due=MIN(due,QBSessionReportLastAttemptAt+QBSessionIncidentUploadSeconds);
    CFTimeInterval wait=MAX(QBSessionReportBusy?1.0:0.05,
        MAX(MAX(due,QBSessionReportRetryAfterAt),QBOutboxNextWake)-now);
    wait=MAX(0.01,MIN(wait,QBPolicyGrantUntil-now));
    QBSessionReportTimer=[NSTimer timerWithTimeInterval:wait repeats:NO block:^(__unused NSTimer *timer){
        QBFlushSessionReport(NO);
        QBUpdateSessionReporting();
    }];
    [NSRunLoop.mainRunLoop addTimer:QBSessionReportTimer forMode:NSRunLoopCommonModes];
}
static BOOL QBQuickAppendSessionReport(void) {
    if(!QBMayAutoReport())return NO;
    QBQuickAppendRequested=YES;
    QBFlushSessionReport(NO);
    QBUpdateSessionReporting();
    return YES;
}
#endif

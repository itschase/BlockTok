#!/usr/bin/env python3
"""Exercise BlockTok's actual identity and reply checks, without UIKit or a network."""

from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SOURCE = (ROOT / "BlockTok.m").read_text(encoding="utf-8")
REPORTS = (ROOT / "BlockTokReports.h").read_text(encoding="utf-8")
RECEIPT = (ROOT / "BlockTokDiagnosticReceipt.h").read_text(encoding="utf-8")
STRUCTURE = (ROOT / "BlockTokStructure.h").read_text(encoding="utf-8")
OUTBOX = (ROOT / "BlockTokReportOutbox.h").read_text(encoding="utf-8")


def between(start, stop, source=SOURCE):
    first = source.index(start)
    return source[first:source.index(stop, first)]


# Compile the actual decision functions, rather than a rewritten model of them.
# Deliberately exclude UIKit, method hooks and the request itself.
FUNCTIONS = (
    between("static id QBGet(", "static NSString *QBNorm(")
    + between("static NSString *QBNorm(", "static BOOL QBVisible(")
    + between("static NSString *QBPostID(", "static char QBCellModelKey;")
    + between("static BOOL QBHasBooleanGetter(", "static BOOL QBHasFeedDislike(")
    + between("static BOOL QBFeedbackMayUsePost(", "// This documented-in-binary")
    + between("static BOOL QBModelsMatch(", "static BOOL QBCenter(")
    + between("static NSString *QBConsistentID(", "static const char *QBType(")
    + between("static const char *QBType(", "static QBFollowState QBFeedFollowState(")
    + between("static NSString *QBLivePositiveInteger(", "static char QBLiveAppearanceKey;")
    + between("static NSString *const QBLiveShoppingPreferenceKey", "static NSString *const QBUnifiedShopPreferenceKey")
    + between("static NSString *const QBUnifiedShopPreferenceKey", "static BOOL QBLiveShoppingConfigured(")
    + between("static BOOL QBHasFeedShopAttempt(", "static BOOL QBConfirmedRepeatMayPage(")
    + between("static BOOL QBConfirmedRepeatMayPage(", "// Session-scoped:")
    + between("static BOOL QBExplicitStatus(", "static BOOL QBSubmitBlock(")
    + between("static NSString *QBDecimalID(", "static void QBSetLiveCheck(")
    + between("static NSNumber *QBStructureAttachmentFlag(", "static NSString *QBStructureClass(", STRUCTURE)
    + REPORTS.split("#import <CommonCrypto/CommonDigest.h>", 1)[0]
    + between("static NSDictionary *QBMakePublicationBatch(", "static NSURLSessionDataTask *QBMakePublicationTask(", REPORTS).replace('#import "BlockTokDiagnosticReceipt.h"', RECEIPT)
    + "static BOOL QBOutboxDirty; static BOOL QBOutboxSave(void) { return QBOutboxDirty; }\n"
    + between("static NSDictionary *QBOutboxBatch(", "static BOOL QBSessionUploadDenied(", OUTBOX)
    + between("static BOOL QBSeriesPlaybackMayMatch(", "static BOOL QBNativeDramaAnchor(")
    + between("static BOOL QBFeedbackRoomMatches(", "static NSDictionary *QBForYouFeedbackRoom(")
    + between("static BOOL QBLiveRoomNativeCommerce(", "static UITableViewCell *QBCenteredForYouCell(")
)

CASES = r"""
@interface AWEAwemeModel : NSObject
@property(nonatomic,copy) NSString *awemeId;
@property(nonatomic,copy) NSDictionary *author;
@property(nonatomic,copy) NSArray *imagePostInfo;
@property(nonatomic,copy) NSArray *commerceAnchors;
@property(nonatomic) BOOL isAd;
@property(nonatomic) BOOL isLive;
@property(nonatomic) BOOL isLiveRoom;
@end
@implementation AWEAwemeModel
@end

@interface LiveNumericFixture : NSObject
@property(nonatomic) unsigned long long roomID;
@property(nonatomic) int rank;
@property(nonatomic) long long followStatus;
@property(nonatomic) BOOL following;
@end
@implementation LiveNumericFixture
@end

static unsigned checks;
static void check(BOOL condition, const char *name) {
    if (!condition) { fprintf(stderr, "Failure: %s\n", name); exit(1); }
    ++checks;
}

static NSHTTPURLResponse *fixtureResponse(NSInteger status, NSDictionary *headers) {
    return [[NSHTTPURLResponse alloc] initWithURL:[NSURL URLWithString:@"https://receipt.example.invalid/"]
        statusCode:status HTTPVersion:@"HTTP/1.1" headerFields:headers];
}

static NSData *fixtureJSON(id value) {
    return [NSJSONSerialization dataWithJSONObject:value options:0 error:NULL];
}

static void checkOutboxReplay(void) {
    NSString *originalToken=@"62c72505-75aa-48c1-9978-0972a07c8177";
    NSMutableArray *rows=[NSMutableArray array];
    for(NSUInteger i=0;i<1001;i++)[rows addObject:@[@(i),@"feedback",@"observed",@1,@[],@0,NSNull.null]];
    NSMutableDictionary *previous=[@{@"seq":@1,@"token":originalToken,@"rows":rows,
      @"tiktok":@"48.1.0",@"ios":@"27.2.1",@"lost":@0} mutableCopy];
    NSDictionary *first=QBOutboxBatch(previous);
    check([first[@"rows"] unsignedIntegerValue]==600&&[previous[@"rows"] count]==1001,
      "persist original prefix without acknowledging it");
    NSData *saved=fixtureJSON(previous);
    NSMutableDictionary *restored=[NSJSONSerialization JSONObjectWithData:saved options:NSJSONReadingMutableContainers error:NULL];
    NSDictionary *retry=QBOutboxBatch(restored);
    check([first[@"body"] isEqual:retry[@"body"]]&&[first[@"digest"] isEqual:retry[@"digest"]]&&
          [retry[@"submission"] isEqual:originalToken]&&[retry[@"sequence"] isEqual:@1],
          "relaunch keeps exact bytes and idempotency identity");
    QBOutboxAcknowledge(restored,@124);
    NSDictionary *tail=QBOutboxBatch(restored);
    check([tail[@"rows"] isEqual:@401]&&[tail[@"sequence"] isEqual:@2]&&
          [tail[@"submission"] isEqual:originalToken]&&[restored[@"issue"] isEqual:@124],
          "receipt drains only the matching prefix and keeps its issue");
    QBOutboxAcknowledge(restored,nil);
    check([restored[@"rows"] count]==0&&[restored[@"seq"] isEqual:@3]&&[restored[@"issue"] isEqual:@124],
          "stored-only acknowledgement drains the next prefix without inventing or clearing an issue");
    NSMutableDictionary *fresh=[@{@"seq":@1,@"token":@"e6a591e3-678b-4a75-83db-567f57ae6066",
      @"rows":[[rows subarrayWithRange:NSMakeRange(0,1)] mutableCopy],@"tiktok":@"48.1.0",@"ios":@"27.2.1"} mutableCopy];
    NSDictionary *newBatch=QBOutboxBatch(fresh);
    check([newBatch[@"sequence"] isEqual:@1]&&![newBatch[@"submission"] isEqual:originalToken]&&!fresh[@"issue"],
          "new foreground launch starts a separate issue");
}
static void checkPublicFlagProjection(void) {
    checkOutboxReplay();
    AWEAwemeModel *post=[AWEAwemeModel new];
    post.awemeId=@"video-1";
    post.author=@{@"userID":@"20",@"secUid":@"creator-sec",@"uniqueID":@"fixture.creator"};
    check(QBPostIsRegularVideo(post),"ordinary native content uses post feedback");
    post.commerceAnchors=@[@"native product anchor fixture"];
    check(QBPostIsRegularVideo(post),"organic Shop posts use the same post feedback");
    post.imagePostInfo=@[@"first image fixture",@"second image fixture"];
    check(QBPostIsRegularVideo(post),"organic photo carousels use the same post feedback");
    post.isLiveRoom=YES;
    check(!QBPostIsRegularVideo(post),"LIVE must never fall through to generic post feedback");
    post.isLiveRoom=NO;
    post.isAd=YES;
    check(!QBPostIsRegularVideo(post),"paid posts cannot use the organic direct fallback");
    NSDictionary *liveSubject=@{@"room":@"1",@"owner":@"20"};
    check(QBFeedbackRoomMatches(liveSubject,@{@"room":@"1",@"owner":@"20"}),
          "stream feedback can use matching typed native room and owner IDs without a handle");
    check(!QBFeedbackRoomMatches(liveSubject,@{@"room":@"1",@"owner":@"99"})&&
          !QBFeedbackRoomMatches(liveSubject,@{@"room":@"2",@"owner":@"20"})&&
          !QBFeedbackRoomMatches(liveSubject,@{@"room":@"1"}),
          "a different room or creator or missing evidence cannot receive feedback");
    check(QBSeriesPlaybackMayMatch(YES,YES,YES,YES),"typed visible Series playback with matching post and creator is proof");
    check(!QBSeriesPlaybackMayMatch(NO,YES,YES,YES)&&!QBSeriesPlaybackMayMatch(YES,NO,YES,YES)&&
          !QBSeriesPlaybackMayMatch(YES,YES,NO,YES)&&!QBSeriesPlaybackMayMatch(YES,YES,YES,NO),
          "ordinary, offscreen, recycled, or wrong-creator Series evidence does not match");
    check(QBFeedbackMayUsePost(NO,NO), "ordinary feedback route unchanged");
    check(QBFeedbackMayUsePost(YES,YES), "LIVE badge cannot override a verified recorded cell");
    check(!QBFeedbackMayUsePost(YES,NO), "ambiguous LIVE-marked item cannot use post transport");
    check(QBLiveRoomNativeCommerce(YES,NO,NO), "native Shop room metadata can lead the card");
    check(QBLiveRoomNativeCommerce(NO,YES,YES), "goods plus commerce info qualify");
    check(!QBLiveRoomNativeCommerce(NO,YES,NO)&&!QBLiveRoomNativeCommerce(NO,NO,YES),
          "one incomplete room flag cannot qualify");
    check(QBPreviewCommerceMayBlock(YES,YES,YES,NO,@"room", @"host", @"host"),"same-room typed preview may match");
    check(!QBPreviewCommerceMayBlock(YES,NO,YES,NO,@"room",@"host",@"host"),"generic LIVE preview is not auction proof");
    check(!QBPreviewCommerceMayBlock(YES,YES,YES,NO,@"room",@"guest",@"host"),"guest or wrong creator cannot inherit auction proof");
    check(!QBPreviewCommerceMayBlock(YES,YES,NO,NO,@"room",@"host",@"host"),"LIVE toggle stays authoritative");
    check(!QBPreviewCommerceMayBlock(YES,YES,YES,YES,@"room",@"host",@"host"),"known paid placements cannot inherit auction proof");
    check(!QBPreviewCommerceMayBlock(NO,YES,YES,NO,@"room",@"host",@"host"),"offscreen or ordinary post cannot inherit auction proof");
    NSDictionary *creator=QBDirectTarget(@{@"userID":@"4321",@"secUid":@"creator-A",@"uniqueID":@"artist.a"});
    NSOrderedSet *confirmed=[NSOrderedSet orderedSetWithObject:@[@"actor-A",@"4321"]];
    check(QBConfirmedRepeatMayPage(confirmed,@"actor-A",@"4321",@"next-post",@[@"actor-A",@"4321",@"first-post"]),
        "another post from a confirmed creator may advance");
    check(!QBConfirmedRepeatMayPage(confirmed,@"actor-A",@"4321",@"next-post",@[@"actor-A",@"4321",@"next-post"]),
        "no repeated advance from the same post");
    check(!QBConfirmedRepeatMayPage(confirmed,@"actor-B",@"4321",@"next-post",nil)&&
          !QBConfirmedRepeatMayPage(confirmed,@"actor-A",@"9876",@"next-post",nil)&&
          !QBConfirmedRepeatMayPage(confirmed,@"actor-A",@"4321",nil,nil),
        "account changes, unconfirmed attempts and unknown posts cannot advance");
    NSDictionary *same=QBDirectTarget(@{@"userID":@"4321",@"secUid":@"creator-A",@"uniqueID":@"artist.a"});
    NSDictionary *sameName=QBDirectTarget(@{@"userID":@"9876",@"secUid":@"creator-B",@"uniqueID":@"artist.a"});
    check(QBFlagMatches(@"visible-post-a",creator,@"visible-post-a",same),"Flag binds a repeated observation of the same item and creator");
    check(!QBFlagMatches(@"visible-post-a",creator,@"visible-post-b",same),"a rapid swipe to another post by the same creator invalidates Flag evidence");
    check(!QBFlagMatches(@"visible-post-a",creator,@"visible-post-a",sameName),"an identical handle does not rescue a changed creator identity");
    check(!QBFlagMatches(@"visible-post-a",creator,nil,nil)&&!QBFlagMatches(nil,nil,nil,nil),"missing or ambiguous item state never borrows the prior Flag subject");

    NSArray *localOnly=@[@"fixture.signed_in",@"Signed In Person",@"9301245608"];
    NSDictionary *handle=QBPublicField(@"artist.a",YES,24,localOnly);
    NSDictionary *caption=QBPublicField(@"The Blue Pottery Collection",NO,120,localOnly);
    NSDictionary *product=QBPublicField(@"Ceramic Bowl, Sea Blue",NO,80,localOnly);
    check([handle isEqual:@{@"status":@"visible",@"value":@"artist.a"}]&&
          [caption[@"value"] isEqual:@"The Blue Pottery Collection"]&&
          [product[@"value"] isEqual:@"Ceramic Bowl, Sea Blue"],"real public handle, caption, and product wording is kept");
    for(NSString *value in @[@"Ask user@example.invalid", @"Call me at 123-555-0101", @"MFA code is 62178",
                             @"Verification prompt", @"Private message from a friend", @"Bearer fixture",
                             @"Open example.invalid", @"<strong>Text</strong>", @"@somebody", @"Blue bowl\nNext row",
                             @"AbcdeABCDEABCDEabcdEFABCD", @"From FIXTURE SIGNED-IN", @"From Signed In Person"]){
        NSDictionary *field=QBPublicField(value,NO,120,localOnly);
        check([field isEqual:@{@"status":@"withheld"}],"sensitive, formatted or uploader text is withheld as a whole");
    }
    check([QBPublicField(@"fixture.signed_in",YES,24,localOnly) isEqual:@{@"status":@"withheld"}]&&
          [QBPublicField(@"artist.a\n",YES,24,localOnly) isEqual:@{@"status":@"withheld"}],
          "uploader handle and newline are both invalid public creator evidence");
    check([QBPublicField(nil,NO,80,localOnly) isEqual:@{@"status":@"not_visible"}]&&
          [QBPublicField(@"Ceramic bowl",NO,4,localOnly) isEqual:@{@"status":@"too_long"}],
          "missing and oversized text reasons are distinct and retain no partial value");

    NSDictionary *flag=@{@"kind":@"flag",@"content":@"shop",@"fields":@{
        @"handle":handle,@"name":@{@"status":@"not_visible"},@"category":@{@"status":@"ambiguous"},
        @"caption":caption,@"product":product}};
    NSArray *mark=@[@1.1,@"Marked miss",@"#41 Search | shop=matched | post=9301245608",@7];
    NSArray *next=@[@1.13,@"Marked miss",@"#42 Search | identity unverified or changed",@0];
    NSArray *sent=@[@1.12,@"Search",@"#41 Search | Type: sent",@7];
    NSArray *settled=@[@1.52,@"Search",@"#41 Search | Type: settled",@8];
    NSDictionary *ui=@{@"kind":@"ui",@"surface":@"search",@"coverage":@"container_only",
        @"nodes":@[@[@"add",@"MTKView",@"AWEPlayView",@"container",@"center",@"visible",@YES]]};
    NSArray *structure=@[@1.521,@"Playback structure",@"#41 | Type: observed | search container_only",@8,ui];
    NSArray *screen=@[@1.11,@"Flag screen snapshot",@"#41 | Type: observed | search baseline",@7,ui];
    NSMutableArray *noisy=[NSMutableArray arrayWithObject:screen];
    for(NSUInteger i=3;i<=630;i++)
        [noisy addObject:@[@(i),@"Playback structure",@"#99 | Type: observed | search container_only",@8,ui]];
    NSDictionary *focused=QBRedactedReportWithSources(noisy,@[mark],@"1.3.1",@"48.1.0",@"27.2.1",nil,nil,NULL);
    NSArray *focusedRows=focused[@"events"];
    NSPredicate *flagStructure=[NSPredicate predicateWithBlock:^BOOL(NSArray *row,__unused NSDictionary *bindings){
        return [row[1] isEqual:@"structure"]&&[row[3] isEqual:@41]&&[row[6] isEqual:ui];
    }];
    check(focusedRows.count<=600&&[focusedRows filteredArrayUsingPredicate:flagStructure].count==1,
        "Flag-linked screen structure survives busy-session trimming with its operation and valid attachment");
    NSMutableArray *recent=[NSMutableArray arrayWithArray:@[settled,sent,structure,sent,@[@2,@"Unclassified private text",@"user@example.invalid"]]];
    for(NSUInteger i=2;i<=630;i++)
        [recent addObject:@[@(i),@"BlockTok network",@"HTTP response completed | Diag: HTTP 2xx response"]];
    NSArray *sources=nil;
    NSDictionary *report=QBRedactedReportWithSources(recent,@[mark,next],@"1.2.73",@"48.1.0",@"27.2.1",
        @{@41:flag},@{@"skipped":@2,@"coalesced":@4},&sources);
    NSArray *events=report[@"events"];
    check([report[@"schema"] isEqual:@3]&&events.count==600&&[report[@"counts"][@"trimmed"] unsignedIntegerValue]>0&&
          [report[@"counts"][@"skipped"] isEqual:@3]&&[report[@"counts"][@"coalesced"] isEqual:@4],
          "schema three records source loss and trims a burst of repeated network events");
    check([sources.firstObject isEqual:mark]&&[sources containsObject:sent]&&[sources containsObject:next]&&
          [sources indexOfObject:sent]==1&&sources.count==events.count-2,"selected sources are chronological, unique, and bound to all projected rows");
    check([events[0] isEqual:@[@1100,@"miss",@"observed",@41,@[@"Shop matched",@"Search"],@7,flag]]&&
          [events[1][2] isEqual:@"matched"]&&events[1][6]==NSNull.null&&
          [events[3][3] isEqual:@42]&&events[3][6]==NSNull.null,
          "typed Flag evidence attaches exactly once to its marked operation without leaking to a rapidly replaced post");
    check([events[5] isEqual:@[@1520,@"search",@"settled",@41,@[@"Search"],@8,NSNull.null]]&&
          [events[6][6] isEqual:ui],"settled target and structural evidence keep their visit independently of the request");
    NSDictionary *automatic=QBRedactedReportWithSources(@[settled,sent],@[mark,next],@"1.2.73",@"48.1.0",@"27.2.1",nil,nil,NULL);
    for(NSArray *row in automatic[@"events"])
        check(row[6]==NSNull.null,"automatic redacted timeline cannot include the public text held for manual publication");
    NSString *json=[[NSString alloc] initWithData:fixtureJSON(report) encoding:NSUTF8StringEncoding];
    check(![json containsString:@"9301245608"]&&![json containsString:@"user@example.invalid"],
          "incidental account identifiers and private contact text never reach the projected rows");
}

static void checkPublicationReceipts(void) {
    NSDictionary *report=QBRedactedReport(@[@[@1,@"Search",@"#41 Search | Type: settled",@8]],@[],@"1.2.73",@"48.1.0",@"27.2.1");
    NSDictionary *batch=QBMakePublicationBatch(report,@[],@"12345678-1234-4234-a234-123456789012",2);
    NSURLRequest *first=QBPublicationRequest(batch,YES),*retry=QBPublicationRequest(batch,YES);
    NSURLRequest *manual=QBPublicationRequest(batch,NO);
    check([batch[@"digest"] length]==64&&[batch[@"rows"] isEqual:@1]&&
          [first.HTTPBody isEqual:retry.HTTPBody]&&
          [[first valueForHTTPHeaderField:@"BlockTok-Submission"] isEqual:[retry valueForHTTPHeaderField:@"BlockTok-Submission"]]&&
          [[first valueForHTTPHeaderField:@"BlockTok-Batch"] isEqual:@"2"],
          "retry retains the same bytes, submission, row count, and sequence");
    check([[first valueForHTTPHeaderField:@"BlockTok-Report-Visibility"] isEqual:@"public-session-v3"]&&
          [[first valueForHTTPHeaderField:@"BlockTok-Consent"] isEqual:@"granted"]&&
          [[first valueForHTTPHeaderField:@"BlockTok-Preview"] isEqual:@"0"]&&
          [[manual valueForHTTPHeaderField:@"BlockTok-Report-Visibility"] isEqual:@"public-github-v3"]&&
          ![manual valueForHTTPHeaderField:@"BlockTok-Consent"]&&
          [[first valueForHTTPHeaderField:@"X-BlockTok-Diagnostic-Ack"] isEqual:@"stored-v1"]&&
          [[manual valueForHTTPHeaderField:@"X-BlockTok-Diagnostic-Ack"] isEqual:@"stored-v1"],
          "automatic publication is identified by the exact stable build and explicit consent");
    NSMutableDictionary *receipt=[@{@"published":@YES,@"issue":@101,@"sequence":@2,
        @"rows":@1,@"digest":batch[@"digest"]} mutableCopy];
    check([QBDiagnosticReceipt(batch,201,fixtureJSON(receipt))[@"issue"] isEqual:@101]&&
          [QBDiagnosticReceipt(batch,200,fixtureJSON(receipt))[@"issue"] isEqual:@101],
          "fresh publication and acknowledged replay both confirm the exact batch");
    check(!QBDiagnosticReceipt(batch,200,nil)&&
          !QBDiagnosticReceipt(batch,503,fixtureJSON(receipt))&&
          !QBDiagnosticReceipt(batch,201,fixtureJSON(@{@"issue":@101})),
          "lost, non-success and legacy storage receipts do not confirm GitHub publication");
    for(NSArray *invalid in @[@[@"published",@NO],@[@"published",@1],@[@"issue",@YES],@[@"issue",@1.25],
                             @[@"sequence",@3],@[@"rows",@0],@[@"rows",@YES],@[@"digest",@"nonmatching"]]){
        NSMutableDictionary *forged=[receipt mutableCopy];
        forged[invalid[0]]=invalid[1];
        check(!QBDiagnosticReceipt(batch,200,fixtureJSON(forged)),
              "false, partial or mismatched receipts never acknowledge rows");
    }
    NSDictionary *secondReport=QBRedactedReport(@[
        @[@1,@"Search", @"#7 | Type: observed",@4],
        @[@2,@"For You", @"#8 | Type: observed",@5]
    ],@[],@"1.3.0",@"48.1.0",@"27.2.1");
    NSDictionary *original=QBMakePublicationBatch(secondReport,@[],@"12345678-1234-4234-a234-123456789012",4);
    NSDictionary *reject=@{@"error":@"invalid_report",@"invalidRows":@[@1]};
    NSDictionary *repaired=QBRepairPublication(original,QBInvalidPublication(fixtureResponse(400,nil),fixtureJSON(reject)));
    check([repaired[@"sequence"] isEqual:@4]&&[repaired[@"submission"] isEqual:original[@"submission"]]&&
          ![repaired[@"digest"] isEqual:original[@"digest"]]&&[repaired[@"rows"] isEqual:@1]&&
          [repaired[@"report"][@"events"][0] isEqual:secondReport[@"events"][0]],
          "an explicit schema rejection retries the same ordinal with every non-rejected event intact");
    check(!QBRepairPublication(repaired,reject)&&
          !QBInvalidPublication(fixtureResponse(409,nil),fixtureJSON(reject))&&
          !QBInvalidPublication(fixtureResponse(503,nil),fixtureJSON(reject)),
          "retry mutates the body only once and never for an ambiguous publication response");
    NSDictionary *fallback=QBRepairPublication(original,@{@"error":@"invalid_report"});
    check([fallback[@"rows"] isEqual:@2]&&[fallback[@"report"][@"events"][0][4] count]==0,
          "older receivers get the safe core of all non-structural timeline rows");
    check(QBPublicationRetry(fixtureResponse(429,nil))==30&&
          QBPublicationRetry(fixtureResponse(429,@{@"Retry-After":@"60"}))==60&&
          QBPublicationRetry(fixtureResponse(503,@{@"Retry-After":@"999999"}))==86400,
          "publication throttling honors a bounded Retry-After");
}

int main(void) {
    @autoreleasepool {
        checkPublicFlagProjection();
        checkPublicationReceipts();
        check([QBLiveChoiceForExactLabel(@"Not interested in this LIVE") isEqual:@"LIVE choice: this stream"]&&
              [QBLiveChoiceForExactLabel(@"Not interested in this LIVE creator") isEqual:@"LIVE choice: this creator"]&&
              [QBLiveChoiceForExactLabel(@"Not interested in any LIVE streams") isEqual:@"LIVE choice: all streams"]&&
              !QBLiveChoiceForExactLabel(@"Not interested")&&
              !QBLiveChoiceForExactLabel(@"Not interested in this LIVE - other text"),
              "native options are distinguished without guessing from generic buttons or copying UI text");
        check([QBLiveShortcutChoice(@"Not interested",YES) isEqual:@"Not interested"]&&
              !QBLiveShortcutChoice(@"Not interested",NO)&&
              [QBLiveShortcutChoice(@"Not interested in this LIVE",NO) isEqual:@"LIVE choice: this stream"]&&
              !QBLiveShortcutChoice(@"Not interested in this LIVE creator",YES)&&
              !QBLiveShortcutChoice(@"Not interested in any LIVE streams",YES),
              "initial row requires a verified menu and broader choices are never dispatched");

        NSArray *layoutFlags=@[QBStructureAttachmentFlag(YES),QBStructureAttachmentFlag(NO)];
        NSArray *wireFlags=[NSJSONSerialization JSONObjectWithData:fixtureJSON(layoutFlags) options:0 error:NULL];
        check(wireFlags.count==2&&CFGetTypeID((__bridge CFTypeRef)wireFlags[0])==CFBooleanGetTypeID()&&
              CFGetTypeID((__bridge CFTypeRef)wireFlags[1])==CFBooleanGetTypeID()&&
              [wireFlags[0] boolValue]&&![wireFlags[1] boolValue],
              "layout attachment is true or false on the actual schema v3 JSON wire, never numeric 0 or 1");
        NSDictionary *launch=QBRedactedReport(@[@[@1,@"Interruption",@"Automatic diagnostics session ready | Type: observed",@0]],@[],@"1.3.0",@"48.1.0",@"27.2.1");
        check([launch[@"events"] isEqual:@[@[@1000,@"interruption",@"observed",@0,@[],@0,NSNull.null]]],
            "a returning opted-in session can submit a single neutral marker without identifiers or other event data");
        NSArray *localOnlyStages=@[
            @"Search Shop proof observed",
            @"Search Shop proof missing",
            @"Search Shop recheck did not authorize send",
            @"Search Shop block not confirmed",
            @"LIVE-marked feed item: native feedback eligible",
            @"LIVE-marked feed item: native feedback unavailable",
            @"Feed video: native feedback eligible",
            @"Feed video: using native feedback fallback",
            @"Feed item: native feedback unavailable"];
        NSMutableArray *mixedTrace=[NSMutableArray arrayWithObject:@[@1,@"Interruption",@"Automatic diagnostics session ready | Type: observed",@0]];
        for(NSString *stage in localOnlyStages){
            NSString *event=[@"Event with local detail | Type: observed | Diag: " stringByAppendingString:stage];
            [mixedTrace addObject:@[@(mixedTrace.count+1),@"Search",event,@0]];
        }
        NSDictionary *mixed=QBRedactedReport(mixedTrace,@[],@"1.3.0",@"48.1.0",@"27.2.1");
        NSArray *mixedRows=mixed[@"events"];
        check(mixedRows.count==mixedTrace.count,"unsupported detail does not remove the redacted event");
        for(NSUInteger i=1;i<mixedRows.count;i++){
            NSArray *row=mixedRows[i];
            check([row[1] isEqual:@"search"]&&[row[2] isEqual:@"observed"]&&[row[4] count]==0,
                "local-only detail is omitted so the receiver accepts the whole v3 batch");
        }
        NSDictionary *a = @{@"userID":@"4321", @"secUid":@"creator-A", @"uniqueID":@"artist.a"};
        NSDictionary *same = @{@"userID":@"4321", @"secUid":@"creator-A", @"uniqueID":@"artist.a"};
        NSDictionary *different = @{@"userID":@"9876", @"secUid":@"creator-B", @"uniqueID":@"artist.b"};
        check([QBDirectTarget(a)[@"handle"] isEqual:@"@artist.a"], "valid handle gets shown in confirmation");
        check([QBDirectTarget(a) isEqual:QBDirectTarget(same)], "re-reading the same creator agrees");
        check(![QBDirectTarget(a) isEqual:QBDirectTarget(different)], "a scrolled-to creator changes the target");
        check(QBMatches(QBIdentity(a), same), "same creator identifiers reconcile");
        check(!QBMatches(QBIdentity(a), different), "different creator identifiers do not reconcile");
        check(QBDirectTarget(@{@"userID":@"1", @"uid":@"2", @"secUid":@"id", @"uniqueID":@"valid"}) == nil,
              "conflicting ID aliases cannot produce a target");
        check(QBDirectTarget(@{@"userID":@"4321", @"uniqueID":@"a"}) == nil, "missing secondary ID stops before sending");
        check(QBDirectTarget(@{@"userID":@"4321", @"secUid":@"id", @"uniqueID":@"not a username"}) == nil,
              "invalid username stops before sending");
        NSDictionary *visible = @{@"awemeId":@"1", @"author":a};
        NSDictionary *otherPost = @{@"awemeId":@"2", @"author":a};
        NSDictionary *otherAuthor = @{@"awemeId":@"1", @"author":different};
        check(QBResolveVisibleModels(@[],visible,YES)==nil, "search cannot use a non-visible model alone");
        check(QBResolveVisibleModels(@[],visible,NO)==visible, "For You still supports the known direct feed");
        check(QBResolveVisibleModels(@[visible],nil,YES)==visible, "one corroborated search video is usable");
        check(QBResolveVisibleModels(@[visible],otherPost,YES)==nil, "a conflicting direct model is rejected by the strict resolver");
        check(QBResolveSearchPlaybackModels(@[otherPost])==otherPost, "settled search targets the new centered result independently of the launcher");
        check(QBChooseSearchContent(YES,YES,NO,YES,YES)==QBSearchContentPost,
            "a recorded Search Shop video is not redirected to a cached LIVE host");
        check(QBChooseSearchContent(YES,YES,YES,YES,YES)==QBSearchContentRoom,
            "actual native LIVE playback with a typed room takes precedence over video-shaped views");
        check(QBChooseSearchContent(YES,YES,YES,NO,YES)==QBSearchContentUnknown,
            "real LIVE playback without a room never targets the video author");
        check(QBChooseSearchContent(YES,NO,NO,YES,YES)==QBSearchContentUnknown,
            "a cached room and generic live flag alone cannot select a host");
        check(QBResolveDisplayedSearchPost(YES,otherPost,nil)==otherPost,
            "TikTok's current displaying post identifies the author even without a populated cell-model getter");
        check(QBResolveDisplayedSearchPost(NO,otherPost,nil)==nil,
            "a model without the registered displaying cell never authorizes a Search action");
        check(QBResolveDisplayedSearchPost(YES,otherPost,visible)==nil,
            "a different post on the live cell invalidates the controller target");
        NSDictionary *queuedCreator=@{@"user_id":@"target",@"handle":@"creator"};
        check(QBFeedQueueStillValid(YES,YES,10,15,@"actor",@"actor",@"post",@"post",queuedCreator,queuedCreator),
            "a short-lived recorded post keeps its already verified creator while the user swipes");
        check(!QBFeedQueueStillValid(YES,YES,15,15,@"actor",@"actor",@"post",@"post",queuedCreator,queuedCreator)&&
            !QBFeedQueueStillValid(YES,NO,10,15,@"actor",@"actor",@"post",@"post",queuedCreator,queuedCreator)&&
            !QBFeedQueueStillValid(NO,YES,10,15,@"actor",@"actor",@"post",@"post",queuedCreator,queuedCreator)&&
            !QBFeedQueueStillValid(YES,YES,10,15,@"actor",@"other",@"post",@"post",queuedCreator,queuedCreator)&&
            !QBFeedQueueStillValid(YES,YES,10,15,@"actor",@"actor",@"post",@"replacement",queuedCreator,queuedCreator),
            "expiry, switching accounts or posts, leaving playback, and disabling the rule cancel queued work");
        check([QBBlockConfirmationText(queuedCreator,@"TikTok Shop") isEqual:@"creator blocked (TikTok Shop)"]&&
            [QBBlockConfirmationText(@{@"handle":@"@creator"},@"TikTok Shop") isEqual:@"@creator blocked (TikTok Shop)"],
            "confirmation preserves the native handle without adding an extra at-sign");
        NSArray *paced=@[@{@"postID":@"older",@"expires":@28},@{@"postID":@"visible",@"expires":@32}];
        check(QBFeedQueuePreferredIndex(paced,@"visible",17)==1&&QBFeedQueuePreferredIndex(paced,@"visible",21)==0&&
            QBFeedQueuePreferredIndex(paced,@"something-else",17)==0,
            "current post gets priority unless the oldest candidate needs the next slot");
        check(QBConfirmedSearchPageMatches(@"post-a",nil,NO,@"post-a",YES),
            "a confirmed block can advance the exact same native post even if author metadata was cleared");
        check(!QBConfirmedSearchPageMatches(@"post-a",nil,NO,@"post-b",YES)&&
            !QBConfirmedSearchPageMatches(@"post-a",nil,NO,@"post-a",NO),
            "a new native post or recycled cell cannot inherit a prior advance");
        check(QBSearchMayRetryAdvance(YES,YES,NO,2,2,@"post-a",@"post-a"),
            "a declined or unsettled Search advance can retry on the same confirmed item");
        check(!QBSearchMayRetryAdvance(YES,YES,NO,2,3,@"post-a",@"post-a")&&
            !QBSearchMayRetryAdvance(YES,YES,NO,2,2,@"post-a",@"post-b")&&
            !QBSearchMayRetryAdvance(YES,NO,NO,2,2,@"post-a",@"post-a"),
            "swiping, displayed item changes, or lost authorization cancel a deferred advance");
        check(QBResolveSearchPageModels(@[otherPost],nil)==otherPost, "a registered Search page targets its own model before visiting a profile");
        check(QBResolveSearchPageModels(@[visible,otherPost],nil)==nil, "conflicting live getters on the registered page fail closed");
        check(QBResolveSearchPageModels(@[],visible)==nil, "a stale cached model alone cannot prove the new registered page");

        check(QBResolveSearchPlaybackModels(@[visible,otherPost])==nil, "two different visible search results are not actionable");
        check(QBResolveSearchPlaybackModels(@[])==nil, "search grid or empty playback cannot produce a target");
        check(QBMayAutoBlockDramaProfile(@"owner",@"owner",@"other",YES), "an exact categorized opened profile may qualify");
        check(!QBMayAutoBlockDramaProfile(@"owner",@"changed",@"other",YES), "an account switch cannot authorize a profile block");
        check(!QBMayAutoBlockDramaProfile(@"owner",@"owner",@"owner",YES), "a profile must not target the current login");
        check(!QBMayAutoBlockDramaProfile(@"owner",@"owner",@"other",NO), "an unverified or hidden profile is not actionable");
        check(QBResolveVisibleModels(@[visible,otherAuthor],nil,YES)==nil, "different visible creators cannot be guessed");
        check(QBFeedbackPostMatches(@"1",@"1"), "native feedback remains on the original post");
        check(!QBFeedbackPostMatches(@"1",@"2"), "scrolling cancels feedback");
        check(!QBFeedbackPostMatches(@"",@"")&&!QBFeedbackPostMatches(@"1",nil), "missing post IDs cannot send feedback");
        NSDictionary *retryTarget=QBDirectTarget(a);
        check(QBShopEvidenceRetryMatches(@"actor",@"actor",@"post",@"post",retryTarget,retryTarget,3,3),
              "late proof may only retry observation of the same settled post and account");
        check(!QBShopEvidenceRetryMatches(@"actor",@"actor",@"post",@"new",retryTarget,retryTarget,3,3)&&
              !QBShopEvidenceRetryMatches(@"actor",@"actor",@"post",@"post",retryTarget,QBDirectTarget(different),3,3)&&
              !QBShopEvidenceRetryMatches(@"actor",@"new",@"post",@"post",retryTarget,retryTarget,3,3)&&
              !QBShopEvidenceRetryMatches(@"actor",@"actor",@"post",@"post",retryTarget,retryTarget,3,4),
              "late proof cannot move between posts, creators, accounts or playback generations");
        NSDictionary *shopDiagnostics=QBRedactedReport(@[
            @[@1,@"Search · Shop",@"#1 | Type: skipped | Diag: Shop anchor owner mismatch",@6],
            @[@2,@"For You · Shop",@"#2 | Type: skipped | Diag: Shop proof not first-party",@7]
        ],@[],@"1.3.0",@"48.1.0",@"27.2.1");
        NSArray *shopRows=shopDiagnostics[@"events"];
        check(shopRows.count==2&&[shopRows[0][4] isEqual:@[@"Shop anchor owner mismatch",@"Search"]]&&
              [shopRows[1][4] isEqual:@[@"Shop proof not first-party",@"For You"]],
              "the public report distinguishes surface and rejection reason without exposing content or account identifiers");
        NSDictionary *rendererProof=@{@"renderer":@YES,@"post":@"1",@"target":QBDirectTarget(a),@"products":@[@"123"]};
        check(QBKeepShopRendererBinding(rendererProof,@"1",QBDirectTarget(a)), "weaker callback cannot discard exact renderer proof");
        check(!QBKeepShopRendererBinding(rendererProof,@"2",QBDirectTarget(a)), "different post cannot reuse renderer proof");
        check(!QBKeepShopRendererBinding(rendererProof,@"1",QBDirectTarget(different)), "different creator cannot reuse renderer proof");
        check(QBMayNavigateInFlight(YES,YES,YES,NO,YES), "active verified automatic request permits early paging");
        check(!QBMayNavigateInFlight(NO,YES,YES,NO,YES), "unstarted native request never pages early");
        check(!QBMayNavigateInFlight(YES,YES,YES,YES,YES), "external handoff never pages early");
        check(!QBMayNavigateInFlight(YES,YES,NO,NO,YES), "background playback never pages early");
        check(!QBMayNavigateInFlight(YES,NO,YES,NO,YES), "manual transaction still waits for confirmation");
        check(!QBMayNavigateInFlight(YES,YES,YES,NO,NO), "replaced controller transaction cannot page early");
        NSMutableDictionary *bounded=[NSMutableDictionary dictionary];
        QBKeepBoundEvidence(bounded,@"old",@{@"proof":@1},2,1);
        QBKeepBoundEvidence(bounded,@"newer",@{@"proof":@2},2,2);
        QBKeepBoundEvidence(bounded,@"newest",@{@"proof":@3},2,3);
        check(!bounded[@"old"]&&bounded[@"newer"]&&bounded[@"newest"], "one cached proof expires instead of flushing all");
        QBKeepBoundEvidence(bounded,@"newer",@{@"proof":@4},2,4);
        check([bounded[@"newer"][@"proof"] isEqual:@4]&&bounded[@"newest"], "refresh existing proof without evicting another post");
        check([QBReportScope(@"BlockTok network") isEqual:@"network"], "own transport has an independent redacted scope");
        check([QBExternalRecovery(YES,5,6,YES,YES,NO,NO) isEqual:@"changed"], "later room cover must not inherit the handoff");
        check(!QBExternalRecovery(YES,27,27,NO,NO,YES,NO), "cover clear with another key window is not recovery");
        check([QBExternalRecovery(YES,27,27,YES,NO,YES,NO) isEqual:@"success"], "key LIVE window plus visible player permits recovery");
        NSDictionary *splitEvidence=QBRedactedReport(@[
            @[@113.7821,@"External open",@"#3 | Type: success"],
            @[@113.7822,@"Block timing",@"#32 | Type: success"]],
            @[@[@113.584,@"External open",@"#3 | Type: observed | Handoff prelude | LIVE labels: v26 r26 h26 prior25 b32"],
              @[@113.5841,@"External open",@"#3 | Type: requested"]],
            @"1.2.3",@"48.1.0",@"27.2.1");
        NSArray *sequence=splitEvidence[@"events"];
        check([sequence[0][4] containsObject:@"LIVE labels: v26 r26 h26 prior25 b32"], "compact prelude survives without earlier trace");
        check([sequence[2][0] isEqual:sequence[3][0]]&&[sequence[2][3] isEqual:@3]&&[sequence[3][3] isEqual:@32],
            "millisecond tie retains both operations without a manufactured timestamp");
        check([QBReportCodes(@"external",@"#2 | Type: requested | GBLStreamMediaCoverView").firstObject isEqual:@"requested"], "cover does not relabel open");
        NSString *manualPrelude=@"#1 | Type: observed | LIVE labels: v31 r31 h31 prior30 b30 | Handoff prelude | Last BlockTok LIVE Block tap 538 ms ago, visit 30 (timing only) | Native selector: tap:";
        NSArray *manualDetails=QBReportDetails(@"external",manualPrelude);
        check([manualDetails containsObject:@"Native selector: tap:"]&&
            [manualDetails containsObject:@"LIVE labels: v31 r31 h31 prior30 b30"]&&
            [QBReportCodes(@"external",manualPrelude).firstObject isEqual:@"observed"],
            "prior room tap survives export as context on an observed row");
        check(![QBReportDetails(@"external",@"#1 | Type: observed | Handoff prelude | no nearby block send observed") containsObject:@"Native selector: tap:"],
            "pre-block open does not acquire a manual tap");
        check([QBReportDetails(@"external",@"#2 | Type: requested | App image UUID: 11111111-1111-1111-1111-111111111111 | App call site: f2 +0x1234 | App call site: https://example.invalid") count]==2,
              "upload preserves valid image UUID and return offset but rejects URL-shaped data");
        NSArray *images=@[@"App image UUID: 11111111-1111-1111-1111-111111111111",
            @"App call site: f2 +0x1234",@"App image UUID: 22222222-2222-2222-2222-222222222222",
            @"App call site: f5 +0x5678"];
        NSString *open=[@"#2 | Type: requested | " stringByAppendingString:[images componentsJoinedByString:@" | "]];
        check([QBReportDetails(@"external",open) isEqual:images],"multi-image upload preserves frame order and UUID association");
        NSArray *deeperStack=[images arrayByAddingObjectsFromArray:@[
            @"App call site: f6 +0x1234",@"App call site: f7 +0x5678",
            @"App call site: f8 +0x1234",@"App call site: f9 +0x5678",
            @"App call site: f10 +0x1234",@"App call site: f23 +0x5678"]];
        NSString *deepOpen=[NSString stringWithFormat:@"#2 | Type: requested | %@ | Frame images: f2 MusicallyCore | LIVE labels: v14 r14 h14 prior13 b0",
            [deeperStack componentsJoinedByString:@" | "]];
        NSArray *deepDetails=QBReportDetails(@"external",deepOpen);
        check(deepDetails.count==11&&[[deepDetails subarrayWithRange:NSMakeRange(0,10)] isEqual:deeperStack]&&
            [deepDetails.lastObject isEqual:@"LIVE labels: v14 r14 h14 prior13 b0"],
            "extended call sites retain frame order and leave room for anonymous LIVE context");
        check([QBExternalURLRoute([NSURL URLWithString:@"x-safari-https://example.invalid/path?token=synthetic"]) isEqual:@"x-safari-https"]&&
            [QBExternalURLRoute([NSURL URLWithString:@"https://example.invalid/private"]) isEqual:@"https"]&&
            [QBExternalURLRoute([NSURL URLWithString:@"private-client://account"]) isEqual:@"other scheme"]&&
            [QBExternalURLRoute(nil) isEqual:@"unverified"],"URL observation uses fixed route names only");
        NSDictionary *origin=QBRedactedReport(@[
            @[@47.182,@"External open",@"#1 | Type: observed | Handoff prelude: open origin | URL route: other scheme | Native selector: openURL:options:completionHandler: | No observed synchronous control dispatch | No observed synchronous touch dispatch"],
            @[@75.513,@"External open",@"#4 | Type: observed | Handoff prelude: open origin | URL route: https | Native selector: openURL:options:completionHandler: | Native selector: sendEvent: | UI class: GBLSystemMessageCollectionViewCell | Platform frame: f4 UIKitCore +0x1234 -[UIWindow sendEvent:] | Platform frame: https://example.invalid/?token=synthetic"]
        ],@[],@"1.2.3",@"48.1.0",@"27.2.1");
        NSArray *origins=origin[@"events"];
        NSDictionary *prevented=QBRedactedReport(@[
            @[@19.552,@"Presentation",@"#1 | Type: state | UI class: OECTuringPresentView | Native selector: setHidden: | Unsolicited verification presentation prevented"],
            @[@19.557,@"External open",@"#2 | Type: state | URL route: x-safari-https | Native selector: openURL:options:completionHandler: | Unsolicited browser handoff prevented"]
        ],@[],@"1.2.5",@"48.1.0",@"27.2.1");
        NSArray *preventedEvents=prevented[@"events"];
        check([preventedEvents[0][2] isEqual:@"state"]&&[preventedEvents[1][2] isEqual:@"state"]&&
            [preventedEvents[0][4] containsObject:@"UI class: OECTuringPresentView"]&&
            [preventedEvents[0][4] containsObject:@"Native selector: setHidden:"]&&
            [preventedEvents[1][4] containsObject:@"URL route: x-safari-https"],
            "prevented browser and verification operations retain state and entry point through redaction");
        check([origins[0][3] isEqual:@1]&&[origins[0][4] isEqual:@[@"URL route: other scheme",@"No observed synchronous control dispatch",@"No observed synchronous touch dispatch",@"Native selector: openURL:options:completionHandler:"]]&&
            [origins[1][3] isEqual:@4]&&[origins[1][4] containsObject:@"Native selector: sendEvent:"]&&
            [origins[1][4] containsObject:@"UI class: GBLSystemMessageCollectionViewCell"]&&
            [origins[1][4] containsObject:@"Platform frame: f4 UIKitCore +0x1234 -[UIWindow sendEvent:]"]&&[origins[1][4] count]==5,
            "only synchronous, allowlisted source details attach to each open; URL-shaped details stay out");
        check([QBReportCodes(@"block",@"#2 | Type: observed | pager accepted | Native reply confirmed").firstObject isEqual:@"observed"], "pager state does not relabel correlation");
        check([QBReportCodes(@"interruption",@"#3 | Type: window_key | GBLStreamMediaCoverView").firstObject isEqual:@"window_key"], "window without open");
        check([QBReportCodes(@"interruption",@"Scene became active").firstObject isEqual:@"foreground"]&&
              [QBReportCodes(@"interruption",@"Scene will deactivate").firstObject isEqual:@"background"],
              "scene transitions remain identifiable without new arbitrary label values");
        NSDictionary *searchTrace=QBRedactedReport(@[
            @[@1,@"Search",@"#41 Search | Type: requested | Diag: Search next item requested"],
            @[@2,@"Search",@"#41 Search | Type: observed | Diag: Search expected index centered on different post | Diag: Search playback start unverified | Diag: private@example.invalid"],
            @[@3,@"Search",@"Search | Diag: Search diagnostic owner or playback unsettled | Diag: Search Flag enabled | Diag: Search Quick Send enabled"]
        ],@[],@"1.2.73",@"48.1.0",@"27.2.1");
        NSArray *searchRows=searchTrace[@"events"];
        check(searchRows.count==3&&[searchRows[0][3] isEqual:@41]&&[searchRows[1][3] isEqual:@41],
              "Search request and settlement share the block operation without exposing post identity");
        check([searchRows[1][4] containsObject:@"Search playback start unverified"]&&
              ![searchRows[1][4] containsObject:@"private@example.invalid"]&&
              [searchRows[2][4] containsObject:@"Search Flag enabled"],
              "Search export allows fixed diagnostics, not arbitrary detail values");
        NSArray *safeStages=QBReportDetails(@"network",@"#12 | Diag: DNS phase observed | Diag: account@example.invalid | Diag: HTTP 2xx response");
        check(safeStages.count==2&&[safeStages containsObject:@"DNS phase observed"]&&[safeStages containsObject:@"HTTP 2xx response"],
              "network details preserve only exact allowlisted stages");
        NSDictionary *link=QBRedactedReport(@[@[@1,@"LIVE Block context",
            @"#42 LIVE | Manual block requested | other scheme request; #7, 230 ms after send; pager accepted; post or room changed | Diag: Native reply confirmed"]],
            @[],@"1.2.3",@"48.1.0",@"27.2.1");
        NSArray *linked=link[@"events"][0];
        NSArray *linkedDetails=linked[4];
        check([linked[1] isEqual:@"block"]&&[linked[3] isEqual:@42]&&
              [linkedDetails containsObject:@"Other open requested"]&&[linkedDetails containsObject:@"Native reply confirmed"]&&
              [linkedDetails containsObject:@"Observed item changed"]&&QBReportEventPriority(linked)==3,
              "LIVE handoff context keeps the local block sequence and only Worker-approved labels");
        NSMutableArray *longTrace=[NSMutableArray array];
        NSMutableString *classList=[NSMutableString string];
        for(NSUInteger j=0;j<20;j++)[classList appendFormat:@" | UI class: DiagnosticTest%02lu_%0120lu",(unsigned long)j,(unsigned long)j];
        for(NSUInteger j=1;j<=650;j++)[longTrace addObject:@[@(j),@"Playback touch",classList]];
        NSDictionary *trimmed=QBRedactedReport(longTrace,@[@[@0,@"External open",@"#4 | Diag: External open accepted by iOS"]],
                                             @"1.2.3",@"48.1.0",@"27.2.1");
        check(trimmed&&[NSJSONSerialization dataWithJSONObject:trimmed options:0 error:NULL].length<144*1024,
              "heavy class traces stay within Worker byte budget");
        check([trimmed[@"events"] count]<600&&[trimmed[@"events"][0][1] isEqual:@"external"],
              "byte trimming retains early handoffs instead of only latest touches");
        check(QBIsShortDramaCategory(@"Short Drama",YES), "exact trusted profile category matches independently of a card");
        check(QBIsShortDramaCategory(@" short drama ",YES), "category ignores only case and surrounding whitespace");
        check(!QBIsShortDramaCategory(@"Short Drama",NO), "category not populated by native author does not qualify");
        check(!QBIsShortDramaCategory(@"Short Drama Channel",YES), "lookalike category does not qualify");
        check(!QBIsShortDramaCategory(@"Drama",YES), "broader category does not qualify");
        check(!QBIsShortDramaCategory(@42,YES)&&!QBIsShortDramaCategory(nil,YES), "numeric and absent payloads do not qualify");
        check(QBMayAutoBlockDrama(@"1",@"1",@"2",@"post-a",@"post-a",YES), "verified session, creator, post, and native proof pass");
        check(!QBMayAutoBlockDrama(@"1",@"3",@"2",@"post-a",@"post-a",YES), "account switching revokes the previous consent");
        check(!QBMayAutoBlockDrama(@"1",@"1",@"1",@"post-a",@"post-a",YES), "automatic mode never targets the signed-in account");
        check(!QBMayAutoBlockDrama(@"1",@"1",@"2",@"post-a",@"post-b",YES), "scrolling cancels an automatic block");
        check(!QBMayAutoBlockDrama(@"1",@"1",@"2",@"post-a",@"post-a",NO), "without native proof no automatic block");
        check(!QBMayAutoBlockDrama(nil,@"1",@"2",@"post-a",@"post-a",YES), "automatic mode requires explicit consent");
        check(!QBMayAutoBlockDrama(@"1",@"1",nil,@"post-a",@"post-a",YES), "missing creator identity stops before sending");
        NSDictionary *creator = QBDirectTarget(a);
        NSDictionary *otherCreator = QBDirectTarget(different);
        check(QBShopBindingMatches(creator, creator, @"1", @"1", @[@"12345"]), "current product card matches its exact creator and post");
        check(!QBShopBindingMatches(creator, creator, @"1", @"2", @[@"12345"]), "different post cannot reuse a Shop card");
        check(!QBShopBindingMatches(creator, otherCreator, @"1", @"1", @[@"12345"]), "different creator cannot inherit the previous Shop card");
        check(!QBShopBindingMatches(creator, creator, @"1", @"1", @[@"TikTok Shop"]), "user-facing text is not a product identifier");
        check(!QBShopProductIDsValid(nil)&&!QBShopProductIDsValid(@[])&&!QBShopProductIDsValid(@"123"), "missing or non-array product IDs fail closed");
        check(!QBShopProductIDsValid(@[@0])&&!QBShopProductIDsValid(@[@"00"])&&!QBShopProductIDsValid(@[@"123", @""]), "zero, number objects, and partial lists fail closed");
        check(QBShopExposedProductMatches(YES,YES,@"12345"), "a native exposed first-party product can match without custom UI");
        check(!QBShopExposedProductMatches(NO,YES,@"12345"), "unrendered preload must not count as product exposure");
        check(!QBShopExposedProductMatches(YES,NO,@"12345"), "external product links must not trigger");
        check(!QBShopExposedProductMatches(YES,YES,@"Shop")&&!QBShopExposedProductMatches(YES,YES,nil), "labels and missing IDs are not native proof");
        check(QBShopRendererProof(YES,YES,YES,NO,@[@"12345"],nil), "native renderer with matching closed-loop products");
        check(QBShopRendererProof(YES,YES,NO,YES,nil,@"12345"), "typed first-party product can prove the compact renderer");
        check(!QBShopRendererProof(NO,YES,YES,YES,@[@"12345"],@"12345"), "ads and unknown ad state must be rejected");
        check(!QBShopRendererProof(YES,NO,YES,YES,@[@"12345"],@"12345"), "stale renderer cannot target a different post");
        check(!QBShopRendererProof(YES,YES,NO,NO,@[@"12345"],@"12345"), "product IDs cannot prove an external link");
        NSDictionary *liveOwner=@{@"userID":@"4321",@"idStr":@"4321",@"secUid":@"creator-A",@"displayID":@"artist.a"};
        NSDictionary *liveTarget=QBLiveOwnerTarget(liveOwner);
        check([liveTarget isEqual:QBDirectTarget(a)], "LIVE verified identity uses the usual block payload");
        check(QBLiveOwnerTarget(@{@"userID":@"4321",@"idStr":@"9876",@"secUid":@"creator-A",@"displayID":@"artist.a"})==nil,
              "conflicting LIVE host IDs fail closed");
        check(QBLiveOwnerTarget(@{@"userID":@"4321",@"secUid":@"creator-A",@"nickname":@"artist.a"})==nil,
              "LIVE nickname cannot stand in for a handle");
        LiveNumericFixture *numeric=[LiveNumericFixture new];
        numeric.roomID=18446744073709551610ULL;
        numeric.rank=3;
        SEL statusSelector=@selector(followStatus), followSelector=@selector(following);
        check(QBReadNativeFollow(numeric,statusSelector,followSelector)==QBNotFollowing,"only a verified zero state allows auto-block");
        numeric.following=YES;
        check(QBReadNativeFollow(numeric,statusSelector,followSelector)==QBFollowing,"a positive native following flag protects the account");
        numeric.following=NO;numeric.followStatus=2;
        check(QBReadNativeFollow(numeric,statusSelector,followSelector)==QBFollowing,"mutual or conflicting following state protects the account");
        numeric.followStatus=3;
        check(QBReadNativeFollow(numeric,statusSelector,followSelector)==QBFollowUnknown,"unrecognized relationship state is not zero");
        check(QBReadNativeFollow(numeric,@selector(roomID),followSelector)==QBFollowUnknown,"unexpected getter type cannot authorize a block");
        check(QBReadNativeFollow(nil,statusSelector,followSelector)==QBFollowUnknown,"missing follow status cannot authorize a block");

        check([QBLivePositiveInteger(numeric,@"roomID") isEqual:@"18446744073709551610"], "unsigned native room ID keeps full precision");
        check([QBLivePositiveInteger(numeric,@"rank") isEqual:@"3"], "native integer Shopping rank is accepted");
        numeric.rank=-1;
        check(!QBLivePositiveInteger(numeric,@"rank"), "negative rank cannot qualify");
        BOOL conflict=NO;
        check(!QBLiveConsistentInteger(@{@"userID":@"12",@"idStr":@"34"}, @[@"userID",@"idStr"], &conflict)&&conflict, "conflicting scalar and string aliases reject the identity");
        check(!QBLivePositiveInteger(@{@"id":@"01"},@"id"), "noncanonical identifiers are not accepted");
        NSDictionary *room=@{@"room":@"3",@"target":liveTarget};
        check(QBLiveSnapshotMatches(room,room), "same room and host match");
        check(!QBLiveSnapshotMatches(room,@{@"room":@"4",@"target":liveTarget}), "moving to another room cancels LIVE blocking");
        check(!QBLiveSnapshotMatches(room,@{@"room":@"3",@"target":QBDirectTarget(different)}), "changed host cancels LIVE blocking");
        NSString *domain=[@"com.itschase.blocktok.fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults=[[NSUserDefaults alloc] initWithSuiteName:domain];
        NSUserDefaults *reopened=[[NSUserDefaults alloc] initWithSuiteName:domain];
        check(QBSeparateShopSaved(defaults,@"account-a",YES)&&QBSeparateShopSaved(defaults,@"account-a",NO), "both Shop switches default on");
        check(!QBSeparateShopSaved(defaults,nil,YES)&&!QBSeparateShopSaved(defaults,nil,NO)&&!QBDramaConfigured(defaults,nil), "no automation while signed out");
        check(QBDramaConfigured(defaults,@"account-a")&&QBDramaConfigured(defaults,@"account-b"), "Drama defaults on for each new account");
        [defaults setBool:YES forKey:QBDramaLegacyOffKey];
        check(!QBDramaConfigured(reopened,@"account-a")&&QBDramaConfigured(reopened,@"account-b"), "legacy Drama opt-out migrates once");
        QBSaveAccountPreference(defaults,QBDramaPreferenceKey,@"account-b",NO);
        check(!QBDramaConfigured(reopened,@"account-b"), "explicit Drama off persists");
        [defaults setObject:@{@"account-d":@NO} forKey:QBLiveShoppingPreferenceKey];
        check(!QBSeparateShopSaved(reopened,@"account-d",YES)&&QBSeparateShopSaved(reopened,@"account-d",NO), "legacy LIVE explicit off stays off");
        [defaults setObject:@{@"account-c":@NO} forKey:QBUnifiedShopPreferenceKey];
        check(!QBSeparateShopSaved(reopened,@"account-c",YES)&&!QBSeparateShopSaved(reopened,@"account-c",NO), "explicit combined off beats defaults");
        QBSaveSeparateShop(reopened,@"account-b",YES,NO);
        check(!QBSeparateShopSaved(defaults,@"account-b",YES)&&QBSeparateShopSaved(defaults,@"account-b",NO),"explicit LIVE off does not change For You");
        QBSaveSeparateShop(reopened,@"account-b",YES,YES);
        [defaults setObject:@{@"account-b":@YES} forKey:@"com.itschase.blocktok.live-shopping-pause.v1"];
        QBSaveSeparateShop(defaults,@"account-b",YES,YES);
        check(QBSeparateShopSaved(reopened,@"account-b",YES), "an old LIVE pause cannot override the enabled setting");
        check(QBLiveProbeWindow(0)==10.0&&QBLiveProbeWindow(3)==10.0,"standard LIVE detection window");
        check(QBLiveProbeWindow(4)==16.0&&QBLiveProbeWindow(40)==16.0,"confirmed streak extends reads within a bounded window, not block retries");
        [defaults setObject:@{@"account-a":@YES} forKey:QBUnifiedShopPreferenceKey];
        check(QBSeparateShopSaved(reopened,@"account-a",NO)&&QBSeparateShopSaved(reopened,@"account-a",YES),"carry the explicit combined choice into the two switches");
        QBSaveSeparateShop(defaults,@"account-a",NO,NO);
        check(!QBSeparateShopSaved(reopened,@"account-a",NO)&&QBSeparateShopSaved(reopened,@"account-a",YES),"turning off For You Shop does not change LIVE");
        QBSaveSeparateShop(defaults,@"account-a",NO,YES);
        NSArray *diagnosticKeys=@[@"com.itschase.blocktok.deep-diagnostics.v1",
            @"com.itschase.blocktok.show-flag.v1",@"com.itschase.blocktok.show-quick-send.v1",
            @"com.itschase.blocktok.automatic-public-reporting.v1"];
        for(NSUInteger toggles=0;toggles<16;toggles++){
            for(NSUInteger i=0;i<3;i++)[defaults setBool:(toggles&(1u<<i))!=0 forKey:diagnosticKeys[i]];
            [defaults setObject:(toggles&8)?@"allow":@"deny" forKey:diagnosticKeys[3]];
            check(QBSeparateShopSaved(reopened,@"account-a",NO)&&QBFeedShopMayRun(reopened,@"account-a"),
                "all four diagnostic switches are independent of the For You Shop setting and runtime");
        }
        QBSetFeedShopPaused(defaults,@"account-a",YES);
        check(QBSeparateShopSaved(reopened,@"account-a",NO)&&QBFeedShopPaused(reopened,@"account-a")&&
            !QBFeedShopMayRun(reopened,@"account-a"),"unconfirmed block pauses runtime while preserving saved preference across reopen");
        check(QBSeparateShopSaved(reopened,@"account-a",YES)&&QBFeedShopMayRun(reopened,@"account-b"),
            "a pause does not affect LIVE or another account");
        QBSetFeedShopPaused(defaults,@"account-a",NO);
        check(QBFeedShopMayRun(reopened,@"account-a"),"explicit resume clears transport pause");
        NSError *timeout=[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorTimedOut userInfo:nil];
        NSError *refusal=[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorUserAuthenticationRequired userInfo:nil];
        check(QBShopTransientNetworkError(timeout)&&!QBShopTransientNetworkError(refusal)&&!QBShopTransientNetworkError(nil),
            "only recognized transient connection errors qualify for timed resume");
        check(QBShopRecordNetworkCooldown(defaults,@"account-a",@"creator-a",100),
            "record transport cooldown and uncertain creator together");
        check(QBShopNetworkCooling(reopened,@"account-a",144.99)&&!QBShopNetworkCooling(reopened,@"account-a",145)&&
            !QBShopNetworkCooling(reopened,@"account-b",105),
            "cooldown expires after 45 seconds and only applies to the acting account");
        check(QBFeedShopMayRun(reopened,@"account-a")&&QBShopUnconfirmedCreator(reopened,@"account-a",@"creator-a")&&
            !QBShopUnconfirmedCreator(reopened,@"account-a",@"creator-b")&&
            !QBShopUnconfirmedCreator(reopened,@"account-b",@"creator-a"),
            "relaunch preserves the setting and skips only the uncertain creator after cooldown");
        QBSaveSeparateShop(defaults,@"account-a",NO,NO);
        QBSetFeedShopPaused(defaults,@"account-a",NO);
        check(!QBFeedShopMayRun(reopened,@"account-a")&&!QBFeedShopMayRun(reopened,nil),
            "clearing a pause cannot enable an opted-out or signed-out account");
        [defaults removePersistentDomainForName:domain];
        NSMutableSet *shopAttempts=[NSMutableSet set];
        for(NSUInteger i=0;i<12;i++)[shopAttempts addObject:@[@"actor",[@(i) stringValue]]];
        NSSet *fullDrama=[NSSet setWithArray:@[@"a",@"b",@"c",@"d",@"e",@"f",@"g",@"h"]];
        check(!QBFeedAttemptRejected(YES,fullDrama,shopAttempts,@"actor",@"new"), "Shop keeps running beyond eight attempts and a full Drama budget");
        check(QBFeedAttemptRejected(NO,fullDrama,shopAttempts,@"actor",@"new"), "independent Short Drama budget is unchanged");
        check(QBHasFeedShopAttempt(shopAttempts,@"actor",@"9"), "do not send again to a previously attempted Shop creator");
        check(!QBHasFeedShopAttempt(shopAttempts,@"other",@"9"), "Shop deduplication is scoped to the signed-in actor");
        check(QBFeedCooldownRemaining(10.5,10,3)==2.5&&QBFeedCooldownRemaining(13,10,3)==0, "Shop detection can defer until existing send cooldown ends");
        check(QBFeedCooldownRemaining(1,0,3)==0, "first verified Shop match need not wait on a cooldown");
        NSInteger status = -100;
        check(QBExplicitStatus(@{@"status_code":@0}, &status) && status == 0, "explicit numeric success");
        check(QBExplicitStatus(@{@"status_code":@"0"}, &status) && status == 0, "explicit string success");
        check(QBExplicitStatus(@{@"status_code":@17}, &status) && status == 17, "explicit refusal is not success");
        check(!QBExplicitStatus(@{@"status_code":@NO}, &status), "boolean false is not numeric success");
        check(!QBExplicitStatus(@{@"status_code":@"0oops"}, &status), "partial parse is not success");
        check(!QBExplicitStatus(@{}, &status), "empty reply cannot be success");
        check(!QBExplicitStatus(@[], &status), "wrong reply shape cannot be success");
        check([QBDecimalID(@"7317866398574330923") isEqual:@"7317866398574330923"], "diagnostics keep numeric public IDs");
        check(!QBDecimalID(@"7317?token=x"), "diagnostics discard nonnumeric ID fields");
        check(!QBDecimalID(@"1234567890123456789012345"), "diagnostics discard oversized IDs");
        check(!QBDecimalID(@"１２３"), "diagnostics discard non-ASCII digits");
        check(!QBDecimalID((id)@123), "diagnostics discard unexpected object types");
        check([QBMissReason(YES,NO,YES,NO,QBNotFollowing,NO,YES,NO) isEqual:@"off"],"disabled is distinct from no signal");
        check([QBMissReason(YES,YES,NO,NO,QBNotFollowing,YES,YES,NO) hasPrefix:@"identity"],"a changed target is not actionable");
        check([QBMissReason(YES,YES,YES,YES,QBNotFollowing,YES,YES,NO) isEqual:@"already attempted"],"prior attempt is distinct");
        check([QBMissReason(YES,YES,YES,NO,QBFollowing,YES,YES,NO) isEqual:@"followed"],"follow protection");
        check([QBMissReason(YES,YES,YES,NO,QBFollowUnknown,YES,YES,NO) isEqual:@"unknown follow status"],"unknown follow protection");
        check([QBMissReason(YES,YES,YES,NO,QBNotFollowing,YES,NO,NO) isEqual:@"blocked by current state"],"state can disqualify a matching signal");
        check(QBTraceHookSignature([NSMethodSignature signatureWithObjCTypes:"v@:@@@?"],@[@"@",@"@",@"@?"]),"typed LIVE feedback ABI");
        check(!QBTraceHookSignature([NSMethodSignature signatureWithObjCTypes:"v@:@@@"],@[@"@",@"@",@"@?"]),"plain object cannot substitute for completion block");
        check(!QBTraceHookSignature([NSMethodSignature signatureWithObjCTypes:"v@:"],@[@"@"]),"missing argument cannot install the hook");
        check(!QBTraceHookSignature([NSMethodSignature signatureWithObjCTypes:"v@:q"],@[@"@"]),"scalar argument cannot substitute for a native object");

        NSString *tag=@"v1.10.0";
        NSMutableArray *assets=[NSMutableArray array];
        for(NSString *name in @[QBUpdateBinary,QBUpdateChecksum]){
            [assets addObject:@{@"name":name,@"state":@"uploaded",@"size":@81,
                @"browser_download_url":[QBUpdateReleaseRoot stringByAppendingFormat:@"/download/%@/%@",tag,name]}];
        }
        NSMutableDictionary *release=[@{@"tag_name":tag,@"html_url":[QBUpdateReleaseRoot stringByAppendingFormat:@"/tag/%@",tag],
            @"draft":@NO,@"prerelease":@NO,@"assets":assets} mutableCopy];
        check([QBUpdateCandidate(release,@"1.2.1")[@"version"] isEqual:@"1.10.0"],"numeric version comparison");
        check([QBUpdateCandidate(release,@"1.10.0") isEqual:@{}],"current version");
        check([QBUpdateCandidate(release,@"2.0.0") isEqual:@{}],"older release");
        release[@"prerelease"]=@YES;
        check([QBUpdateCandidate(release,@"1.2.1") isEqual:@{}],"prerelease");
        release[@"prerelease"]=@NO;
        release[@"draft"]=@YES;
        check([QBUpdateCandidate(release,@"1.2.1") isEqual:@{}],"draft");
        release[@"draft"]=@NO;
        [assets addObject:assets.firstObject];
        check(!QBUpdateCandidate(release,@"1.2.1"),"duplicate intended asset is ambiguous");
        check(!QBUpdateCandidate(@{@"message":@"API error"},@"1.2.1"),"failed API response cannot advertise an update");
        check(!QBUpdateVersion(@"1.02.0")&&!QBUpdateVersion(@"1.2.0-rc.1"),"strict stable version");
        check(QBUpdateEndpoint.length>0,"metadata endpoint is fixed");
        check(QBUpdateNoticeEligible(YES,@"1.2.1-preview.2",@"1.2.1-preview.1"),"show a newer preview notice");
        check(!QBUpdateNoticeEligible(YES,@"1.2.1-preview.2",@"1.2.1-preview.2"),"notice shown only once per version");
        check(!QBUpdateNoticeEligible(NO,@"1.2.1-preview.2",nil)&&!QBUpdateNoticeEligible(YES,nil,nil),"no shared state without opt-in or update");
        check([QBPreviewEndpoint hasPrefix:@"https://apps.itschase.workers.dev/"],"preview metadata origin is fixed");
        NSString *previewTag=@"v1.2.1-preview.24";
        NSMutableArray *previewAssets=[NSMutableArray array];
        for(NSString *name in @[QBUpdateBinary,QBUpdateChecksum]){
            [previewAssets addObject:@{@"name":name,@"state":@"uploaded",@"size":@81,
                @"browser_download_url":[QBUpdateReleaseRoot stringByAppendingFormat:@"/download/%@/%@",previewTag,name]}];
        }
        NSMutableDictionary *preview=[@{@"tag_name":previewTag,@"preview_build":@24,
            @"html_url":[QBUpdateReleaseRoot stringByAppendingFormat:@"/tag/%@",previewTag],
            @"draft":@NO,@"prerelease":@YES,@"assets":previewAssets,
            @"sha256":@"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"} mutableCopy];
        NSDictionary *previewFeed=@{@"preview":preview};
        check([QBUpdateCandidateForBuild(previewFeed,@"1.2.1",23)[@"version"] isEqual:@"1.2.1-preview.24"],"newer preview on same semver");
        check([QBUpdateCandidateForBuild(previewFeed,@"1.2.1",24) isEqual:@{}],"same preview");
        check([QBUpdateCandidateForBuild(previewFeed,@"1.3.0",23) isEqual:@{}],"no preview version downgrade");
        check([QBUpdateCandidateForBuild(@{@"preview":NSNull.null},@"1.2.1",23) isEqual:@{}],"no published preview");
        check([QBUpdateCandidate(preview,@"1.2.0") isEqual:@{}],"stable ignores previews");
        preview[@"preview_build"]=@YES;
        check(!QBUpdateCandidateForBuild(previewFeed,@"1.2.1",23),"invalid build type");
        preview[@"preview_build"]=@25;
        check(!QBUpdateCandidateForBuild(previewFeed,@"1.2.1",23),"build must match the tag");
        preview[@"preview_build"]=@24;
        preview[@"sha256"]=@"bad";
        check(!QBUpdateCandidateForBuild(previewFeed,@"1.2.1",23),"invalid pinned checksum");

        NSURL *source=[NSURL URLWithString:[QBUpdateReleaseRoot stringByAppendingString:@"/download/v1.10.0/BlockTok.dylib"]];
        NSURL *cdn=[NSURL URLWithString:@"https://release-assets.githubusercontent.com/github-production-release-asset/test?signature=fixture"];
        check(QBUpdateRedirectAllowed(source,cdn,0)&&!QBUpdateRedirectAllowed(source,cdn,1),"only the initial release redirect is accepted");
        check(!QBUpdateRedirectAllowed(source,[NSURL URLWithString:@"https://release-assets.githubusercontent.com.example.org/github-production-release-asset/test"],0),"redirect host is exact");
        NSData *payload=[@"abc" dataUsingEncoding:NSASCIIStringEncoding];
        NSData *manifest=[@"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  BlockTok.dylib\n" dataUsingEncoding:NSASCIIStringEncoding];
        check(QBUpdateChecksumMatches(payload,manifest),"known matching SHA-256");
        check(!QBUpdateChecksumMatches([@"abcd" dataUsingEncoding:NSASCIIStringEncoding],manifest),"wrong bytes fail");
        check(!QBUpdateChecksumMatches(payload,[@"invalid  BlockTok.dylib\n" dataUsingEncoding:NSASCIIStringEncoding]),"invalid checksum fails");
        NSDictionary *redacted=QBRedactedReport(@[
            @[@2,@"Block timing",@"#9 sent on LIVE @synthetic 1234567890123456789"],
            @[@3,@"External open",@"web request https://example.invalid/?token=private"],
            @[@4,@"Text input",@"typed private secret"],
        ],@[@[@1,@"Marked miss",@"#3 @synthetic post=773332211 drama=matched"]],@"1.2.1",@"48.1.0",@"27.2.1");
        check([redacted[@"events"] isEqual:@[@[@1000,@"miss",@"observed",@3,@[@"Drama matched"],@0,NSNull.null],
            @[@1000,@"miss",@"matched",@3,@[@"Drama matched"],@0,NSNull.null],
            @[@2000,@"block",@"sent",@9,@[@"LIVE"],@0,NSNull.null],@[@3000,@"external",@"observed",@0,@[],@0,NSNull.null]]],
            "fixed technical evidence and operation numbers ship in order");
        check([QBReportDetails(@"interruption",@"Window became key | eventWindow=OECTuringPresentView root=OECTuringNavigationController | @synthetic sameWindow=0")
            isEqual:@[@"Separate key window",@"Window became key",@"OECTuringPresentView",@"OECTuringNavigationController"]],
            "window and controller survive without exporting arbitrary text");
        check([QBReportDetails(@"external",@"other scheme request; destination unverified | Caller frame: bundled module | https://example.invalid/?token=synthetic")
            isEqual:@[@"Other open requested",@"Caller frame: bundled module"]],
            "caller category survives without exporting a path or URL");
        NSDictionary *handoff=QBRedactedReport(@[
            @[@1,@"External open",@"#7 Other open requested | Caller frame: bundled module | Stack frame: GTok"],
            @[@2,@"External open",@"#7 Entered background after open request"],
            @[@3,@"External open",@"#7 Became active after open request"],
            @[@4,@"External open",@"#7 Native LIVE stream cover cleared"]
        ],@[],@"1.2.1",@"48.1.0",@"27.2.1");
        NSArray *handoffEvents=handoff[@"events"];
        check([handoffEvents[1][2] isEqual:@"background"]&&[handoffEvents[2][2] isEqual:@"foreground"]&&
            [handoffEvents[3][2] isEqual:@"visible"]&&[handoffEvents[3][3] isEqual:@7],
            "the same handoff operation survives lifecycle and cover transitions");
        check([QBReportDetails(@"feedback",@"LIVE | Menu candidate only | UI class: IESLiveMenu | Native selector: dislikeAction: | UI class: https://example.invalid/")
            isEqual:@[@"LIVE",@"dislikeAction",@"UI class: IESLiveMenu",@"Native selector: dislikeAction:"]],
            "runtime names survive without accepting a URL disguised as a class");
        check(!QBRedactedReport(@[],@[],@"1.2.1",@"48.1.0",@"27.2.1"),"empty report cannot be submitted");
        check(!QBRedactedReport(@[],@[],@"1.2.1",@"48.1.0 token=private",@"27.2.1"),"text in a version is rejected");
        printf("%u BlockTok decision checks passed (no iPhone or network).\n", checks);
    }
}
"""


def main():
    with tempfile.TemporaryDirectory(prefix="blocktok-decisions-") as directory:
        scratch = Path(directory)
        source = scratch / "checks.m"
        source.write_text(
            "#import <Foundation/Foundation.h>\n#import <objc/message.h>\n#import \"BlockTokUpdatePolicy.h\"\n"
            "#import \"BlockTokPublicEvidence.h\"\n#define BLOCKTOK_PREVIEW_BUILD 0\n#define BLOCKTOK_VERSION \"1.3.2\"\n"
            "#include <stdio.h>\n#include <stdlib.h>\n#include <math.h>\n" + FUNCTIONS + CASES,
            encoding="utf-8",
        )
        executable = scratch / "checks"
        subprocess.run(
            ["xcrun", "--sdk", "macosx", "clang", "-fobjc-arc", "-Wall", "-Wextra",
             "-Werror", "-I", str(ROOT), "-framework", "Foundation", str(source), "-o", str(executable)],
            check=True,
        )
        subprocess.run([executable], check=True)


if __name__ == "__main__":
    main()

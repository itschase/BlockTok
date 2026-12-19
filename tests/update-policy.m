#import "../BlockTokUpdatePolicy.h"
#import "../BlockTokDiagnosticReceipt.h"
#import "../BlockTokSessionPolicy.h"
#import "../BlockTokOverlayStyle.h"
#include <assert.h>
static NSDictionary *item(NSString *tag, BOOL prerelease, NSString *host, BOOL verified){
    NSString *base=[NSString stringWithFormat:@"https://%@/itschase/BlockTok/releases",host];
    NSString *hash=[@"" stringByPaddingToLength:64 withString:@"1" startingAtIndex:0];
    return @{@"tag_name":tag,@"draft":@NO,@"prerelease":@(prerelease),
        @"html_url":[base stringByAppendingFormat:@"/tag/%@",tag],@"assets":@[
            @{@"name":@"BlockTok.dylib",@"size":@500,@"state":@"uploaded",
              @"digest":verified?[@"sha256:" stringByAppendingString:hash]:@"",
              @"browser_download_url":[base stringByAppendingFormat:@"/download/%@/BlockTok.dylib",tag]},
            @{@"name":@"SHA256.txt",@"size":@81,@"state":@"uploaded",
              @"browser_download_url":[base stringByAppendingFormat:@"/download/%@/SHA256.txt",tag]}]};
}
int main(void){ @autoreleasepool {
    NSDictionary *batch=@{@"sequence":@2,@"rows":@3,@"digest":@"example"};
    NSDictionary *queued=@{@"accepted":@YES,@"sequence":@2,@"rows":@3,@"digest":@"example"};
    NSData *(^data)(NSDictionary *)=^NSData *(NSDictionary *body){
        return [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL];
    };
    assert(QBDiagnosticReceipt(batch,202,data(queued))!=nil);
    assert(QBDiagnosticReceipt(batch,202,data(queued))[@"issue"]==nil);
    assert(QBDiagnosticReceipt(batch,503,data(queued))==nil);
    assert(QBDiagnosticReceipt(batch,200,data(queued))==nil);
    for(NSString *key in queued){
        NSMutableDictionary *bad=[queued mutableCopy];
        bad[key]=@NO;
        assert(QBDiagnosticReceipt(batch,202,data(bad))==nil);
    }
    NSMutableDictionary *bad=[queued mutableCopy];bad[@"issue"]=@4;
    assert(QBDiagnosticReceipt(batch,202,data(bad))==nil);
    NSDictionary *published=@{@"published":@YES,@"sequence":@2,@"rows":@3,@"digest":@"example",@"issue":@4};
    assert([QBDiagnosticReceipt(batch,200,data(published))[@"issue"] isEqual:@4]);
    assert([QBDiagnosticReceipt(batch,201,data(published))[@"issue"] isEqual:@4]);
    assert(QBDiagnosticReceipt(batch,202,data(published))==nil);
    // The same opt-in controls remain available on a verified LIVE surface.
    for (unsigned mask=0; mask<4; mask++) {
        assert(QBDiagnosticControlsVisible(NO,mask&1,mask&2)==0);
        assert(QBDiagnosticControlsVisible(YES,mask&1,mask&2)==mask);
    }
    assert(QBClampGlyphOpacityPercent(NAN)==50);
    assert(QBClampGlyphOpacityPercent(0)==30);
    assert(QBClampGlyphOpacityPercent(30)==30);
    assert(QBClampGlyphOpacityPercent(50)==50);
    assert(QBClampGlyphOpacityPercent(70)==70);
    assert(QBClampGlyphOpacityPercent(100)==70);
    assert(QBClampOpacityPercent(NAN,60)==60);
    assert(QBClampOpacityPercent(INFINITY,55)==55);
    assert(QBClampOpacityPercent(0,60)==40);
    assert(QBClampOpacityPercent(40,60)==40);
    assert(QBClampOpacityPercent(59.6,60)==60);
    assert(QBClampOpacityPercent(90,60)==90);
    assert(QBClampOpacityPercent(100,60)==90);
    assert(QBSessionUploadIntervalSeconds==300);
    assert(QBSessionFirstUploadSeconds==15);
    assert(!QBSessionUploadDue(29,300,false,true,1));
    assert(QBSessionUploadDue(31,300,false,true,1));
    assert(!QBSessionUploadDue(31,300,true,true,1));
    assert(!QBSessionUploadDue(31,300,false,false,1));
    assert(QBSessionUploadDue(15,15,false,false,0));
    assert(QBSessionUploadDue(1,15,false,true,0));
    assert(!QBSessionBatchDue(119,120,false)); assert(QBSessionBatchDue(120,120,false));
    assert(!QBSessionBatchDue(301,301,true)); assert(!QBSessionBatchDue(301,0,false));
    assert(QBSessionReceiptAcknowledges(true,201,true)); assert(QBSessionReceiptAcknowledges(false,200,true));
    assert(!QBSessionReceiptAcknowledges(true,200,true)); assert(!QBSessionReceiptAcknowledges(false,503,true));
    assert(!QBSessionReceiptAcknowledges(false,200,false));
    NSArray *feed=@[item(@"v1.2.4",NO,@"github.com",YES),item(@"v1.2.8-preview.1",YES,@"example.org",YES),
                   item(@"v1.2.6-preview.1",YES,@"github.com",NO),item(@"v1.2.5-preview.1",YES,@"github.com",YES),
                   item(@"v1.2.5-preview.4",YES,@"github.com",YES)];
    NSDictionary *preview=QBPreviewCandidateFromGitHub(feed,@"1.2.4",99);
    assert([preview[@"version"] isEqual:@"1.2.5-preview.4"]);assert([preview[@"sha256"] length]==64);
    assert(QBPreviewCandidateFromGitHub(feed,@"1.2.5",4).count==0);
    assert(QBPreviewCandidateFromGitHub(feed,@"1.2.5",0)==nil);
    assert(QBPreviewCandidateFromGitHub(@{},@"1.2.5",1)==nil);
    assert(QBUpdateCandidate(item(@"v1.2.4",NO,@"github.com",YES),@"1.2.3").count>0);
    assert(QBUpdateCandidate(item(@"v1.2.4",NO,@"github.com",YES),@"1.2.4").count==0);
    assert([QBUpdateCandidate(item(@"v1.2.71",NO,@"github.com",YES),@"1.2.7")[@"version"] isEqual:@"1.2.71"]);
    NSDictionary *stable1273=item(@"v1.2.73",NO,@"github.com",YES);
    assert([QBUpdateCandidate(stable1273,@"1.2.72")[@"version"] isEqual:@"1.2.73"]);
    assert(QBUpdateCandidate(stable1273,@"1.2.73").count==0);
    assert(QBUpdateCandidate(item(@"v1.2.73-preview.2",YES,@"github.com",YES),@"1.2.72").count==0);
    NSDictionary *stablePolicy=@{@"schema":@1,@"version":@"1.2.73",@"preview":@0,@"collectLogs":@YES,@"update":NSNull.null};
    assert(QBPolicyAllowsCollection(stablePolicy,@"1.2.73",0));
    assert(!QBPolicyAllowsCollection(stablePolicy,@"1.2.73",2));
    assert(!QBPolicyAllowsCollection(stablePolicy,@"1.2.72",0));
    assert(!QBAutomaticDiagnosticsAllowed(YES,NO,300,299));
    NSDictionary *policy=@{@"schema":@1,@"version":@"1.2.51",@"preview":@2,@"collectLogs":@YES,@"update":NSNull.null};
    assert(QBPolicyAllowsCollection(policy,@"1.2.51",2));
    assert(!QBPolicyAllowsCollection(policy,@"1.2.51",1));
    assert(!QBPolicyAllowsCollection(policy,@"1.2.6",2));
    assert(!QBPolicyAllowsCollection(@{},@"1.2.51",2));
    assert(!QBPolicyAllowsCollection(@{@"schema":@1,@"version":@"1.2.51",@"preview":@2,@"collectLogs":@1},@"1.2.51",2));
    assert(!QBPolicyAllowsCollection(@{@"schema":@1,@"version":@"1.2.51",@"preview":@2,@"collectLogs":@NO},@"1.2.51",2));
    assert(!QBPolicyMatchesBuild(@{@"schema":@YES,@"version":@"1.2.51",@"preview":@2},@"1.2.51",2));
    assert(!QBPolicyMatchesBuild(@{@"schema":@1,@"version":@"1.2.51",@"preview":@2.25},@"1.2.51",2));
    assert(QBAutomaticDiagnosticsAllowed(YES,YES,180,179));
    assert(!QBAutomaticDiagnosticsAllowed(YES,YES,180,180));
    assert(!QBAutomaticDiagnosticsAllowed(YES,NO,180,179));
    assert(!QBAutomaticDiagnosticsAllowed(NO,YES,180,179));
    assert(QBUpdateNoticeEligible(YES,@"1.2.5",@"1.2.4"));assert(!QBUpdateNoticeEligible(YES,@"1.2.5",@"1.2.5"));
} return 0; }

#import "../BlockTokUpdatePolicy.h"
#import "../BlockTokSessionPolicy.h"
#import "../BlockTokLiveVerificationPolicy.h"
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
    NSString *route=@"cdn-fixture.tiktokcdn-us.com/obj/static-tx/oec-captcha-ttweb/captcha/ttp/example/index.html";
    assert(QBIsLiveShopVerificationRoute([NSURL URLWithString:[@"x-safari-https://" stringByAppendingString:route]]));
    assert(QBIsLiveShopVerificationRoute([NSURL URLWithString:[@"https://" stringByAppendingString:[route stringByAppendingString:@"?fixture=not-read"]]]));
    assert(!QBIsLiveShopVerificationRoute([NSURL URLWithString:@"https://cdn-fixture.tiktokcdn-us.com.example.org/obj/static-tx/oec-captcha-ttweb/captcha/index.html"]));
    assert(!QBIsLiveShopVerificationRoute([NSURL URLWithString:@"https://cdn-fixture.tiktokcdn-us.com/shop/index.html"]));
    assert(!QBIsLiveShopVerificationRoute([NSURL URLWithString:[@"http://" stringByAppendingString:route]]));
    assert(!QBIsLiveShopVerificationRoute(nil));
    assert(QBSessionUploadIntervalSeconds==300&&QBSessionPressureSpacingSeconds==60);
    assert(!QBSessionHasPressure(219,96*1024-1));
    assert(QBSessionHasPressure(220,0));
    assert(QBSessionHasPressure(1,96*1024));
    assert(!QBSessionBatchDue(300,301,false)); assert(QBSessionBatchDue(301,301,false));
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
    assert(QBUpdateNoticeEligible(YES,@"1.2.5",@"1.2.4"));assert(!QBUpdateNoticeEligible(YES,@"1.2.5",@"1.2.5"));
} return 0; }

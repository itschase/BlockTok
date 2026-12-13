#import "BlockTokSessionPolicy.h"

static NSString *QBReportScope(NSString *scope) {
    if([scope isEqual:@"BlockTok network"])return @"network";
    if([scope isEqual:@"Marked miss"])return @"miss";
    if([scope isEqual:@"Interruption"])return @"interruption";
    if([scope isEqual:@"External open"])return @"external";
    if([scope isEqual:@"Presentation"])return @"presentation";
    if([scope isEqual:@"Playback structure"]||[scope isEqual:@"Flag screen snapshot"])return @"structure";
    if([scope containsString:@"feedback"]||[scope isEqual:@"Not interested"])return @"feedback";
    if([scope hasPrefix:@"Playback"])return @"gesture";
    if([scope containsString:@"Short Drama"])return @"drama";
    if([scope containsString:@"Shop"])return @"shop";
    if([scope containsString:@"Block"])return @"block";
    if([scope hasPrefix:@"LIVE"])return @"live";
    if([scope hasPrefix:@"Search"])return @"search";
    if([scope hasPrefix:@"For You"])return @"foryou";
    if([scope isEqual:@"Runtime observation"])return @"drama";
    return nil;
}

// Event codes are fixed. Runtime symbol details are validated separately.
static NSArray<NSString *> *QBReportCodes(NSString *scope, NSString *event) {
    NSArray *fields=[event componentsSeparatedByString:@" | "];
    if(fields.count>1&&[fields[1] hasPrefix:@"Type: "]){
        NSString *code=[fields[1] substringFromIndex:6];
        if([@[@"requested",@"success",@"failed",@"background",@"foreground",@"stream_cover",@"visible",
              @"observed",@"changed",@"window_key",@"window_resigned",@"shown",@"not_verified",@"state",@"sent",
              @"timeout",@"pager_request",@"eligible",@"renderer",@"signal",@"evaluated",@"skipped",@"settled",@"playback"] containsObject:code])return @[code];
    }
    if([scope isEqual:@"external"]){
        NSString *head=fields.firstObject;
        if([head containsString:@"Entered background after open request"])return @[@"background"];
        if([head containsString:@"Became active after open request"])return @[@"foreground"];
        if([head containsString:@"Native LIVE stream cover appeared"])return @[@"stream_cover"];
        if([head containsString:@"Native LIVE stream cover cleared"])return @[@"visible"];
        return @[@"observed"];
    }
    if([scope isEqual:@"interruption"]||[scope isEqual:@"presentation"])event=fields.firstObject;
    if([scope isEqual:@"network"]){
        if([event containsString:@"request started"])return @[@"sent"];
        if([event containsString:@"transport error"]||[event containsString:@"HTTP failure response"])return @[@"failed"];
        if([event containsString:@"HTTP response completed"])return @[@"success"];
    }
    if([scope isEqual:@"external"]){
        if([event containsString:@"Entered background after open request"])return @[@"background"];
        if([event containsString:@"Became active after open request"])return @[@"foreground"];
        if([event containsString:@"Native LIVE stream cover appeared"])return @[@"stream_cover"];
        if([event containsString:@"Native LIVE stream cover cleared"])return @[@"visible"];
    }
    if([scope isEqual:@"miss"]){
        NSMutableArray *codes=[NSMutableArray arrayWithObject:@"observed"];
        if([event containsString:@"drama=matched"]||[event containsString:@"shop=matched"])[codes addObject:@"matched"];
        for(NSArray<NSString *> *pair in @[
            @[@"identity unverified or changed",@"identity_changed"],@[@"already attempted",@"attempted"],
            @[@"unknown follow status",@"follow_unknown"],@[@"decision at mark: Drama=followed",@"followed"],
            @[@"Shop=followed",@"followed"],@[@"=off;",@"off"],@[@"Shop=off ",@"off"],
            @[@"blocked by current state",@"state"],@[@"check pending at mark",@"pending"],
            @[@"signal absent at mark",@"signal_absent"],@[@"eligible at mark",@"eligible"]
        ])if([event containsString:pair[0]]&&![codes containsObject:pair[1]])[codes addObject:pair[1]];
        if([event containsString:@"native renderer visible but not bound"]||
           [event containsString:@"post not verified as organic video"])[codes addObject:@"not_verified"];
        if([event containsString:@"decision at mark: Drama=unsupported"]) [codes addObject:@"not_verified"];
        return codes;
    }
    if([scope isEqual:@"interruption"]){
        if([event containsString:@"eventWindow=OECTuringPresentView"]||
           [event containsString:@"keyWindow=OECTuringPresentView"])return @[@"verification_window"];
        if([event hasPrefix:@"Scene became active"])return @[@"foreground"];
        if([event hasPrefix:@"Scene will deactivate"])return @[@"background"];
        if([event hasPrefix:@"Entered background"])return @[@"background"];
        if([event hasPrefix:@"Became active"])return [event containsString:@"GBLStreamMediaCoverView"]?
            @[@"foreground",@"stream_cover"]:@[@"foreground"];
        if([event hasPrefix:@"Window became key"])return @[@"window_key"];
        if([event hasPrefix:@"Window resigned key"])return @[@"window_resigned"];
    }
    if([scope isEqual:@"feedback"]){
        if([event containsString:@"Menu candidate only"])return @[@"native_menu"];
        if([event containsString:@"postDislikeNotificationWithAweme"])return @[@"native_notification"];
        if([event containsString:@"didDeleteIndexPath"])return @[@"pager_removal"];
        if([event containsString:@"dislikeAction"]||[event containsString:@"longPressDislike"])return @[@"native_menu"];
        if([event containsString:@"called"])return @[@"feedback_selector"];
    }
    for(NSArray<NSString *> *pair in @[
        @[@"no Shop signal",@"ordinary_live"],@[@"GBLStreamMediaCoverView",@"stream_cover"],
        @[@"pager accepted",@"pager_request"],@[@"requested",@"requested"],
        @[@"not verified shown",@"not_verified"],@[@"shown at sample",@"shown"],
        @[@"timed out",@"timeout"],@[@"Timed out",@"timeout"],@[@"status 0)",@"success"],
        @[@"confirmed the block",@"success"],@[@"declined",@"failed"],@[@"not confirmed",@"failed"],
        @[@"callback",@"observed"],@[@"sending native",@"sent"],@[@"Sending native",@"sent"],@[@" sent on ",@"sent"],
        @[@"post or room changed",@"changed"],@[@"changed before send",@"identity_changed"],
        @[@"manual feed block already confirmed",@"attempted"],@[@"Manual block",@"manual"],
        @[@"blocked by playback",@"state"],@[@"waiting for block cooldown",@"pending"],
        @[@"renderer displayed, but its model did not bind",@"not_verified"],@[@"without verified first-party product data",@"not_verified"],
        @[@"touch ended",@"observed"],
        @[@"evidence detected",@"matched"],@[@"Shop signal verified",@"matched"],
        @[@"native renderer visible but not bound",@"not_verified"],@[@"post not verified as organic video",@"not_verified"],
        @[@"no native",@"signal_absent"],@[@"No native",@"signal_absent"],@[@"No qualifying",@"signal_absent"]
    ])if([event containsString:pair[0]])return @[pair[1]];
    return @[@"observed"];
}

// Only fixed labels from production instrumentation are accepted for upload.
// Public schema v3 accepts a fixed, server-side vocabulary. Keep new local trace
// labels out of this list until the deployed receiver explicitly supports them.
static BOOL QBReportKnownStage(NSString *stage) {
    static NSSet<NSString *> *values;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        values=[NSSet setWithArray:@[@"Playback not visible",
            @"Feedback LIVE share panel",
            @"Feedback LIVE room action",
            @"Feedback LIVE long press",
            @"Feedback starting LIVE room observed",
            @"Feedback starting LIVE room unverified",
            @"Feedback choice unverified",
            @"LIVE choice: this stream",
            @"LIVE choice: this creator",
            @"LIVE choice: all streams",
            @"Feedback same LIVE room",
            @"Feedback different LIVE room",
            @"Feedback LIVE room unobserved",
            @"Feedback acceptance unconfirmed at timeout",
            @"Search Flag enabled",
            @"Search Flag disabled",
            @"Search Quick Send enabled",
            @"Search Quick Send disabled",
            @"Search diagnostic controls disabled",
            @"Search diagnostic controls detached",
            @"Search diagnostic owner or playback unsettled",
            @"Search Block control unavailable",
            @"Search diagnostic safe area unavailable",
            @"Search diagnostic placement unavailable",
            @"Search diagnostic controls visible",
            @"Search next item requested",
            @"Search settlement unobserved",
            @"Search original post still centered",
            @"Search expected index centered on different post",
            @"Search other index centered on different post",
            @"Search playback start unverified",
            @"Search early settlement sample",
            @"Search late settlement sample",
            @"Playback evidence unavailable",
            @"Player visible",
            @"Player playing",
            @"Visible item changed",
            @"Shop proof observed",
            @"Drama proof observed",
            @"Room Shop proof observed",
            @"Auction structure observed; proof unavailable",
            @"LIVE feed teaser",
            @"Search Shop unsupported",
            @"Search pager skipped after item or gesture changed",
            @"BlockTok feedback",
            @"Not interested",
            @"Native feedback source",
            @"TikTok verification visible",
            @"Playback window not key",
            @"Playback not centered",
            @"Playback moving",
            @"Popup visible",
            @"Auto-block disabled",
            @"Unsupported TikTok build",
            @"Another native action pending",
            @"Block cooldown",
            @"Target no longer matches",
            @"Target already attempted",
            @"Creator block previously confirmed",
            @"Native evidence missing",
            @"Follow status unavailable",
            @"Creator protected",
            @"Block send accepted by bridge",
            @"Block bridge unavailable",
            @"Block bridge threw or changed",
            @"Native reply missing status",
            @"Native reply refused",
            @"Native reply transport error",
            @"Native reply arrived late",
            @"Native reply confirmed",
            @"Reply timed out",
            @"Pager advanced before reply",
            @"Pager stayed on original item",
            @"Pager reached next item",
            @"Popup dismissal requested",
            @"Popup no longer visible",
            @"Popup still visible",
            @"Native control handled",
            @"Native control not handled",
            @"External open accepted by iOS",
            @"External open declined by iOS",
            @"Shop anchor bound",
            @"Shop anchor owner mismatch",
            @"Shop proof not first-party",
            @"Shop paid or unknown ad status",
            @"Short Drama session limit",
            @"Update metadata request",
            @"Update asset request",
            @"Diagnostic upload request",
            @"HTTPS redirect followed",
            @"HTTPS redirect blocked",
            @"Network response body capped",
            @"DNS phase observed",
            @"TLS phase observed",
            @"HTTP 2xx response",
            @"HTTP 3xx response",
            @"HTTP 4xx response",
            @"HTTP 5xx response",
            @"No HTTP response"]];
    });
    return [values containsObject:stage];
}
// Leave room for the open type, playback labels, and other incident evidence.
static const NSUInteger QBExternalCallSiteBudget=10;

// A fixed vocabulary keeps arbitrary schemes, hosts and URL contents out of both exports.
static NSString *QBExternalURLRoute(NSURL *url) {
    NSString *scheme=[url isKindOfClass:NSURL.class]?url.scheme.lowercaseString:nil;
    if([scheme isEqual:@"http"]||[scheme isEqual:@"https"]||
       [scheme isEqual:@"x-safari-http"]||[scheme isEqual:@"x-safari-https"])return scheme;
    return scheme.length?@"other scheme":@"unverified";
}

static NSArray<NSString *> *QBReportDetails(NSString *scope, NSString *event) {
    NSMutableArray<NSString *> *callSites=[NSMutableArray array];
    if([scope isEqual:@"external"]&&[event containsString:@" | Type: requested | "]){
        NSRegularExpression *format=[NSRegularExpression regularExpressionWithPattern:
            @"\\A(?:App image UUID: (?:[0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}|unknown)|App call site: (?:f(?:[1-9]|1[0-9]|2[0-3]) \\+0x[0-9a-f]{1,16}|unobserved))\\z"
            options:0 error:NULL];
        for(NSString *piece in [event componentsSeparatedByString:@" | "]){
            if(callSites.count>=QBExternalCallSiteBudget)break;
            if([format numberOfMatchesInString:piece options:0 range:NSMakeRange(0,piece.length)]==1)
                [callSites addObject:piece];
        }
    }
    NSMutableOrderedSet<NSString *> *details=[NSMutableOrderedSet orderedSet];
    if([scope isEqual:@"external"]||[scope isEqual:@"interruption"]){
        NSRegularExpression *origin=[NSRegularExpression regularExpressionWithPattern:
            @"\\A(?:URL route: (?:https?|x-safari-https?|other scheme|unverified)|Universal-link-only option: (?:yes|no|not supplied)|No observed synchronous (?:control|touch) dispatch|Open nested in (?:control dispatch \\(touch event\\)|control dispatch \\(no event supplied\\)|completed touch dispatch)|Platform frame: f(?:[1-9]|[1-3][0-9]) [A-Za-z0-9_.-]{1,80} \\+0x[0-9a-f]{1,16}(?: (?:[+-]\\[[A-Za-z0-9_.$(): +\\-]{1,300}\\]|[_A-Za-z0-9]+))?)\\z"
            options:0 error:NULL];
        for(NSString *piece in [event componentsSeparatedByString:@" | "]){
            if(details.count>=13)break;
            if([origin numberOfMatchesInString:piece options:0 range:NSMakeRange(0,piece.length)]==1)
                [details addObject:piece];
        }
    }
    for(NSArray<NSString *> *pair in @[
        @[@"drama=matched",@"Drama matched"],@[@"shop=matched",@"Shop matched"],
        @[@"Drama=signal absent",@"Drama signal absent"],@[@"Shop=signal absent",@"Shop signal absent"],
        @[@"Drama=eligible",@"Drama eligible"],@[@"Shop=eligible",@"Shop eligible"],
        @[@"Drama=check pending",@"Drama pending"],@[@"Shop=check pending",@"Shop pending"],
        @[@"Drama=off",@"Drama off"],@[@"Shop=off",@"Shop off"],
        @[@"Drama=blocked by current state",@"Drama blocked by state"],@[@"Shop=blocked by current state",@"Shop blocked by state"],
        @[@"follow=following",@"Following"],@[@"follow=not following",@"Not following"],@[@"follow=unknown",@"Follow unknown"],
        @[@"configured=1",@"Renderer configured"],@[@"presented=1",@"Renderer presented"],@[@"exposure=1",@"Product exposed"],
        @[@"busy=1",@"Block in flight"],@[@"Block hidden=1",@"Playback control hidden"],@[@"sameWindow=0",@"Separate key window"],
        @[@"blockTokDialog=1",@"BlockTok presentation"],@[@"BlockTok dialog=1",@"BlockTok presentation"],
        @[@"No visible playback",@"No visible playback"],@[@"web request;",@"Web open requested"],
        @[@"other scheme request;",@"Other open requested"],@[@"callback after",@"Native block response"],
        @[@"Caller frame: app executable",@"Caller frame: app executable"],
        @[@"Caller frame: bundled module",@"Caller frame: bundled module"],
        @[@"Caller frame: outside app bundle",@"Caller frame: outside app bundle"],
        @[@"Caller frame: unverified",@"Caller frame: unverified"],
        @[@"Stack frame: ASJTok",@"Stack frame: ASJTok"],@[@"Stack frame: Infinitok",@"Stack frame: Infinitok"],
        @[@"Stack frame: GTok",@"Stack frame: GTok"],@[@"Stack frame: LoadControl",@"Stack frame: LoadControl"],
        @[@"Stack frame: zxPluginsInject",@"Stack frame: zxPluginsInject"],
        @[@"Native LIVE stream cover appeared",@"Native LIVE stream cover appeared"],
        @[@"Native LIVE stream cover cleared",@"Native LIVE stream cover cleared"],
        @[@"Search detail owner did not bind",@"Search owner mismatch"],
        @[@"LIVE external handoff observed",@"LIVE handoff awaiting playback return"],
        @[@"decision at mark: Drama=unsupported",@"TikTok version unsupported for native detectors"],
        @[@"acceptedByController=1",@"Controller accepted reply"],@[@"declined the block",@"Native block declined"],
        @[@"post or room changed",@"Observed item changed"],@[@"Will resign active",@"Application will resign active"],
        @[@"Will enter foreground",@"Application will enter foreground"],@[@"Window became key",@"Window became key"],
        @[@"Window resigned key",@"Window resigned key"],@[@"Automatic block candidate",@"Automatic block candidate"],
        @[@"Manual block requested",@"Manual block requested"],@[@"TikTok room commerce data",@"Room commerce data"],
        @[@"standard Shop detection window",@"Standard room check"],@[@"extended Shop detection window",@"Extended room check"],
        @[@"already confirmed for this host",@"Manual LIVE already confirmed"],
        @[@"LIVE Shop is off",@"LIVE Shop off"],
        @[@"LIVE host and Shop signal verified",@"LIVE Shop eligible"],
        @[@"you follow this host",@"LIVE host followed"],
        @[@"did not verify whether you follow this host",@"LIVE follow status unknown"],
        @[@"no automatic retry for this host",@"LIVE host not retried"],
        @[@"external open pending or playback cover visible",@"LIVE action deferred for cover or handoff"],
        @[@"playback window does not have focus",@"Playback window lacks focus"]
    ])if([event containsString:pair[0]])[details addObject:pair[1]];
    for(NSString *value in @[@"For You",@"Search",@"LIVE"]){
        if([event containsString:[NSString stringWithFormat:@" %@ |",value]]||
           [event hasPrefix:[value stringByAppendingString:@" "]]||[event containsString:[@"on " stringByAppendingString:value]])
            [details addObject:value];
    }
    for(NSString *value in @[@"OECTuringPresentView",@"OECTuringNavigationController",@"AWEMaskWindow",@"GBLStreamMediaCoverView",
        @"IESLiveSecurityView",@"TTKTabBarController",@"IESLiveRoomSlideViewController",@"UIAlertController",@"SFSafariViewController",
        @"LyraxPlayerView",@"TTPlayerView",@"GBLPopupContainer",@"HTSLivePopupContainer",@"GBLDrawerRoomsCollectionView",
        @"TTKSeriesVideoFeedCell",@"DramaTapToWatchView",@"TTKECFeedCustomAnchorView",@"TTKECAnchorLabel",
        @"postDislikeNotificationWithAweme",@"dislikeAweme",@"dislikeAction",@"didDeleteIndexPath"]){
        if([event containsString:value])[details addObject:value];
    }
    if([scope isEqual:@"live"]&&![details containsObject:@"LIVE"])[details addObject:@"LIVE"];
    for(NSString *piece in [event componentsSeparatedByString:@" | "]){
        if(details.count>=20)break;
        if([piece hasPrefix:@"LIVE labels: "]){
            NSRegularExpression *re=[NSRegularExpression regularExpressionWithPattern:@"\\ALIVE labels: v[0-9]{1,4} r[0-9]{1,4} h[0-9]{1,4} prior[0-9]{1,4} b[0-9]{1,8}\\z" options:0 error:NULL];
            if([re numberOfMatchesInString:piece options:0 range:NSMakeRange(0,piece.length)]) [details addObject:piece];
        }
        if([piece hasPrefix:@"Diag: "]){
            NSString *stage=[piece substringFromIndex:6];
            if(QBReportKnownStage(stage))[details addObject:stage];
        }
    }
    if([event containsString:@"UI class: "]||[event containsString:@"Native selector: "]){
        NSRegularExpression *syntax=[NSRegularExpression regularExpressionWithPattern:
            @"\\A(?:UI class: [A-Za-z_$][A-Za-z0-9_.$]{0,159}|Native selector: [A-Za-z_][A-Za-z0-9_:]{0,119})\\z"
            options:0 error:NULL];
        for(NSString *piece in [event componentsSeparatedByString:@" | "]){
            if(details.count>=20)break;
            if([syntax numberOfMatchesInString:piece options:0 range:NSMakeRange(0,piece.length)]==1)[details addObject:piece];
        }
    }
    [details insertObjects:callSites atIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0,callSites.count)]];
    NSArray *values=details.array;
    return values.count>20?[values subarrayWithRange:NSMakeRange(0,20)]:values;
}

static NSUInteger QBReportEventPriority(NSArray *row) {
    NSString *scope=row[1],*code=row[2];
    NSArray *details=row[4];
    BOOL linkedHandoff=[scope isEqual:@"block"]&&
        ([details containsObject:@"Web open requested"]||[details containsObject:@"Other open requested"]);
    if([scope isEqual:@"miss"])return 4;
    if([scope isEqual:@"network"])return [code isEqual:@"failed"]?1:0;
    if(linkedHandoff||[scope isEqual:@"external"]||
       [code isEqual:@"verification_window"]||[code isEqual:@"timeout"])return 3;
    if([scope isEqual:@"structure"]||[scope isEqual:@"interruption"]||[scope isEqual:@"presentation"]||[scope isEqual:@"feedback"]||
       [code isEqual:@"failed"]||[code isEqual:@"success"]||[code isEqual:@"sent"]||
       [code isEqual:@"pager_request"]||[code isEqual:@"identity_changed"]||
       [@[@"renderer",@"signal",@"evaluated",@"skipped",@"eligible",@"settled",@"playback"] containsObject:code])return 2;
    return details.count||![code isEqual:@"observed"]?1:0;
}
static NSString *QBExternalRecovery(BOOL returned, NSUInteger returnVisit, NSUInteger visit,
                                     BOOL key, BOOL cover, BOOL player, BOOL expired) {
    if(!returned)return nil;
    if(returnVisit&&visit&&returnVisit!=visit)return @"changed";
    if(key&&!cover&&player)return @"success";
    return expired?@"not_verified":nil;
}
static NSDictionary *QBRedactedReportWithSources(NSArray<NSArray *> *recent, NSArray<NSArray *> *marks,
    NSString *blocktok, NSString *tiktok, NSString *ios, NSDictionary *flagFields, NSDictionary *loss, NSArray **selectedSources) {
    NSPredicate *version=[NSPredicate predicateWithFormat:@"SELF MATCHES %@",@"[0-9]{1,3}\\.[0-9]{1,3}(\\.[0-9]{1,3})?"];
    for(id value in @[blocktok?:NSNull.null,tiktok?:NSNull.null,ios?:NSNull.null])
        if(![value isKindOfClass:NSString.class]||![version evaluateWithObject:value])return nil;
    NSArray *ordered=[[NSOrderedSet orderedSetWithArray:[recent arrayByAddingObjectsFromArray:marks]].array
        sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSArray *a,NSArray *b){return [a[0] compare:b[0]];}];
    NSMutableArray<NSDictionary *> *groups=[NSMutableArray array];
    NSUInteger eventCount=0,bytes=512,skipped=[loss[@"skipped"] unsignedIntegerValue];
    for(NSArray *entry in ordered){
        NSString *scope=QBReportScope(entry[1]),*event=entry[2];
        if(!scope||[entry[0] doubleValue]>7*86400){skipped++;continue;}
        long long operation=0;
        if([event hasPrefix:@"#"]){
            NSScanner *scanner=[NSScanner scannerWithString:[event substringFromIndex:1]];
            if(![scanner scanLongLong:&operation]||operation<1||operation>1000000)operation=0;
        }
        NSArray *details=QBReportDetails(scope,event);
        if([scope isEqual:@"shop"]&&details.count<20){
            NSString *surface=[entry[1] hasPrefix:@"Search"]?@"Search":
                ([entry[1] hasPrefix:@"For You"]?@"For You":nil);
            if(surface&&![details containsObject:surface])details=[details arrayByAddingObject:surface];
        }
        NSNumber *visit=entry.count>=4?entry[3]:@0;
        id structure=[scope isEqual:@"structure"]&&entry.count>=5?entry[4]:NSNull.null;
        NSMutableArray *rows=[NSMutableArray array];
        NSUInteger size=0,priority=[entry[1] isEqual:@"Flag screen snapshot"]?4:0;
        for(NSString *code in QBReportCodes(scope,event)){
            id extra=([scope isEqual:@"miss"]&&[code isEqual:@"observed"])?flagFields[@(operation)]:structure;
            NSArray *row=@[@(llround([entry[0] doubleValue]*1000)),scope,code,@(operation),details,visit,extra?:NSNull.null];
            [rows addObject:row];
            priority=MAX(priority,QBReportEventPriority(row));
            size+=[NSJSONSerialization dataWithJSONObject:row options:0 error:NULL].length+1;
        }
        [groups addObject:@{@"source":entry,@"rows":rows,@"bytes":@(size),@"priority":@(priority)}];
        bytes+=size;
        eventCount+=rows.count;
    }
    // Keep all rows from one event together and preserve chronological order.
    NSMutableIndexSet *trimmed=[NSMutableIndexSet indexSet];
    for(NSUInteger priority=0;priority<=4&&(eventCount>600||bytes>143360);priority++){
        for(NSUInteger i=0;i<groups.count&&(eventCount>600||bytes>143360);i++){
            NSDictionary *group=groups[i];
            if([group[@"priority"] unsignedIntegerValue]!=priority)continue;
            [trimmed addIndex:i];
            bytes-=[group[@"bytes"] unsignedIntegerValue];
            eventCount-=[group[@"rows"] count];
        }
    }
    if(!eventCount)return nil;
    NSMutableArray *events=[NSMutableArray arrayWithCapacity:eventCount],*sources=[NSMutableArray array];
    for(NSUInteger i=0;i<groups.count;i++){
        if([trimmed containsIndex:i])continue;
        [events addObjectsFromArray:groups[i][@"rows"]];
        if(selectedSources)[sources addObject:groups[i][@"source"]];
    }
    if(selectedSources)*selectedSources=sources;
    return @{@"schema":@3,@"blocktok":blocktok,@"tiktok":tiktok,@"ios":ios,@"events":events,
        @"counts":@{@"skipped":@(MIN(skipped,1000000)),@"trimmed":@(trimmed.count),
        @"coalesced":@(MIN([loss[@"coalesced"] unsignedIntegerValue],1000000))}};
}
static __attribute__((unused)) NSDictionary *QBRedactedReport(NSArray<NSArray *> *recent, NSArray<NSArray *> *marks,
    NSString *blocktok, NSString *tiktok, NSString *ios) {
    return QBRedactedReportWithSources(recent,marks,blocktok,tiktok,ios,nil,nil,NULL);
}

#import <CommonCrypto/CommonDigest.h>

static NSDictionary *QBManualPendingBatch;
static BOOL QBManualReportSending;
static CFTimeInterval QBManualRetryAfterAt;
static NSOrderedSet<NSArray *> *QBManualFlagTimeline;
static NSMutableOrderedSet<NSArray *> *QBManualAcknowledged;

static NSDictionary *QBMakePublicationBatch(NSDictionary *report, NSArray *sources, NSString *submission, NSUInteger sequence) {
    if(!report)return nil;
    NSData *body=[NSJSONSerialization dataWithJSONObject:report options:0 error:NULL];
    if(!body.length||body.length>147456)return nil;
    unsigned char bytes[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(body.bytes,(CC_LONG)body.length,bytes);
    NSMutableString *digest=[NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH*2];
    for(NSUInteger i=0;i<CC_SHA256_DIGEST_LENGTH;i++)[digest appendFormat:@"%02x",(unsigned)bytes[i]];
    return @{@"report":report,@"sources":sources?:@[],@"body":body,@"submission":submission,
        @"digest":[digest copy],@"sequence":@(sequence),@"rows":@([report[@"events"] count])};
}

static NSString *const QBPublicationURL=@"https://apps.itschase.workers.dev/api/blocktok/v3/diagnostics";
static NSMutableURLRequest *QBPublicationRequest(NSDictionary *batch, BOOL automatic) {
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:QBPublicationURL]];
    request.HTTPMethod=@"POST";
    request.HTTPBody=batch[@"body"];
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:automatic?@"public-session-v3":@"public-github-v3" forHTTPHeaderField:@"BlockTok-Report-Visibility"];
    [request setValue:batch[@"submission"] forHTTPHeaderField:@"BlockTok-Submission"];
    [request setValue:[batch[@"sequence"] stringValue] forHTTPHeaderField:@"BlockTok-Batch"];
    if(automatic){
        [request setValue:@"granted" forHTTPHeaderField:@"BlockTok-Consent"];
        [request setValue:[NSString stringWithFormat:@"%lu",(unsigned long)BLOCKTOK_PREVIEW_BUILD] forHTTPHeaderField:@"BlockTok-Preview"];
    }
    return request;
}

static NSNumber *QBPublicationReceipt(NSDictionary *batch, NSHTTPURLResponse *response, NSData *data) {
    if((response.statusCode!=200&&response.statusCode!=201)||!data.length)return nil;
    id result=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if(![result isKindOfClass:NSDictionary.class])return nil;
    id published=result[@"published"],issue=result[@"issue"];
    if(![published isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)published)!=CFBooleanGetTypeID()||
       ![published boolValue]||![issue isKindOfClass:NSNumber.class]||
       CFGetTypeID((__bridge CFTypeRef)issue)==CFBooleanGetTypeID()||[issue integerValue]<1||
       [issue doubleValue]!=(double)[issue integerValue])return nil;
    id sequence=result[@"sequence"],rows=result[@"rows"];
    if(![sequence isKindOfClass:NSNumber.class]||![rows isKindOfClass:NSNumber.class]||
       CFGetTypeID((__bridge CFTypeRef)sequence)==CFBooleanGetTypeID()||
       CFGetTypeID((__bridge CFTypeRef)rows)==CFBooleanGetTypeID())return nil;
    return [sequence isEqual:batch[@"sequence"]]&&[rows isEqual:batch[@"rows"]]&&
        [result[@"digest"] isEqual:batch[@"digest"]]?issue:nil;
}

// Only a definitive schema rejection permits changing bytes for the same
// submission and sequence. A timeout, 409, or GitHub 5xx may already have
// published the original body, so those must keep the original digest.
static NSDictionary *QBInvalidPublication(NSHTTPURLResponse *response, NSData *data) {
    if(response.statusCode!=400||!data.length)return nil;
    id result=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    return [result isKindOfClass:NSDictionary.class]&&[@"invalid_report" isEqual:result[@"error"]]?result:nil;
}

static NSDictionary *QBRepairPublication(NSDictionary *batch,NSDictionary *rejection) {
    if(!rejection||[batch[@"repaired"] boolValue])return nil;
    NSDictionary *original=batch[@"report"];
    NSArray *events=original[@"events"];
    NSArray *bad=[rejection[@"invalidRows"] isKindOfClass:NSArray.class]?rejection[@"invalidRows"]:nil;
    NSMutableIndexSet *invalid=[NSMutableIndexSet indexSet];
    for(id n in bad){
        if(![n isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)n)==CFBooleanGetTypeID()||
           [n doubleValue]!=(double)[n unsignedIntegerValue]||[n unsignedIntegerValue]>=events.count)return nil;
        [invalid addIndex:[n unsignedIntegerValue]];
    }
    NSMutableArray *rows=[NSMutableArray arrayWithCapacity:events.count];
    for(NSUInteger i=0;i<events.count;i++){
        if([invalid containsIndex:i])continue;
        NSArray *row=events[i];
        if(invalid.count)[rows addObject:row];
        else if(row.count==7&&![row[1] isEqual:@"structure"]){
            // Older receivers don't identify the bad row. Keep the core
            // decision timeline; don't guess which optional detail was rejected.
            [rows addObject:@[row[0],row[1],row[2],row[3],@[],row[5],NSNull.null]];
        }
    }
    if(!rows.count)
        [rows addObject:@[@0,@"interruption",@"observed",@0,@[],@0,NSNull.null]];
    NSMutableDictionary *report=[original mutableCopy];
    report[@"events"]=rows;
    NSMutableDictionary *counts=[original[@"counts"] mutableCopy];
    counts[@"skipped"]=@(MIN(1000000,[counts[@"skipped"] unsignedIntegerValue]+(events.count>rows.count?events.count-rows.count:0)));
    report[@"counts"]=counts;
    NSMutableDictionary *repair=[QBMakePublicationBatch(report,batch[@"sources"],batch[@"submission"],
        [batch[@"sequence"] unsignedIntegerValue]) mutableCopy];
    repair[@"repaired"]=@YES;
    return repair;
}

static NSTimeInterval QBPublicationRetry(NSHTTPURLResponse *response) {
    double retry=[[response valueForHTTPHeaderField:@"Retry-After"] doubleValue];
    if(response.statusCode==429)retry=MAX(30,retry);
    return MAX(0,MIN(86400,retry));
}

static NSURLSessionDataTask *QBMakePublicationTask(NSDictionary *batch, BOOL automatic, QBUpdateReply reply) {
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPShouldSetCookies=NO;config.HTTPCookieStorage=nil;config.URLCredentialStorage=nil;config.URLCache=nil;
    config.timeoutIntervalForRequest=25;config.timeoutIntervalForResource=40;
    QBUpdateRequest *delegate=[QBUpdateRequest new];
    delegate.limit=1024;delegate.data=[NSMutableData data];delegate.reply=reply;
    [delegate beginTrace:@"Diagnostic upload request"];
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:delegate delegateQueue:NSOperationQueue.mainQueue];
    return [session dataTaskWithRequest:QBPublicationRequest(batch,automatic)];
}

static NSUInteger QBRawReportOperation(NSArray *row) {
    NSString *event=row[2];
    if(![event hasPrefix:@"#"])return 0;
    return (NSUInteger)[[event substringFromIndex:1] integerValue];
}

static void QBRetireManualFlags(NSDictionary *batch) {
    if(!QBManualAcknowledged)QBManualAcknowledged=[NSMutableOrderedSet orderedSet];
    [QBManualAcknowledged addObjectsFromArray:batch[@"sources"]];
    if(QBManualAcknowledged.count>900)
        [QBManualAcknowledged removeObjectsInRange:NSMakeRange(0,QBManualAcknowledged.count-900)];
    for(NSArray *row in batch[@"sources"]){
        if(![row[1] isEqual:@"Marked miss"])continue;
        [QBFlagEvidence removeObjectForKey:@(QBRawReportOperation(row))];
        [QBFlagRows removeObject:row];
    }
    NSMutableOrderedSet *remaining=[QBManualFlagTimeline mutableCopy];
    for(NSArray *row in QBManualFlagTimeline)
        if(!QBFlagEvidence[@(QBRawReportOperation(row))])[remaining removeObject:row];
    QBManualFlagTimeline=remaining;
}

@interface QBReportPreviewController : UIViewController
@property(nonatomic,copy) NSDictionary *batch;
@end

@implementation QBReportPreviewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"Public diagnostics";
    self.view.backgroundColor=UIColor.systemBackgroundColor;
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
        target:self action:@selector(cancel)];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Send"
        style:UIBarButtonItemStyleDone target:self action:@selector(upload)];
    UITextView *preview=[UITextView new];
    preview.editable=NO;
    preview.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    preview.adjustsFontForContentSizeCategory=YES;
    preview.translatesAutoresizingMaskIntoConstraints=NO;
    NSDictionary *report=self.batch[@"report"];
    NSMutableString *content=[NSMutableString stringWithFormat:
        @"Send publishes this report as a public GitHub issue. If you flagged a post, the issue may include the public creator handle, name, category and visible post text listed below.\n\nBlockTok %@ · TikTok %@ · iOS %@\n\n",
        report[@"blocktok"],report[@"tiktok"],report[@"ios"]];
    for(NSArray *entry in report[@"events"]){
        [content appendFormat:@"%@ ms · %@ · %@ · operation %@ · visit %@%@\n",entry[0],entry[1],entry[2],entry[3],entry[5],
            [entry[4] count]?[NSString stringWithFormat:@" · %@",[entry[4] componentsJoinedByString:@", "]]:@""];
        NSDictionary *extra=entry[6]!=NSNull.null?entry[6]:nil;
        if([extra[@"kind"] isEqual:@"flag"]){
            [content appendFormat:@"  Flagged post · %@\n",extra[@"content"]];
            for(NSString *key in @[@"handle",@"name",@"category",@"caption",@"product"]){
                NSDictionary *field=extra[@"fields"][key];
                [content appendFormat:@"  %@ · %@\n",key,field[@"value"]?:field[@"status"]];
            }
        }else if([extra[@"kind"] isEqual:@"ui"]){
            [content appendFormat:@"  %@ · %@\n",extra[@"surface"],extra[@"coverage"]];
            for(NSArray *node in extra[@"nodes"])
                [content appendFormat:@"  %@ %@ in %@ · %@ · %@ · %@ · %@\n",node[0],node[1],node[2],node[3],node[4],node[5],
                    [node[6] boolValue]?@"attached":@"detached"];
        }
    }
    preview.text=content;
    [self.view addSubview:preview];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [preview.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [preview.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [preview.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [preview.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]]];
}
- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)upload {
    if(QBManualReportSending||!self.batch||!self.viewIfLoaded.window||self.navigationController.isBeingDismissed||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    if(CACurrentMediaTime()<QBManualRetryAfterAt){
        self.title=@"Retry later";
        return;
    }
    if(QBManualPendingBatch&&QBManualPendingBatch!=self.batch)return;
    NSDictionary *batch=self.batch;
    QBManualPendingBatch=batch;
    QBManualReportSending=YES;
    QBStartDiagnosticUpload();
    NSURLSessionDataTask *task=QBMakePublicationTask(batch,NO,^(NSHTTPURLResponse *response,NSData *data){
        NSNumber *issue=QBPublicationReceipt(batch,response,data);
        if(QBManualPendingBatch==batch){
            if(issue){
                QBRetireManualFlags(batch);
                QBManualPendingBatch=nil;
            }else{
                QBManualRetryAfterAt=CACurrentMediaTime()+QBPublicationRetry(response);
            }
        }
        QBManualReportSending=NO;
        QBFinishDiagnosticUpload(issue!=nil);
    });
    [task resume];
    [self dismissViewControllerAnimated:YES completion:nil];
}
@end

static NSString *const QBAutoReportChoiceKey=@"com.itschase.blocktok.automatic-public-reporting.v1";
static CFTimeInterval QBAutoReportShareFrom,QBAutoReportLastGrantUntil;
static BOOL QBAutoReportEnabled(void) {
    return [[NSUserDefaults.standardUserDefaults stringForKey:QBAutoReportChoiceKey] isEqualToString:@"allow"];
}
static BOOL QBMayAutoReport(void) {
    return QBAutomaticDiagnosticsAllowed(QBDeepDiagnostics(),QBAutoReportEnabled(),QBPolicyGrantUntil,CACurrentMediaTime());
}

static NSDictionary *QBReportInputs(BOOL manual) {
    NSArray *recent=[[(QBReportTrace?:@[]) arrayByAddingObjectsFromArray:QBReportContexts.array?:@[]]
        arrayByAddingObjectsFromArray:QBReportNativeActions?:@[]];
    recent=[recent arrayByAddingObjectsFromArray:QBImportantReportRows.array?:@[]];
    recent=[recent arrayByAddingObjectsFromArray:QBFlagScreenRows.array?:@[]];
    NSArray *marks=[(QBReportMarks?:@[]) arrayByAddingObjectsFromArray:QBReportExternalOpens?:@[]];
    if(manual){
        recent=[recent arrayByAddingObjectsFromArray:QBManualFlagTimeline.array?:@[]];
        marks=[marks arrayByAddingObjectsFromArray:QBFlagRows.array?:@[]];
        if(QBManualAcknowledged.count){
            NSPredicate *unpublished=[NSPredicate predicateWithBlock:^BOOL(NSArray *row,__unused NSDictionary *bindings){
                return ![QBManualAcknowledged containsObject:row];
            }];
            recent=[recent filteredArrayUsingPredicate:unpublished];
            marks=[marks filteredArrayUsingPredicate:unpublished];
        }
    }else{
        // Sending a diagnostic batch must not create the next batch by itself.
        double epoch=QBLiveTraceEpoch,allowedFrom=QBAutoReportShareFrom;
        NSPredicate *eligible=[NSPredicate predicateWithBlock:^BOOL(NSArray *row,__unused NSDictionary *bindings){
            return epoch+[row[0] doubleValue]>=allowedFrom &&
                !([row[1] isEqual:@"BlockTok network"]&&[row[2] containsString:@"Diag: Diagnostic upload request"]);
        }];
        recent=[recent filteredArrayUsingPredicate:eligible];
        marks=[marks filteredArrayUsingPredicate:eligible];
    }
    return @{@"recent":recent,@"marks":marks,@"flagFields":manual?([QBFlagEvidence copy]?:@{}):@{},
        @"loss":@{@"skipped":@(QBReportSkipped),@"coalesced":@(QBReportCoalesced)},
        @"tiktok":[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"",
        @"ios":UIDevice.currentDevice.systemVersion?:@""};
}

static NSDictionary *QBPreparedPublication(NSDictionary *inputs, NSString *submission, NSUInteger sequence) {
    NSArray *sources=nil;
    NSDictionary *report=QBRedactedReportWithSources(inputs[@"recent"],inputs[@"marks"],@BLOCKTOK_VERSION,
        inputs[@"tiktok"],inputs[@"ios"],inputs[@"flagFields"],inputs[@"loss"],&sources);
    return QBMakePublicationBatch(report,sources,submission,sequence);
}

static void QBDiscardAcknowledgedRows(NSArray *sources) {
    if(!sources.count)return;
    NSMutableOrderedSet *flagTimeline=[QBManualFlagTimeline mutableCopy]?:[NSMutableOrderedSet orderedSet];
    for(NSArray *row in sources){
        if([@[@"Block timing",@"Search",@"For You · Shop",@"For You · Short Drama",@"Search · Short Drama",@"Search · Shop",@"LIVE"] containsObject:row[1]]&&
           QBFlagEvidence[@(QBRawReportOperation(row))]) [flagTimeline addObject:row];
    }
    if(flagTimeline.count>80)[flagTimeline removeObjectsInRange:NSMakeRange(0,flagTimeline.count-80)];
    QBManualFlagTimeline=flagTimeline;
    NSSet *received=[NSSet setWithArray:sources];
    [QBReportTrace removeObjectsInArray:sources];[QBReportMarks removeObjectsInArray:sources];
    [QBReportExternalOpens removeObjectsInArray:sources];[QBReportNativeActions removeObjectsInArray:sources];
    for(NSArray *row in sources){[QBReportContexts removeObject:row];[QBImportantReportRows removeObject:row];[QBFlagScreenRows removeObject:row];}
    for(NSUInteger i=QBTraceReportSources.count;i>0;i--){
        if(![received containsObject:QBTraceReportSources[i-1]])continue;
        [QBTraceReportSources removeObjectAtIndex:i-1];[QBLiveTrace removeObjectAtIndex:i-1];
    }
}

static NSTimer *QBSessionReportTimer;
static NSURLSessionDataTask *QBSessionReportTask;
static BOOL QBConsentPromptInFlight,QBConsentAskedThisLaunch;
static NSString *QBSessionReportToken;
static NSUInteger QBSessionReportSequence;
static NSNumber *QBSessionIssue;
static NSDictionary *QBSessionPendingBatch;
static BOOL QBSessionReportBusy,QBQuickAppendRequested;
static BOOL QBSessionStartMarkerPending;
static NSString *QBSessionLastUploadStatus;
static NSData *QBSessionLastRejectedReport;
static CFTimeInterval QBSessionReportNextAt,QBSessionReportLastAttemptAt,QBSessionReportRetryAfterAt;
static void QBUpdateSessionReporting(void);

static void QBResetDiagnosticBuffers(void) {
    QBReportRevision++;
    QBSessionLastRejectedReport=nil;
    [QBFlagRows removeAllObjects];
    [QBFlagScreenRows removeAllObjects];
    [QBFlagEvidence removeAllObjects];
    [QBImportantReportRows removeAllObjects];
    QBManualFlagTimeline=nil;
    [QBManualAcknowledged removeAllObjects];
    QBManualPendingBatch=nil;
    QBReportSkipped=0;
    QBReportCoalesced=0;
    // Clearing unacknowledged data abandons that batch, including its sequence.
    QBSessionPendingBatch=nil;
    QBSessionReportToken=nil;
    QBSessionIssue=nil;
    QBSessionReportSequence=0;
    [QBSessionReportTask cancel];
}

static BOOL QBSessionUploadDenied(NSHTTPURLResponse *response, NSData *data) {
    if(response.statusCode!=403||!data.length)return NO;
    id result=[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    return [result isKindOfClass:NSDictionary.class]&&[@"automatic_logging_disabled" isEqual:result[@"error"]];
}

static void QBSendSessionBatch(NSDictionary *batch, NSUInteger revision) {
    UIApplication *app=UIApplication.sharedApplication;
    QBSessionReportLastAttemptAt=CACurrentMediaTime();
    __block NSURLSessionDataTask *task=nil;
    __block UIBackgroundTaskIdentifier backgroundTask=UIBackgroundTaskInvalid;
    backgroundTask=[app beginBackgroundTaskWithName:@"BlockTok diagnostic upload" expirationHandler:^{
        [task cancel];
        if(backgroundTask!=UIBackgroundTaskInvalid){
            [app endBackgroundTask:backgroundTask];
            backgroundTask=UIBackgroundTaskInvalid;
        }
    }];
    QBStartDiagnosticUpload();
    task=QBMakePublicationTask(batch,YES,^(NSHTTPURLResponse *response,NSData *data){
        task=nil;
        QBSessionReportTask=nil;
        if(backgroundTask!=UIBackgroundTaskInvalid){
            [app endBackgroundTask:backgroundTask];
            backgroundTask=UIBackgroundTaskInvalid;
        }
        NSNumber *issue=QBPublicationReceipt(batch,response,data);
        BOOL received=issue&&(!QBSessionIssue||[issue isEqual:QBSessionIssue])&&revision==QBReportRevision;
        NSDictionary *rejection=(!received&&QBMayAutoReport()&&QBSessionPendingBatch==batch&&revision==QBReportRevision)?
            QBInvalidPublication(response,data):nil;
        NSDictionary *repair=QBRepairPublication(batch,rejection);
        if(rejection&&![batch[@"repaired"] boolValue])QBSessionLastRejectedReport=batch[@"body"];
        CFTimeInterval now=CACurrentMediaTime();
        if(QBMayAutoReport()&&QBSessionPendingBatch==batch&&revision==QBReportRevision){
            NSInteger status=response.statusCode;
            if(received)QBSessionLastUploadStatus=[NSString stringWithFormat:
                [batch[@"repaired"] boolValue]?@"Recovered upload confirmed in GitHub issue #%ld. The original redacted batch is available to copy locally.":
                                                @"Last automatic upload confirmed in GitHub issue #%ld.",(long)issue.integerValue];
            else if(repair)QBSessionLastUploadStatus=@"Receiver rejected part of this batch. Retrying the compatible events; the original stays on this phone.";
            else if(!status)QBSessionLastUploadStatus=@"No response to the last automatic upload. Waiting to retry.";
            else QBSessionLastUploadStatus=[NSString stringWithFormat:@"Last automatic upload was not confirmed (HTTP %ld). Waiting to retry.",(long)status];
            [NSNotificationCenter.defaultCenter postNotificationName:@"BlockTok.SettingsPolicyChanged" object:nil];
        }
        if(received&&QBMayAutoReport()&&QBSessionPendingBatch==batch){
            QBSessionIssue=issue;
            QBSessionPendingBatch=nil;
            QBSessionReportSequence++;
            QBSessionReportRetryAfterAt=0;
            QBDiscardAcknowledgedRows(batch[@"sources"]);
        }else if(repair&&QBSessionPendingBatch==batch){
            // Receiver rejected before publication: the same ordinal is safe.
            QBSessionPendingBatch=repair;
            QBSessionReportRetryAfterAt=now+QBUploadFailureSeconds;
            QBSessionReportNextAt=QBSessionReportRetryAfterAt;
        }else if(rejection&&QBSessionPendingBatch==batch){
            // Two definitively rejected representations must not wedge the
            // queue. The original batch remains available on this device.
            QBSessionPendingBatch=nil;
            QBDiscardAcknowledgedRows(batch[@"sources"]);
            QBSessionReportRetryAfterAt=now+QBSessionIncidentUploadSeconds;
            QBSessionReportNextAt=QBSessionReportRetryAfterAt;
        }else if(QBSessionPendingBatch==batch){
            QBSessionReportRetryAfterAt=now+MAX(QBSessionIncidentUploadSeconds,QBPublicationRetry(response));
            QBSessionReportNextAt=QBSessionReportRetryAfterAt;
        }
        QBSessionReportBusy=NO;
        QBFinishDiagnosticUpload(received);
        if(revision==QBReportRevision&&QBSessionPendingBatch==batch&&QBSessionUploadDenied(response,data))
            QBInvalidateUploadGrant();
        else QBUpdateSessionReporting();
    });
    QBSessionReportTask=task;
    [task resume];
}

static void QBFlushSessionReport(BOOL handoff) {
    UIApplication *app=UIApplication.sharedApplication;
    if(!QBMayAutoReport()||(!handoff&&app.applicationState!=UIApplicationStateActive)||QBSessionReportBusy)return;
    CFTimeInterval now=CACurrentMediaTime();
    if(now<QBSessionReportRetryAfterAt||
       !QBSessionUploadDue(now,QBSessionReportNextAt,false,handoff||QBQuickAppendRequested,QBSessionReportLastAttemptAt))return;
    QBSessionReportNextAt=now+QBSessionUploadIntervalSeconds;
    QBSessionReportBusy=YES;
    NSUInteger revision=QBReportRevision;
    if(QBSessionPendingBatch){
        QBSendSessionBatch(QBSessionPendingBatch,revision);
        return;
    }
    QBQuickAppendRequested=NO;
    if(!QBSessionReportToken){
        QBSessionReportToken=NSUUID.UUID.UUIDString.lowercaseString;
        QBSessionReportSequence=1;
    }
    NSDictionary *inputs=QBReportInputs(NO);
    NSString *submission=QBSessionReportToken;
    NSUInteger sequence=QBSessionReportSequence;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSDictionary *batch=QBPreparedPublication(inputs,submission,sequence);
        dispatch_async(dispatch_get_main_queue(),^{
            if(batch&&QBMayAutoReport()&&QBReportRevision==revision&&[submission isEqual:QBSessionReportToken]){
                QBSessionPendingBatch=batch;
                QBSendSessionBatch(batch,revision);
            }else{
                QBSessionReportBusy=NO;
                if(!batch&&QBSessionReportLastAttemptAt<=0)QBSessionReportNextAt=CACurrentMediaTime()+QBSessionFirstUploadSeconds;
                if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive)QBUpdateSessionReporting();
            }
        });
    });
}

static void QBUpdateSessionReporting(void) {
    [QBSessionReportTimer invalidate];QBSessionReportTimer=nil;
    if(!QBMayAutoReport()){
        QBAutoReportShareFrom=0;QBAutoReportLastGrantUntil=0;
        QBSessionReportNextAt=0;
        QBQuickAppendRequested=NO;
        QBSessionStartMarkerPending=NO;
        if(!QBAutoReportEnabled()||!QBDeepDiagnostics()){
            QBSessionPendingBatch=nil;QBSessionReportToken=nil;QBSessionIssue=nil;QBSessionReportSequence=0;
            QBSessionLastUploadStatus=nil;
            QBSessionLastRejectedReport=nil;
        }
        [QBSessionReportTask cancel];
        return;
    }
    CFTimeInterval now=CACurrentMediaTime();
    if(QBAutoReportLastGrantUntil<=now||QBAutoReportShareFrom<=0){
        QBAutoReportShareFrom=now;
        QBSessionReportNextAt=0;
        QBSessionStartMarkerPending=!QBSessionIssue&&!QBSessionPendingBatch;
    }
    QBAutoReportLastGrantUntil=QBPolicyGrantUntil;
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        // Only use the background checkpoint while there is actual retained work.
        if(QBSessionPendingBatch||QBReportTrace.count||QBReportMarks.count)QBFlushSessionReport(YES);
        return;
    }
    if(QBSessionStartMarkerPending){
        QBSessionStartMarkerPending=NO;
        // An existing opt-in gets a first batch on relaunch, without including pre-consent events.
        QBTraceRecordAt(@"Interruption",@"Automatic diagnostics session ready | Type: observed",nil,0,nil,CACurrentMediaTime());
    }
    if(QBSessionReportNextAt<=0)QBSessionReportNextAt=now+QBSessionFirstUploadSeconds;
    CFTimeInterval due=QBSessionReportNextAt;
    if(QBQuickAppendRequested)due=MIN(due,QBSessionReportLastAttemptAt+QBSessionIncidentUploadSeconds);
    NSTimeInterval wait=MAX(QBSessionReportBusy?1.0:0.05,MAX(due,QBSessionReportRetryAfterAt)-now);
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

static void QBAskAutoReporting(UIWindow *window,BOOL fromSettings);
static void QBMaybeAskLaunchReporting(void);
static void QBPolicyDidChange(void) {
    QBUpdateSessionReporting();
    [NSNotificationCenter.defaultCenter postNotificationName:@"BlockTok.SettingsPolicyChanged" object:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,800*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        QBMaybeAskLaunchReporting();
    });
}
static void QBAskAutoReporting(UIWindow *window,BOOL fromSettings) {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    if(QBConsentPromptInFlight||(QBDeepDiagnostics()&&QBAutoReportEnabled())||
       QBPolicyGrantUntil<=CACurrentMediaTime()||(!fromSettings&&QBConsentAskedThisLaunch)||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
       !window.isKeyWindow||window.windowScene.activationState!=UISceneActivationStateForegroundActive)return;
    UIViewController *presenter=QBPresenter(window);
    BOOL inSettings=fromSettings&&[presenter isKindOfClass:UINavigationController.class]&&
        [objc_getAssociatedObject(presenter,&QBOwnedPresentationKey) boolValue];
    if(!presenter||(!inSettings&&presenter!=window.rootViewController)||
       presenter.viewIfLoaded.window!=window||presenter.isBeingDismissed||presenter.transitionCoordinator)return;
    NSString *version=BLOCKTOK_PREVIEW_BUILD>0?[NSString stringWithFormat:@"%@ Preview %lu",
        @BLOCKTOK_VERSION,(unsigned long)BLOCKTOK_PREVIEW_BUILD]:@BLOCKTOK_VERSION;
    NSString *message=[NSString stringWithFormat:@"BlockTok %@ is accepting diagnostics. Turning them on helps us investigate missed detections and fix bugs. BlockTok redacts personal information before uploading reports to a public GitHub issue, where anyone can read them. You can turn automatic uploads off in BlockTok Settings.",version];
    UIAlertController *dialog=[UIAlertController alertControllerWithTitle:@"Enable automatic diagnostics?"
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [dialog addAction:[UIAlertAction actionWithTitle:@"Not now" style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action){
        QBConsentPromptInFlight=NO;
        QBUpdateSessionReporting();
        [NSNotificationCenter.defaultCenter postNotificationName:@"BlockTok.SettingsPolicyChanged" object:nil];
    }]];
    [dialog addAction:[UIAlertAction actionWithTitle:@"Enable automatic diagnostics" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){
        if(QBPolicyGrantUntil<=CACurrentMediaTime()){
            QBConsentPromptInFlight=NO;
            [NSNotificationCenter.defaultCenter postNotificationName:@"BlockTok.SettingsPolicyChanged" object:nil];
            return;
        }
        QBAutoReportShareFrom=CACurrentMediaTime();
        [defaults setBool:YES forKey:QBDeepDiagnosticsKey];
        [defaults setObject:@"allow" forKey:QBAutoReportChoiceKey];
        QBUpdateInterruptionMonitor();
        QBConsentPromptInFlight=NO;QBSessionReportNextAt=0;
        QBUpdateSessionReporting();
        [NSNotificationCenter.defaultCenter postNotificationName:@"BlockTok.SettingsPolicyChanged" object:nil];
    }]];
    QBConsentPromptInFlight=YES;QBConsentAskedThisLaunch=YES;
    objc_setAssociatedObject(dialog,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [presenter presentViewController:dialog animated:YES completion:nil];
}

static void QBPreviewReport(UIWindow *window,UIViewController *presenter,UIView *root) {
    if(QBManualReportSending)return;
    NSDictionary *pending=QBManualPendingBatch;
    NSDictionary *inputs=pending?nil:QBReportInputs(YES);
    NSUInteger revision=QBReportRevision;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSDictionary *batch=pending?:QBPreparedPublication(inputs,NSUUID.UUID.UUIDString.lowercaseString,1);
        dispatch_async(dispatch_get_main_queue(),^{
            if(!batch||QBReportRevision!=revision||QBManualReportSending||!QBUpdateCanPresent(window,presenter,root))return;
            QBReportPreviewController *preview=[QBReportPreviewController new];
            preview.batch=batch;
            UINavigationController *navigation=[[UINavigationController alloc] initWithRootViewController:preview];
            objc_setAssociatedObject(navigation,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [presenter presentViewController:navigation animated:YES completion:nil];
        });
    });
}

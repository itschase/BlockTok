#import "BlockTokSessionPolicy.h"

static NSString *QBReportScope(NSString *scope) {
    if([scope isEqual:@"BlockTok network"])return @"network";
    if([scope isEqual:@"Marked miss"])return @"miss";
    if([scope isEqual:@"Interruption"])return @"interruption";
    if([scope isEqual:@"External open"])return @"external";
    if([scope isEqual:@"Presentation"])return @"presentation";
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
              @"observed",@"changed",@"window_key",@"window_resigned",@"shown",@"not_verified",@"state"] containsObject:code])return @[code];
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
    if(linkedHandoff||[scope isEqual:@"miss"]||[scope isEqual:@"external"]||[scope isEqual:@"network"]||
       [code isEqual:@"verification_window"]||[code isEqual:@"timeout"])return 3;
    if([scope isEqual:@"interruption"]||[scope isEqual:@"presentation"]||[scope isEqual:@"feedback"]||
       [code isEqual:@"failed"]||[code isEqual:@"success"]||[code isEqual:@"sent"]||
       [code isEqual:@"pager_request"]||[code isEqual:@"identity_changed"])return 2;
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
                                      NSString *blocktok, NSString *tiktok, NSString *ios, NSArray **selectedSources) {
    NSPredicate *version=[NSPredicate predicateWithFormat:@"SELF MATCHES %@",@"[0-9]{1,3}\\.[0-9]{1,3}(\\.[0-9]{1,3})?"];
    for(id value in @[blocktok?:NSNull.null,tiktok?:NSNull.null,ios?:NSNull.null])
        if(![value isKindOfClass:NSString.class]||![version evaluateWithObject:value])return nil;
    NSArray *ordered=[[NSOrderedSet orderedSetWithArray:[recent arrayByAddingObjectsFromArray:marks]].array sortedArrayWithOptions:NSSortStable usingComparator:
        ^NSComparisonResult(NSArray *a,NSArray *b){return [a[0] compare:b[0]];}];
    NSMutableArray *events=[NSMutableArray array],*sources=[NSMutableArray array];
    for(NSArray *entry in ordered){
        NSString *scope=QBReportScope(entry[1]);
        NSString *event=entry[2];
        if(!scope||[entry[0] doubleValue]>7*86400)continue;
        long long operation=0;
        if([event hasPrefix:@"#"]){
            NSScanner *scanner=[NSScanner scannerWithString:[event substringFromIndex:1]];
            if(![scanner scanLongLong:&operation]||operation<1||operation>100000)operation=0;
        }
        NSArray *details=QBReportDetails(scope,event);
        for(NSString *code in QBReportCodes(scope,event)){
            [events addObject:@[@(llround([entry[0] doubleValue]*1000)),scope,code,@(operation),details]];
            if(selectedSources)[sources addObject:entry];
        }
    }
    // Bound the encoded report too: detailed UI-class traces can otherwise
    // reach the transport limit well before the number-of-events limit.
    NSMutableArray<NSNumber *> *sizes=[NSMutableArray arrayWithCapacity:events.count];
    NSUInteger bytes=512;
    for(NSArray *row in events){
        NSUInteger size=[NSJSONSerialization dataWithJSONObject:row options:0 error:NULL].length+1;
        [sizes addObject:@(size)];bytes+=size;
    }
    for(NSUInteger priority=0;priority<=3;priority++){
        NSUInteger i=0;
        while(i<events.count&&(events.count>600||bytes>143360)){
            if(QBReportEventPriority(events[i])!=priority){i++;continue;}
            // A session batch is acknowledged by raw event, so its projected
            // rows must stay together even at the redacted budget boundary.
            if(selectedSources){
                NSArray *source=sources[i];
                for(NSUInteger j=sources.count;j>0;j--){
                    NSUInteger at=j-1;
                    if(![sources[at] isEqual:source])continue;
                    bytes-=sizes[at].unsignedIntegerValue;
                    [sizes removeObjectAtIndex:at];[events removeObjectAtIndex:at];[sources removeObjectAtIndex:at];
                }
                i=0;
            }else{
                bytes-=sizes[i].unsignedIntegerValue;
                [sizes removeObjectAtIndex:i];[events removeObjectAtIndex:i];
            }
        }
    }
    if(!events.count)return nil;
    if(selectedSources)*selectedSources=[NSOrderedSet orderedSetWithArray:sources].array;
    return @{@"schema":@2,@"blocktok":blocktok,@"tiktok":tiktok,@"ios":ios,@"events":events};
}

static NSDictionary *QBRedactedReport(NSArray<NSArray *> *recent, NSArray<NSArray *> *marks,
                                      NSString *blocktok, NSString *tiktok, NSString *ios) {
    return QBRedactedReportWithSources(recent,marks,blocktok,tiktok,ios,NULL);
}

@interface QBReportPreviewController : UIViewController
@property(nonatomic,copy) NSDictionary *report;
@property(nonatomic,strong) UIBarButtonItem *sendButton;
@property(nonatomic,strong) UIButton *uploadIcon;
@property(nonatomic,strong) NSTimer *uploadStatusTimer;
@property(nonatomic,copy) NSString *uploadError;
@end

@implementation QBReportPreviewController {
    QBUploadIndicator _uploadStatus;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"Redacted diagnostics";
    self.view.backgroundColor=UIColor.systemBackgroundColor;
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
        target:self action:@selector(cancel)];
    self.sendButton=[[UIBarButtonItem alloc] initWithTitle:@"Send" style:UIBarButtonItemStyleDone target:self action:@selector(upload)];
    self.navigationItem.rightBarButtonItem=self.sendButton;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(uploadMotionChanged:)
        name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
    UITextView *preview=[UITextView new];
    preview.editable=NO;
    preview.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    preview.adjustsFontForContentSizeCategory=YES;
    preview.translatesAutoresizingMaskIntoConstraints=NO;
    NSMutableString *content=[NSMutableString stringWithFormat:
        @"All diagnostic logs redact personal information, and are uploaded as an issue in github.com/itschase/blocktok\n\nBlockTok %@ · TikTok %@ · iOS %@\n\n",
        self.report[@"blocktok"],self.report[@"tiktok"],self.report[@"ios"]];
    for(NSArray *entry in self.report[@"events"])
        [content appendFormat:@"%@ · %@ · %@%@%@\n",entry[0],entry[1],entry[2],
            [entry[3] integerValue]?[NSString stringWithFormat:@" · #%@",entry[3]]:@"",
            [entry[4] count]?[NSString stringWithFormat:@" · %@",[entry[4] componentsJoinedByString:@", "]]:@""];
    preview.text=content;
    [self.view addSubview:preview];
    UILayoutGuide *safe=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [preview.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [preview.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [preview.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [preview.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]]];
}
- (void)uploadMotionChanged:(__unused NSNotification *)notice {
    if(self.uploadIcon)QBDiagnosticUploadMotion(self.uploadIcon,(QBUploadPhase)self.uploadIcon.tag,self.viewIfLoaded.window!=nil);
}
- (void)refreshUploadStatus {
    [self.uploadStatusTimer invalidate];self.uploadStatusTimer=nil;
    double now=CACurrentMediaTime();
    QBUploadPhase phase=QBUploadCurrentPhase(_uploadStatus,now);
    double next=QBUploadNextChange(_uploadStatus,now);
    if(next>0){
        __weak QBReportPreviewController *weakSelf=self;
        self.uploadStatusTimer=[NSTimer timerWithTimeInterval:MAX(0.01,next-now)
            repeats:NO block:^(__unused NSTimer *timer){ [weakSelf refreshUploadStatus]; }];
        [NSRunLoop.mainRunLoop addTimer:self.uploadStatusTimer forMode:NSRunLoopCommonModes];
    }
    self.sendButton.enabled=phase==QBUploadIdle;
    self.title=phase==QBUploadSending?@"Uploading diagnostics":
        phase==QBUploadReceived?@"Diagnostics received":@"Redacted diagnostics";
    if(phase==QBUploadIdle){
        QBDiagnosticUploadMotion(self.uploadIcon,QBUploadIdle,NO);
        self.uploadIcon=nil;
        self.navigationItem.rightBarButtonItem=self.sendButton;
        NSString *error=self.uploadError;self.uploadError=nil;
        if(error)[self notice:@"Report not confirmed" message:error];
        return;
    }
    if(!self.uploadIcon){
        UIButton *icon=[UIButton buttonWithType:UIButtonTypeCustom];
        icon.translatesAutoresizingMaskIntoConstraints=NO;
        icon.userInteractionEnabled=NO;
        icon.accessibilityLabel=@"Diagnostic upload status";
        icon.accessibilityTraits=UIAccessibilityTraitStaticText;
        [NSLayoutConstraint activateConstraints:@[[icon.widthAnchor constraintEqualToConstant:44],
            [icon.heightAnchor constraintEqualToConstant:44]]];
        self.uploadIcon=icon;
        self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithCustomView:icon];
    }
    BOOL announce=self.uploadIcon.tag!=phase;
    QBApplyUploadIcon(self.uploadIcon,phase,YES);
    if(announce&&self.viewIfLoaded.window&&!self.isBeingDismissed&&!self.navigationController.isBeingDismissed)
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,self.uploadIcon.accessibilityValue);
}
- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)notice:(NSString *)title message:(NSString *)message {
    if(!self.viewIfLoaded.window||self.presentedViewController||self.isBeingDismissed||self.navigationController.isBeingDismissed)return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    objc_setAssociatedObject(alert,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)upload {
    if(QBUploadCurrentPhase(_uploadStatus,CACurrentMediaTime())!=QBUploadIdle||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
       !self.viewIfLoaded.window||self.isBeingDismissed||self.navigationController.isBeingDismissed)return;
    NSData *body=[NSJSONSerialization dataWithJSONObject:self.report options:0 error:NULL];
    if(!body.length||body.length>147456){[self notice:@"Report unavailable" message:@"The report exceeded the size limit."];return;}
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://apps.itschase.workers.dev/api/blocktok/v1/reports"]];
    request.HTTPMethod=@"POST";
    request.HTTPBody=body;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:@"public-github-v1" forHTTPHeaderField:@"BlockTok-Report-Visibility"];
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPShouldSetCookies=NO;
    config.HTTPCookieStorage=nil;
    config.URLCredentialStorage=nil;
    config.URLCache=nil;
    config.timeoutIntervalForRequest=10;
    config.timeoutIntervalForResource=20;
    // This bounded delegate refuses redirects from the reporting host.
    QBUpdateRequest *delegate=[QBUpdateRequest new];
    delegate.limit=1024;
    delegate.data=[NSMutableData data];
    [delegate beginTrace:@"Diagnostic upload request"];
    QBUploadBegin(&_uploadStatus,CACurrentMediaTime());
    [self refreshUploadStatus];
    QBStartDiagnosticUpload();
    __weak QBReportPreviewController *weakSelf=self;
    delegate.reply=^(NSHTTPURLResponse *response, NSData *data){
        QBReportPreviewController *controller=weakSelf;
        id payload=(response.statusCode==201&&data.length)?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;
        NSString *idText=[payload isKindOfClass:NSDictionary.class]&&[payload[@"id"] isKindOfClass:NSString.class]?payload[@"id"]:nil;
        BOOL received=idText.length==36&&[[NSUUID alloc] initWithUUIDString:idText]!=nil;
        QBFinishDiagnosticUpload(received);
        if(controller){
            if(!received)controller.uploadError=response.statusCode==429?
                @"Too many reports were sent recently. Try again in a minute.":
                @"The server did not confirm receipt. You can try again from the preview.";
            QBUploadFinish(&controller->_uploadStatus,CACurrentMediaTime(),received);
            [controller refreshUploadStatus];
        }
    };
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:delegate delegateQueue:NSOperationQueue.mainQueue];
    [[session dataTaskWithRequest:request] resume];
}
@end

static NSString *const QBAutoReportChoiceKey=@"com.itschase.blocktok.automatic-public-reporting.v1";
static CFTimeInterval QBAutoReportShareFrom;
static CFTimeInterval QBAutoReportLastGrantUntil;
static BOOL QBAutoReportEnabled(void) {
    return [[NSUserDefaults.standardUserDefaults stringForKey:QBAutoReportChoiceKey] isEqualToString:@"allow"];
}
static BOOL QBMayAutoReport(void) {
    return QBAutomaticDiagnosticsAllowed(QBDeepDiagnostics(),QBAutoReportEnabled(),QBPolicyGrantUntil,CACurrentMediaTime());
}
static NSDictionary *QBReportSnapshot(NSArray **selectedSources) {
    NSArray *recent=[[(QBReportTrace?:@[]) arrayByAddingObjectsFromArray:QBReportContexts.array?:@[]]
        arrayByAddingObjectsFromArray:QBReportNativeActions?:@[]];
    NSArray *marks=[(QBReportMarks?:@[]) arrayByAddingObjectsFromArray:QBReportExternalOpens?:@[]];
    if(QBAutoReportShareFrom>0){
        NSPredicate *eligible=[NSPredicate predicateWithBlock:^BOOL(NSArray *row,__unused NSDictionary *bindings){
            return QBLiveTraceEpoch+[row[0] doubleValue]>=QBAutoReportShareFrom;
        }];
        recent=[recent filteredArrayUsingPredicate:eligible];
        marks=[marks filteredArrayUsingPredicate:eligible];
    }
    return QBRedactedReportWithSources(recent,marks,@BLOCKTOK_VERSION,
        [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"],UIDevice.currentDevice.systemVersion,selectedSources);
}

static NSTimer *QBSessionReportTimer;
static NSURLSessionDataTask *QBSessionReportTask;
static BOOL QBConsentPromptInFlight,QBConsentAskedThisLaunch;
static NSString *QBSessionReportToken;
static const NSTimeInterval QBSessionReportInterval=QBSessionUploadIntervalSeconds;
static BOOL QBSessionReportBusy,QBSessionReportOpened;
static CFTimeInterval QBSessionReportNextAt;
static CFTimeInterval QBSessionReportLastAttemptAt;
static CFTimeInterval QBSessionReportRetryAfterAt;
static void QBUpdateSessionReporting(void);
static void QBDiscardAcknowledgedRows(NSArray *sources) {
    if(!sources.count)return;
    NSSet *received=[NSSet setWithArray:sources];
    [QBReportTrace removeObjectsInArray:sources];[QBReportMarks removeObjectsInArray:sources];
    [QBReportExternalOpens removeObjectsInArray:sources];[QBReportNativeActions removeObjectsInArray:sources];
    for(NSArray *row in sources)[QBReportContexts removeObject:row];
    for(NSUInteger i=QBTraceReportSources.count;i>0;i--){
        if(![received containsObject:QBTraceReportSources[i-1]])continue;
        [QBTraceReportSources removeObjectAtIndex:i-1];[QBLiveTrace removeObjectAtIndex:i-1];
    }
}
static void QBFlushSessionReport(BOOL handoff) {
    UIApplication *app=UIApplication.sharedApplication;
    if(!QBMayAutoReport()||(!handoff&&app.applicationState!=UIApplicationStateActive))return;
    CFTimeInterval now=CACurrentMediaTime();
    if(now<QBSessionReportRetryAfterAt)return;
    if(!QBSessionUploadDue(now,QBSessionReportNextAt,QBSessionReportBusy,handoff,QBSessionReportLastAttemptAt))return;
    QBSessionReportNextAt=now+QBSessionReportInterval;
    if(!QBSessionReportToken){
        QBSessionReportToken=NSUUID.UUID.UUIDString;
        QBTraceEvent(@"Interruption",@"Session became active | Type: observed",nil);
    }
    NSArray *sources=nil;
    NSDictionary *snapshot=QBReportSnapshot(&sources);
    if(!snapshot||!sources.count)return;
    BOOL opening=!QBSessionReportOpened;
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:
        [NSURL URLWithString:@"https://apps.itschase.workers.dev/api/blocktok/v1/session"]];
    request.HTTPMethod=opening?@"POST":@"PATCH";
    request.HTTPBody=[NSJSONSerialization dataWithJSONObject:snapshot options:0 error:NULL];
    if(!request.HTTPBody.length)return;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:QBSessionReportToken forHTTPHeaderField:@"BlockTok-Session"];
    [request setValue:[NSString stringWithFormat:@"%lu",(unsigned long)BLOCKTOK_PREVIEW_BUILD]
        forHTTPHeaderField:@"BlockTok-Preview"];
    [request setValue:@"public-session-v1" forHTTPHeaderField:@"BlockTok-Report-Visibility"];
    NSURLSessionConfiguration *config=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPShouldSetCookies=NO;config.HTTPCookieStorage=nil;config.URLCredentialStorage=nil;config.URLCache=nil;
    config.timeoutIntervalForRequest=15;config.timeoutIntervalForResource=45;
    QBUpdateRequest *delegate=[QBUpdateRequest new];
    delegate.limit=1024;delegate.data=[NSMutableData data];
    __block NSURLSessionDataTask *task=nil;
    __block UIBackgroundTaskIdentifier backgroundTask=UIBackgroundTaskInvalid;
    backgroundTask=[app beginBackgroundTaskWithName:@"BlockTok diagnostic upload" expirationHandler:^{
        [task cancel];
        if(backgroundTask!=UIBackgroundTaskInvalid){
            [app endBackgroundTask:backgroundTask];
            backgroundTask=UIBackgroundTaskInvalid;
        }
    }];
    QBSessionReportBusy=YES;
    QBSessionReportLastAttemptAt=now;
    [delegate beginTrace:@"Diagnostic upload request"];
    QBStartDiagnosticUpload();
    delegate.reply=^(NSHTTPURLResponse *response,NSData *data){
        task=nil;QBSessionReportTask=nil;
        if(backgroundTask!=UIBackgroundTaskInvalid){
            [app endBackgroundTask:backgroundTask];
            backgroundTask=UIBackgroundTaskInvalid;
        }
        id result=data.length?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;
        BOOL hasIssue=[result isKindOfClass:NSDictionary.class]&&[result[@"issue"] isKindOfClass:NSNumber.class]&&[result[@"issue"] integerValue]>0;
        if(hasIssue)QBSessionReportOpened=YES;
        // A POST 200 can mean that only an existing issue was found. Do
        // not discard any rows until the opening body or append is confirmed.
        BOOL received=QBSessionReceiptAcknowledges(opening,response.statusCode,hasIssue);
        if(received&&QBAutoReportEnabled()){
            QBSessionReportRetryAfterAt=0;
            QBDiscardAcknowledgedRows(sources);
        }else if(response.statusCode==429){
            double retry=[[response valueForHTTPHeaderField:@"Retry-After"] doubleValue];
            QBSessionReportRetryAfterAt=CACurrentMediaTime()+MIN(86400,MAX(30,retry));
            QBSessionReportNextAt=QBSessionReportRetryAfterAt;
        }else{
            QBSessionReportNextAt=CACurrentMediaTime()+QBSessionIncidentUploadSeconds;
        }
        QBSessionReportBusy=NO;
        QBFinishDiagnosticUpload(received);
        QBUpdateSessionReporting();
    };
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:delegate delegateQueue:NSOperationQueue.mainQueue];
    task=[session dataTaskWithRequest:request];
    QBSessionReportTask=task;
    [task resume];
}

static void QBUpdateSessionReporting(void) {
    [QBSessionReportTimer invalidate];QBSessionReportTimer=nil;
    if(!QBMayAutoReport()){
        QBAutoReportShareFrom=0;QBAutoReportLastGrantUntil=0;
        QBSessionReportNextAt=0;
        [QBSessionReportTask cancel];
        return;
    }
    CFTimeInterval now=CACurrentMediaTime();
    if(QBAutoReportLastGrantUntil<=now||QBAutoReportShareFrom<=0){
        QBAutoReportShareFrom=now;
        QBSessionReportNextAt=0;
    }
    QBAutoReportLastGrantUntil=QBPolicyGrantUntil;
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        QBFlushSessionReport(YES);
        return;
    }
    if(QBSessionReportNextAt<=0)QBSessionReportNextAt=now+QBSessionFirstUploadSeconds;
    NSTimeInterval wait=MAX(QBSessionReportBusy?1.0:0.05,MAX(QBSessionReportNextAt,QBSessionReportRetryAfterAt)-now);
    wait=MAX(0.01,MIN(wait,QBPolicyGrantUntil-now));
    QBSessionReportTimer=[NSTimer timerWithTimeInterval:wait repeats:NO block:^(__unused NSTimer *timer){
        QBFlushSessionReport(NO);
        QBUpdateSessionReporting();
    }];
    [NSRunLoop.mainRunLoop addTimer:QBSessionReportTimer forMode:NSRunLoopCommonModes];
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
        QBTraceEvent(@"Interruption",@"Session became active | Type: observed",nil);
        QBUpdateSessionReporting();
        [NSNotificationCenter.defaultCenter postNotificationName:@"BlockTok.SettingsPolicyChanged" object:nil];
    }]];
    QBConsentPromptInFlight=YES;QBConsentAskedThisLaunch=YES;
    objc_setAssociatedObject(dialog,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [presenter presentViewController:dialog animated:YES completion:nil];
}

static void QBPreviewReport(UIWindow *window,UIViewController *presenter,UIView *root) {
    NSArray *recent=[[(QBReportTrace?:@[]) arrayByAddingObjectsFromArray:QBReportContexts.array?:@[]]
        arrayByAddingObjectsFromArray:QBReportNativeActions?:@[]];
    NSArray *marks=[(QBReportMarks?:@[]) arrayByAddingObjectsFromArray:QBReportExternalOpens?:@[]];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if(!QBUpdateCanPresent(window,presenter,root))return;
        NSDictionary *report=QBRedactedReport(recent,marks,@BLOCKTOK_VERSION,
            [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"],UIDevice.currentDevice.systemVersion);
        if(!report)return;
        QBReportPreviewController *preview=[QBReportPreviewController new];
        preview.report=report;
        UINavigationController *navigation=[[UINavigationController alloc] initWithRootViewController:preview];
        objc_setAssociatedObject(navigation,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [presenter presentViewController:navigation animated:YES completion:nil];
    });
}

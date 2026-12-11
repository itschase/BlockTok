static NSString *QBReportScope(NSString *scope) {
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
        @[@"blocked by playback",@"state"],@[@"touch ended",@"observed"],
        @[@"evidence detected",@"matched"],@[@"Shop signal verified",@"matched"],
        @[@"native renderer visible but not bound",@"not_verified"],@[@"post not verified as organic video",@"not_verified"],
        @[@"no native",@"signal_absent"],@[@"No native",@"signal_absent"],@[@"No qualifying",@"signal_absent"]
    ])if([event containsString:pair[0]])return @[pair[1]];
    return @[@"observed"];
}

static NSArray<NSString *> *QBReportDetails(NSString *scope, NSString *event) {
    NSMutableOrderedSet<NSString *> *details=[NSMutableOrderedSet orderedSet];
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
    if([event containsString:@"UI class: "]||[event containsString:@"Native selector: "]){
        NSRegularExpression *syntax=[NSRegularExpression regularExpressionWithPattern:
            @"\\A(?:UI class: [A-Za-z_$][A-Za-z0-9_.$]{0,159}|Native selector: [A-Za-z_][A-Za-z0-9_:]{0,119})\\z"
            options:0 error:NULL];
        for(NSString *piece in [event componentsSeparatedByString:@" | "]){
            if(details.count>=20)break;
            if([syntax numberOfMatchesInString:piece options:0 range:NSMakeRange(0,piece.length)]==1)[details addObject:piece];
        }
    }
    NSArray *values=details.array;
    return values.count>20?[values subarrayWithRange:NSMakeRange(0,20)]:values;
}

static NSDictionary *QBRedactedReport(NSArray<NSArray *> *recent, NSArray<NSArray *> *marks,
                                      NSString *blocktok, NSString *tiktok, NSString *ios) {
    NSPredicate *version=[NSPredicate predicateWithFormat:@"SELF MATCHES %@",@"[0-9]{1,3}\\.[0-9]{1,3}(\\.[0-9]{1,3})?"];
    for(id value in @[blocktok?:NSNull.null,tiktok?:NSNull.null,ios?:NSNull.null])
        if(![value isKindOfClass:NSString.class]||![version evaluateWithObject:value])return nil;
    NSArray *ordered=[[NSOrderedSet orderedSetWithArray:[recent arrayByAddingObjectsFromArray:marks]].array sortedArrayUsingComparator:
        ^NSComparisonResult(NSArray *a,NSArray *b){return [a[0] compare:b[0]];}];
    NSMutableArray *events=[NSMutableArray array];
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
        for(NSString *code in QBReportCodes(scope,event))
            [events addObject:@[@(llround([entry[0] doubleValue]*1000)),scope,code,@(operation),details]];
    }
    while(events.count>600){
        NSUInteger index=[events indexOfObjectPassingTest:^BOOL(NSArray *row,__unused NSUInteger idx,__unused BOOL *stop){
            return ![row[1] isEqual:@"miss"]&&![row[1] isEqual:@"external"]&&![row[1] isEqual:@"feedback"];
        }];
        [events removeObjectAtIndex:index==NSNotFound?0:index];
    }
    if(!events.count)return nil;
    return @{@"schema":@2,@"blocktok":blocktok,@"tiktok":tiktok,@"ios":ios,@"events":events};
}

@interface QBReportPreviewController : UIViewController
@property(nonatomic,copy) NSDictionary *report;
@property(nonatomic,strong) UIBarButtonItem *sendButton;
- (void)confirmPublicIssue;
- (void)upload:(BOOL)publicIssue;
@end

@implementation QBReportPreviewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"Redacted diagnostics";
    self.view.backgroundColor=UIColor.systemBackgroundColor;
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
        target:self action:@selector(cancel)];
    __weak QBReportPreviewController *weakSelf=self;
    self.sendButton=[[UIBarButtonItem alloc] initWithTitle:@"Send" image:nil primaryAction:nil menu:
        [UIMenu menuWithTitle:@"Send diagnostics" children:@[
            [UIAction actionWithTitle:@"Send privately" image:[UIImage systemImageNamed:@"lock"] identifier:nil
                handler:^(__unused UIAction *action){[weakSelf upload:NO];}],
            [UIAction actionWithTitle:@"Create public GitHub issue" image:[UIImage systemImageNamed:@"globe"] identifier:nil
                handler:^(__unused UIAction *action){[weakSelf confirmPublicIssue];}]
        ]]];
    self.navigationItem.rightBarButtonItem=self.sendButton;
    UITextView *preview=[UITextView new];
    preview.editable=NO;
    preview.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    preview.adjustsFontForContentSizeCategory=YES;
    preview.translatesAutoresizingMaskIntoConstraints=NO;
    NSMutableString *content=[NSMutableString stringWithFormat:
        @"Choose a private seven-day report or explicitly opt in to a public GitHub issue. Public reports omit extra runtime class and selector names and may drop older entries to fit GitHub. Times are milliseconds since logging began.\n\nBlockTok %@ · TikTok %@ · iOS %@\n\n",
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
- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)notice:(NSString *)title message:(NSString *)message {
    if(!self.viewIfLoaded.window||self.presentedViewController||self.isBeingDismissed||self.navigationController.isBeingDismissed)return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    objc_setAssociatedObject(alert,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)confirmPublicIssue {
    if(!self.viewIfLoaded.window||self.presentedViewController||!self.sendButton.enabled)return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Create a public GitHub issue?"
        message:@"Anyone can read and copy this redacted report on GitHub. The server copy expires after 7 days, but the public GitHub copy does not. Nothing is posted unless you confirm." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    __weak QBReportPreviewController *weakSelf=self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Send for public posting" style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action){[weakSelf upload:YES];}]];
    objc_setAssociatedObject(alert,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)upload:(BOOL)publicIssue {
    if(!QBDeepDiagnostics()||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
       !self.viewIfLoaded.window||self.isBeingDismissed||self.navigationController.isBeingDismissed)return;
    if(!self.sendButton.enabled)return;
    NSDictionary *payload=self.report;
    if(publicIssue){
        NSMutableDictionary *copy=[payload mutableCopy];
        copy[@"schema"]=@3;
        copy[@"publication"]=@"github_public";
        NSMutableArray *events=[NSMutableArray array];
        for(NSArray *entry in payload[@"events"]){
            NSMutableArray *details=[NSMutableArray array];
            for(NSString *detail in entry[4])
                if(![detail hasPrefix:@"UI class: "]&&![detail hasPrefix:@"Native selector: "])[details addObject:detail];
            [events addObject:@[entry[0],entry[1],entry[2],entry[3],details]];
        }
        copy[@"events"]=events;
        while(events.count>1&&[NSJSONSerialization dataWithJSONObject:copy options:0 error:NULL].length>53000)
            [events removeObjectsInRange:NSMakeRange(0,MIN(events.count-1,25))];
        payload=copy;
    }
    NSData *body=[NSJSONSerialization dataWithJSONObject:payload options:0 error:NULL];
    if(!body.length||body.length>147456){[self notice:@"Report unavailable" message:@"The report exceeded the size limit."];return;}
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://apps.itschase.workers.dev/api/blocktok/v1/reports"]];
    request.HTTPMethod=@"POST";
    request.HTTPBody=body;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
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
    self.sendButton.enabled=NO;
    self.title=@"Sending diagnostics…";
    __weak QBReportPreviewController *weakSelf=self;
    delegate.reply=^(NSHTTPURLResponse *response, NSData *data){
        QBReportPreviewController *controller=weakSelf;
        controller.sendButton.enabled=YES;
        controller.title=@"Redacted diagnostics";
        id payload=(response.statusCode==201&&data.length)?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;
        NSString *idText=[payload isKindOfClass:NSDictionary.class]&&[payload[@"id"] isKindOfClass:NSString.class]?payload[@"id"]:nil;
        if(idText.length==36&&[[NSUUID alloc] initWithUUIDString:idText]){
            [controller notice:publicIssue?@"Queued for public posting":@"Diagnostics sent" message:[@"Report ID: " stringByAppendingString:idText]];
        }else{
            NSString *message=response.statusCode==429?@"Too many reports were sent recently. Try again in a minute.":
                @"The server did not confirm receipt. You can try again from the preview.";
            [controller notice:@"Report not confirmed" message:message];
        }
    };
    NSURLSession *session=[NSURLSession sessionWithConfiguration:config delegate:delegate delegateQueue:NSOperationQueue.mainQueue];
    [[session dataTaskWithRequest:request] resume];
}
@end

static void QBPreviewReport(UIWindow *window,UIViewController *presenter,UIView *root) {
    NSArray *recent=[[(QBReportTrace?:@[]) arrayByAddingObjectsFromArray:QBReportContexts.array?:@[]]
        arrayByAddingObjectsFromArray:QBReportNativeActions?:@[]];
    NSArray *marks=[(QBReportMarks?:@[]) arrayByAddingObjectsFromArray:QBReportExternalOpens?:@[]];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if(!QBDeepDiagnostics()||!QBUpdateCanPresent(window,presenter,root))return;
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

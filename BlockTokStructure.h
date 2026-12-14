// Included after the trace helpers. UIKit reads stay on the main thread,
// and run only from coalesced, existing playback and presentation callbacks.
@interface QBVisibleVisit : NSObject
@property(nonatomic) NSUInteger number;
@property(nonatomic,copy) NSString *identity;
@property(nonatomic,copy) NSString *surface;
@property(nonatomic,weak) UIView *root;
@property(nonatomic) BOOL scheduled;
@property(nonatomic,copy) NSDictionary<NSString *,NSArray *> *nodes;
@property(nonatomic,copy) NSString *coverage;
@property(nonatomic) CFTimeInterval sampledAt;
@property(nonatomic) CFTimeInterval rendererAt;
@property(nonatomic,strong) NSMutableDictionary<NSString *,NSNumber *> *operations;
@property(nonatomic,strong) NSMutableDictionary<NSString *,NSString *> *lastStage;
@end
@implementation QBVisibleVisit
@end

static char QBVisibleVisitKey;
static NSUInteger QBVisitSequence,QBTimelineSequence;
static QBVisibleVisit *QBPlaybackVisit(UIViewController *owner, NSString *surface, NSString *identity) {
    if(!QBDeepDiagnostics()||!owner||!identity.length)return nil;
    QBVisibleVisit *visit=objc_getAssociatedObject(owner,&QBVisibleVisitKey);
    if(visit.root==owner.viewIfLoaded&&[visit.identity isEqual:identity]&&[visit.surface isEqual:surface])return visit;
    visit=[QBVisibleVisit new];
    visit.number=++QBVisitSequence;
    visit.root=owner.viewIfLoaded;
    visit.identity=identity;
    visit.surface=surface;
    visit.operations=[NSMutableDictionary dictionary];
    visit.lastStage=[NSMutableDictionary dictionary];
    objc_setAssociatedObject(owner,&QBVisibleVisitKey,visit,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return visit;
}

static NSUInteger QBVisitOperation(QBVisibleVisit *visit, NSString *lane) {
    if(!visit)return 0;
    NSNumber *operation=visit.operations[lane];
    if(!operation){operation=@(++QBTimelineSequence);visit.operations[lane]=operation;}
    return operation.unsignedIntegerValue;
}

static void QBFlowAt(NSString *lane, NSString *code, NSString *detail, NSUInteger visit,
                     NSUInteger operation, CFTimeInterval now) {
    if(!QBDeepDiagnostics()||!operation)return;
    NSString *event=[NSString stringWithFormat:@"#%lu | Type: %@ | Diag: %@",
        (unsigned long)operation,code,detail?:@""];
    QBTraceRecordAt(lane,event,nil,visit,nil,now);
}

static void QBFlow(QBVisibleVisit *visit, NSString *lane, NSString *code, NSString *detail) {
    if(!visit||!QBDeepDiagnostics())return;
    NSString *stage=detail?:@"";
    NSString *key=[lane stringByAppendingFormat:@"/%@",code];
    if([visit.lastStage[key] isEqual:stage]){QBReportCoalesced++;return;}
    visit.lastStage[key]=stage;
    QBFlowAt(lane,code,detail,visit.number,QBVisitOperation(visit,lane),CACurrentMediaTime());
}

// Schema v3 expects a JSON boolean, not a boxed C integer comparison.
static NSNumber *QBStructureAttachmentFlag(BOOL attached) {
    return attached ? @YES : @NO;
}

static NSString *QBStructureClass(UIView *view) {
    if(!view)return @"None";
    NSString *name=NSStringFromClass(view.class);
    static NSRegularExpression *syntax;
    static dispatch_once_t once;
    dispatch_once(&once,^{syntax=[NSRegularExpression regularExpressionWithPattern:
        @"\\A[A-Za-z_$][A-Za-z0-9_.$]{0,95}\\z" options:0 error:NULL];});
    if(name.length>96||![syntax numberOfMatchesInString:name options:0 range:NSMakeRange(0,name.length)])return @"Unknown";
    return name;
}

static NSString *QBStructureRole(UIView *view, NSString *name, BOOL root) {
    if(root)return @"surface";
    if([name containsString:@"Auction"]||([name containsString:@"Live"]&&[name containsString:@"Bid"]))
        return @"auction_candidate";
    if([name containsString:@"LivePreviewPage"]||[name containsString:@"LongPressMenu"]||
       [name containsString:@"LiveShare"]||[name containsString:@"LiveDislike"])return @"overlay";
    if([name hasPrefix:@"WK"]||[name containsString:@"Metal"]||[name isEqual:@"MTKView"]||
       [name containsString:@"Canvas"])return @"container";
    if([name containsString:@"PlayerView"])return @"player";
    if([name containsString:@"Anchor"]||[name containsString:@"Commerce"]||
       [name containsString:@"Shop"]||[name containsString:@"Product"])return @"commerce";
    if([name containsString:@"CoverView"]||[name containsString:@"Popup"])return @"overlay";
    if([view isKindOfClass:UIControl.class])return @"control";
    if([view isKindOfClass:UILabel.class])return @"label";
    return nil;
}

static NSString *QBStructureRegion(CGRect rect, CGRect viewport) {
    if(!CGRectIntersectsRect(rect,viewport))return @"offscreen";
    CGFloat x=(CGRectGetMidX(rect)-CGRectGetMinX(viewport))/CGRectGetWidth(viewport);
    CGFloat y=(CGRectGetMidY(rect)-CGRectGetMinY(viewport))/CGRectGetHeight(viewport);
    if(y<0.3)return @"top";
    if(y>0.7)return @"bottom";
    if(x<0.25)return @"left";
    if(x>0.75)return @"right";
    return @"center";
}

static NSString *QBPlaybackEvidence(UIView *root) {
    if(!QBVisible(root)||!root.window.isKeyWindow||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return @"Playback evidence unavailable";
    NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:root];
    CFTimeInterval deadline=CACurrentMediaTime()+0.001;
    BOOL playerVisible=NO;
    for(NSUInteger i=0;i<views.count&&CACurrentMediaTime()<deadline;i++){
        UIView *view=views[i];
        if(view.hidden||view.alpha<0.05||
           !CGRectIntersectsRect([view convertRect:view.bounds toView:root],root.bounds))continue;
        if(QBCenter(view,root)){
            if([NSStringFromClass(view.class) containsString:@"PlayerView"])playerVisible=YES;
            if([view.layer isKindOfClass:AVPlayerLayer.class]){
                AVPlayerLayer *layer=(AVPlayerLayer *)view.layer;
                if(layer.readyForDisplay&&layer.player.timeControlStatus==AVPlayerTimeControlStatusPlaying&&
                   layer.player.rate>0)return @"Player playing";
                playerVisible=YES;
            }
        }
        for(UIView *child in view.subviews){
            if(views.count>=80)break;
            [views addObject:child];
        }
    }
    return playerVisible?@"Player visible":@"Playback evidence unavailable";
}

static void QBRecordStructure(QBVisibleVisit *visit, NSString *surface, NSString *coverage, NSArray *nodes, NSUInteger operation) {
    NSString *event=[NSString stringWithFormat:@"#%lu | Type: observed | %@ %@",
        (unsigned long)operation,surface,coverage];
    QBTraceRecordAt(@"Playback structure",event,nil,visit.number,
        @{@"kind":@"ui",@"surface":surface,@"coverage":coverage,@"nodes":nodes},CACurrentMediaTime());
}

// An explicit Flag can take a deeper one-shot sample than the periodic delta.
// Record only runtime symbols, roles, and coarse positions. No label values,
// accessibility descriptions, images, identifiers, frame coordinates or input.
static void QBFlagScreenSnapshot(UIView *root, NSString *surface, NSUInteger visit, NSUInteger operation) {
    UIWindow *window=root.window;
    if(!operation||!QBDeepDiagnostics()||!window.isKeyWindow||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||!QBVisible(root))return;
    if([QBStructureClass(root) hasPrefix:@"OECTuring"])return;
    // Explicit Flag has a deeper but bounded snapshot budget. Each wire row
    // still holds at most 12 structural nodes for the existing receiver.
    const NSUInteger nodeLimit=240, scanLimit=1280;
    CFTimeInterval deadline=CACurrentMediaTime()+0.012;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:root];
    NSMutableArray<NSValue *> *clips=[NSMutableArray arrayWithObject:[NSValue valueWithCGRect:window.bounds]];
    NSMutableArray *critical=[NSMutableArray array],*high=[NSMutableArray array],*normal=[NSMutableArray array];
    NSMutableSet *seen=[NSMutableSet set];
    BOOL truncated=NO,opaque=NO,auction=NO;
    for(NSUInteger i=0;i<queue.count;i++){
        if(CACurrentMediaTime()>deadline){truncated=YES;break;}
        UIView *view=queue[i];
        if(view.hidden||view.alpha<0.05||view.window!=window)continue;
        CGRect clip=clips[i].CGRectValue,frame=[view convertRect:view.bounds toView:window];
        CGRect visible=CGRectIntersection(frame,clip);
        if(CGRectIsNull(visible)||CGRectIsEmpty(visible))continue;
        NSString *kind=QBStructureClass(view);
        NSString *role=QBStructureRole(view,kind,view==root);
        if([kind hasPrefix:@"OECTuring"]){opaque=YES;continue;}
        if([kind hasPrefix:@"BlockTok"]||[kind hasPrefix:@"QB"])continue;
        BOOL live=[kind containsString:@"IESLive"]||[kind containsString:@"TTKLive"]||[kind containsString:@"Lyrax"];
        if(live&&([kind containsString:@"Bid"]||[kind containsString:@"Auction"]))role=@"auction_candidate";
        else if(live&&!role)role=@"overlay";
        if(role){
            NSString *parent=QBStructureClass(view.superview),*region=QBStructureRegion(visible,window.bounds);
            NSString *key=[NSString stringWithFormat:@"%@/%@/%@",kind,parent,region];
            if(![seen containsObject:key]){
                [seen addObject:key];
                NSArray *row=@[@"add",kind,parent,role,region,@"visible",QBStructureAttachmentFlag(YES)];
                BOOL distinctive=live||[role isEqual:@"auction_candidate"]||[role isEqual:@"commerce"]||
                    [role isEqual:@"player"]||view==root;
                BOOL keyControl=[role isEqual:@"auction_candidate"]||[role isEqual:@"commerce"]||
                    [kind containsString:@"LongPressMenu"]||[kind containsString:@"LiveDislike"];
                NSMutableArray *bucket=keyControl?critical:(distinctive?high:normal);
                if(bucket.count<nodeLimit)[bucket addObject:row];else truncated=YES;
                if([role isEqual:@"auction_candidate"])auction=YES;
            }
        }
        if([kind hasPrefix:@"WK"]||[view conformsToProtocol:@protocol(UITextInput)]||
           [view isKindOfClass:UISearchBar.class]){opaque=YES;continue;}
        CGRect childClip=view.clipsToBounds?visible:clip;
        for(UIView *child in [view.subviews reverseObjectEnumerator]){
            if(queue.count>=scanLimit){truncated=YES;break;}
            [queue addObject:child];
            [clips addObject:[NSValue valueWithCGRect:childClip]];
        }
    }
    NSArray *all=[[critical arrayByAddingObjectsFromArray:high] arrayByAddingObjectsFromArray:normal];
    NSUInteger limit=MIN(all.count,nodeLimit);
    NSString *coverage=(truncated||all.count>limit)?@"truncated":(opaque?@"container_only":@"baseline");
    for(NSUInteger offset=0;offset<MAX(limit,(NSUInteger)1);offset+=12){
        NSArray *nodes=limit?[all subarrayWithRange:NSMakeRange(offset,MIN((NSUInteger)12,limit-offset))]:@[];
        NSString *entry=[NSString stringWithFormat:@"#%lu | Type: observed | %@ %@",(unsigned long)operation,surface,coverage];
        QBTraceRecordAt(@"Flag screen snapshot",entry,nil,visit,
            @{@"kind":@"ui",@"surface":surface,@"coverage":coverage,@"nodes":nodes},CACurrentMediaTime());
    }
    if(auction){
        NSString *lane=[surface isEqual:@"live"]?@"LIVE":([surface isEqual:@"search"]?@"Search":@"For You");
        QBFlowAt(lane,@"not_verified",@"Auction structure observed; proof unavailable",visit,operation,CACurrentMediaTime());
    }
}

static void QBSampleStructure(QBVisibleVisit *visit, UIView *root, NSString *surface, NSUInteger operation) {
    if(!root||!root.window||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        if(![visit.coverage isEqual:@"not_inspected"])QBRecordStructure(visit,surface,@"not_inspected",@[],operation);
        visit.coverage=@"not_inspected";
        return;
    }
    if(!QBVisible(root)){
        if(![visit.coverage isEqual:@"not_present"])QBRecordStructure(visit,surface,@"not_present",@[],operation);
        visit.coverage=@"not_present";
        return;
    }
    if([QBStructureClass(root) hasPrefix:@"OECTuring"]){
        QBRecordStructure(visit,surface,@"container_only",@[],operation);
        visit.coverage=@"container_only";
        return;
    }
    UIWindow *window=root.window;
    BOOL detailed=[surface isEqual:@"live"]||[surface isEqual:@"teaser"]||
        [surface isEqual:@"foryou"]||[surface isEqual:@"search"];
    // Expand bounded, technical inspection only on recognized playback
    // surfaces. It never saves labels, values, pixels, or editable content.
    CFTimeInterval deadline=CACurrentMediaTime()+(detailed?0.004:0.002);
    NSUInteger nodeLimit=detailed?168:96,depthLimit=detailed?12:8;
    NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:root];
    NSMutableArray<NSNumber *> *depths=[NSMutableArray arrayWithObject:@0];
    NSMutableDictionary<NSString *,NSArray *> *current=[NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *,NSNumber *> *ordinals=[NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *ordered=[NSMutableArray array];
    BOOL truncated=NO,container=NO;
    for(NSUInteger index=0;index<views.count;index++){
        if(CACurrentMediaTime()>deadline){truncated=YES;break;}
        UIView *view=views[index];
        NSUInteger depth=depths[index].unsignedIntegerValue;
        CGRect frame=[view convertRect:view.bounds toView:window];
        BOOL hidden=view.hidden||view.alpha<0.05;
        NSString *kind=QBStructureClass(view);
        NSString *role=QBStructureRole(view,kind,view==root);
        if([role isEqual:@"auction_candidate"]&&![surface isEqual:@"presentation"]&&
           !hidden&&CGRectIntersectsRect(frame,window.bounds))
            QBFlow(visit,[surface isEqual:@"live"]?@"LIVE":@"For You",@"not_verified",
                @"Auction structure observed; proof unavailable");
        if(role){
            NSString *parent=QBStructureClass(view.superview);
            NSString *key=[NSString stringWithFormat:@"%@/%@",parent,kind];
            NSUInteger ordinal=[ordinals[key] unsignedIntegerValue]+1;
            ordinals[key]=@(ordinal);
            NSString *recordKey=[key stringByAppendingFormat:@"/%lu",(unsigned long)ordinal];
            current[recordKey]=@[kind,parent,role,QBStructureRegion(frame,window.bounds),
                hidden?@"hidden":(CGRectIntersectsRect(frame,window.bounds)?@"visible":@"unknown"),QBStructureAttachmentFlag(view.window==window)];
            [ordered addObject:recordKey];
        }
        if([role isEqual:@"container"]||[kind hasPrefix:@"OECTuring"]||
           [view conformsToProtocol:@protocol(UITextInput)]||[view isKindOfClass:UISearchBar.class]){
            container=YES;continue;
        }
        if(hidden||!CGRectIntersectsRect(frame,window.bounds))continue;
        if(depth>=depthLimit){if(view.subviews.count)truncated=YES;continue;}
        for(UIView *child in [view.subviews reverseObjectEnumerator]){
            if(views.count>=nodeLimit){truncated=YES;break;}
            [views addObject:child];
            [depths addObject:@(depth+1)];
        }
    }
    NSMutableDictionary *known=[visit.nodes mutableCopy]?:[NSMutableDictionary dictionary];
    NSMutableArray *changes=[NSMutableArray arrayWithCapacity:12];
    for(NSString *key in ordered){
        NSArray *row=current[key],*old=known[key];
        if([row isEqual:old])continue;
        if(changes.count==12){truncated=YES;break;}
        [changes addObject:[@[old?@"change":@"add"] arrayByAddingObjectsFromArray:row]];
        known[key]=row;
    }
    if(!truncated){
        for(NSString *key in [known.allKeys sortedArrayUsingSelector:@selector(compare:)]){
            if(current[key])continue;
            if(changes.count==12){truncated=YES;break;}
            [changes addObject:[@[@"remove"] arrayByAddingObjectsFromArray:known[key]]];
            [known removeObjectForKey:key];
        }
    }
    NSString *coverage=truncated?@"truncated":(container?@"container_only":(visit.nodes?@"delta":@"baseline"));
    if(changes.count||![visit.coverage isEqual:coverage]){
        QBRecordStructure(visit,surface,coverage,changes,operation);
    }else QBReportCoalesced++;
    // Under a truncated read, keep previously observed nodes until a full pass
    // can actually establish their absence. The retained comparison is bounded.
    visit.nodes=known.count<=96?known:current;
    visit.coverage=coverage;
}

static void QBQueueStructure(UIViewController *owner,QBVisibleVisit *visit,NSUInteger operation) {
    CFTimeInterval now=CACurrentMediaTime();
    if(!visit||!QBDeepDiagnostics())return;
    if(visit.scheduled||now-visit.sampledAt<0.25){QBReportCoalesced++;return;}
    __weak UIViewController *weakOwner=owner;
    visit.scheduled=YES;
    dispatch_async(dispatch_get_main_queue(),^{
        visit.scheduled=NO;
        if(!QBDeepDiagnostics())return;
        UIViewController *visible=weakOwner;
        if(!visible||objc_getAssociatedObject(visible,&QBVisibleVisitKey)!=visit||visible.viewIfLoaded!=visit.root){
            QBRecordStructure(visit,visit.surface,@"stale",@[],operation);
            return;
        }
        id list=QBGet(visible,@"tableView");
        if([list isKindOfClass:UIScrollView.class]&&([(UIScrollView *)list isDragging]||[(UIScrollView *)list isDecelerating])){
            QBRecordStructure(visit,visit.surface,@"stale",@[],operation);
            return;
        }
        visit.sampledAt=CACurrentMediaTime();
        QBSampleStructure(visit,visit.root,visit.surface,operation);
    });
}

static QBVisibleVisit *QBTrackPlayback(UIViewController *owner,NSString *surface,NSString *identity,NSString *lane) {
    QBVisibleVisit *visit=QBPlaybackVisit(owner,surface,identity);
    if(!visit)return nil;
    if(!visit.rendererAt)visit.rendererAt=CACurrentMediaTime();
    if(!visit.lastStage[[lane stringByAppendingString:@"/renderer"]])
        QBFlow(visit,lane,@"renderer",nil);
    QBQueueStructure(owner,visit,0);
    return visit;
}

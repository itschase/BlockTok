#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>
#import <string.h>
#import "BlockTokPlacement.h"

#ifndef BLOCKTOK_VERSION
#define BLOCKTOK_VERSION "development"
#endif

static NSString *const QBPlacementKey = @"com.itschase.blocktok.position.v1";
static NSString *const QBFeedbackPlacementKey = @"com.itschase.blocktok.feedback-position.v1";
static const CGFloat QBButtonSize = 36.0; // Keep touch and drag geometry unchanged.
static const CGFloat QBButtonFaceSize = 26.0;

// Experimental, English UI only. Uses native TikTok controls.
static id QBGet(id o, NSString *name) {
    SEL s=NSSelectorFromString(name);
    if([o isKindOfClass:NSDictionary.class]){id v=[o objectForKey:name];return v==NSNull.null?nil:v;}
    if (!o || ![o respondsToSelector:s]) return nil;
    NSMethodSignature *sig=[o methodSignatureForSelector:s];
    if (!sig || sig.numberOfArguments!=2 || sig.methodReturnType[0]!='@') return nil;
    @try{return ((id(*)(id,SEL))objc_msgSend)(o,s);}@catch(__unused NSException *e){return nil;}
}
static NSString *QBString(id o, NSString *key) {
    id x=QBGet(o,key);
    if ([x isKindOfClass:NSString.class]) return [x length]?x:nil;
    if ([x isKindOfClass:NSNumber.class]) return [x stringValue];
    return nil;
}
static NSArray<NSString *> *QBIdentityKeys(void) { return @[@"secUid",@"secUserID",@"secUID",@"userID",@"userId",@"uid",@"uniqueID",@"uniqueId",@"userUniqueId",@"socialName",@"sec_uid",@"user_id",@"unique_id"]; }
static NSDictionary *QBIdentity(id user) {
    NSMutableDictionary *d=[NSMutableDictionary dictionary];
    for(NSString *k in QBIdentityKeys()){NSString *v=QBString(user,k);if(v.length)d[k]=v;}
    return d;
}
static BOOL QBMatches(NSDictionary *a,id user) {
    NSDictionary *b=QBIdentity(user);BOOL common=NO;
    for(NSString *k in a){if(!b[k])continue;if(![a[k] isEqual:b[k]])return NO;common=YES;}
    return common;
}
static NSString *QBHandle(id user) {
    for(NSString *k in @[@"uniqueID",@"uniqueId",@"userUniqueId",@"socialName",@"unique_id"]){NSString *v=QBString(user,k);if(v.length){NSString *h=[v hasPrefix:@"@"]?[v substringFromIndex:1]:v;if(h.length&&h.length<=64&&[h rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._"] invertedSet]].location==NSNotFound)return [@"@" stringByAppendingString:h];}}
    return nil;
}
static NSString *QBNorm(NSString *s){return [[(s?:@"") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] lowercaseString];}
static BOOL QBVisible(UIView *v){
    if(!v || !v.window || CGRectIsEmpty(v.bounds))return NO;
    for(UIView *p=v;p;p=p.superview)if(p.hidden || p.alpha<0.05)return NO;
    return CGRectIntersectsRect([v convertRect:v.bounds toView:v.window],v.window.bounds);
}
static void QBViews(UIView *root,NSMutableArray *out){
    if(!root || !QBVisible(root))return;
    [out addObject:root];for(UIView *v in root.subviews)QBViews(v,out);
}
static NSArray *QBWindowViews(UIWindow *w){NSMutableArray *a=[NSMutableArray array];QBViews(w,a);return a;}
static NSString *QBPostID(id model){return QBString(model,@"awemeId")?:QBString(model,@"itemID")?:QBString(model,@"awemeID")?:QBString(model,@"itemId")?:QBString(model,@"aweme_id");}
static id QBAuthor(id model){
    for(NSString *k in @[@"author",@"authorModel",@"authorUser",@"authorInfo"]){
        id u=QBGet(model,k);if(QBIdentity(u).count&&QBHandle(u))return u;
    }return nil;
}
static char QBCellModelKey;
static id QBModel(id obj){
    for(NSString *k in @[@"currentAweme",@"currentAwemeModel",@"currentModel",@"awemeModel",@"aweme",@"model",@"itemModel",@"item"]){
        id m=QBGet(obj,k);if(QBAuthor(m))return m;
    }return nil;
}
static BOOL QBModelsMatch(id a,id b){
    if(!a||!b)return NO;if(a==b)return YES;
    NSString *x=QBPostID(a),*y=QBPostID(b);
    return x.length&&[x isEqual:y]&&QBMatches(QBIdentity(QBAuthor(a)),QBAuthor(b));
}
static BOOL QBFeedbackPostMatches(NSString *expected, NSString *current){
    return expected.length&&current.length&&[expected isEqualToString:current];
}
static id QBResolveVisibleModels(NSArray *visible, id direct, BOOL visibleRequired){
    if(!visible.count)return visibleRequired?nil:direct;
    id first=visible.firstObject;
    for(id model in visible)if(!QBModelsMatch(first,model))return nil;
    return direct&&!QBModelsMatch(first,direct)?nil:first;
}
static BOOL QBCenter(UIView *v,UIView *root){
    if(!QBVisible(v))return NO;
    CGRect r=[v convertRect:v.bounds toView:root];
    return CGRectContainsPoint(r,CGPointMake(CGRectGetMidX(root.bounds),CGRectGetMidY(root.bounds)))&&CGRectGetHeight(r)>=CGRectGetHeight(root.bounds)*0.4&&CGRectGetWidth(r)>=CGRectGetWidth(root.bounds)*0.55;
}
static id QBCurrentPost(UIViewController *feed, BOOL search){
    if(!feed.isViewLoaded||!QBVisible(feed.view))return nil;
    NSMutableArray *views=[NSMutableArray array],*models=[NSMutableArray array];QBViews(feed.view,views);
    for(UIView *v in views){
        NSString *name=NSStringFromClass(v.class);
        BOOL feedCell=[name containsString:@"Feed"]&&([name containsString:@"Cell"]||[name containsString:@"Template"]);
        BOOL searchDetail=search&&[name hasPrefix:@"AWEAwemeDetailTableView"]&&[name hasSuffix:@"Cell"];
        if((!feedCell&&!searchDetail)||!QBCenter(v,feed.view))continue;
        id m=QBModel(QBGet(v,@"viewController"))?:QBModel(QBGet(v,@"yy_viewController"))?:QBModel(v);
        id captured=objc_getAssociatedObject(v,&QBCellModelKey);
        if(QBAuthor(captured)&&(!m||QBModelsMatch(m,captured)))m=captured;
        if(m&&![models containsObject:m])[models addObject:m];
    }
    // Resolve models on visible cell and interaction controllers, not preloaded cells.
    NSMutableArray *pending=[NSMutableArray arrayWithArray:feed.childViewControllers];
    for(NSUInteger idx=0;idx<pending.count&&idx<100;idx++){
        UIViewController *vc=pending[idx];[pending addObjectsFromArray:vc.childViewControllers];
        NSString *name=NSStringFromClass(vc.class);
        if(!vc.isViewLoaded||!QBCenter(vc.view,feed.view))continue;
        if(![name containsString:@"FeedCell"]&&![name containsString:@"PlayInteraction"]&&![name containsString:@"PhotoAlbumFeed"]&&
           !(search&&[name isEqualToString:@"AWEAwemeDetailCellViewController"]))continue;
        id m=QBModel(vc);if(m&&![models containsObject:m])[models addObject:m];
    }
    // The author-name element's yy_viewController is a documented historical
    // TikTok model path. Only consider controls actually on the visible feed.
    for(UIView *v in views){
        NSString *name=NSStringFromClass(v.class);
        if(![name containsString:@"AuthorUserNameButton"]&&![name containsString:@"UserAvatarElement"])continue;
        CGRect r=[v convertRect:v.bounds toView:feed.view];
        if(CGRectIsEmpty(r)||CGRectGetWidth(r)>CGRectGetWidth(feed.view.bounds)||CGRectGetHeight(r)>CGRectGetHeight(feed.view.bounds)*0.35)continue;
        id owner=QBGet(v,@"yy_viewController")?:QBGet(v,@"viewController");
        if([owner isKindOfClass:UIViewController.class]){
            UIViewController *vc=owner;
            if(!vc.isViewLoaded||!QBCenter(vc.view,feed.view))continue;
        }else continue;
        id m=QBModel(owner);if(m&&![models containsObject:m])[models addObject:m];
    }
    return QBResolveVisibleModels(models,QBModel(feed),search);
}
static BOOL QBLabelMatches(UIView *v,NSArray<NSString *> *labels){
    NSMutableArray *names=[NSMutableArray array];
    if(v.accessibilityLabel)[names addObject:v.accessibilityLabel];
    if([v isKindOfClass:UIButton.class] && ((UIButton *)v).currentTitle)[names addObject:((UIButton *)v).currentTitle];
    if([v isKindOfClass:UILabel.class] && ((UILabel *)v).text)[names addObject:((UILabel *)v).text];
    for(NSString *n in names)for(NSString *label in labels)if([QBNorm(n) isEqual:QBNorm(label)])return YES;
    return NO;
}
static UIView *QBFind(NSArray *views,NSArray<NSString *> *labels,UIView *exclude){
    NSMutableArray *matches=[NSMutableArray array];
    for(UIView *v in views){
        if(v==exclude || (exclude && [v isDescendantOfView:exclude]))continue;
        if(!QBLabelMatches(v,labels))continue;
        UIView *candidate=v;
        while(candidate && ![candidate isKindOfClass:UIControl.class] && !(candidate.accessibilityTraits & UIAccessibilityTraitButton))candidate=candidate.superview;
        if(!candidate || !QBVisible(candidate) || !candidate.userInteractionEnabled || candidate==exclude || (exclude && [candidate isDescendantOfView:exclude]))continue;
        if([candidate isKindOfClass:UIControl.class] && !((UIControl *)candidate).enabled)continue;
        if(![matches containsObject:candidate])[matches addObject:candidate];
    }
    return matches.count==1?matches.firstObject:nil;
}
static BOOL QBActivate(UIView *v){
    if(!v || !QBVisible(v))return NO;
    if([v accessibilityActivate])return YES;
    if([v isKindOfClass:UIControl.class]){
        UIControl *c=(UIControl *)v;
        if(c.allControlEvents & UIControlEventTouchUpInside){[c sendActionsForControlEvents:UIControlEventTouchUpInside];return YES;}
        if(c.allControlEvents & UIControlEventPrimaryActionTriggered){[c sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];return YES;}
    }
    return NO;
}
static void QBControllers(UIViewController *vc,NSMutableArray *out){
    if(!vc || [out containsObject:vc])return;
    [out addObject:vc];for(UIViewController *child in vc.childViewControllers)QBControllers(child,out);
    QBControllers(vc.presentedViewController,out);
}
static id QBProfileUser(UIViewController *vc){
    for(NSString *k in @[@"user",@"userModel",@"profileUser",@"targetUser",@"userInfo"]){
        id u=QBGet(vc,k);if(QBIdentity(u).count&&QBHandle(u))return u;
    }return nil;
}
static NSArray *QBProfiles(UIWindow *window){
    NSMutableArray *a=[NSMutableArray array],*hits=[NSMutableArray array];QBControllers(window.rootViewController,a);
    for(UIViewController *vc in a){
        if(![NSStringFromClass(vc.class) containsString:@"Profile"]||!vc.isViewLoaded||!QBVisible(vc.view)||!QBProfileUser(vc))continue;
        UINavigationController *nav=vc.navigationController;
        if(nav&&nav.topViewController!=vc&&![vc.view isDescendantOfView:nav.topViewController.view])continue;
        [hits addObject:vc];
    }return hits;
}
static UIViewController *QBProfile(UIWindow *window,NSDictionary *identity,NSArray *exclude){
    UIViewController *best=nil;id bestUser=nil;
    for(UIViewController *vc in QBProfiles(window)){
        if([exclude containsObject:vc])continue;
        id u=QBProfileUser(vc);
        if(identity.count&&!QBMatches(identity,u))continue;
        if(best&&!QBMatches(QBIdentity(bestUser),u))return nil;
        if(!best||[vc.view isDescendantOfView:best.view]){best=vc;bestUser=u;}
        else if(![best.view isDescendantOfView:vc.view])return nil;
    }return best;
}
static BOOL QBNativeClassIn(id object, NSArray<NSString *> *names){
    for(Class c=[object class];c;c=class_getSuperclass(c))
        if([names containsObject:NSStringFromClass(c)])return YES;
    return NO;
}
static NSMapTable<id,NSString *> *QBShareOwners;
static NSMapTable<id,NSString *> *QBLongPressOwners;
static BOOL QBHasVoidAction(id owner, SEL action, NSUInteger args){
    NSMethodSignature *sig=[owner methodSignatureForSelector:action];
    return sig&&sig.numberOfArguments==args&&strcmp(sig.methodReturnType,@encode(void))==0;
}
static BOOL QBControlVisibleInFeed(UIView *control,UIView *root){
    if(![control isKindOfClass:UIView.class]||!QBVisible(control)||![control isDescendantOfView:root]||
       !control.userInteractionEnabled||control.window!=root.window)return NO;
    if([control isKindOfClass:UIControl.class]&&!((UIControl *)control).enabled)return NO;
    CGRect rect=[control convertRect:control.bounds toView:root];
    if(!CGRectContainsPoint(root.bounds,CGPointMake(CGRectGetMidX(rect),CGRectGetMidY(rect))))return NO;
    for(UIView *v=control.superview;v&&v!=root;v=v.superview){
        CGRect boundsAtRoot=[v convertRect:v.bounds toView:root];
        if(v.clipsToBounds&&!CGRectContainsPoint(boundsAtRoot,CGPointMake(CGRectGetMidX(rect),CGRectGetMidY(rect))))return NO;
        if([v isKindOfClass:UICollectionViewCell.class]||[v isKindOfClass:UITableViewCell.class]){
            if(!QBCenter(v,root))return NO;
            break;
        }
    }
    return YES;
}
typedef BOOL (^QBMenuOpener)(void);
static QBMenuOpener QBShareOpener(UIView *root, NSString *postID, NSArray<UIView *> *views){
    SEL show=NSSelectorFromString(@"showSharePanel");
    NSMutableOrderedSet *owners=[NSMutableOrderedSet orderedSet];
    for(id owner in QBShareOwners.keyEnumerator){
        if(!QBFeedbackPostMatches(postID,[QBShareOwners objectForKey:owner])||
           !QBHasVoidAction(owner,show,2))continue;
        if(QBControlVisibleInFeed(QBGet(owner,@"shareButton"),root))[owners addObject:owner];
    }
    // UIKit's real configured target identifies a Share button even if the
    // accessibility label is absent or currently shows the share count.
    for(UIView *view in views){
        if(![view isKindOfClass:UIControl.class]||!QBControlVisibleInFeed(view,root))continue;
        UIControl *control=(UIControl *)view;
        for(id owner in control.allTargets){
            if(!QBNativeClassIn(owner,@[@"AWEPlayInteractionShareElement"])||
               QBGet(owner,@"shareButton")!=control||!QBHasVoidAction(owner,show,2))continue;
            NSString *ownerPost=[QBShareOwners objectForKey:owner]?:QBPostID(QBModel(QBGet(owner,@"viewModel")));
            if(QBFeedbackPostMatches(postID,ownerPost))[owners addObject:owner];
        }
    }
    if(owners.count!=1)return nil;
    id owner=owners.firstObject;
    return ^BOOL{
        if(!QBHasVoidAction(owner,show,2)||!QBControlVisibleInFeed(QBGet(owner,@"shareButton"),root))return NO;
        ((void(*)(id,SEL))objc_msgSend)(owner,show);
        return YES;
    };
}
static QBMenuOpener QBLongPressOpener(UIView *root,NSString *postID){
    SEL show=NSSelectorFromString(@"showLongPressPanelWithPoint:extraLogParam:");
    SEL allowed=NSSelectorFromString(@"shouldRecognizeLongPressPanel");
    NSMutableArray *matches=[NSMutableArray array];
    for(id owner in QBLongPressOwners.keyEnumerator){
        if(!QBFeedbackPostMatches(postID,[QBLongPressOwners objectForKey:owner])||
           !QBFeedbackPostMatches(postID,QBPostID(QBGet(owner,@"model"))))continue;
        UIGestureRecognizer *g=QBGet(owner,@"longPressGesture");
        if(![g isKindOfClass:UILongPressGestureRecognizer.class]||!g.enabled||
           !QBControlVisibleInFeed(g.view,root)||!QBCenter(g.view,root))continue;
        NSMethodSignature *sig=[owner methodSignatureForSelector:show],*cap=[owner methodSignatureForSelector:allowed];
        if(!sig||!QBHasVoidAction(owner,show,4)||strcmp([sig getArgumentTypeAtIndex:2],@encode(CGPoint))||
           [sig getArgumentTypeAtIndex:3][0]!='@'||!cap||cap.numberOfArguments!=2||
           strcmp(cap.methodReturnType,@encode(BOOL))||!((BOOL(*)(id,SEL))objc_msgSend)(owner,allowed))continue;
        [matches addObject:owner];
    }
    if(matches.count!=1)return nil;
    id owner=matches.firstObject;
    return ^BOOL{
        if(!QBFeedbackPostMatches(postID,QBPostID(QBGet(owner,@"model"))))return NO;
        UIGestureRecognizer *g=QBGet(owner,@"longPressGesture");
        UIView *host=g.view;
        if(!QBControlVisibleInFeed(host,root)||!QBCenter(host,root))return NO;
        CGPoint point=CGPointMake(CGRectGetMidX(host.bounds),CGRectGetMidY(host.bounds));
        ((void(*)(id,SEL,CGPoint,id))objc_msgSend)(owner,show,point,@{});
        return YES;
    };
}
static BOOL QBIsFeedbackRow(UIView *view){
    return [view isKindOfClass:UITableViewCell.class]&&
        QBNativeClassIn(view,@[@"TTKNSharePanelActionCell",@"TTKSharePanelActionV2Cell"]);
}
// TikTok 48.1.0 handles vertical Share actions via UITableViewDelegate.
static BOOL QBSelectFeedbackRow(UITableViewCell *row, UIWindow *window){
    if(!QBIsFeedbackRow(row)||row.window!=window||!QBVisible(row)||!row.userInteractionEnabled)return NO;
    UIView *title=QBGet(row,@"titleLabel");
    if(![title isKindOfClass:UILabel.class]||!QBVisible(title)||![title isDescendantOfView:row]||
       !QBLabelMatches(title,@[@"Not interested"]))return NO;
    SEL enabled=NSSelectorFromString(@"isItemEnabled");
    NSMethodSignature *sig=[row methodSignatureForSelector:enabled];
    if(!sig||sig.numberOfArguments!=2||strcmp(sig.methodReturnType,@encode(BOOL))!=0||
       !((BOOL(*)(id,SEL))objc_msgSend)(row,enabled))return NO;
    UIView *owner=row.superview;
    while(owner&&![owner isKindOfClass:UITableView.class])owner=owner.superview;
    UITableView *table=(UITableView *)owner;
    NSIndexPath *index=[table indexPathForCell:row];
    id<UITableViewDelegate> delegate=table.delegate;
    if(!index||table.window!=window||!table.allowsSelection||
       ![table.indexPathsForVisibleRows containsObject:index]||[table cellForRowAtIndexPath:index]!=row||
       !QBNativeClassIn(delegate,@[@"TTKNSharePanelViewController",@"TTKNSharePanelV2ViewController",
          @"TTKSharePanelVariableHeightStyleViewController"])||
       ![delegate respondsToSelector:@selector(tableView:didSelectRowAtIndexPath:)])return NO;
    [delegate tableView:table didSelectRowAtIndexPath:index];
    return YES;
}
static BOOL QBViewHasFeedbackMenu(UIView *v){
    NSArray<NSString *> *classes=@[@"TTKNShareBasePanelViewController",@"TTKNSharePanelV2ViewController",@"TTKNSharePanelViewController",
        @"SharePanelViewController",@"TTKSharePanelVariableHeightStyleViewController",
        @"LongPressPanelViewController",@"LongPressPanelBottomMenuView",
        @"TTKNSharePanelActionCell",@"TTKSharePanelActionV2Cell"];
    for(UIResponder *r=v;r;r=r.nextResponder){
        for(Class c=[r class];c;c=class_getSuperclass(c)){
            if([classes containsObject:NSStringFromClass(c)])return YES;
            if(c==UIViewController.class||c==UIView.class)break;
        }
        if([r isKindOfClass:UIWindow.class])break;
    }
    return NO;
}
static NSArray<UIWindow *> *QBFeedbackSceneWindows(UIWindow *window){
    if(!window)return @[];
    NSMutableArray<UIWindow *> *windows=[NSMutableArray arrayWithObject:window];
    for(UIWindow *candidate in window.windowScene.windows){
        if(candidate!=window&&candidate.windowScene==window.windowScene&&!candidate.hidden&&candidate.alpha>0.05)
            [windows addObject:candidate];
    }
    return windows;
}
static NSArray<UIView *> *QBNewFeedbackMenuViews(UIWindow *window, NSHashTable<UIView *> *before){
    NSMutableArray<UIView *> *out=[NSMutableArray array];
    for(UIWindow *candidate in QBFeedbackSceneWindows(window)){
        for(UIView *v in QBWindowViews(candidate)){
            if(![before containsObject:v]&&QBViewHasFeedbackMenu(v))[out addObject:v];
        }
    }
    return out;
}
static UIViewController *QBPresenter(UIWindow *w){
    UIViewController *p=w.rootViewController;
    while(p.presentedViewController)p=p.presentedViewController;
    return p;
}
// Match the visible avatar itself, not a follow button or its wider interaction wrapper.
static CGRect QBFeedAvatarFrame(UIView *root){
    NSMutableArray *views=[NSMutableArray array];QBViews(root,views);
    CGRect best=CGRectNull;
    NSInteger bestRank=0;
    BOOL ambiguous=NO;
    for(UIView *view in views){
        NSString *kind=NSStringFromClass(view.class).lowercaseString;
        NSString *identifier=QBNorm(view.accessibilityIdentifier), *label=QBNorm(view.accessibilityLabel);
        BOOL semantic=[kind containsString:@"authoravatar"]||[kind containsString:@"useravatar"]||
            [kind containsString:@"feedavatar"]||[kind containsString:@"playinteractionavatar"]||
            [identifier containsString:@"author_avatar"]||[identifier containsString:@"author_profile"]||
            [label hasPrefix:@"view creator profile"]||[label isEqual:@"creator profile"];
        if(!semantic)continue;
        CGRect frame=[view convertRect:view.bounds toView:root];
        CGFloat w=CGRectGetWidth(frame),h=CGRectGetHeight(frame);
        if(w<24||w>82||h<24||h>82||fabs(w-h)>fmax(w,h)*0.23||
           CGRectGetMidX(frame)<CGRectGetMinX(root.bounds)+CGRectGetWidth(root.bounds)*0.68)continue;
        NSInteger rank=[view isKindOfClass:UIImageView.class]?3:[kind containsString:@"avatar"]?2:1;
        if(rank>bestRank){best=frame;bestRank=rank;ambiguous=NO;}
        else if(rank==bestRank){
            if(fabs(CGRectGetMidX(frame)-CGRectGetMidX(best))>8||
               fabs(CGRectGetMidY(frame)-CGRectGetMidY(best))>12){ambiguous=YES;}
            else if(w<CGRectGetWidth(best)){best=frame;}
        }
    }
    return ambiguous?CGRectNull:best;
}
static UIImage *QBBlockGlyph(void){
    static UIImage *glyph;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(16,16)];
        glyph=[renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *context){
            [UIColor.whiteColor setStroke];
            UIBezierPath *path=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(2,2,12,12)];
            [path moveToPoint:CGPointMake(3.75736,3.75736)];
            [path addLineToPoint:CGPointMake(12.24264,12.24264)];
            path.lineWidth=1.6;
            path.lineCapStyle=kCGLineCapRound;
            [path stroke];
        }];
    });
    return glyph;
}
static NSString *QBDiagnostics(UIViewController *feed){
    NSMutableSet *classes=[NSMutableSet set];NSMutableArray *views=[NSMutableArray array];QBViews(feed.view,views);
    for(UIView *v in views){
        NSString *n=NSStringFromClass(v.class);
        if([n containsString:@"Feed"]||[n containsString:@"Avatar"]||[n containsString:@"Author"]||[n containsString:@"Profile"]||[n containsString:@"Drama"]||[n containsString:@"Series"]||[n containsString:@"Shop"]||[n containsString:@"Menu"]||[n containsString:@"Alert"]) [classes addObject:n];
        if(classes.count>=60)break;
    }
    NSMutableArray *selectors=[NSMutableArray array];
    for(NSString *k in @[@"currentAweme",@"currentAwemeModel",@"currentModel",@"model",@"aweme",@"awemeModel",@"itemModel"])if([feed respondsToSelector:NSSelectorFromString(k)])[selectors addObject:k];
    return [NSString stringWithFormat:@"BlockTok %s; TikTok %@; iOS %@; feed %@; getters %@; visible classes %@",BLOCKTOK_VERSION,[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"?",UIDevice.currentDevice.systemVersion,NSStringFromClass(feed.class),[selectors componentsJoinedByString:@", "],[[classes.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]];
}
// Native TTNet transport. Request schema is corroborated by HushFeed's Android BlockService;
// iOS transport signature is documented in frida-ios-mcp. No credentials, cookies, or
// security headers are extracted or manufactured. This combination is experimental on 48.1.0.
static NSString *QBConsistentID(id user,NSArray<NSString *> *keys){
    NSString *value=nil;for(NSString *k in keys){NSString *v=QBString(user,k);if(!v.length)continue;if(value&&![value isEqual:v])return nil;value=v;}return value;
}
static NSDictionary *QBDirectTarget(id user){
    NSString *uid=QBConsistentID(user,@[@"userID",@"userId",@"uid",@"user_id"]);
    NSString *sec=QBConsistentID(user,@[@"secUid",@"secUID",@"secUserID",@"sec_uid"]);
    NSString *handle=QBHandle(user);
    NSCharacterSet *digits=NSCharacterSet.decimalDigitCharacterSet;
    NSCharacterSet *safe=[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-=."];
    if(!uid.length||uid.length>32||[uid isEqual:@"0"]||[uid rangeOfCharacterFromSet:digits.invertedSet].location!=NSNotFound)return nil;
    if(!sec.length||sec.length>256||[sec rangeOfCharacterFromSet:safe.invertedSet].location!=NSNotFound||!handle.length)return nil;
    return @{@"user_id":uid,@"sec_user_id":sec,@"handle":handle};
}
static const char *QBType(const char *type){while(type&&*type&&strchr("rnNoORV",*type))type++;return type;}
static id QBDirectManager(void){
    for(NSString *name in @[@"TTNetworkManagerChromium",@"TTNetworkManager"]){
        Class cls=NSClassFromString(name);id manager=QBGet(cls,@"shareInstance");if(manager)return manager;
    }return nil;
}
static SEL QBDirectSelector(id manager){
    // Prefer the documented two-object callback variant; avoid the response variant,
    // whose block ABI may differ. Refuse incompatible Objective-C signatures.
    SEL sel=NSSelectorFromString(@"requestForJSONWithURL:params:method:needCommonParams:callback:");
    NSMethodSignature *sig=[manager methodSignatureForSelector:sel];
    if(!sig||sig.numberOfArguments!=7)return NULL;
    const char *ret=QBType(sig.methodReturnType);
    if(*ret!='@'&&*ret!='v')return NULL;
    for(NSUInteger i=2;i<=4;i++)if(*QBType([sig getArgumentTypeAtIndex:i])!='@')return NULL;
    const char *flag=QBType([sig getArgumentTypeAtIndex:5]);if(*flag!='B'&&*flag!='c')return NULL;
    const char *block=QBType([sig getArgumentTypeAtIndex:6]);if(strcmp(block,"@?")!=0)return NULL;
    return sel;
}
static BOOL QBExplicitStatus(id response,NSInteger *status){
    if(![response isKindOfClass:NSDictionary.class])return NO;
    id value=response[@"status_code"];
    if([value isKindOfClass:NSNumber.class]||[value isKindOfClass:NSString.class]){
        if([value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID())return NO;
        NSString *str=[value description];NSScanner *scan=[NSScanner scannerWithString:str];NSInteger n=0;
        if([scan scanInteger:&n]&&scan.isAtEnd){*status=n;return YES;}
    }return NO;
}
static BOOL QBSubmitBlock(id manager,SEL sel,NSDictionary *target,void(^callback)(NSError *,id)){
    NSDictionary *params=@{@"user_id":target[@"user_id"],@"sec_user_id":target[@"sec_user_id"],@"block_type":@1,@"source":@0};
    NSString *url=@"https://api.tiktokv.com/aweme/v1/user/block/";
    NSMethodSignature *sig=[manager methodSignatureForSelector:sel];
    if(!sig)return NO;
    @try {
        if(*QBType(sig.methodReturnType)=='v')((void(*)(id,SEL,id,id,id,BOOL,id))objc_msgSend)(manager,sel,url,params,@"GET",YES,[callback copy]);
        else (void)((id(*)(id,SEL,id,id,id,BOOL,id))objc_msgSend)(manager,sel,url,params,@"GET",YES,[callback copy]);
        return YES;
    } @catch(__unused NSException *e){return NO;}
}
@interface QBOverlayPosition : NSObject
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,strong) NSLayoutConstraint *top;
@property(nonatomic,strong) NSLayoutConstraint *trailing;
@property(nonatomic,copy) NSString *key;
@property(nonatomic) BOOL saved;
@property(nonatomic) CGPoint fraction;
@end
@implementation QBOverlayPosition
@end

@interface QBController:NSObject
@property(nonatomic,weak) UIViewController *feed;
@property(nonatomic,weak) UIWindow *window;
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,copy) NSDictionary *identity;
@property(nonatomic,copy) NSString *postID;
@property(nonatomic,weak) UIView *menuBlock;
@property(nonatomic,weak) UIViewController *profile;
@property(nonatomic,copy) NSString *confirmedHandle;
@property(nonatomic,strong) QBOverlayPosition *blockPosition;
@property(nonatomic,strong) QBOverlayPosition *feedbackPosition;
@property(nonatomic,strong) QBOverlayPosition *draggedPosition;
- (void)updatePlacement;
- (void)tapFeedback:(UIButton *)sender;
@property(nonatomic) NSInteger generation;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL feedbackActive;
@property(nonatomic) BOOL searchPlayback;
@property(nonatomic) BOOL dragging;
@property(nonatomic) BOOL dragMoved;
@property(nonatomic) CGPoint dragStartPoint;
@property(nonatomic) CGPoint dragStartOrigin;
@end
@implementation QBController
- (void)status:(NSString *)message{
    NSLog(@"[BlockTok] %@",message);
    UIViewController *p=QBPresenter(self.window);
    if(!p || [p isKindOfClass:UIAlertController.class])return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"BlockTok" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Copy diagnostics" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){UIPasteboard.generalPasteboard.string=QBDiagnostics(self.feed);}]];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
- (void)finish:(NSString *)message{
    self.generation++;self.busy=NO;self.button.enabled=YES;self.confirmedHandle=nil;
    [self.button setImage:QBBlockGlyph() forState:UIControlStateNormal];
    self.button.accessibilityLabel=@"BlockTok: Block account";
    if(message)[self status:message];
}
- (void)waitFor:(BOOL(^)(void))condition then:(void(^)(void))completion failure:(NSString *)failure remaining:(NSInteger)remaining generation:(NSInteger)generation{
    if(!self.busy || self.generation!=generation)return;
    if(condition()){completion();return;}
    if(remaining<=0){[self finish:failure];return;}
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,200*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self waitFor:condition then:completion failure:failure remaining:remaining-1 generation:generation];});
}
- (void)waitFor:(BOOL(^)(void))condition then:(void(^)(void))completion failure:(NSString *)failure{[self waitFor:condition then:completion failure:failure remaining:35 generation:self.generation];}
- (BOOL)verifiedProfile{
    id user=QBProfileUser(self.profile);
    return self.profile&&QBVisible(self.profile.view)&&QBMatches(self.identity,user)&&self.confirmedHandle.length&&[QBNorm(QBHandle(user)) isEqual:QBNorm(self.confirmedHandle)];
}
- (CGRect)movementBoundsInView:(UIView *)root{
    return QBPlacementBounds(root.safeAreaLayoutGuide.layoutFrame,CGSizeMake(QBButtonSize,QBButtonSize));
}
- (void)applyOrigin:(CGPoint)origin forPosition:(QBOverlayPosition *)position inView:(UIView *)root{
    CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
    CGFloat y=origin.y-CGRectGetMinY(safe), x=origin.x+QBButtonSize-CGRectGetMaxX(safe);
    if(fabs(position.top.constant-y)>0.25)position.top.constant=y;
    if(fabs(position.trailing.constant-x)>0.25)position.trailing.constant=x;
}
- (void)restorePosition:(QBOverlayPosition *)position{
    if(!position)return;
    position.saved=NO;
    NSDictionary *saved=[NSUserDefaults.standardUserDefaults dictionaryForKey:position.key];
    NSNumber *x=saved[@"x"], *y=saved[@"y"];
    if(![x isKindOfClass:NSNumber.class]||![y isKindOfClass:NSNumber.class])return;
    double horizontal=x.doubleValue, vertical=y.doubleValue;
    if(!isfinite(horizontal)||!isfinite(vertical)||horizontal<0||horizontal>1||vertical<0||vertical>1)return;
    position.fraction=CGPointMake(horizontal,vertical);
    position.saved=YES;
}
- (void)rememberPosition:(QBOverlayPosition *)position origin:(CGPoint)origin movement:(CGRect)movement{
    CGPoint fraction=QBPositionFraction(origin,movement);
    if(movement.size.width<=0&&position.saved)fraction.x=position.fraction.x;
    if(movement.size.height<=0&&position.saved)fraction.y=position.fraction.y;
    position.fraction=fraction;
    position.saved=YES;
    [NSUserDefaults.standardUserDefaults setObject:@{@"x":@(fraction.x),@"y":@(fraction.y)} forKey:position.key];
}
- (void)keepFeedbackInPlace{
    QBOverlayPosition *feedback=self.feedbackPosition;
    UIView *root=self.feed.viewIfLoaded;
    if(!feedback||feedback.saved||!root.window||CGRectIsEmpty(root.safeAreaLayoutGuide.layoutFrame))return;
    [self rememberPosition:feedback origin:feedback.button.frame.origin movement:[self movementBoundsInView:root]];
}
- (BOOL)resetOverlay:(QBOverlayPosition *)position{
    if(!position||self.busy||self.feedbackActive||self.dragging)return NO;
    if(position==self.blockPosition&&position.saved)[self keepFeedbackInPlace];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:position.key];
    position.saved=NO;
    [self updatePlacement];
    return YES;
}
- (BOOL)resetPosition:(__unused UIAccessibilityCustomAction *)action{return [self resetOverlay:self.blockPosition];}
- (BOOL)resetFeedbackPosition:(__unused UIAccessibilityCustomAction *)action{return [self resetOverlay:self.feedbackPosition];}
- (void)moveButton:(UILongPressGestureRecognizer *)gesture{
    UIView *root=self.feed.viewIfLoaded;
    if(!root)return;
    QBOverlayPosition *position=gesture.view==self.button?self.blockPosition:
        (gesture.view==self.feedbackPosition.button?self.feedbackPosition:nil);
    if(!position)return;
    if(gesture.state==UIGestureRecognizerStateBegan){
        if(self.busy||self.feedbackActive||self.dragging||!root.window||CGRectIsEmpty(root.safeAreaLayoutGuide.layoutFrame))return;
        [root layoutIfNeeded];
        self.dragging=YES;
        self.draggedPosition=position;
        self.dragMoved=NO;
        position.button.highlighted=NO;
        self.dragStartPoint=[gesture locationInView:root];
        self.dragStartOrigin=position.button.frame.origin;
        return;
    }
    if(!self.dragging||self.draggedPosition!=position)return;
    if(gesture.state==UIGestureRecognizerStateChanged||gesture.state==UIGestureRecognizerStateEnded){
        CGPoint point=[gesture locationInView:root];
        CGFloat dx=point.x-self.dragStartPoint.x, dy=point.y-self.dragStartPoint.y;
        if(hypot(dx,dy)>=4)self.dragMoved=YES;
        CGRect movement=[self movementBoundsInView:root];
        CGPoint origin=QBClampOrigin(CGPointMake(self.dragStartOrigin.x+dx,self.dragStartOrigin.y+dy),movement);
        if(self.dragMoved){
            [self applyOrigin:origin forPosition:position inView:root];
            [root layoutIfNeeded];
        }
        if(gesture.state!=UIGestureRecognizerStateEnded)return;
        if(self.dragMoved&&root.window&&!CGRectIsEmpty(root.safeAreaLayoutGuide.layoutFrame)){
            if(position==self.blockPosition)[self keepFeedbackInPlace];
            [self rememberPosition:position origin:origin movement:movement];
        }
    }else if(gesture.state!=UIGestureRecognizerStateCancelled&&gesture.state!=UIGestureRecognizerStateFailed)return;
    self.dragging=NO;
    self.draggedPosition=nil;
    [self updatePlacement];
}
- (void)updatePlacement{
    UIView *root=self.feed.viewIfLoaded;
    if(!root||!self.blockPosition||self.dragging)return;
    CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
    if(CGRectIsEmpty(safe))return;
    CGRect movement=[self movementBoundsInView:root];
    CGRect avatar=QBFeedAvatarFrame(root);
    CGPoint anchor=CGRectIsNull(avatar)
        ? QBClampOrigin(CGPointMake(CGRectGetMaxX(safe)-QBButtonSize-12,
                                    fmax(CGRectGetMinY(safe)+78,CGRectGetHeight(root.bounds)*0.21)),movement)
        : QBOriginAboveAvatar(avatar,QBButtonSize,QBVisibleAvatarGap(6,QBButtonSize,QBButtonFaceSize),movement);
    CGPoint blockDefault=anchor, feedbackDefault=anchor;
    if(self.feedbackPosition)QBDefaultButtonStack(anchor,QBButtonSize+4,movement,&blockDefault,&feedbackDefault);
    QBOverlayPosition *block=self.blockPosition, *feedback=self.feedbackPosition;
    CGPoint blockOrigin=block.saved?QBOriginForFraction(block.fraction,movement):blockDefault;
    if(feedback&&block.saved)feedbackDefault=QBDefaultBelowSavedButton(blockOrigin,QBButtonSize+4,movement);
    [self applyOrigin:blockOrigin forPosition:block inView:root];
    if(feedback)[self applyOrigin:feedback.saved?QBOriginForFraction(feedback.fraction,movement):feedbackDefault forPosition:feedback inView:root];
}
- (void)requestConfirmation:(NSString *)handle completion:(void(^)(void))completion{
    UIViewController *p=QBPresenter(self.window);
    if(!p||[p isKindOfClass:UIAlertController.class]){[self finish:@"Could not show confirmation."];return;}
    UIAlertController *a=[UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Block %@?",handle] message:nil preferredStyle:UIAlertControllerStyleAlert];
    NSInteger generation=self.generation;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action){
        // If resolution opened the profile, return only via its own navigation stack.
        UIViewController *profile=self.profile;UINavigationController *nav=profile.navigationController;
        if(profile&&nav.topViewController==profile&&nav.viewControllers.count>1)[nav popViewControllerAnimated:YES];
        else if(profile.presentingViewController&& !profile.presentedViewController)[profile dismissViewControllerAnimated:YES completion:nil];
        [self finish:nil];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Block" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{if(self.busy&&self.generation==generation)completion();});
    }]];
    [p presentViewController:a animated:YES completion:nil];
}

- (void)feedbackNotice:(NSString *)message{
    NSLog(@"[BlockTok] %@",message);
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,message);
    UIWindow *w=self.feed.viewIfLoaded.window;
    if(!w)return;
    UILabel *notice=[UILabel new];
    notice.translatesAutoresizingMaskIntoConstraints=NO;
    notice.text=message;
    notice.textColor=UIColor.whiteColor;
    notice.backgroundColor=[UIColor colorWithWhite:0.13 alpha:0.95];
    notice.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    notice.adjustsFontForContentSizeCategory=YES;
    notice.textAlignment=NSTextAlignmentCenter;
    notice.numberOfLines=0;
    notice.layer.cornerRadius=10.0;
    notice.clipsToBounds=YES;
    notice.userInteractionEnabled=NO;
    notice.isAccessibilityElement=NO;
    [w addSubview:notice];
    UILayoutGuide *safe=w.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [notice.topAnchor constraintEqualToAnchor:safe.topAnchor constant:10],
        [notice.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:18],
        [notice.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-18],
        [notice.heightAnchor constraintGreaterThanOrEqualToConstant:38]
    ]];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2200*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[notice removeFromSuperview];});
}

// Route to the app's native action; never fabricate feedback or retry a write.
- (void)watchFeedbackMenu:(NSHashTable<UIView *> *)before post:(NSString *)postID
                     scene:(UIWindow *)window deadline:(CFTimeInterval)deadline{
    if(!self.feedbackActive)return;
    NSString *currentID=QBPostID(QBCurrentPost(self.feed,NO));
    if(self.feed.viewIfLoaded.window!=window||!QBFeedbackPostMatches(postID,currentID)){
        self.feedbackActive=NO;
        return;
    }
    NSArray<UIView *> *menu=QBNewFeedbackMenuViews(window,before);
    NSArray<NSString *> *labels=@[@"Not interested"];
    NSMutableOrderedSet<UITableViewCell *> *tableRows=[NSMutableOrderedSet orderedSet];
    NSMutableOrderedSet<UIView *> *collectionCells=[NSMutableOrderedSet orderedSet];
    for(UIView *label in menu){
        if(QBIsFeedbackRow(label)){
            UIView *title=QBGet(label,@"titleLabel");
            if([title isKindOfClass:UILabel.class]&&QBLabelMatches(title,labels))
                [tableRows addObject:(UITableViewCell *)label];
        }
        if(!QBLabelMatches(label,labels))continue;
        for(UIView *v=label;v&&[menu containsObject:v];v=v.superview){
            if(QBIsFeedbackRow(v)){[tableRows addObject:(UITableViewCell *)v];break;}
            if([v isKindOfClass:UICollectionViewCell.class]){[collectionCells addObject:v];break;}
        }
    }
    UITableViewCell *row=tableRows.count==1?tableRows.firstObject:nil;
    if(row&&row.window.windowScene==window.windowScene&&collectionCells.count==0&&QBSelectFeedbackRow(row,row.window)){
        self.feedbackActive=NO;
        return;
    }
    // Never try another activation path for a disabled or ambiguous native row.
    UIView *action=nil;
    if(!tableRows.count&&collectionCells.count<=1){
        action=QBFind(menu,labels,nil);
        if(!action&&collectionCells.count==1)action=collectionCells.firstObject;
    }
    if(action){
        self.feedbackActive=NO;
        if(QBActivate(action))return;
        // Some native share actions are collection cells and invoke their
        // delegate, rather than registering a UIControl target.
        for(UIView *v=action;v&&QBViewHasFeedbackMenu(v);v=v.superview){
            if(![v isKindOfClass:UICollectionViewCell.class])continue;
            UICollectionViewCell *cell=(UICollectionViewCell *)v;
            UIView *owner=cell.superview;
            while(owner&&![owner isKindOfClass:UICollectionView.class])owner=owner.superview;
            UICollectionView *list=(UICollectionView *)owner;
            NSIndexPath *index=[list indexPathForCell:cell];
            if(index&&[list cellForItemAtIndexPath:index]==cell&&[list.delegate respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]){
                [list.delegate collectionView:list didSelectItemAtIndexPath:index];
                return;
            }
            break;
        }
        [self feedbackNotice:@"Could not select Not interested. Use the open menu."];
        return;
    }
    if(CACurrentMediaTime()>=deadline){
        self.feedbackActive=NO;
        // Leave the share menu intact if this post has no supported native action.
        [self feedbackNotice:@"Could not find Not interested in the menu that opened."];
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,80*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        [self watchFeedbackMenu:before post:postID scene:window deadline:deadline];
    });
}
- (void)tapFeedback:(__unused UIButton *)sender{
    if(self.busy||self.feedbackActive||self.dragging||self.searchPlayback)return;
    UIView *root=self.feed.viewIfLoaded;
    UIWindow *window=root.window;
    if(!window||!QBVisible(root)||self.feed.presentedViewController)return;
    NSString *postID=[QBPostID(QBCurrentPost(self.feed,NO)) copy];
    if(!postID.length){[self feedbackNotice:@"Could not identify the visible post. No feedback was sent."];return;}
    NSMutableArray *feedViews=[NSMutableArray array];
    QBViews(root,feedViews);
    // The feed's own hold menu is the primary feedback surface. Some builds or
    // post types show different actions in the Share sheet.
    QBMenuOpener open=QBLongPressOpener(root,postID);
    if(!open)open=QBShareOpener(root,postID,feedViews);
    if(!open){
        UIView *share=QBFind(feedViews,@[@"Share",@"Share post",@"Share video",@"Share this post",@"Share this video"],nil);
        if(QBControlVisibleInFeed(share,root))open=^BOOL{return QBActivate(share);};
    }
    if(!open){[self feedbackNotice:@"Could not find the feedback menu for this post."];return;}
    NSHashTable<UIView *> *before=[NSHashTable weakObjectsHashTable];
    for(UIWindow *candidate in QBFeedbackSceneWindows(window)){
        for(UIView *v in QBWindowViews(candidate))[before addObject:v];
    }
    if(!QBFeedbackPostMatches(postID,QBPostID(QBCurrentPost(self.feed,NO))))return;
    self.feedbackActive=YES;
    if(!open()){
        self.feedbackActive=NO;
        [self feedbackNotice:@"Could not open TikTok feedback for this post."];
        return;
    }
    [self watchFeedbackMenu:before post:postID scene:window deadline:CACurrentMediaTime()+1.5];
}

- (void)tap:(UIButton *)sender{
    if(self.busy||self.feedbackActive||self.dragging)return;
    self.window=self.feed.view.window;
    if(!self.window||!QBVisible(self.feed.view))return;
    id post=QBCurrentPost(self.feed,self.searchPlayback);
    NSDictionary *target=QBDirectTarget(QBAuthor(post));
    NSString *postID=QBPostID(post);
    if(!target||!postID.length){[self status:@"This post did not expose a verifiable account ID and username. No block was sent."];return;}
    id manager=QBDirectManager();SEL sel=QBDirectSelector(manager);
    if(!sel){[self status:@"Native iOS block transport is unavailable on this build. No block was sent."];return;}
    self.busy=YES;self.generation++;sender.enabled=NO;
    self.confirmedHandle=target[@"handle"];self.profile=nil;
    NSInteger generation=self.generation;
    [self requestConfirmation:target[@"handle"] completion:^{
        id current=QBCurrentPost(self.feed,self.searchPlayback);
        if(![postID isEqual:QBPostID(current)]||![target isEqual:QBDirectTarget(QBAuthor(current))]){
            [self finish:@"The visible post changed. No block was sent."];return;
        }
        if(QBDirectSelector(manager)!=sel){[self finish:@"Native transport changed. No block was sent."];return;}
        [sender setImage:[UIImage systemImageNamed:@"hourglass"] forState:UIControlStateNormal];
        sender.accessibilityLabel=@"BlockTok: Blocking account";
        BOOL started=QBSubmitBlock(manager,sel,target,^(NSError *error,id response){
            NSInteger status=0;BOOL known=QBExplicitStatus(response,&status);
            BOOL success=!error&&known&&status==0;
            dispatch_async(dispatch_get_main_queue(),^{
                if(!self.busy||self.generation!=generation)return;
                if(!success){
                    NSString *message=known&&status!=0?[NSString stringWithFormat:@"TikTok declined the block (status %ld). No automatic retry.",(long)status]:@"TikTok did not return a verifiable success response. Check Blocked accounts before retrying.";
                    [self finish:message];return;
                }
                // Never advance a different post that appeared during the request.
                id visible=QBCurrentPost(self.feed,self.searchPlayback);
                if(!self.searchPlayback&&[postID isEqual:QBPostID(visible)]&&[target isEqual:QBDirectTarget(QBAuthor(visible))]){
                    SEL next=NSSelectorFromString(@"scrollToNextVideo");NSMethodSignature *sig=[self.feed methodSignatureForSelector:next];
                    if(sig.numberOfArguments==2&&sig.methodReturnType[0]=='v')((void(*)(id,SEL))objc_msgSend)(self.feed,next);
                }
                [self finish:nil];
                UINotificationFeedbackGenerator *feedback=[UINotificationFeedbackGenerator new];[feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
            });
        });
        if(!started){[self finish:@"Native request could not be started. Check Blocked accounts before retrying."];return;}
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{
            if(self.busy&&self.generation==generation)[self finish:@"Block request timed out. Check Blocked accounts before retrying."];
        });
    }];
}

@end
static char QBKey;
static QBOverlayPosition *QBMakeOverlay(QBController *c, UIView *root, BOOL feedback){
    QBOverlayPosition *position=[QBOverlayPosition new];
    UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];
    position.button=b;
    position.key=feedback?QBFeedbackPlacementKey:QBPlacementKey;
    b.translatesAutoresizingMaskIntoConstraints=NO;
    UIView *face=[UIView new];
    face.translatesAutoresizingMaskIntoConstraints=NO;
    face.userInteractionEnabled=NO;
    face.accessibilityElementsHidden=YES;
    face.backgroundColor=feedback?[UIColor colorWithWhite:0.26 alpha:0.50]:[UIColor colorWithRed:0.92 green:0.025 blue:0.14 alpha:0.50];
    face.layer.cornerRadius=QBButtonFaceSize/2.0;
    face.layer.borderWidth=1.0;
    face.layer.borderColor=(feedback?[UIColor colorWithWhite:0.85 alpha:0.48]:[UIColor colorWithRed:1 green:0.62 blue:0.66 alpha:0.48]).CGColor;
    [b insertSubview:face atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [face.centerXAnchor constraintEqualToAnchor:b.centerXAnchor],
        [face.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],
        [face.widthAnchor constraintEqualToConstant:QBButtonFaceSize],
        [face.heightAnchor constraintEqualToConstant:QBButtonFaceSize]
    ]];
    UIImage *glyph=feedback?[UIImage systemImageNamed:@"xmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold]]:QBBlockGlyph();
    [b setImage:glyph forState:UIControlStateNormal];b.tintColor=UIColor.whiteColor;
    [b sendSubviewToBack:face];
    b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentCenter;
    b.contentVerticalAlignment=UIControlContentVerticalAlignmentCenter;
    b.adjustsImageWhenHighlighted=NO;
    b.adjustsImageWhenDisabled=NO;
    b.accessibilityLabel=feedback?@"BlockTok: Not interested":@"BlockTok: Block account";
    b.accessibilityHint=feedback?@"Mark this post not interested. Touch and hold, then drag to move this button.":@"Confirm a block. Touch and hold, then drag to move this button.";
    SEL reset=feedback?@selector(resetFeedbackPosition:):@selector(resetPosition:);
    b.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc] initWithName:@"Reset button position" target:c selector:reset]];
    [b addTarget:c action:(feedback?@selector(tapFeedback:):@selector(tap:)) forControlEvents:UIControlEventTouchUpInside];
    UILongPressGestureRecognizer *drag=[[UILongPressGestureRecognizer alloc] initWithTarget:c action:@selector(moveButton:)];
    drag.minimumPressDuration=0.30;
    drag.allowableMovement=12;
    drag.cancelsTouchesInView=YES;
    [b addGestureRecognizer:drag];
    [root addSubview:b];
    position.top=[b.topAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.topAnchor constant:(feedback?160:120)];
    position.trailing=[b.trailingAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.trailingAnchor constant:-12];
    [NSLayoutConstraint activateConstraints:@[position.trailing,position.top,[b.widthAnchor constraintEqualToConstant:QBButtonSize],[b.heightAnchor constraintEqualToConstant:QBButtonSize]]];
    [c restorePosition:position];
    return position;
}
static void QBInstall(UIViewController *vc, BOOL searchPlayback){
    if(!vc.isViewLoaded||!vc.view.window)return;
    QBController *existing=objc_getAssociatedObject(vc,&QBKey);
    if(existing){
        [vc.view bringSubviewToFront:existing.button];
        if(existing.feedbackPosition)[vc.view bringSubviewToFront:existing.feedbackPosition.button];
        if(!existing.dragging){
            [existing restorePosition:existing.blockPosition];
            [existing restorePosition:existing.feedbackPosition];
        }
        [existing updatePlacement];
        return;
    }
    QBController *c=[QBController new];c.feed=vc;c.window=vc.view.window;c.searchPlayback=searchPlayback;
    c.blockPosition=QBMakeOverlay(c,vc.view,NO);c.button=c.blockPosition.button;
    if(searchPlayback)c.button.accessibilityIdentifier=@"BlockTok.search.block";
    if(!searchPlayback)c.feedbackPosition=QBMakeOverlay(c,vc.view,YES);
    objc_setAssociatedObject(vc,&QBKey,c,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [c updatePlacement];
}
static BOOL QBIsClassNamed(id obj, NSArray<NSString *> *names){
    for(Class c=[obj class];c;c=class_getSuperclass(c))if([names containsObject:NSStringFromClass(c)])return YES;
    return NO;
}
static BOOL QBSearchContext(UIViewController *vc){
    if(QBIsClassNamed(vc,@[@"AWEFeedCollectionViewForSearchController",@"TTKSearchMultiVideoDetailViewController",@"SearchMultiVideoDetailViewController"]))return YES;
    NSArray<NSString *> *roots=@[@"AWESearchResultViewController",@"AWEGeneralSearchViewController",
        @"TTKGeneralSearchViewController",@"AWESearchVideoViewController",@"AWESearchVideoListDataViewController",
        @"AWESearchViewController"];
    for(UIViewController *p=vc;p;p=p.parentViewController){
        if(QBIsClassNamed(p,roots)||QBIsClassNamed(p.presentingViewController,roots))return YES;
        for(UIViewController *stack in p.navigationController.viewControllers){
            if(stack==p)break;
            if(QBIsClassNamed(stack,roots))return YES;
        }
        for(NSString *key in @[@"enterFrom",@"previousPage",@"refer",@"source"]){
            NSString *entry=QBNorm(QBString(p,key));
            if([@[@"search_result",@"search_result_page",@"general_search",@"search_video",@"search_video_result",@"search_tab"] containsObject:entry])return YES;
        }
    }
    return NO;
}
static void QBRefreshSearchOverlay(UIViewController *vc){
    QBController *existing=objc_getAssociatedObject(vc,&QBKey);
    UIView *root=vc.viewIfLoaded;
    BOOL eligible=QBVisible(root)&&QBCenter(root,root.window)&&QBSearchContext(vc)&&
        QBDirectTarget(QBAuthor(QBCurrentPost(vc,YES)))!=nil;
    if(eligible){
        // The first eligible visible owner wins; do not stack controls across
        // parent/child playback controllers of the same screen.
        for(UIView *p=root.superview;p&&eligible;p=p.superview){
            for(UIView *s in p.subviews){
                if(s!=root&&[s isKindOfClass:UIButton.class]&&QBVisible(s)&&
                   [s.accessibilityIdentifier isEqualToString:@"BlockTok.search.block"]){eligible=NO;break;}
            }
        }
    }
    if(eligible&&!existing){
        NSMutableArray *views=[NSMutableArray array];QBViews(root,views);
        for(UIView *v in views)if([v.accessibilityIdentifier isEqualToString:@"BlockTok.search.block"]){eligible=NO;break;}
        if(eligible){QBInstall(vc,YES);existing=objc_getAssociatedObject(vc,&QBKey);}
    }
    if(existing.searchPlayback){
        existing.button.hidden=!eligible;
        if(eligible)[existing updatePlacement];
    }
}
static IMP QBOrig,QBLayoutOrig;
static void QBLayout(UIViewController *self,SEL cmd){
    ((void(*)(id,SEL))QBLayoutOrig)(self,cmd);
    QBController *c=objc_getAssociatedObject(self,&QBKey);
    if(c.searchPlayback)QBRefreshSearchOverlay(self);else if(c)[c updatePlacement];
}
static void QBViewDidAppear(UIViewController *self,SEL cmd,BOOL animated){
    ((void(*)(id,SEL,BOOL))QBOrig)(self,cmd,animated);
    if(QBSearchContext(self))QBRefreshSearchOverlay(self);else QBInstall(self,NO);
}
static IMP QBCellConfigOrig,QBCellConfigureOrig,QBCellReuseOrig;
static void QBCellConfig(id self,SEL cmd,id model){((void(*)(id,SEL,id))QBCellConfigOrig)(self,cmd,model);objc_setAssociatedObject(self,&QBCellModelKey,QBAuthor(model)?model:nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
static void QBCellConfigure(id self,SEL cmd,id model){((void(*)(id,SEL,id))QBCellConfigureOrig)(self,cmd,model);objc_setAssociatedObject(self,&QBCellModelKey,QBAuthor(model)?model:nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
static void QBCellReuse(id self,SEL cmd){objc_setAssociatedObject(self,&QBCellModelKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);((void(*)(id,SEL))QBCellReuseOrig)(self,cmd);}
static void QBHookCellMethod(Class cls,SEL sel,IMP hook,IMP *original,BOOL objectArg){
    Method m=class_getInstanceMethod(cls,sel);if(!m)return;
    NSMethodSignature *sig=[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(m)];
    if(sig.methodReturnType[0]!='v'||sig.numberOfArguments!=(objectArg?3:2))return;
    if(objectArg&&[sig getArgumentTypeAtIndex:2][0]!='@')return;
    *original=method_getImplementation(m);
    if(!class_addMethod(cls,sel,hook,method_getTypeEncoding(m)))method_setImplementation(m,hook);
}
static void QBHookSearchPlayback(void){
    NSArray *names=@[@"AWENewAwemeDetailTableViewController",@"AWEFeedCollectionViewForSearchController",
        @"TTKSearchMultiVideoDetailViewController",@"SearchMultiVideoDetailViewController"];
    SEL appear=@selector(viewDidAppear:),layout=@selector(viewDidLayoutSubviews);
    NSMutableArray<void (^)(void)> *install=[NSMutableArray array];
    // Capture all inherited implementations before installing any hooks.
    for(NSString *name in names){
        Class cls=NSClassFromString(name);
        if(!cls||![cls isSubclassOfClass:UIViewController.class])continue;
        Method am=class_getInstanceMethod(cls,appear),lm=class_getInstanceMethod(cls,layout);
        if(!am||!lm)continue;
        IMP a=method_getImplementation(am),l=method_getImplementation(lm);
        const char *at=method_getTypeEncoding(am),*lt=method_getTypeEncoding(lm);
        [install addObject:[^{
            IMP newA=imp_implementationWithBlock(^(UIViewController *vc,BOOL animated){
                ((void(*)(id,SEL,BOOL))a)(vc,appear,animated);
                if(QBSearchContext(vc))QBRefreshSearchOverlay(vc);
            });
            IMP newL=imp_implementationWithBlock(^(UIViewController *vc){
                ((void(*)(id,SEL))l)(vc,layout);
                if(QBSearchContext(vc))QBRefreshSearchOverlay(vc);
            });
            class_replaceMethod(cls,appear,newA,at);
            class_replaceMethod(cls,layout,newL,lt);
        } copy]];
    }
    for(void (^block)(void) in install)block();
}
static void QBHookFeedbackMenuOwner(NSString *className,NSMapTable<id,NSString *> *owners){
    Class cls=NSClassFromString(className);
    SEL sel=NSSelectorFromString(@"updateWithModel:");
    Method m=cls?class_getInstanceMethod(cls,sel):NULL;
    if(!m)return;
    const char *types=method_getTypeEncoding(m);
    NSMethodSignature *sig=[NSMethodSignature signatureWithObjCTypes:types];
    if(!sig||sig.numberOfArguments!=3||sig.methodReturnType[0]!='v'||[sig getArgumentTypeAtIndex:2][0]!='@')return;
    IMP original=method_getImplementation(m);
    IMP hook=imp_implementationWithBlock(^(id owner,id model){
        ((void(*)(id,SEL,id))original)(owner,sel,model);
        NSString *postID=[QBPostID(model) copy];
        if(NSThread.isMainThread){
            if(postID.length)[owners setObject:postID forKey:owner];else [owners removeObjectForKey:owner];
        }
    });
    class_replaceMethod(cls,sel,hook,types);
}
static void QBHook(void){
    QBShareOwners=[NSMapTable weakToStrongObjectsMapTable];
    QBLongPressOwners=[NSMapTable weakToStrongObjectsMapTable];
    QBHookFeedbackMenuOwner(@"AWEPlayInteractionShareElement",QBShareOwners);
    QBHookFeedbackMenuOwner(@"TTKFeedInteractionLongPressGestureManager",QBLongPressOwners);
    Class cell=NSClassFromString(@"AWEFeedViewTemplateCell");
    if(cell){
        QBHookCellMethod(cell,NSSelectorFromString(@"configWithModel:"),(IMP)QBCellConfig,&QBCellConfigOrig,YES);
        QBHookCellMethod(cell,NSSelectorFromString(@"configureWithModel:"),(IMP)QBCellConfigure,&QBCellConfigureOrig,YES);
        QBHookCellMethod(cell,@selector(prepareForReuse),(IMP)QBCellReuse,&QBCellReuseOrig,NO);
    }
    QBHookSearchPlayback();
    Class cls=NSClassFromString(@"AWENewFeedTableViewController");
    if(!cls){NSLog(@"[BlockTok] Feed class missing; disabled");return;}
    SEL sel=@selector(viewDidAppear:);Method m=class_getInstanceMethod(cls,sel);if(!m)return;
    QBOrig=method_getImplementation(m);
    if(!class_addMethod(cls,sel,(IMP)QBViewDidAppear,method_getTypeEncoding(m)))method_setImplementation(m,(IMP)QBViewDidAppear);
    SEL layout=@selector(viewDidLayoutSubviews);Method lm=class_getInstanceMethod(cls,layout);
    if(lm){QBLayoutOrig=method_getImplementation(lm);if(!class_addMethod(cls,layout,(IMP)QBLayout,method_getTypeEncoding(lm)))method_setImplementation(lm,(IMP)QBLayout);}
    NSLog(@"[BlockTok] %s feed hook installed",BLOCKTOK_VERSION);
}
__attribute__((constructor)) static void QBLoad(void){
    @autoreleasepool{
        NSString *bundle=NSBundle.mainBundle.bundleIdentifier;
        NSString *lower=bundle.lowercaseString;
        if(![lower containsString:@"musically"] && ![lower containsString:@"tiktok"] && ![lower containsString:@"com.ss.iphone.ugc.ame"]){NSLog(@"[BlockTok] Non-TikTok bundle; disabled");return;}
        dispatch_async(dispatch_get_main_queue(),^{QBHook();});
    }
}

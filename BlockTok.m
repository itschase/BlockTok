#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <math.h>
#import <string.h>
#import <sys/utsname.h>
#import <dlfcn.h>
#import "BlockTokPlacement.h"
#import "BlockTokOverlayStyle.h"
#import "BlockTokPublicEvidence.h"
// PROTECTED: restored in 1.2.74. Do not modify, remove, or adjust without
// explicit permission. See AGENTS.md.
// Efficiency & Dispatch Pacing Module (Resource Optimization)
#import "BlockTokEfficiencyHandler.h"

#ifndef BLOCKTOK_VERSION
#define BLOCKTOK_VERSION "development"
#endif

static NSString *const QBPlacementKey = @"com.itschase.blocktok.position.v1";
static NSString *const QBFeedbackPlacementKey = @"com.itschase.blocktok.feedback-position.v1";
static NSString *const QBConfirmBlockKey = @"com.itschase.blocktok.confirm-block.v1";
static BOOL QBConfirmBlock(void) {
    id value=[NSUserDefaults.standardUserDefaults objectForKey:QBConfirmBlockKey];
    return ![value isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)value)!=CFBooleanGetTypeID()||[value boolValue];
}
static NSString *const QBDeepDiagnosticsKey = @"com.itschase.blocktok.deep-diagnostics.v1";
static BOOL QBDeepDiagnostics(void) {
    NSNumber *setting=[NSUserDefaults.standardUserDefaults objectForKey:QBDeepDiagnosticsKey];
    return setting?[setting boolValue]:YES;
}
static NSString *const QBDiagnosticFlagVisibleKey=@"com.itschase.blocktok.show-flag.v1";
static NSString *const QBDiagnosticSendVisibleKey=@"com.itschase.blocktok.show-quick-send.v1";
static NSString *const QBDiagnosticPairPlacementKey=@"com.itschase.blocktok.diagnostic-pair-position.v1";
static const CGFloat QBDiagnosticTargetSize=44.0;
static const CGFloat QBDiagnosticFaceSize=28.0;
static const CGFloat QBDiagnosticPairGap=2.0;
static NSArray<NSString *> *QBOpacityKeys(void) {
    return @[@"BlockTok.opacity.block.v1",@"BlockTok.opacity.feedback.v1",
        @"BlockTok.opacity.flag.v1",@"BlockTok.opacity.send.v1"];
}
static int QBStoredOpacity(QBOpacityKind kind) {
    const int initial[]={60,55,60,60};
    id saved=[NSUserDefaults.standardUserDefaults objectForKey:QBOpacityKeys()[kind]];
    return [saved isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)saved)!=CFBooleanGetTypeID()?
        QBClampOpacityPercent([saved doubleValue],initial[kind]):initial[kind];
}
static NSString *const QBGlyphOpacityKey=@"BlockTok.opacity.glyphs.v1";
static int QBStoredGlyphOpacity(void) {
    id saved=[NSUserDefaults.standardUserDefaults objectForKey:QBGlyphOpacityKey];
    return [saved isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)saved)!=CFBooleanGetTypeID()?
        QBClampGlyphOpacityPercent([saved doubleValue]):QBGlyphOpacityDefault;
}
static CGFloat QBGlyphOpacity(void) {return QBStoredGlyphOpacity()/100.0;}
static UIColor *QBOpacityColor(UIColor *color,QBOpacityKind kind) {
    return [color colorWithAlphaComponent:QBStoredOpacity(kind)/100.0];
}
static UIColor *QBButtonFill(QBOpacityKind kind) {
    switch(kind){
        case QBOpacityBlock:return [UIColor colorWithRed:0.80 green:0.035 blue:0.14 alpha:1];
        case QBOpacityFeedback:return [UIColor colorWithWhite:0.20 alpha:1];
        case QBOpacityFlag:return [UIColor colorWithRed:0.73 green:0.31 blue:0.035 alpha:1];
        default:return [UIColor colorWithRed:0.10 green:0.31 blue:0.73 alpha:1];
    }
}
static const NSTimeInterval QBDragHoldDelay = 0.30;
static const NSTimeInterval QBSettingsHoldDuration = 5.0;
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
static NSString *QBLiveChoiceForExactLabel(NSString *label) {
    NSString *name=QBNorm(label);
    if([name isEqual:@"not interested in this live"])return @"LIVE choice: this stream";
    if([name isEqual:@"not interested in this live creator"])return @"LIVE choice: this creator";
    if([name isEqual:@"not interested in any live streams"])return @"LIVE choice: all streams";
    return nil;
}
// The initial row is distinct from creator-wide and all-LIVE reason choices.
static NSString *QBLiveShortcutChoice(NSString *label, BOOL verifiedInitialMenu) {
    NSString *choice=QBLiveChoiceForExactLabel(label);
    if([choice isEqual:@"LIVE choice: this stream"])return choice;
    return verifiedInitialMenu&&[QBNorm(label) isEqual:@"not interested"]?@"Not interested":nil;
}

static BOOL QBVisible(UIView *v){
    if(!v || !v.window || CGRectIsEmpty(v.bounds))return NO;
    for(UIView *p=v;p;p=p.superview)if(p.hidden || p.alpha<0.05)return NO;
    return CGRectIntersectsRect([v convertRect:v.bounds toView:v.window],v.window.bounds);
}
static void QBViews(UIView *root,NSMutableArray *out){
    if(!root || !QBVisible(root))return;
    [out addObject:root];for(UIView *v in root.subviews)QBViews(v,out);
}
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
static BOOL QBSearchMayRetryAdvance(BOOL active, BOOL consent, BOOL busy, NSUInteger originalGesture,
                                    NSUInteger currentGesture, NSString *expected, NSString *visible) {
    return active&&consent&&!busy&&originalGesture==currentGesture&&QBFeedbackPostMatches(expected,visible);
}
static BOOL QBConfirmedSearchPageMatches(NSString *expected, NSString *enriched, BOOL authorMatches,
                                         NSString *nativeDisplayed, BOOL originalCellStillRegistered) {
    return (authorMatches&&QBFeedbackPostMatches(expected,enriched))||
        (originalCellStillRegistered&&QBFeedbackPostMatches(expected,nativeDisplayed));
}
static BOOL QBFeedQueueStillValid(BOOL active, BOOL consent, double now, double expires,
                                  NSString *actor, NSString *currentActor, NSString *post, NSString *boundPost,
                                  NSDictionary *target, NSDictionary *boundTarget) {
    return active&&consent&&now<expires&&actor.length&&[actor isEqual:currentActor]&&target.count&&
        ![actor isEqual:target[@"user_id"]]&&QBFeedbackPostMatches(post,boundPost)&&[target isEqual:boundTarget];
}
static NSString *QBBlockConfirmationText(NSDictionary *target, NSString *kind){
    NSString *handle=target[@"handle"];
    if(!handle.length)return [NSString stringWithFormat:@"%@ blocked",kind?:@"Creator"];
    return [NSString stringWithFormat:@"%@ blocked%@",handle,kind.length?[NSString stringWithFormat:@" (%@)",kind]:@""];
}
static NSUInteger QBFeedQueuePreferredIndex(NSArray<NSDictionary *> *queue, NSString *visible, double now) {
    if(!visible.length||queue.count<2)return 0;
    // Keep old verified items from starving while giving the post the user
    // stopped on the next opportunity to block and advance normally.
    if([queue.firstObject[@"expires"] doubleValue]-now<=7.0)return 0;
    NSUInteger index=[queue indexOfObjectPassingTest:^BOOL(NSDictionary *row,__unused NSUInteger i,__unused BOOL *stop){
        return QBFeedbackPostMatches(row[@"postID"],visible);
    }];
    return index==NSNotFound?0:index;
}
static id QBResolveVisibleModels(NSArray *visible, id direct, BOOL visibleRequired){
    if(!visible.count)return visibleRequired?nil:direct;
    id first=visible.firstObject;
    for(id model in visible)if(!QBModelsMatch(first,model))return nil;
    return direct&&!QBModelsMatch(first,direct)?nil:first;
}
typedef enum { QBSearchContentUnknown, QBSearchContentPost, QBSearchContentRoom } QBSearchContent;
static QBSearchContent QBChooseSearchContent(BOOL post, BOOL recordedPlayer, BOOL livePlayer, BOOL room, BOOL liveHint) {
    if(livePlayer)return room?QBSearchContentRoom:QBSearchContentUnknown;
    if(post&&recordedPlayer)return QBSearchContentPost;
    // Cached room objects and an ambiguous feed flag cannot select a host.
    if(room||liveHint)return QBSearchContentUnknown;
    return post?QBSearchContentPost:QBSearchContentUnknown;
}
static id QBResolveDisplayedSearchPost(BOOL boundCell,id displayed,id cellPost) {
    if(!boundCell||!QBPostID(displayed).length||!QBAuthor(displayed))return nil;
    return !cellPost||QBModelsMatch(displayed,cellPost)?displayed:nil;
}
static id QBResolveSearchPageModels(NSArray *pageModels, id cachedWhenUnconfigured) {
    // Search cells can recycle before a cached configure hook is refreshed.
    // If the actual registered cell has live model getters, only those can
    // select the target. Disagreement between live getters always fails closed.
    return QBResolveVisibleModels(pageModels,cachedWhenUnconfigured,YES);
}
static id QBResolveSearchPlaybackModels(NSArray *centered) {
    // The search launcher can retain the first result after playback has advanced.
    // Only an unambiguous model on the currently centered surface may be targeted.
    return QBResolveVisibleModels(centered,nil,YES);
}
static BOOL QBCenter(UIView *v,UIView *root){
    if(!QBVisible(v))return NO;
    CGRect r=[v convertRect:v.bounds toView:root];
    return CGRectContainsPoint(r,CGPointMake(CGRectGetMidX(root.bounds),CGRectGetMidY(root.bounds)))&&CGRectGetHeight(r)>=CGRectGetHeight(root.bounds)*0.4&&CGRectGetWidth(r)>=CGRectGetWidth(root.bounds)*0.55;
}
static BOOL QBGetTrue(id owner, SEL sel);
static NSDictionary *QBDirectTarget(id user);
static UIScrollView *QBSearchPlaybackScroll(UIViewController *vc, UIView *root);
static UIView *QBSearchCenteredPlaybackCell(UIScrollView *list) {
    if(!list.window)return nil;
    CGPoint point=CGPointMake(CGRectGetMidX(list.bounds),CGRectGetMidY(list.bounds));
    UIView *page=nil;
    if([list isKindOfClass:UITableView.class]){
        UITableView *table=(UITableView *)list;
        NSIndexPath *index=[table indexPathForRowAtPoint:point];
        if(index)page=[table cellForRowAtIndexPath:index];
    }else if([list isKindOfClass:UICollectionView.class]){
        UICollectionView *grid=(UICollectionView *)list;
        NSIndexPath *index=[grid indexPathForItemAtPoint:point];
        if(index)page=[grid cellForItemAtIndexPath:index];
    }
    return QBCenter(page,list)?page:nil;
}
static UIView *QBSearchDisplayedPlaybackCell(UIViewController *feed, UIScrollView *pager) {
    UIView *centered=QBSearchCenteredPlaybackCell(pager);
    Class ownerClass=NSClassFromString(@"AWENewAwemeDetailTableViewController");
    if(![feed isKindOfClass:ownerClass]||![pager isKindOfClass:UITableView.class])return centered;
    // In TikTok 48.1 the detail presenter exposes the actual playing cell
    // separately from its initial result and preload. Require UIKit to
    // still own that exact cell and require visible playback geometry.
    id displayed=QBGet(feed,@"currentDisplayingCell");
    if(![displayed isKindOfClass:UITableViewCell.class])return centered;
    UITableView *table=(UITableView *)pager;
    NSIndexPath *index=[table indexPathForCell:displayed];
    if(!index||[table cellForRowAtIndexPath:index]!=displayed||
        ![(UIView *)displayed isDescendantOfView:table]||!QBCenter(displayed,table))return nil;
    return displayed;
}
static NSString *QBSearchNativeDisplayingPostID(UIViewController *feed, UIScrollView *pager, UIView *original) {
    Class controllerClass=NSClassFromString(@"AWENewAwemeDetailTableViewController");
    if(!original||![feed isKindOfClass:controllerClass]||
        QBSearchDisplayedPlaybackCell(feed,pager)!=original||QBGet(feed,@"currentDisplayingCell")!=original)return nil;
    id displayed=QBGet(feed,@"currentDisplayingAweme");
    return [displayed isKindOfClass:NSClassFromString(@"AWEAwemeModel")]?QBPostID(displayed):nil;
}
static id QBCurrentSearchPageModel(UIViewController *feed, UIView *page, BOOL *hasEvidence) {
    *hasEvidence=NO;
    if(!page)return nil;
    Class postClass=NSClassFromString(@"AWEAwemeModel");
    if(!postClass)return nil;
    Class ownerClass=NSClassFromString(@"AWENewAwemeDetailTableViewController");
    if([feed isKindOfClass:ownerClass]&&QBGet(feed,@"currentDisplayingCell")==page){
        id native=QBGet(feed,@"currentDisplayingAweme");
        if([native isKindOfClass:postClass]&&QBPostID(native).length){
            *hasEvidence=YES;
            id cellOwner=QBGet(page,@"viewController");
            Class cellOwnerClass=NSClassFromString(@"AWEAwemeDetailCellViewController");
            id bound=[cellOwner isKindOfClass:cellOwnerClass]?QBGet(cellOwner,@"model"):nil;
            if(![bound isKindOfClass:postClass]||!QBPostID(bound).length||!QBAuthor(bound))bound=nil;
            id agreed=QBResolveDisplayedSearchPost(YES,native,bound);
            // Prefer the same verified post's complete author record, whichever
            // of the two fresh native paths supplied it. Never use a profile.
            if(agreed&&!QBDirectTarget(QBAuthor(agreed))&&QBDirectTarget(QBAuthor(bound)))return bound;
            return agreed;
        }
    }
    NSMutableArray *sources=[NSMutableArray arrayWithObject:page];
    for(NSString *key in @[@"viewController",@"yy_viewController"]){
        id owner=QBGet(page,key);
        if([owner isKindOfClass:UIViewController.class]&&
            QBCenter(((UIViewController *)owner).viewIfLoaded,page)&&
            ![sources containsObject:owner])[sources addObject:owner];
    }
    Class detail=NSClassFromString(@"AWEAwemeDetailCellViewController");
    NSMutableArray<UIViewController *> *children=[feed.childViewControllers mutableCopy];
    for(NSUInteger i=0;i<children.count&&i<64;i++){
        UIViewController *owner=children[i];
        if(children.count<64)[children addObjectsFromArray:owner.childViewControllers];
        UIView *view=owner.viewIfLoaded;
        if(detail&&[owner isKindOfClass:detail]&&view&&[view isDescendantOfView:page]&&
            QBCenter(view,page)&&![sources containsObject:owner])[sources addObject:owner];
    }
    NSMutableArray *models=[NSMutableArray array];
    for(id source in sources){
        id model=QBModel(source);
        if([model isKindOfClass:postClass]&&QBPostID(model).length&&![models containsObject:model])
            [models addObject:model];
    }
    // A native interaction renderer may own the live author before the
    // detail controller publishes its own getter. Use only current,
    // attached content inside the actual registered page.
    if(!models.count){
        NSMutableArray<UIView *> *visible=[NSMutableArray array];
        QBViews(page,visible);
        for(UIView *node in visible){
            NSString *kind=NSStringFromClass(node.class);
            if(![kind containsString:@"AuthorUserNameButton"]&&![kind containsString:@"UserAvatarElement"]&&
               ![kind isEqual:@"TTKFeedInteractionRootView"])continue;
            id owner=QBGet(node,@"yy_viewController")?:QBGet(node,@"viewController");
            if(![owner isKindOfClass:UIViewController.class])continue;
            UIView *owned=((UIViewController *)owner).viewIfLoaded;
            if(!owned||![owned isDescendantOfView:page]||![node isDescendantOfView:owned]||
               !QBCenter(owned,page))continue;
            id model=QBModel(owner);
            if([model isKindOfClass:postClass]&&QBPostID(model).length&&![models containsObject:model])
                [models addObject:model];
        }
    }
    if(!models.count){
        // Search's bottom commerce anchor can be the first object to carry
        // the post. Both native contexts must agree if both are populated.
        NSMutableArray<UIView *> *visible=[NSMutableArray array];
        QBViews(page,visible);
        Class cardClass=NSClassFromString(@"TTKECFeedCustomAnchorView");
        Class vmClass=NSClassFromString(@"TTKECECommerceAnchorViewModel");
        Class contextClass=NSClassFromString(@"TikTokFeedAnchorContext");
        for(UIView *view in visible){
            if(![view isKindOfClass:cardClass])continue;
            CGRect card=[view convertRect:view.bounds toView:page];
            if(CGRectIsEmpty(card)||!CGRectIntersectsRect(card,page.bounds))continue;
            id vm=QBGet(view,@"viewModel"), context=QBGet(view,@"context");
            id vmContext=QBGet(vm,@"context");
            id post=QBGet(context,@"awemeModel");
            if(![vm isKindOfClass:vmClass]||![context isKindOfClass:contextClass]||
                ![post isKindOfClass:postClass]||!QBPostID(post).length||!QBDirectTarget(QBAuthor(post)))continue;
            if(vmContext&&vmContext!=context&&(![vmContext isKindOfClass:contextClass]||
                !QBModelsMatch(post,QBGet(vmContext,@"awemeModel"))))continue;
            if(![models containsObject:post])[models addObject:post];
        }
    }
    *hasEvidence=models.count>0;
    id agreed=QBResolveSearchPageModels(models,nil);
    if(!agreed)return nil;
    for(id model in models)if(QBDirectTarget(QBAuthor(model)))return model;
    return agreed;
}
static QBSearchContent QBSearchPlaybackKind(UIView *page,id post,BOOL room) {
    BOOL recorded=NO,authorControl=NO,liveUI=NO;
    if(page){
        id origin=QBGet(page,@"parentVC");
        Class ownerClass=NSClassFromString(@"AWENewAwemeDetailTableViewController");
        if([origin isKindOfClass:ownerClass]&&QBGet(origin,@"currentDisplayingCell")==page&&
           QBGet(origin,@"p_currentLivePreviewPageCell")==page)liveUI=YES;
        NSMutableArray<UIView *> *nodes=[NSMutableArray arrayWithObject:page];
        for(NSUInteger i=0;i<nodes.count&&i<224;i++){
            UIView *v=nodes[i];
            if(v.hidden||v.alpha<0.05||v.window!=page.window||
                !CGRectIntersectsRect([v convertRect:v.bounds toView:page],page.bounds))continue;
            NSString *name=NSStringFromClass(v.class);
            if([@[@"IESLiveSecurityView",@"LyraxPlayerView",@"IESLiveRoomView",@"IESLiveRoomContainerView"] containsObject:name])
                liveUI=YES;
            if([name isEqual:@"TTPlayerView"]&&QBCenter(v,page))recorded=YES;
            if([name isEqual:@"AWEPlayInteractionAuthorUserNameButton"]||
                [name isEqual:@"TTKECFeedCustomAnchorView"])authorControl=YES;
            for(UIView *child in v.subviews){
                if(nodes.count>=224)break;
                [nodes addObject:child];
            }
        }
    }
    BOOL hint=QBGetTrue(post,NSSelectorFromString(@"isLive"))||QBGetTrue(post,NSSelectorFromString(@"isLiveRoom"));
    return QBChooseSearchContent(QBPostID(post).length&&QBDirectTarget(QBAuthor(post))!=nil,
                                 recorded&&authorControl,liveUI,room,hint);
}
static id QBCurrentPost(UIViewController *feed, BOOL search){
    if(!feed.isViewLoaded||!QBVisible(feed.view))return nil;
    if(search){
        UIView *page=QBSearchDisplayedPlaybackCell(feed,QBSearchPlaybackScroll(feed,feed.viewIfLoaded));
        BOOL hasEvidence=NO;
        id model=QBCurrentSearchPageModel(feed,page,&hasEvidence);
        if(hasEvidence)return model; // including a conflict, never fall back after conflicting live page evidence
    }
    NSMutableArray *views=[NSMutableArray array],*models=[NSMutableArray array];QBViews(feed.view,views);
    for(UIView *v in views){
        NSString *name=NSStringFromClass(v.class);
        BOOL feedCell=[name containsString:@"Feed"]&&([name containsString:@"Cell"]||[name containsString:@"Template"]);
        BOOL searchDetail=search&&[name hasPrefix:@"AWEAwemeDetailTableView"]&&[name hasSuffix:@"Cell"];
        if((!feedCell&&!searchDetail)||!QBCenter(v,feed.view))continue;
        id m=QBModel(QBGet(v,@"viewController"))?:QBModel(QBGet(v,@"yy_viewController"))?:QBModel(v);
        id captured=objc_getAssociatedObject(v,&QBCellModelKey);
        if(search&&m&&captured&&!QBModelsMatch(m,captured))return nil;
        if(QBAuthor(captured)&&(!m||QBModelsMatch(m,captured)))m=captured;
        if(m&&![models containsObject:m])[models addObject:m];
    }
    if(search&&models.count)return QBResolveSearchPlaybackModels(models);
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
    return search?QBResolveSearchPlaybackModels(models):QBResolveVisibleModels(models,QBModel(feed),NO);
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
static NSMapTable<id,NSString *> *QBFeedbackOwners;
static BOOL QBFeedbackSignalInstalled=NO;
static SEL QBFeedDislikeSelector(void){return NSSelectorFromString(@"longPressDislikeVideo:filterHashtagsError:");}
static BOOL QBHasBooleanGetter(id owner,SEL sel){
    NSMethodSignature *sig=[owner methodSignatureForSelector:sel];
    return sig&&sig.numberOfArguments==2&&strcmp(sig.methodReturnType,@encode(BOOL))==0;
}
static BOOL QBGetTrue(id owner, SEL sel){
    @try{return QBHasBooleanGetter(owner,sel)&&((BOOL(*)(id,SEL))objc_msgSend)(owner,sel);}
    @catch(__unused NSException *exception){return NO;}
}
static BOOL QBHasFeedDislike(id owner){
    NSMethodSignature *sig=[owner methodSignatureForSelector:QBFeedDislikeSelector()];
    return sig&&sig.numberOfArguments==4&&strcmp(sig.methodReturnType,@encode(void))==0&&
        strcmp([sig getArgumentTypeAtIndex:2],@encode(BOOL))==0&&[sig getArgumentTypeAtIndex:3][0]=='@';
}
static id QBFeedbackOwner(id post, BOOL requireBoundModel){
    NSString *postID=QBPostID(post);
    if(!postID.length)return nil;
    NSMutableArray *owners=[NSMutableArray array];
    for(id owner in QBFeedbackOwners.keyEnumerator){
        if(!QBFeedbackPostMatches(postID,[QBFeedbackOwners objectForKey:owner])||!QBHasFeedDislike(owner))continue;
        id context=QBGet(owner,@"context");
        id model=QBGet(owner,@"model")?:QBGet(context,@"model");
        if((requireBoundModel&&!model)||(model&&!QBModelsMatch(model,post)))continue;
        SEL eligible=NSSelectorFromString(@"p_canFypShowDislike");
        if(!QBGetTrue(owner,eligible))continue;
        [owners addObject:owner];
    }
    return owners.count==1?owners.firstObject:nil;
}
static BOOL QBFeedbackMayUsePost(BOOL liveHint, BOOL verifiedRecordedCell) {
    return !liveHint||verifiedRecordedCell;
}
static BOOL QBPostIsRegularVideo(id model){
    Class cls=NSClassFromString(@"AWEAwemeModel");
    if(!cls||![model isKindOfClass:cls]||!QBPostID(model).length||!QBAuthor(model))return NO;
    for(NSString *k in @[@"isAd",@"isLive",@"isLiveRoom"]){
        if(QBGetTrue(model,NSSelectorFromString(k)))return NO;
    }
    return YES;
}
// This documented-in-binary Objective-C entry point is the same native
// interaction manager called by the feed's Not interested action. It does
// not require a Share sheet, a fabricated gesture, or a private HTTP call.
static BOOL QBSubmitDirectFeedback(id model, BOOL verifiedRecordedCell){
    Class manager=NSClassFromString(@"AWEAwemeInteractionManager");
    SEL action=NSSelectorFromString(@"dislikeAweme:withMethodType:enterFrom:enterMethod:completion:");
    NSMethodSignature *sig=[manager methodSignatureForSelector:action];
    if((!QBPostIsRegularVideo(model)&&!verifiedRecordedCell)||!manager||!sig||sig.numberOfArguments!=7||
       strcmp(sig.methodReturnType,@encode(void))||[sig getArgumentTypeAtIndex:2][0]!='@'||
       strcmp([sig getArgumentTypeAtIndex:3],@encode(NSUInteger))||
       [sig getArgumentTypeAtIndex:4][0]!='@'||[sig getArgumentTypeAtIndex:5][0]!='@'||
       strcmp([sig getArgumentTypeAtIndex:6],"@?"))return NO;
    ((void(*)(id,SEL,id,NSUInteger,id,id,id))objc_msgSend)(manager,action,model,2,@"homepage_hot",@"long_press",nil);
    return YES;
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
            path.lineWidth=2.1;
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
static BOOL QBIsShortDramaCategory(id category, BOOL hasCategory) {
    if(!hasCategory||![category isKindOfClass:NSString.class])return NO;
    NSString *name=[(NSString *)category stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return [name compare:@"Short Drama" options:NSCaseInsensitiveSearch|NSLiteralSearch]==NSOrderedSame;
}
static NSDictionary *QBLiveOwnerTarget(id owner) {
    NSString *uid=QBConsistentID(owner,@[@"userID",@"userIDString",@"idStr"]);
    NSString *sec=QBConsistentID(owner,@[@"secUserID",@"secUid"]);
    NSString *handle=QBConsistentID(owner,@[@"displayID",@"displayId"]);
    if(!uid.length||!sec.length||!handle.length)return nil;
    return QBDirectTarget(@{@"userID":uid,@"secUid":sec,@"uniqueID":handle});
}
static BOOL QBLiveSnapshotMatches(NSDictionary *expected, NSDictionary *current) {
    return expected[@"room"]&&expected[@"target"]&&
        [expected[@"room"] isEqual:current[@"room"]]&&[expected[@"target"] isEqual:current[@"target"]];
}
static BOOL QBMayAutoBlockDramaProfile(NSString *consentAccount, NSString *activeAccount, NSString *targetAccount, BOOL verifiedProfile) {
    return verifiedProfile&&consentAccount.length&&[consentAccount isEqualToString:activeAccount]&&
        targetAccount.length&&![targetAccount isEqualToString:activeAccount];
}
static BOOL QBMayAutoBlockDrama(NSString *consentAccount, NSString *activeAccount, NSString *targetAccount,
                                NSString *expectedPost, NSString *actualPost, BOOL nativeProof) {
    return QBMayAutoBlockDramaProfile(consentAccount,activeAccount,targetAccount,nativeProof)&&QBFeedbackPostMatches(expectedPost,actualPost);
}
// Pure eligibility checks run before any account mutation.
static BOOL QBShopProductIDsValid(id productIDs) {
    if(![productIDs isKindOfClass:NSArray.class]||![productIDs count]||[productIDs count]>32)return NO;
    NSCharacterSet *nonDigits=[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    NSCharacterSet *zeros=[NSCharacterSet characterSetWithCharactersInString:@"0"];
    for(id idValue in productIDs){
        if(![idValue isKindOfClass:NSString.class])return NO;
        NSString *productID=idValue;
        if(!productID.length||productID.length>32||[productID rangeOfCharacterFromSet:nonDigits].location!=NSNotFound||
           ![productID stringByTrimmingCharactersInSet:zeros].length)return NO;
    }
    return YES;
}
static BOOL QBShopBindingMatches(NSDictionary *target, NSDictionary *boundTarget, NSString *postID,
                                 NSString *boundPostID, id productIDs) {
    return target.count&&[target isEqualToDictionary:boundTarget]&&QBFeedbackPostMatches(postID,boundPostID)&&
        QBShopProductIDsValid(productIDs);
}
static BOOL QBShopEvidenceRetryMatches(NSString *account,NSString *currentAccount,NSString *postID,
                                       NSString *shownID,NSDictionary *target,NSDictionary *shownTarget,
                                       NSInteger generation,NSInteger currentGeneration) {
    return generation==currentGeneration&&QBFeedbackPostMatches(account,currentAccount)&&
        QBFeedbackPostMatches(postID,shownID)&&target.count&&[target isEqualToDictionary:shownTarget];
}
static BOOL QBShopExposedProductMatches(BOOL exposed,BOOL firstParty,id productID) {
    return exposed&&firstParty&&productID&&QBShopProductIDsValid(@[productID]);
}
static BOOL QBShopRendererProof(BOOL adStatusVerified, BOOL boundCommerceModel, BOOL closedLoop,
                                BOOL platformProduct, id aggregateIDs, id platformID) {
    if(!adStatusVerified||!boundCommerceModel)return NO;
    return (closedLoop&&QBShopProductIDsValid(aggregateIDs))||
        (platformProduct&&platformID&&QBShopProductIDsValid(@[platformID]));
}
// A secondary anchor callback must not erase stronger proof for the same post.
static BOOL QBKeepShopRendererBinding(NSDictionary *existing,NSString *postID,NSDictionary *target) {
    return [existing[@"renderer"] boolValue]&&
        QBShopBindingMatches(target,existing[@"target"],postID,existing[@"post"],existing[@"products"]);
}
static BOOL QBMayNavigateInFlight(BOOL started,BOOL automatic,BOOL active,BOOL handoff,BOOL stillCurrent) {
    return started&&automatic&&active&&!handoff&&stillCurrent;
}
// Evict one stale entry, never all proof when the feed reaches capacity.
static void QBKeepBoundEvidence(NSMutableDictionary *cache,NSString *key,NSDictionary *record,NSUInteger limit,double now) {
    if(!cache||!key.length||!record||!limit)return;
    if(!cache[key]&&cache.count>=limit){
        NSString *oldest=nil;
        double oldestTime=0;
        for(NSString *candidate in cache){
            double stamp=[cache[candidate][@"time"] doubleValue];
            if(!oldest||stamp<oldestTime){oldest=candidate;oldestTime=stamp;}
        }
        if(oldest)[cache removeObjectForKey:oldest];
    }
    NSMutableDictionary *entry=[record mutableCopy];entry[@"time"]=@(now);
    cache[key]=[entry copy];
}
static const char *QBType(const char *type){while(type&&*type&&strchr("rnNoORV",*type))type++;return type;}
// 48.1.0: match the room slide controller's room against its visible model,
// not against a feed preview, a guest, or a user listed in a ranking.
typedef NS_ENUM(NSInteger,QBFollowState){QBFollowUnknown=-1,QBNotFollowing=0,QBFollowing=1};
static QBFollowState QBReadNativeFollow(id subject, SEL statusSelector, SEL followSelector) {
    if(!subject||!statusSelector||!followSelector)return QBFollowUnknown;
    @try{
        NSMethodSignature *f=[subject methodSignatureForSelector:followSelector];
        if(!f||f.numberOfArguments!=2||strcmp(QBType(f.methodReturnType),@encode(BOOL)))return QBFollowUnknown;
        if(((BOOL(*)(id,SEL))objc_msgSend)(subject,followSelector))return QBFollowing;
        NSMethodSignature *n=[subject methodSignatureForSelector:statusSelector];
        if(!n||n.numberOfArguments!=2||strcmp(QBType(n.methodReturnType),@encode(long long)))return QBFollowUnknown;
        long long value=((long long(*)(id,SEL))objc_msgSend)(subject,statusSelector);
        if(value==0)return QBNotFollowing;
        if(value==1||value==2)return QBFollowing;
    }@catch(__unused NSException *exception){}
    return QBFollowUnknown;
}
static QBFollowState QBFeedFollowState(id user) {
    Class model=NSClassFromString(@"AWEUserModel");
    if(!model||![user isKindOfClass:model])return QBFollowUnknown;
    return QBReadNativeFollow(user,NSSelectorFromString(@"followStatus"),NSSelectorFromString(@"following"));
}
static NSString *QBLivePositiveInteger(id object, NSString *name) {
    id value=QBGet(object,name);
    if([object isKindOfClass:NSDictionary.class]||value){
        NSString *digits=QBString(object,name);
        if(!digits.length||digits.length>32||
           [digits rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location!=NSNotFound||
           [digits hasPrefix:@"0"])return nil;
        return digits;
    }
    SEL sel=NSSelectorFromString(name);
    NSMethodSignature *sig=[object methodSignatureForSelector:sel];
    const char *type=QBType(sig.methodReturnType);
    if(!sig||sig.numberOfArguments!=2||!type||!type[0]||type[1])return nil;
    @try{
        if(type[0]=='q'){long long n=((long long(*)(id,SEL))objc_msgSend)(object,sel);return n>0?[@(n) stringValue]:nil;}
        if(type[0]=='Q'){unsigned long long n=((unsigned long long(*)(id,SEL))objc_msgSend)(object,sel);return n?[@(n) stringValue]:nil;}
        if(type[0]=='i'){int n=((int(*)(id,SEL))objc_msgSend)(object,sel);return n>0?[@(n) stringValue]:nil;}
        if(type[0]=='I'){unsigned int n=((unsigned int(*)(id,SEL))objc_msgSend)(object,sel);return n?[@(n) stringValue]:nil;}
    }@catch(__unused NSException *exception){}
    return nil;
}
static NSString *QBLiveConsistentInteger(id object, NSArray<NSString *> *aliases, BOOL *conflict) {
    NSString *result=nil;
    for(NSString *key in aliases){
        NSString *value=QBLivePositiveInteger(object,key);
        if(!value)continue;
        if(result&&![result isEqual:value]){*conflict=YES;return nil;}
        result=value;
    }
    return result;
}
static char QBLiveAppearanceKey;
static NSString *QBLiveLastCheck=@"No opened LIVE screen was detected.";
// Local diagnostics: fixed events, public handles, and per-launch room labels.
static NSMutableArray<NSString *> *QBLiveTrace;
static NSUInteger QBLiveEarlierEvents;
static NSString *QBLivePreviousTraceEvent,*QBLiveTraceContext;
static NSMutableDictionary<NSString *,NSNumber *> *QBLiveTraceRoomLabels;
static NSMutableDictionary<NSString *,NSNumber *> *QBLiveTraceHosts;
static NSUInteger QBObservedVisit,QBObservedRoom,QBObservedHost,QBPreviousRoom;
static CFTimeInterval QBObservedEntryAt;
static NSString *QBCurrentDramaAccount(void);
static void QBTraceLiveRoom(NSDictionary *host) {
    NSString *room=host[@"room"];
    if(![room isKindOfClass:NSString.class]||!room.length){QBLiveTraceContext=nil;return;}
    if(!QBLiveTraceRoomLabels)QBLiveTraceRoomLabels=[NSMutableDictionary dictionary];
    NSNumber *label=QBLiveTraceRoomLabels[room];
    if(!label&&QBLiveTraceRoomLabels.count<512){
        label=@(QBLiveTraceRoomLabels.count+1);QBLiveTraceRoomLabels[room]=label;
    }
    QBLiveTraceContext=[NSString stringWithFormat:@"room %@",label?:@"?"];
}
static void QBTraceObservedLiveRoom(NSDictionary *host) {
    if(!QBDeepDiagnostics())return;
    NSNumber *room=QBLiveTraceRoomLabels[host[@"room"]?:@""];
    if(!room)return;
    NSString *user=host[@"target"][@"user_id"];
    if(!QBLiveTraceHosts)QBLiveTraceHosts=[NSMutableDictionary dictionary];
    if(user.length&&!QBLiveTraceHosts[user]&&QBLiveTraceHosts.count<512)
        QBLiveTraceHosts[user]=@(QBLiveTraceHosts.count+1);
    QBObservedHost=[QBLiveTraceHosts[user?:@""] unsignedIntegerValue];
    if(QBObservedRoom!=room.unsignedIntegerValue){
        QBPreviousRoom=QBObservedRoom;QBObservedRoom=room.unsignedIntegerValue;QBObservedVisit++;
        QBObservedEntryAt=CACurrentMediaTime();
    }
}
static NSString *QBLiveLabels(NSUInteger block) {
    return [NSString stringWithFormat:@"LIVE labels: v%lu r%lu h%lu prior%lu b%lu",
        (unsigned long)QBObservedVisit,(unsigned long)QBObservedRoom,(unsigned long)QBObservedHost,
        (unsigned long)QBPreviousRoom,(unsigned long)block];
}
static NSString *QBLiveDeviceModel(void) {
    struct utsname info;
    return uname(&info)==0?([NSString stringWithUTF8String:info.machine]?:UIDevice.currentDevice.model):UIDevice.currentDevice.model;
}
static CFTimeInterval QBLiveTraceEpoch,QBLivePreviousTraceTime;
static NSMutableArray<NSArray *> *QBReportTrace,*QBReportMarks;
// Parallel to QBLiveTrace; only acknowledged upload rows are pruned.
static NSMutableArray *QBTraceReportSources;
static NSMutableArray<NSArray *> *QBReportExternalOpens;
static NSMutableArray<NSArray *> *QBReportNativeActions;
static NSMutableOrderedSet<NSArray *> *QBReportContexts;
static NSMutableOrderedSet<NSArray *> *QBFlagRows;
static NSMutableOrderedSet<NSArray *> *QBFlagScreenRows;
static NSMutableDictionary<NSNumber *,NSDictionary *> *QBFlagEvidence;
static NSMutableOrderedSet<NSArray *> *QBImportantReportRows;
static NSUInteger QBReportSkipped,QBReportCoalesced,QBReportRevision;
static NSString *QBLastActionType;
static CFTimeInterval QBLastActionAt;
static CFTimeInterval QBLastLiveManualTapAt;
static NSUInteger QBLastLiveManualTapVisit;
static __weak UIViewController *QBLastLiveManualTapController;
static CFTimeInterval QBReportContextUntil;
static void QBStageAutomaticDiagnosticRow(NSArray *row, CFTimeInterval now);
static void QBTraceRecordAt(NSString *scope, NSString *event, NSString *context,
                            NSUInteger visit, NSDictionary *extra, CFTimeInterval now) {
    if(!NSThread.isMainThread||!event.length)return;
    if(QBDeepDiagnostics()&&([scope isEqual:@"Playback action"]||[scope isEqual:@"Playback touch"])){
        QBLastActionType=[scope isEqual:@"Playback action"]?@"control action":@"touch ended";
        QBLastActionAt=now;
    }
    if(!QBLiveTrace){
        QBLiveTrace=[NSMutableArray array];
        QBTraceReportSources=[NSMutableArray array];
        QBLiveTraceEpoch=now;
    }
    NSString *entry=[NSString stringWithFormat:@"[%@] %@%@",scope,context.length?[NSString stringWithFormat:@"[%@] ",context]:@"",event];
    if(!extra&&[entry isEqual:QBLivePreviousTraceEvent]&&now-QBLivePreviousTraceTime<2.0){
        if(QBDeepDiagnostics())QBReportCoalesced++;
        return;
    }
    QBLivePreviousTraceEvent=entry;
    QBLivePreviousTraceTime=now;
    [QBLiveTrace addObject:[NSString stringWithFormat:@"+%.1fs %@",now-QBLiveTraceEpoch,entry]];
    [QBTraceReportSources addObject:NSNull.null];
    NSUInteger timelineLimit=QBDeepDiagnostics()?5120:512;
    if(QBLiveTrace.count>timelineLimit){
        NSUInteger remove=QBLiveTrace.count-timelineLimit+(timelineLimit==5120?31:0);
        NSRange trim=NSMakeRange(0,remove);
        [QBLiveTrace removeObjectsInRange:trim];
        [QBTraceReportSources removeObjectsInRange:trim];
        QBLiveEarlierEvents+=remove;
    }
    if(QBDeepDiagnostics()){
        BOOL mark=[scope isEqual:@"Marked miss"];
        if(!QBReportTrace)QBReportTrace=[NSMutableArray array];
        if(!QBReportMarks)QBReportMarks=[NSMutableArray array];
        NSMutableArray *trace=mark?QBReportMarks:QBReportTrace;
        NSArray *row=@[@(MAX(0,now-QBLiveTraceEpoch)),scope,event,@(visit),extra?:NSNull.null];
        QBTraceReportSources[QBTraceReportSources.count-1]=row;
        [trace addObject:row];
        QBStageAutomaticDiagnosticRow(row,now);
        if(trace.count>(mark?32:420)){[trace removeObjectAtIndex:0];QBReportSkipped++;}
        if(visit||[scope isEqual:@"Block timing"]||[scope isEqual:@"Playback structure"]){
            if(!QBImportantReportRows)QBImportantReportRows=[NSMutableOrderedSet orderedSet];
            [QBImportantReportRows addObject:row];
            if(QBImportantReportRows.count>160){[QBImportantReportRows removeObjectAtIndex:0];QBReportSkipped++;}
        }
        if([scope isEqual:@"Flag screen snapshot"]){
            if(!QBFlagScreenRows)QBFlagScreenRows=[NSMutableOrderedSet orderedSet];
            [QBFlagScreenRows addObject:row];
            if(QBFlagScreenRows.count>160){[QBFlagScreenRows removeObjectAtIndex:0];QBReportSkipped++;}
        }
        if(mark){
            if(!QBFlagRows)QBFlagRows=[NSMutableOrderedSet orderedSet];
            [QBFlagRows addObject:row];
            if(QBFlagRows.count>16){[QBFlagRows removeObjectAtIndex:0];QBReportSkipped++;}
        }
        if([scope isEqual:@"External open"]){
            if(!QBReportExternalOpens)QBReportExternalOpens=[NSMutableArray array];
            [QBReportExternalOpens addObject:row];
            if(QBReportExternalOpens.count>64){
                NSUInteger evict=[QBReportExternalOpens indexOfObjectPassingTest:^BOOL(NSArray *candidate,__unused NSUInteger idx,__unused BOOL *stop){
                    return ![candidate[2] containsString:@"Type: requested"]&&![candidate[2] containsString:@"Handoff prelude"];
                }];
                [QBReportExternalOpens removeObjectAtIndex:evict==NSNotFound?0:evict];
            }
        }
        if([scope isEqual:@"Native feedback"]||[scope isEqual:@"Runtime observation"]||
           [scope isEqual:@"LIVE Block context"]){
            if(!QBReportNativeActions)QBReportNativeActions=[NSMutableArray array];
            [QBReportNativeActions addObject:row];
            if(QBReportNativeActions.count>40)[QBReportNativeActions removeObjectAtIndex:0];
        }
        BOOL incident=mark||[scope isEqual:@"External open"]||
            ([scope isEqual:@"Interruption"]&&([event hasPrefix:@"Entered background"]||
             [event hasPrefix:@"Became active"]));
        if(incident){
            if(!QBReportContexts)QBReportContexts=[NSMutableOrderedSet orderedSet];
            NSUInteger count=MIN(trace.count,18);
            if(mark){trace=QBReportTrace;count=MIN(trace.count,18);}
            if(count)[QBReportContexts addObjectsFromArray:[trace subarrayWithRange:NSMakeRange(trace.count-count,count)]];
            QBReportContextUntil=now+5.0;
        }
        if(now<QBReportContextUntil)[QBReportContexts addObject:row];
        if(QBReportContexts.count>200)[QBReportContexts removeObjectsInRange:NSMakeRange(0,QBReportContexts.count-200)];
    }
}
static void QBTraceEvent(NSString *scope, NSString *event, NSString *context) {
    QBTraceRecordAt(scope,event,context,0,nil,CACurrentMediaTime());
}
#import "BlockTokStructure.h"
static void QBTraceLive(NSString *event){QBTraceEvent(@"LIVE",event,QBLiveTraceContext);}
static void QBTraceAction(NSString *scope, NSString *event, __unused NSDictionary *target) {
    QBTraceEvent(scope,event,nil);
}
// Pinned copies of marked misses and interruption transitions survive routine trace churn.
static NSMutableArray<NSString *> *QBIncidentTrace;
static NSMutableArray<NSString *> *QBPinnedMisses;
static NSUInteger QBEarlierIncidents,QBEarlierMisses;
static NSDictionary *QBLastVisibleTrace;
static void QBIncident(NSString *scope, NSString *event, NSString *context) {
    if(!QBDeepDiagnostics()||!NSThread.isMainThread)return;
    QBTraceEvent(scope,event,context);
    NSString *entry=[NSString stringWithFormat:@"+%.1fs [%@] %@%@",
        CACurrentMediaTime()-QBLiveTraceEpoch,scope,context.length?[context stringByAppendingString:@" "]:@"",event];
    if([scope isEqual:@"Marked miss"]){
        if(!QBPinnedMisses)QBPinnedMisses=[NSMutableArray array];
        [QBPinnedMisses addObject:entry];
        if(QBPinnedMisses.count>16){[QBPinnedMisses removeObjectAtIndex:0];QBEarlierMisses++;}
        return;
    }
    if(!QBIncidentTrace)QBIncidentTrace=[NSMutableArray array];
    [QBIncidentTrace addObject:entry];
    if(QBIncidentTrace.count>32){[QBIncidentTrace removeObjectAtIndex:0];QBEarlierIncidents++;}
}
static NSString *QBDiagClass(id object) {return object?NSStringFromClass([object class]):@"none";}
static void QBTraceStage(NSString *scope, NSString *stage, id surface) {
    if(!QBDeepDiagnostics()||!NSThread.isMainThread||!stage.length)return;
    static NSMutableDictionary<NSString *,NSNumber *> *recent;
    if(!recent)recent=[NSMutableDictionary dictionary];
    NSString *key=[NSString stringWithFormat:@"%@:%@:%@",scope,stage,QBDiagClass(surface)];
    CFTimeInterval now=CACurrentMediaTime();
    if(recent[key]&&now-recent[key].doubleValue<2.0)return;
    if(recent.count>=128)[recent removeAllObjects];
    recent[key]=@(now);
    QBTraceEvent(scope,[NSString stringWithFormat:@"Diag: %@ | UI class: %@",stage,QBDiagClass(surface)],nil);
}
static void QBObserveDramaRuntime(id post, NSArray<NSString *> *rendererClasses) {
    NSMutableOrderedSet<NSString *> *signals=[NSMutableOrderedSet orderedSet];
    NSMutableArray *objects=[NSMutableArray array];
    if(post)[objects addObject:post];
    id author=QBAuthor(post);
    if(author)[objects addObject:author];
    for(id object in objects){
        for(Class cls=object_getClass(object);cls&&cls!=NSObject.class&&signals.count<10;cls=class_getSuperclass(cls)){
            unsigned int count=0;
            Method *list=class_copyMethodList(cls,&count);
            for(unsigned int i=0;i<count&&signals.count<10;i++){
                NSString *name=NSStringFromSelector(method_getName(list[i]));
                NSString *lower=name.lowercaseString;
                if([lower hasPrefix:@"set"]||[name containsString:@":"])continue;
                if([lower containsString:@"drama"]||[lower containsString:@"microseries"]||
                   [lower containsString:@"episode"]||[lower containsString:@"series"])
                    [signals addObject:[@"Native selector: " stringByAppendingString:name]];
            }
            free(list);
        }
    }
    NSUInteger n=MIN(8,rendererClasses.count);
    for(NSUInteger i=0;i<n;i++)[signals addObject:[@"UI class: " stringByAppendingString:rendererClasses[i]]];
    if(signals.count)QBTraceEvent(@"Runtime observation",[signals.array componentsJoinedByString:@" | "],nil);
}
static NSUInteger QBLiveDiagBlock;
static CFTimeInterval QBLiveDiagSent;
static CFTimeInterval QBLiveDiagReplyAt,QBLiveDiagPagerAt,QBLiveDiagPagerResultAt;
static CFTimeInterval QBLiveDiagPresentationAt;
static NSString *QBLiveDiagPresentationClass;
static __weak UIViewController *QBLiveDiagController;
static NSString *QBLiveDiagRoom,*QBLiveDiagReply,*QBLiveDiagPager;
static BOOL QBLiveDiagAuto;
static void QBResetLiveDiagBlock(void) {
    QBLiveDiagBlock=0;QBLiveDiagSent=0;QBLiveDiagController=nil;
    QBLiveDiagRoom=nil;QBLiveDiagReply=nil;QBLiveDiagPager=nil;
    QBLiveDiagReplyAt=0;QBLiveDiagPagerAt=0;QBLiveDiagPagerResultAt=0;
}
static char QBOwnedPresentationKey;
#import "BlockTokManifest.h"
#import "BlockTokUpdates.h"
#import "BlockTokUploadIndicator.h"
static QBUploadIndicator QBDiagnosticUploadState;
static NSTimer *QBDiagnosticUploadTimer;
static void QBRefreshDiagnosticUploadIndicator(void);
static UIImage *QBDiagnosticGlyph(NSString *name) {
    return [[UIImage systemImageNamed:name withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightBold]]
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
static UIImage *QBDiagnosticSpinnerGlyph(void) {
    static UIImage *image;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(16,16)];
        image=[[renderer imageWithActions:^(__unused UIGraphicsImageRendererContext *context){
            [UIColor.blackColor setStroke];
            UIBezierPath *arc=[UIBezierPath bezierPathWithArcCenter:CGPointMake(8,8)
                radius:5.75 startAngle:-M_PI_2 endAngle:M_PI clockwise:YES];
            arc.lineWidth=2.4;arc.lineCapStyle=kCGLineCapRound;
            [arc stroke];
        }] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    });
    return image;
}
static char QBDiagnosticPlateKey;
static UIView *QBOverlayPlate(UIButton *button,CGFloat face) {
    UIView *plate=objc_getAssociatedObject(button,&QBDiagnosticPlateKey);
    if(plate)return plate;
    plate=[[UIView alloc] initWithFrame:CGRectMake(0,0,face,face)];
    plate.translatesAutoresizingMaskIntoConstraints=NO;
    plate.userInteractionEnabled=NO;
    plate.accessibilityElementsHidden=YES;
    plate.layer.cornerRadius=face/2.0;
    plate.layer.zPosition=-1;
    plate.layer.masksToBounds=NO;
    plate.layer.shadowOffset=CGSizeMake(0,1);
    plate.layer.shadowPath=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0,0,face,face)].CGPath;
    [button insertSubview:plate atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [plate.widthAnchor constraintEqualToConstant:face],[plate.heightAnchor constraintEqualToConstant:face],
        [plate.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],[plate.centerYAnchor constraintEqualToAnchor:button.centerYAnchor]
    ]];
    objc_setAssociatedObject(button,&QBDiagnosticPlateKey,plate,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return plate;
}
static char QBCenterGlyphKey;
static UIImageView *QBCenterGlyph(UIButton *button) {
    return objc_getAssociatedObject(button,&QBCenterGlyphKey);
}
static void QBSetCenterGlyph(UIButton *button,UIImage *image,BOOL dark) {
    UIImageView *glyph=QBCenterGlyph(button);
    if(!glyph){
        glyph=[UIImageView new];
        glyph.translatesAutoresizingMaskIntoConstraints=NO;
        glyph.userInteractionEnabled=NO;
        glyph.accessibilityElementsHidden=YES;
        glyph.contentMode=UIViewContentModeCenter;
        glyph.tintColor=UIColor.whiteColor;
        glyph.layer.zPosition=1;
        glyph.layer.masksToBounds=NO;
        [button addSubview:glyph];
        [NSLayoutConstraint activateConstraints:@[
            [glyph.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
            [glyph.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
            [glyph.widthAnchor constraintEqualToAnchor:button.widthAnchor],
            [glyph.heightAnchor constraintEqualToAnchor:button.heightAnchor]
        ]];
        objc_setAssociatedObject(button,&QBCenterGlyphKey,glyph,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    glyph.image=image;
    glyph.alpha=QBGlyphOpacity();
    glyph.layer.shadowColor=(dark?UIColor.whiteColor:UIColor.blackColor).CGColor;
    glyph.layer.shadowOffset=CGSizeMake(0,0.5);
    glyph.layer.shadowRadius=1;
    glyph.layer.shadowOpacity=dark?0.83:0.95;
}
static void QBDiagnosticUploadMotion(UIButton *button,QBUploadPhase phase,BOOL visible) {
    NSString *const rotationKey=@"BlockTok.diagnostic-rotation";
    NSString *const pulseKey=@"BlockTok.diagnostic-pulse";
    CALayer *glyph=QBCenterGlyph(button).layer;
    CALayer *plate=((UIView *)objc_getAssociatedObject(button,&QBDiagnosticPlateKey)).layer;
    BOOL animate=visible&&!UIAccessibilityIsReduceMotionEnabled();
    if(!animate||phase!=QBUploadSending){
        [glyph removeAnimationForKey:rotationKey];
    }else if(glyph&&![glyph animationForKey:rotationKey]){
        CABasicAnimation *turn=[CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
        turn.fromValue=@0;turn.toValue=@(2*M_PI);
        turn.duration=0.78;turn.repeatCount=HUGE_VALF;
        turn.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
        [glyph addAnimation:turn forKey:rotationKey];
    }
    if(!animate||phase==QBUploadIdle){
        [plate removeAnimationForKey:pulseKey];
    }else if(plate&&![plate animationForKey:pulseKey]){
        CABasicAnimation *pulse=[CABasicAnimation animationWithKeyPath:@"shadowOpacity"];
        pulse.fromValue=@0.30;pulse.toValue=@0.92;
        pulse.duration=phase==QBUploadSending?0.46:0.62;
        pulse.autoreverses=YES;pulse.repeatCount=HUGE_VALF;
        pulse.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
        [plate addAnimation:pulse forKey:pulseKey];
    }
}
static UIImage *QBReadableGlyph(UIImage *glyph,UIColor *color) {
    return [glyph imageWithTintColor:color renderingMode:UIImageRenderingModeAlwaysOriginal];
}
static UIColor *QBUploadFill(QBUploadPhase phase) {
    return phase==QBUploadSending?[UIColor colorWithRed:1 green:0.78 blue:0.16 alpha:1]:
        phase==QBUploadReceived?[UIColor colorWithRed:0.26 green:0.89 blue:0.55 alpha:1]:
        phase==QBUploadFailed?[UIColor colorWithRed:1 green:0.20 blue:0.26 alpha:1]:QBButtonFill(QBOpacityQuickSend);
}
static void QBApplyUploadIcon(UIButton *button,QBUploadPhase phase,BOOL visible) {
    if(!button)return;
    UIView *face=QBOverlayPlate(button,QBDiagnosticFaceSize);
    UIColor *accent=QBUploadFill(phase);
    face.backgroundColor=QBOpacityColor(accent,QBOpacityQuickSend);
    if(button.tag!=phase||!QBCenterGlyph(button).image){
        [QBCenterGlyph(button).layer removeAnimationForKey:@"BlockTok.diagnostic-rotation"];
        [face.layer removeAnimationForKey:@"BlockTok.diagnostic-pulse"];
        button.tag=phase;
        UIImage *glyph=phase==QBUploadSending?QBDiagnosticSpinnerGlyph():
            QBDiagnosticGlyph(phase==QBUploadReceived?@"checkmark":(phase==QBUploadFailed?@"xmark":@"paperplane.fill"));
        BOOL active=phase!=QBUploadIdle;
        UIImage *center=QBReadableGlyph(glyph,active&&phase!=QBUploadFailed?[UIColor colorWithWhite:0.09 alpha:1]:UIColor.whiteColor);
        QBSetCenterGlyph(button,center,active);
        face.layer.shadowColor=accent.CGColor;
        face.layer.shadowRadius=active?6:0;
        face.layer.shadowOpacity=active?0.54:0;
        button.accessibilityValue=phase==QBUploadSending?@"Uploading diagnostics":
            phase==QBUploadReceived?@"Diagnostics received by BlockTok":
            phase==QBUploadFailed?@"Diagnostics upload failed":nil;
        button.accessibilityHint=active?nil:
            @"Opens the report preview. Hold and drag to move the diagnostics controls.";
    }
    QBCenterGlyph(button).alpha=QBGlyphOpacity();
    QBDiagnosticUploadMotion(button,phase,visible);
}
static void QBUpdateDiagnosticUploadDisplay(void) {
    [QBDiagnosticUploadTimer invalidate];QBDiagnosticUploadTimer=nil;
    double now=CACurrentMediaTime();
    double next=QBUploadNextChange(QBDiagnosticUploadState,now);
    if(next>0){
        QBDiagnosticUploadTimer=[NSTimer timerWithTimeInterval:MAX(0.01,next-now)
            repeats:NO block:^(__unused NSTimer *timer){ QBUpdateDiagnosticUploadDisplay(); }];
        [NSRunLoop.mainRunLoop addTimer:QBDiagnosticUploadTimer forMode:NSRunLoopCommonModes];
    }
    QBRefreshDiagnosticUploadIndicator();
}
static void QBStartDiagnosticUpload(void) {
    QBUploadBegin(&QBDiagnosticUploadState,CACurrentMediaTime());
    QBUpdateDiagnosticUploadDisplay();
}
static void QBFinishDiagnosticUpload(BOOL received) {
    QBUploadFinish(&QBDiagnosticUploadState,CACurrentMediaTime(),received);
    QBUpdateDiagnosticUploadDisplay();
}
static void QBUpdateInterruptionMonitor(void);
#import "BlockTokReports.h"
static NSString *QBDecimalID(NSString *value) {
    if(![value isKindOfClass:NSString.class]||!value.length||value.length>24)return nil;
    return [value rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet]].location==NSNotFound?value:nil;
}
static NSString *QBMissReason(BOOL supported, BOOL enabled, BOOL identity, BOOL attempted,
                              QBFollowState follow, BOOL signal, BOOL ready, BOOL queued) {
    if(!supported)return @"unsupported";
    if(!enabled)return @"off";
    if(!identity)return @"identity unverified or changed";
    if(attempted)return @"already attempted";
    if(follow==QBFollowing)return @"followed";
    if(follow!=QBNotFollowing)return @"unknown follow status";
    if(!signal)return @"signal absent at mark";
    if(!ready)return @"blocked by current state";
    if(queued)return @"check pending at mark";
    return @"eligible at mark; previous decision unverified";
}
static BOOL QBTraceHookSignature(NSMethodSignature *signature, NSArray<NSString *> *arguments) {
    if(!signature||strcmp(signature.methodReturnType,"v")||signature.numberOfArguments!=arguments.count+2)return NO;
    for(NSUInteger i=0;i<arguments.count;i++){
        const char *actual=[signature getArgumentTypeAtIndex:i+2];
        NSString *expected=arguments[i];
        if([expected isEqual:@"@"]&&actual[0]=='@'&&actual[1]!='?')continue;
        if(strcmp(actual,expected.UTF8String))return NO;
    }
    return YES;
}
static void QBSetLiveCheck(NSString *status) {
    QBLiveLastCheck=status;
    QBTraceLive(status);
}

static void QBLiveCheckAfterBlock(UIViewController *vc, NSString *previousRoom, NSUInteger trace);
static void QBRecheckSettledLive(UIViewController *vc);
static NSDictionary *QBSearchLiveTileSnapshot(UIViewController *owner, UIView *cell, BOOL settled);
static NSHashTable *QBSearchLiveTileControls;
static NSArray *QBTypedRoomsForSearchCell(UIView *cell);
static NSArray *QBSearchInlineLiveRooms(UIViewController *vc, UIScrollView *pager);
static NSDictionary *QBMatchingTypedRoom(NSArray *rooms);
static BOOL QBLiveOpenedSurface(UIViewController *vc) {
    Class cls=NSClassFromString(@"IESLiveRoomSlideViewController");
    UIView *root=vc.viewIfLoaded;
    UIWindow *window=root.window;
    if(!cls||![vc isKindOfClass:cls]||!window||!QBCenter(root,window)||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
       !objc_getAssociatedObject(vc,&QBLiveAppearanceKey))return NO;
    UIViewController *presenter=QBPresenter(window);
    return presenter.isViewLoaded&&![presenter isKindOfClass:UIAlertController.class]&&
        !presenter.isBeingDismissed&&[root isDescendantOfView:presenter.view];
}
static id QBLiveUnwrapRoom(id value) {
    Class roomClass=NSClassFromString(@"HTSLiveRoom");
    if(roomClass&&[value isKindOfClass:roomClass])return value;
    Class wrapper=NSClassFromString(@"TikTokLiveRoomModel");
    id room=wrapper&&[value isKindOfClass:wrapper]?QBGet(value,@"roomModel"):nil;
    return roomClass&&[room isKindOfClass:roomClass]?room:nil;
}
static NSDictionary *QBLiveRoomSnapshot(id room) {
    room=QBLiveUnwrapRoom(room);
    if(!room)return nil;
    Class userClass=NSClassFromString(@"HTSLiveUser");
    BOOL conflict=NO;
    NSString *roomID=QBLiveConsistentInteger(room,@[@"roomID",@"idStr"],&conflict);
    id owner=QBGet(room,@"owner");
    if(!userClass||![owner isKindOfClass:userClass])owner=nil;
    NSString *ownerID=QBLiveConsistentInteger(owner,@[@"userID",@"userIDString",@"idStr",@"id_p"],&conflict);
    NSString *declared=QBLiveConsistentInteger(room,@[@"ownerUserID",@"ownerUserIdStr",@"ownerUserId"],&conflict);
    if(conflict||!roomID||(declared&&ownerID&&![ownerID isEqual:declared]))return nil;
    NSString *resolved=ownerID?:declared;
    if(!resolved)return @{@"room":roomID};
    NSString *sec=QBString(owner,@"secUserID")?:QBString(owner,@"secUid");
    NSString *handle=QBString(owner,@"displayID")?:QBString(owner,@"displayId");
    NSDictionary *target=sec.length&&handle.length?QBLiveOwnerTarget(@{@"userID":resolved,@"secUid":sec,@"displayID":handle}):nil;
    return target?@{@"room":roomID,@"owner":resolved,@"target":target}:@{@"room":roomID,@"owner":resolved};
}
static NSArray *QBLiveRoomCandidates(UIViewController *vc) {
    id model=QBGet(vc,@"viewModel");
    return @[QBGet(model,@"currentShowingRoom")?:NSNull.null,
             QBGet(vc,@"currentRoom")?:NSNull.null,
             QBGet(vc,@"currentLiveRoomModel")?:NSNull.null,
             QBGet(vc,@"currentLiveRoom")?:NSNull.null];
}
static UICollectionView *QBLiveCollection(UIViewController *vc) {
    UIView *root=vc.viewIfLoaded;
    NSArray *sources=@[QBGet(vc,@"collectionView")?:NSNull.null,
                       QBGet(QBGet(vc,@"viewModel"),@"collectionView")?:NSNull.null];
    for(id value in sources)
        if([value isKindOfClass:UICollectionView.class]&&QBVisible(value)&&
           [(UICollectionView *)value isDescendantOfView:root])return value;
    return nil;
}
static BOOL QBLiveIsMoving(UIViewController *vc) {
    UICollectionView *list=QBLiveCollection(vc);
    return list.dragging||list.tracking||list.decelerating;
}
static NSIndexPath *QBLiveNextIndex(UICollectionView *list) {
    CGPoint center=CGPointMake(CGRectGetMidX(list.bounds),CGRectGetMidY(list.bounds));
    NSIndexPath *shown=nil;
    for(NSIndexPath *path in list.indexPathsForVisibleItems){
        UICollectionViewCell *cell=[list cellForItemAtIndexPath:path];
        if(!cell||!CGRectContainsPoint(cell.frame,center))continue;
        if(shown)return nil;
        shown=path;
    }
    if(!shown||shown.section>=list.numberOfSections)return nil;
    if(shown.item+1<[list numberOfItemsInSection:shown.section])
        return [NSIndexPath indexPathForItem:shown.item+1 inSection:shown.section];
    return nil;
}
static BOOL QBLivePendingExternalOpen(void);
static BOOL QBLivePlaybackCoverVisible(UIViewController *vc) {
    Class cover=NSClassFromString(@"GBLStreamMediaCoverView");
    UIView *root=vc.viewIfLoaded;
    UIWindow *window=root.window;
    if(!cover||!root||!window)return NO;
    CGPoint center=CGPointMake(CGRectGetMidX(root.bounds),CGRectGetMidY(root.bounds));
    UIView *hit=[window hitTest:[root convertPoint:center toView:window] withEvent:nil];
    for(UIView *view=hit;view&&view!=window;view=view.superview)
        if([view isKindOfClass:cover]&&[view isDescendantOfView:root])return YES;
    return NO;
}
static BOOL QBLiveAdvanceAfterBlock(UIViewController *vc, NSString *expectedRoom, NSDictionary *target) {
    if(!vc.viewIfLoaded.window.isKeyWindow){
        QBTraceLive(@"Advance skipped: playback window does not have focus.");
        return NO;
    }
    if(QBLivePendingExternalOpen()||QBLivePlaybackCoverVisible(vc)){
        QBTraceLive(@"Advance deferred: external open pending or playback cover visible.");
        return NO;
    }
    QBTraceLiveRoom(@{@"room":expectedRoom,@"target":target});
    if(!QBLiveOpenedSurface(vc)||QBLiveIsMoving(vc)){
        QBTraceLive(@"Advance skipped: LIVE not active or pager is moving.");return NO;
    }
    // Do not advance if TikTok already moved or a swipe replaced this room.
    NSString *present=nil;
    for(id value in QBLiveRoomCandidates(vc)){
        NSDictionary *snapshot=QBLiveRoomSnapshot(value);
        if(!snapshot)continue;
        if(![expectedRoom isEqual:snapshot[@"room"]]||
           (snapshot[@"owner"]&&![target[@"user_id"] isEqual:snapshot[@"owner"]])){
            QBTraceLive(@"Advance skipped: TikTok reports a different room or host.");return NO;
        }
        present=snapshot[@"room"];
    }
    if(!present){QBTraceLive(@"Advance skipped: TikTok exposed no current room.");return NO;}
    // TikTok 48.1.0: direction 0 is the next index, direction 1 is the
    // previous index. Use the same transition as TikTok's room pager.
    SEL has=NSSelectorFromString(@"hasNextRoomWithDirection:");
    SEL slide=NSSelectorFromString(@"slideToNextRoomWithDirection:animated:");
    NSMethodSignature *hm=[vc methodSignatureForSelector:has],*sm=[vc methodSignatureForSelector:slide];
    if(hm.numberOfArguments==3&&sm.numberOfArguments==4&&
       !strcmp(hm.methodReturnType,@encode(BOOL))&&!strcmp(sm.methodReturnType,@encode(BOOL))&&
       !strcmp([hm getArgumentTypeAtIndex:2],@encode(NSUInteger))&&
       !strcmp([sm getArgumentTypeAtIndex:2],@encode(NSUInteger))&&
       !strcmp([sm getArgumentTypeAtIndex:3],@encode(BOOL))){
        @try{
            if(!((BOOL(*)(id,SEL,NSUInteger))objc_msgSend)(vc,has,0)){
                QBTraceLive(@"Advance skipped: TikTok reports no next LIVE.");return NO;
            }
            BOOL moved=((BOOL(*)(id,SEL,NSUInteger,BOOL))objc_msgSend)(vc,slide,0,YES);
            QBTraceLive(moved?@"TikTok's pager accepted the advance request; awaiting room observation.":@"TikTok's pager declined the advance request.");
            return moved;
        }@catch(__unused NSException *exception){QBTraceLive(@"TikTok's pager did not complete the advance call.");return NO;}
    }
    UICollectionView *list=QBLiveCollection(vc);
    if(!list)return NO;
    NSIndexPath *next=QBLiveNextIndex(list);
    if(!next){QBTraceLive(@"Advance skipped: no queued next LIVE in the visible pager.");return NO;}
    QBTraceLive(@"Advance requested through the visible LIVE pager.");
    [list scrollToItemAtIndexPath:next atScrollPosition:UICollectionViewScrollPositionCenteredVertically animated:YES];
    return YES;
}
static BOOL QBTraceLiveAdvance(UIViewController *vc, NSString *room, NSDictionary *target, NSUInteger trace) {
    BOOL observe=trace&&QBDeepDiagnostics();
    if(observe&&trace==QBLiveDiagBlock){QBLiveDiagPager=@"calling";QBLiveDiagPagerAt=CACurrentMediaTime();QBLiveDiagPagerResultAt=0;}
    if(observe)QBTraceEvent(@"Block timing",[NSString stringWithFormat:@"#%lu LIVE | LIVE pager call started",
        (unsigned long)trace],nil);
    BOOL accepted=QBLiveAdvanceAfterBlock(vc,room,target);
    QBVisibleVisit *visit=objc_getAssociatedObject(vc,&QBVisibleVisitKey);
    if(accepted&&[visit.identity isEqual:room])
        QBFlowAt(@"LIVE",@"pager_request",nil,visit.number,trace,CACurrentMediaTime());
    if(observe&&trace==QBLiveDiagBlock){QBLiveDiagPager=accepted?@"accepted":@"not accepted";QBLiveDiagPagerResultAt=CACurrentMediaTime();}
    if(observe)QBTraceEvent(@"Block timing",[NSString stringWithFormat:@"#%lu LIVE | %@",
        (unsigned long)trace,accepted?@"pager accepted LIVE request":@"LIVE pager did not accept request"],nil);
    return accepted;
}
static NSDictionary *QBCurrentLiveHost(UIViewController *vc) {
    if(!QBLiveOpenedSurface(vc)||QBLiveIsMoving(vc))return nil;
    NSString *roomID=nil,*ownerID=nil;
    NSDictionary *target=nil;
    NSArray *candidates=QBLiveRoomCandidates(vc);
    BOOL visibleRoom=QBLiveRoomSnapshot(candidates.firstObject)!=nil;
    if(!visibleRoom&&!QBGetTrue(vc,NSSelectorFromString(@"roomHasLoaded"))&&
       !QBGetTrue(vc,NSSelectorFromString(@"liveEnterRoomFullSuccess")))return nil;
    for(id value in candidates){
        if(!QBLiveUnwrapRoom(value))continue;
        NSDictionary *snapshot=QBLiveRoomSnapshot(value);
        if(!snapshot|| (roomID&&![roomID isEqual:snapshot[@"room"]]))return nil;
        roomID=snapshot[@"room"];
        NSString *owner=snapshot[@"owner"];
        if(ownerID&&owner&&![ownerID isEqual:owner])return nil;
        ownerID=owner?:ownerID;
        NSDictionary *identity=snapshot[@"target"];
        if(target&&identity&&![target isEqual:identity])return nil;
        target=identity?:target;
    }
    return roomID&&target?@{@"room":roomID,@"target":target}:nil;
}
// Only inspect commerce metadata bound to the currently visible room owner.
static QBFollowState QBLiveFollowStateForRooms(NSArray *rooms, NSDictionary *host) {
    BOOL confirmedNotFollowing=NO;
    Class nativeUser=NSClassFromString(@"HTSLiveUser"), infoClass=NSClassFromString(@"HTSLiveUser_FollowInfo");
    if(!nativeUser||!infoClass)return QBFollowUnknown;
    for(id value in rooms){
        id room=QBLiveUnwrapRoom(value);
        NSDictionary *snapshot=QBLiveRoomSnapshot(room);
        if(![host[@"room"] isEqual:snapshot[@"room"]]||
           ![host[@"target"][@"user_id"] isEqual:snapshot[@"owner"]])continue;
        id owner=QBGet(room,@"owner");
        if(![owner isKindOfClass:nativeUser])continue;
        if(QBGetTrue(owner,NSSelectorFromString(@"isFollow"))||
           QBGetTrue(owner,NSSelectorFromString(@"isFollowing")))return QBFollowing;
        if(!QBGetTrue(owner,NSSelectorFromString(@"hasFollowInfo")))continue;
        id info=QBGet(owner,@"followInfo");
        if(![info isKindOfClass:infoClass])continue;
        QBFollowState state=QBReadNativeFollow(info,NSSelectorFromString(@"followStatus"),NSSelectorFromString(@"isFollow"));
        if(state==QBFollowing)return state;
        if(state==QBNotFollowing)confirmedNotFollowing=YES;
    }
    return confirmedNotFollowing?QBNotFollowing:QBFollowUnknown;
}
static NSMapTable<UIView *,NSDictionary *> *QBLiveShoppingBagViews;
static QBFollowState QBLiveFollowState(UIViewController *vc, NSDictionary *host) {
    return QBLiveFollowStateForRooms(QBLiveRoomCandidates(vc),host);
}
// TikTok 48.1.0 exports these exact auction-card types and their typed
// liveRoomModel getter. Require a visible card bound to the same room AND host.
static BOOL QBOpenedLiveAuctionCardMatches(UIView *root, NSDictionary *host) {
    if(!root.window||![host[@"room"] length]||![host[@"target"][@"user_id"] length])return NO;
    Class international=NSClassFromString(@"TTKECLivePopAuctionCardView");
    Class us=NSClassFromString(@"TTKECUSLivePopAuctionCardView");
    if(!international&&!us)return NO;
    NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<views.count;i++){
        UIView *view=views[i];
        if(!QBVisible(view))continue;
        if((international&&[view isKindOfClass:international])||(us&&[view isKindOfClass:us])){
            CGRect r=[view convertRect:view.bounds toView:root.window];
            CGPoint center=CGPointMake(CGRectGetMidX(r),CGRectGetMidY(r));
            UIView *hit=[root.window hitTest:center withEvent:nil];
            NSDictionary *binding=QBLiveRoomSnapshot(QBGet(view,@"liveRoomModel"));
            if((hit==view||[hit isDescendantOfView:view])&&
               [host[@"room"] isEqual:binding[@"room"]]&&
               [host[@"target"][@"user_id"] isEqual:binding[@"owner"]]){
                QBTraceLive(@"Shop signal: visible native LIVE auction card matches the room and host.");
                return YES;
            }
        }
        for(UIView *child in [view.subviews reverseObjectEnumerator]){
            if(views.count>=420)break;
            [views addObject:child];
        }
    }
    return NO;
}
static BOOL QBLiveShoppingEvidenceForRooms(UIView *root, NSArray *rooms, NSDictionary *host) {
    for(UIView *bag in QBLiveShoppingBagViews.keyEnumerator){
        NSDictionary *binding=[QBLiveShoppingBagViews objectForKey:bag];
        if(QBVisible(bag)&&[bag isDescendantOfView:root]&&
           [binding[@"room"] isEqual:host[@"room"]]&&
           [binding[@"owner"] isEqual:host[@"target"][@"user_id"]]){
            QBTraceLive(@"Shop signal: native shopping bag matches the current LIVE host.");
            return YES;
        }
    }
    for(id value in rooms){
        id room=QBLiveUnwrapRoom(value);
        NSDictionary *snapshot=QBLiveRoomSnapshot(room);
        if(![host[@"room"] isEqual:snapshot[@"room"]]||
           ![host[@"target"][@"user_id"] isEqual:snapshot[@"owner"]])continue;
        if(QBGetTrue(room,NSSelectorFromString(@"isShopLiveRoom"))||
           (QBGetTrue(room,NSSelectorFromString(@"hasCommerceGoods"))&&
            QBGetTrue(room,NSSelectorFromString(@"hasCommerceInfo")))){
            QBTraceLive(@"Shop signal: TikTok room commerce data.");
            return YES;
        }

        id owner=QBGet(room,@"owner");
        id entrance=QBGet(owner,@"ecommerceEntrance");
        Class entranceClass=NSClassFromString(@"HTSLiveUser_EcommerceEntrance");
        Class shopClass=NSClassFromString(@"HTSLiveUser_EcommerceEntrance_ShopEntranceInfo");
        Class showcaseClass=NSClassFromString(@"HTSLiveUser_EcommerceEntrance_ShowcaseEntranceInfo");
        id shop=QBGet(entrance,@"shopEntranceInfo"), showcase=QBGet(entrance,@"showcaseEntranceInfo");
        if(entranceClass&&[entrance isKindOfClass:entranceClass]&&
           (QBGetTrue(room,NSSelectorFromString(@"hasCommerceGoods"))||QBGetTrue(room,NSSelectorFromString(@"existedCommerceGoods")))&&
           ((shopClass&&[shop isKindOfClass:shopClass]&&QBString(shop,@"shopId").length)||
            (showcaseClass&&[showcase isKindOfClass:showcaseClass]&&QBString(showcase,@"showcaseName").length))){
            QBTraceLive(@"Shop signal: host shop or showcase with room goods.");
            return YES;
        }

        Class infoClass=NSClassFromString(@"HTSLiveEcomRankInfo");
        Class entryClass=NSClassFromString(@"HTSLiveEcomRankInfo_Rank");
        id info=QBGet(room,@"ecomRankInfo"), entry=QBGet(info,@"selfInfo");
        if(!infoClass||![info isKindOfClass:infoClass]||!entryClass||![entry isKindOfClass:entryClass]||
           !QBLivePositiveInteger(entry,@"rank").length)continue;
        id user=QBGet(entry,@"user"), ranked=QBGet(entry,@"rankUser");
        Class userClass=NSClassFromString(@"HTSLiveUser"), rankedClass=NSClassFromString(@"RankUser");
        BOOL conflict=NO;
        NSString *userID=userClass&&[user isKindOfClass:userClass]?QBLiveConsistentInteger(user,@[@"userID",@"userIDString",@"idStr",@"id_p"],&conflict):nil;
        NSString *rankedID=rankedClass&&[ranked isKindOfClass:rankedClass]?QBLiveConsistentInteger(ranked,@[@"idStr",@"id_p"],&conflict):nil;
        NSString *hostID=host[@"target"][@"user_id"];
        if(!conflict&&(userID||rankedID)&&(!userID||[userID isEqual:hostID])&&(!rankedID||[rankedID isEqual:hostID])){
            QBTraceLive(@"Shop signal: room ranking matches the current host.");
            return YES;
        }
    }
    return NO;
}
static BOOL QBLiveShoppingEvidence(UIViewController *vc, NSDictionary *host) {
    return QBLiveShoppingEvidenceForRooms(vc.viewIfLoaded,QBLiveRoomCandidates(vc),host)||
        (QBLiveSnapshotMatches(host,QBCurrentLiveHost(vc))&&QBOpenedLiveAuctionCardMatches(vc.viewIfLoaded,host));
}

static NSString *QBCurrentDramaAccount(void) {
    id service=QBGet(NSClassFromString(@"AWEUserService"),@"sharedService");
    if(!QBGetTrue(service,NSSelectorFromString(@"isLogin")))return nil;
    return QBDirectTarget(QBGet(service,@"currentLoginUser"))[@"user_id"];
}
static NSString *const QBLiveShoppingPreferenceKey=@"com.itschase.blocktok.live-shopping-accounts.v1";
static double QBLiveProbeWindow(NSUInteger confirmedStreak) {
    return confirmedStreak>=4?16.0:10.0;
}
static NSString *const QBUnifiedShopPreferenceKey=@"com.itschase.blocktok.shop-accounts.v2";
static NSString *const QBFeedShopPreferenceKey=@"com.itschase.blocktok.feed-shop-accounts.v3";
static NSString *const QBLiveShopPreferenceKey=@"com.itschase.blocktok.live-shop-accounts.v3";
static NSString *const QBLegacyFeedShopPreferenceKey=@"com.itschase.blocktok.shop-opt-in-account.v1";
static BOOL QBSeparateShopSaved(NSUserDefaults *defaults,NSString *account,BOOL live) {
    if(!account.length)return NO;
    NSString *key=live?QBLiveShopPreferenceKey:QBFeedShopPreferenceKey;
    id value=[defaults dictionaryForKey:key][account];
    if(value)return [value isEqual:@YES];
    id unified=[defaults dictionaryForKey:QBUnifiedShopPreferenceKey][account];
    if(unified)return [unified isEqual:@YES];
    id legacy=live?[defaults dictionaryForKey:QBLiveShoppingPreferenceKey][account]:
        ([[defaults objectForKey:QBLegacyFeedShopPreferenceKey] isEqual:account]?@YES:nil);
    return legacy?[legacy isEqual:@YES]:YES;
}
static void QBSaveAccountPreference(NSUserDefaults *defaults,NSString *key,NSString *account,BOOL enabled) {
    if(!account.length)return;
    NSMutableDictionary *saved=[[defaults dictionaryForKey:key] mutableCopy]?:[NSMutableDictionary dictionary];
    saved[account]=@(enabled);
    [defaults setObject:saved forKey:key];
}
static void QBSaveSeparateShop(NSUserDefaults *defaults,NSString *account,BOOL live,BOOL enabled) {
    QBSaveAccountPreference(defaults,live?QBLiveShopPreferenceKey:QBFeedShopPreferenceKey,account,enabled);
}
// A transport hold is not a change to the user's setting. Persist it separately
// so relaunching the app cannot accidentally retry an uncertain automatic block.
static NSString *const QBFeedShopPauseKey=@"com.itschase.blocktok.feed-shop-transport-pause.v1";
static BOOL QBFeedShopPaused(NSUserDefaults *defaults,NSString *account) {
    return account.length&&[[defaults dictionaryForKey:QBFeedShopPauseKey][account] isEqual:@YES];
}
static void QBSetFeedShopPaused(NSUserDefaults *defaults,NSString *account,BOOL paused) {
    QBSaveAccountPreference(defaults,QBFeedShopPauseKey,account,paused);
}
static BOOL QBFeedShopMayRun(NSUserDefaults *defaults,NSString *account) {
    return QBSeparateShopSaved(defaults,account,NO)&&!QBFeedShopPaused(defaults,account);
}
// A connection error can arrive after TikTok processed a block. Keep that
// creator excluded across relaunches, but do not strand all other Shop posts.
static NSString *const QBShopNetworkCooldownKey=@"com.itschase.blocktok.shop-network-cooldown.v1";
static NSString *const QBShopUnconfirmedCreatorsKey=@"com.itschase.blocktok.shop-unconfirmed-creators.v1";
static BOOL QBShopTransientNetworkError(NSError *error) {
    return [error.domain isEqual:NSURLErrorDomain]&&
        (error.code==NSURLErrorNotConnectedToInternet||error.code==NSURLErrorNetworkConnectionLost||
         error.code==NSURLErrorTimedOut);
}
static BOOL QBShopNetworkCooling(NSUserDefaults *defaults,NSString *account,NSTimeInterval now) {
    NSDictionary *windows=[defaults dictionaryForKey:QBShopNetworkCooldownKey];
    return account.length&&[windows[account] doubleValue]>now;
}
static BOOL QBShopUnconfirmedCreator(NSUserDefaults *defaults,NSString *account,NSString *creator) {
    return account.length&&creator.length&&[[defaults dictionaryForKey:QBShopUnconfirmedCreatorsKey][account] containsObject:creator];
}
static BOOL QBShopRecordNetworkCooldown(NSUserDefaults *defaults,NSString *account,NSString *creator,NSTimeInterval now) {
    if(!account.length||!creator.length)return NO;
    NSMutableDictionary *saved=[[defaults dictionaryForKey:QBShopUnconfirmedCreatorsKey] mutableCopy]?:[NSMutableDictionary dictionary];
    NSMutableArray *unconfirmed=[saved[account] mutableCopy]?:[NSMutableArray array];
    if(![unconfirmed containsObject:creator]){
        if(unconfirmed.count>=128)return NO; // Do not evict an uncertain block and retry it.
        [unconfirmed addObject:creator];
        saved[account]=unconfirmed;
        [defaults setObject:saved forKey:QBShopUnconfirmedCreatorsKey];
    }
    NSMutableDictionary *windows=[[defaults dictionaryForKey:QBShopNetworkCooldownKey] mutableCopy]?:[NSMutableDictionary dictionary];
    windows[account]=@(now+45.0);
    [defaults setObject:windows forKey:QBShopNetworkCooldownKey];
    return YES;
}
static NSString *const QBDramaPreferenceKey=@"com.itschase.blocktok.drama-accounts.v2";
static NSString *const QBDramaLegacyOffKey=@"com.itschase.blocktok.drama-disabled.v1";
static NSString *const QBDramaLegacyMigratedKey=@"com.itschase.blocktok.drama-migrated.v2";
static BOOL QBDramaConfigured(NSUserDefaults *defaults,NSString *account) {
    if(!account.length)return NO;
    // The old switch had no account ID. Preserve it on the first verified account.
    if([defaults boolForKey:QBDramaLegacyOffKey]&&![defaults boolForKey:QBDramaLegacyMigratedKey]){
        if(![defaults dictionaryForKey:QBDramaPreferenceKey][account])
            QBSaveAccountPreference(defaults,QBDramaPreferenceKey,account,NO);
        [defaults setBool:YES forKey:QBDramaLegacyMigratedKey];
    }
    id value=[defaults dictionaryForKey:QBDramaPreferenceKey][account];
    return value?[value isEqual:@YES]:YES;
}
static BOOL QBLiveShoppingConfigured(NSString *account) {
    return QBSeparateShopSaved(NSUserDefaults.standardUserDefaults,account,YES);
}
static void QBSetLiveShoppingConfigured(NSString *account, BOOL enabled) {
    QBSaveSeparateShop(NSUserDefaults.standardUserDefaults,account,YES,enabled);
}
static BOOL QBFeedShoppingConfigured(NSString *account) {
    return QBSeparateShopSaved(NSUserDefaults.standardUserDefaults,account,NO);
}
static BOOL QBLiveShoppingConsentMatches(void) {
    NSString *account=QBCurrentDramaAccount();
    return UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&QBLiveShoppingConfigured(account);
}
static NSMutableSet<NSString *> *QBDramaPausedActors;
static NSMutableSet<NSString *> *QBDramaAttemptedAccounts;
static NSMutableSet<NSArray<NSString *> *> *QBFeedShopAttempts;
static BOOL QBHasFeedShopAttempt(NSSet *attempts, NSString *actor, NSString *creator) {
    return actor.length&&creator.length&&[attempts containsObject:@[actor,creator]];
}
static BOOL QBFeedAttemptRejected(BOOL shop, NSSet *drama, NSSet *shopAttempts, NSString *actor, NSString *creator) {
    return !creator.length||(!shop&&drama.count>=8)||[drama containsObject:creator]||
        QBHasFeedShopAttempt(shopAttempts,actor,creator);
}
static double QBFeedCooldownRemaining(double now,double last,double interval) {
    return last>0?MAX(0,interval-(now-last)):0;
}
static BOOL QBConfirmedRepeatMayPage(NSOrderedSet *confirmed, NSString *actor, NSString *creator,
                                    NSString *item, NSArray *lastPaged) {
    return actor.length&&creator.length&&item.length&&![actor isEqual:creator]&&
        [confirmed containsObject:@[actor,creator]]&&![lastPaged isEqual:@[actor,creator,item]];
}
// Session-scoped: attempts, timeouts and declined requests never populate this.
static NSMutableOrderedSet<NSArray<NSString *> *> *QBConfirmedPlaybackBlocks;
static void QBRecordConfirmedPlaybackBlock(NSString *actor, NSString *creator) {
    if(!actor.length||!creator.length||[actor isEqual:creator])return;
    if(!QBConfirmedPlaybackBlocks)QBConfirmedPlaybackBlocks=[NSMutableOrderedSet orderedSet];
    [QBConfirmedPlaybackBlocks addObject:@[actor,creator]];
    if(QBConfirmedPlaybackBlocks.count>256)[QBConfirmedPlaybackBlocks removeObjectAtIndex:0];
}
static BOOL QBConfirmedPlaybackBlockKnown(NSString *actor,NSString *creator) {
    return actor.length&&creator.length&&[QBConfirmedPlaybackBlocks containsObject:@[actor,creator]];
}
static NSMutableOrderedSet<NSArray<NSString *> *> *QBConfirmedManualFeedBlocks;
static BOOL QBManualFeedBlockKnown(NSString *actor, NSString *target) {
    return actor.length&&target.length&&[QBConfirmedManualFeedBlocks containsObject:@[actor,target]];
}
static CFTimeInterval QBLastDramaAttempt;
static NSUInteger QBAutoSendSequence,QBAutoSendLease;
static const CFTimeInterval QBFeedBlockCooldown=3.0;
static const CFTimeInterval QBFeedProbeSpacing=0.65;
static const int64_t QBFeedSettleMillis=130;
static CFTimeInterval QBLastLiveShopAttempt;
static NSString *QBLiveRecentExternalAccount;
static CFTimeInterval QBLiveRecentExternalAt;
static BOOL QBLivePendingExternalOpen(void) {
    return QBLiveRecentExternalAccount.length&&CACurrentMediaTime()-QBLiveRecentExternalAt<=2.0;
}
static NSMutableSet<NSString *> *QBLiveShopAttemptedHosts;
static NSMutableOrderedSet<NSArray<NSString *> *> *QBLiveConfirmedManualBlocks;
static BOOL QBLiveManualBlockKnown(NSString *account, NSString *host) {
    return account.length&&host.length&&[QBLiveConfirmedManualBlocks containsObject:@[account,host]];
}
static NSUInteger QBLiveShopConfirmedStreak;
static NSUInteger QBDramaProfileInFlight;
static BOOL QBDramaConsentMatches(void) {
    NSString *account=QBCurrentDramaAccount();
    return QBDramaConfigured(NSUserDefaults.standardUserDefaults,account)&&![QBDramaPausedActors containsObject:account];
}
static void QBPauseDramaFor(NSString *account) {
    if(!account.length)return;
    if(!QBDramaPausedActors)QBDramaPausedActors=[NSMutableSet set];
    [QBDramaPausedActors addObject:account];
}
static BOOL QBVerifiedDramaBuild(void) {
    return [[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] isEqual:@"48.1.0"];
}
static BOOL QBVerifiedForYou(UIViewController *feed) {
    return [QBString(feed,@"ttk_eventContextEnterFrom") isEqualToString:@"homepage_hot"];
}
static BOOL QBHasNativeDramaCategory(id author) {
    Class userClass=NSClassFromString(@"AWEUserModel");
    return userClass&&[author isKindOfClass:userClass]&&
        QBIsShortDramaCategory(QBGet(author,@"category"),QBGetTrue(author,NSSelectorFromString(@"haveCategory")));
}
static NSMutableDictionary<NSString *,NSNumber *> *QBRecentNativeDramaCategories;
static BOOL QBDramaCategoryConflicts(id author, NSDictionary *target) {
    Class cls=NSClassFromString(@"AWEUserModel");
    if(!cls||![author isKindOfClass:cls]||![target isEqual:QBDirectTarget(author)]||
       !QBGetTrue(author,NSSelectorFromString(@"haveCategory")))return NO;
    id category=QBGet(author,@"category");
    return [category isKindOfClass:NSString.class]&&[category length]&&!QBIsShortDramaCategory(category,YES);
}
static BOOL QBDramaCategoryForBoundAuthor(id author, NSDictionary *target, BOOL allowRemembered) {
    Class cls=NSClassFromString(@"AWEUserModel");
    if(!cls||![author isKindOfClass:cls]||![target isEqual:QBDirectTarget(author)])return NO;
    NSString *uid=target[@"user_id"];
    CFTimeInterval now=CACurrentMediaTime();
    if(QBHasNativeDramaCategory(author)){
        if(!QBRecentNativeDramaCategories)QBRecentNativeDramaCategories=[NSMutableDictionary dictionary];
        if(QBRecentNativeDramaCategories.count>=128&&!QBRecentNativeDramaCategories[uid])
            [QBRecentNativeDramaCategories removeAllObjects];
        QBRecentNativeDramaCategories[uid]=@(now);
        return YES;
    }
    if(QBDramaCategoryConflicts(author,target)){
        [QBRecentNativeDramaCategories removeObjectForKey:uid];
        return NO;
    }
    NSNumber *seen=QBRecentNativeDramaCategories[uid];
    return allowRemembered&&seen&&now-seen.doubleValue<=600.0;
}
static BOOL QBOrganicDramaPost(id model) {
    if(!QBPostIsRegularVideo(model))return NO;
    SEL ads=NSSelectorFromString(@"isAdsOrPseudoAds");
    if(!QBHasBooleanGetter(model,ads)||QBGetTrue(model,ads))return NO;
    for(NSString *key in @[@"isAds",@"hasAd",@"isSoftAds",@"isLiveHighlightCard",@"isLiveReplay"]){
        if(QBGetTrue(model,NSSelectorFromString(key)))return NO;
    }
    return YES;
}
static NSMapTable *QBPineDramaModels;
static NSMutableDictionary<NSString *,NSDictionary *> *QBPineDramaPosts;
static NSMutableDictionary<NSString *,NSDictionary *> *QBShopPostBindings;
static void QBHookNativeCommerceAndDrama(void);
static NSString *QBLastSearchDramaCheck=@"No observed drama check in opened search playback.";
static BOOL QBSeriesPlaybackMayMatch(BOOL typed, BOOL visible, BOOL samePost, BOOL sameCreator) {
    return typed&&visible&&samePost&&sameCreator;
}
static BOOL QBNativeDramaAnchor(UIView *view) {
    const char *name=class_getName(view.class);
    return name&&(!strcmp(name,"_TtC21TikTokMicroSeriesImplP33_92633D17A5C65C222B1C131486CA008419DramaTapToWatchView")||
                  !strcmp(name,"_TtC21TikTokMicroSeriesImplP33_92633D17A5C65C222B1C131486CA008419DramaInfoAnchorView"));
}
static BOOL QBSearchContext(UIViewController *vc);
static BOOL QBSearchBoundDramaCategory(UIView *root, id post, NSDictionary *target, NSString **reason) {
    Class detail=NSClassFromString(@"AWEAwemeDetailCellViewController");
    if(!detail)return NO;
    for(UIResponder *r=root;r;r=r.nextResponder){
        if(![r isKindOfClass:UIViewController.class])continue;
        UIViewController *search=(UIViewController *)r;
        if(!QBSearchContext(search))return NO;
        NSMutableArray<UIViewController *> *children=[search.childViewControllers mutableCopy];
        for(NSUInteger i=0;i<children.count&&i<60;i++){
            UIViewController *owner=children[i];
            [children addObjectsFromArray:owner.childViewControllers];
            UIView *view=owner.viewIfLoaded;
            if(![owner isKindOfClass:detail]||!view||![view isDescendantOfView:root]||!QBCenter(view,root))continue;
            id model=QBModel(owner);
            if(!QBModelsMatch(model,post)||![target isEqual:QBDirectTarget(QBAuthor(model))]){
                if(reason)*reason=@"Search detail owner did not bind to the centered post";
                continue;
            }
            NSArray *authors=@[QBGet(model,@"author")?:NSNull.null,QBGet(owner,@"authorModel")?:NSNull.null,
                QBGet(owner,@"userModel")?:NSNull.null];
            BOOL conflict=NO;
            for(id author in authors)if(QBDramaCategoryConflicts(author,target)){conflict=YES;break;}
            if(conflict)continue;
            if(QBDramaCategoryForBoundAuthor(authors[0],target,YES)||
               QBDramaCategoryForBoundAuthor(authors[1],target,NO)||
               QBDramaCategoryForBoundAuthor(authors[2],target,NO))return YES;
        }
        return NO;
    }
    return NO;
}
// Both native signals must belong to the centered post's matching creator.
static BOOL QBVerifiedDramaSignalDetail(id post, UIView *root, NSString **reason) {
    if(reason)*reason=@"post not verified as organic video";
    if(!QBOrganicDramaPost(post)||!root.window)return NO;
    NSDictionary *target=QBDirectTarget(QBAuthor(post));
    if(reason)*reason=@"creator identity not verified";
    if(!target)return NO;
    if(reason)*reason=@"no supported native category or renderer";
    // 48.1.0 declares AWEAwemeModel.author as AWEUserModel and its category as NSString.
    // Do not accept alternate projections, captions, bios, or post-level categories.
    id author=QBGet(post,@"author");
    if(QBDramaCategoryForBoundAuthor(author,target,NO)||
       (!QBDramaCategoryConflicts(author,target)&&QBSearchBoundDramaCategory(root,post,target,reason)))return YES;
    NSDictionary *configured=QBPineDramaPosts[QBPostID(post)?:@""];
    if([configured[@"target"] isEqual:target]&&CACurrentMediaTime()-[configured[@"time"] doubleValue]<=30.0)
        return YES;
    Class pineView=NSClassFromString(@"TTKFeedBannerTemplateView");
    Class pineModel=NSClassFromString(@"TTKFeedBannerPineDramaViewModel");
    Class seriesCell=NSClassFromString(@"TTKSeriesVideoFeedCell");
    NSMutableArray *views=[NSMutableArray array];QBViews(root,views);
    for(UIView *view in views){
        if(!pineView||!pineModel||![view isKindOfClass:pineView])continue;
        id model=QBGet(view,@"viewModel");
        if(![model isKindOfClass:pineModel])continue;
        NSDictionary *binding=[QBPineDramaModels objectForKey:model];
        if(QBFeedbackPostMatches(binding[@"post"],QBPostID(post))&&[target isEqual:binding[@"target"]]){
            QBTraceAction(@"Drama",@"Native PineDrama banner bound to the current post.",target);
            return YES;
        }
    }
    for(UIView *cell in views){
        if(![cell isKindOfClass:UITableViewCell.class]&&![cell isKindOfClass:UICollectionViewCell.class])continue;
        if(!QBCenter(cell,root))continue;
        id captured=objc_getAssociatedObject(cell,&QBCellModelKey);
        id direct=QBModel(QBGet(cell,@"viewController"))?:QBModel(QBGet(cell,@"yy_viewController"))?:QBModel(cell);
        if((captured&&!QBModelsMatch(captured,post))||(direct&&!QBModelsMatch(direct,post)))continue;
        BOOL samePost=QBModelsMatch(captured?:direct,post);
        BOOL sameCreator=[target isEqual:QBDirectTarget(QBAuthor(captured?:direct))];
        // A typed Series playback cell is evidence only for its own verified,
        // centered organic post. A generic recording shield is not evidence.
        if(QBSeriesPlaybackMayMatch(seriesCell&&[cell isKindOfClass:seriesCell],
             QBVisible(cell),samePost,sameCreator)){
            if(reason)*reason=@"Native Series cell matched";
            return YES;
        }
        if(!samePost||!sameCreator)continue;

        // This exact Swift view is native MicroSeries UI, not text a creator can type.
        NSMutableArray *contents=[NSMutableArray array];QBViews(cell,contents);
        for(UIView *v in contents){
            BOOL nativeAnchor=QBNativeDramaAnchor(v);
            BOOL nativePineBanner=pineView&&pineModel&&[v isKindOfClass:pineView]&&[QBGet(v,@"viewModel") isKindOfClass:pineModel];
            if(!nativeAnchor&&!nativePineBanner)continue;
            UIView *ancestor=v.superview;
            for(;ancestor&&ancestor!=cell;ancestor=ancestor.superview){
                if([ancestor isKindOfClass:UITableViewCell.class]||[ancestor isKindOfClass:UICollectionViewCell.class])break;
            }
            if(ancestor==cell)return YES;
        }
    }
    // Search can host the anchor under the playback child instead of a feed cell.
    // Bind it to the exact centered native owner, with no intervening reusable cell.
    Class detailClass=NSClassFromString(@"AWEAwemeDetailCellViewController");
    for(UIView *anchor in views){
        if(!QBNativeDramaAnchor(anchor))continue;
        if(reason)*reason=@"native renderer visible but not bound to the centered post";
        if(!detailClass)continue;
        for(UIView *node=anchor;node&&node!=root;node=node.superview){
            if([node isKindOfClass:UITableViewCell.class]||[node isKindOfClass:UICollectionViewCell.class])break;
            UIResponder *responder=node.nextResponder;
            if(![responder isKindOfClass:UIViewController.class])continue;
            if(![responder isKindOfClass:detailClass])break;
            UIViewController *owner=(UIViewController *)responder;
            if(owner.viewIfLoaded!=node||!QBCenter(node,root))break;
            UIViewController *searchOwner=owner.parentViewController;
            while(searchOwner&&!QBSearchContext(searchOwner))searchOwner=searchOwner.parentViewController;
            id bound=QBModel(owner);
            if(searchOwner&&QBModelsMatch(bound,post)&&[target isEqual:QBDirectTarget(QBAuthor(bound))])return YES;
            break;
        }
    }
    return NO;
}
static BOOL QBVerifiedDramaSignal(id post, UIView *root) {
    return QBVerifiedDramaSignalDetail(post,root,NULL);
}
static BOOL QBShopConsentMatches(void) {
    NSString *account=QBCurrentDramaAccount();
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    return UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
        QBFeedShopMayRun(defaults,account)&&!QBShopNetworkCooling(defaults,account,NSDate.date.timeIntervalSince1970);
}
static BOOL QBShopSupported(void) {
    return QBVerifiedDramaBuild()&&(NSClassFromString(@"AWEI18nAnchorModel")||
        (NSClassFromString(@"TTKECFeedCustomAnchorView")&&NSClassFromString(@"TTKECECommerceAnchorViewModel")&&
         NSClassFromString(@"TikTokFeedAnchorContext")));
}
static BOOL QBShopNativeFlag(id model, NSString *key, BOOL expected) {
    SEL selector=NSSelectorFromString(key);
    if(!QBHasBooleanGetter(model,selector))return NO;
    @try{return ((BOOL(*)(id,SEL))objc_msgSend)(model,selector)==expected;}
    @catch(__unused NSException *exception){return NO;}
}
static BOOL QBFlagPublicPost(id post, id author) {
    id status=QBGet(post,@"status");
    BOOL visibleToEveryone=QBShopNativeFlag(post,@"isPublic",YES)||QBShopNativeFlag(status,@"isPublic",YES)||
        [QBString(status,@"privacyLevel") isEqualToString:@"PUBLIC_TO_EVERYONE"];
    return visibleToEveryone&&!QBShopNativeFlag(post,@"isPrivate",YES)&&
        !QBShopNativeFlag(status,@"isPrivate",YES)&&!QBShopNativeFlag(author,@"isPrivateAccount",YES);
}

static BOOL QBFlagViewMatchesPost(UIView *view, UIView *root, id post) {
    for(UIView *node=view;node&&node!=root;node=node.superview){
        id model=objc_getAssociatedObject(node,&QBCellModelKey);
        if(model)return QBCenter(node,root)&&QBModelsMatch(model,post);
        if([node isKindOfClass:UICollectionViewCell.class]||[node isKindOfClass:UITableViewCell.class]){
            id owner=QBGet(node,@"viewController")?:QBGet(node,@"yy_viewController");
            return QBCenter(node,root)&&QBModelsMatch(QBModel(owner)?:QBModel(node),post);
        }
    }
    return NO;
}

static NSDictionary *QBFlagPublicEvidence(UIView *root, NSArray<UIView *> *visible,
    id post, id author, NSDictionary *creator, BOOL same, BOOL shop, BOOL drama) {
    NSArray *keys=@[@"handle",@"name",@"category",@"caption",@"product"];
    NSMutableDictionary *fields=[NSMutableDictionary dictionary];
    NSString *content=@"unknown";
    for(NSString *key in keys)fields[key]=@{@"status":same?@"unverified":@"ambiguous"};
    if(!same)return @{@"kind":@"flag",@"content":content,@"fields":fields};

    content=shop?@"shop":(drama?@"drama":@"unknown");
    if(!shop&&!drama){
        if(QBShopNativeFlag(post,@"isPhotoMode",YES))content=@"photo";
        else if(QBGet(post,@"video"))content=@"video";
    }
    // Read the already-known local account only for exclusion. It is never
    // placed in capture state or in an output value.
    id service=QBGet(NSClassFromString(@"AWEUserService"),@"sharedService");
    id signedIn=QBGetTrue(service,NSSelectorFromString(@"isLogin"))?QBGet(service,@"currentLoginUser"):nil;
    NSDictionary *viewer=QBDirectTarget(signedIn);
    if(!viewer.count||!QBFlagPublicPost(post,author)||[viewer[@"user_id"] isEqual:creator[@"user_id"]]||
       [viewer[@"sec_user_id"] isEqual:creator[@"sec_user_id"]]||
       [QBNorm(viewer[@"handle"]) isEqualToString:QBNorm(creator[@"handle"])]){
        for(NSString *key in keys)fields[key]=@{@"status":@"withheld"};
        return @{@"kind":@"flag",@"content":content,@"fields":fields};
    }
    NSMutableArray *excluded=[NSMutableArray arrayWithArray:viewer.allValues];
    NSString *viewerName=QBString(signedIn,@"nickname");
    if(viewerName.length)[excluded addObject:viewerName];
    fields[@"handle"]=QBPublicField([creator[@"handle"] substringFromIndex:1],YES,24,excluded);
    NSDictionary *candidates=@{@"name":QBString(author,@"nickname")?:@"",
        @"category":QBString(author,@"category")?:@"",@"caption":QBString(post,@"desc")?:@""};
    NSMutableSet *shown=[NSMutableSet set];
    NSMutableSet *productLabels=[NSMutableSet set];
    for(UIView *view in visible){
        if(![view isKindOfClass:UILabel.class]||!QBVisible(view)||!QBFlagViewMatchesPost(view,root,post))continue;
        NSString *label=[(UILabel *)view text];
        if(!label.length||label.length>512)continue;
        for(NSString *key in candidates)
            if([label isEqualToString:candidates[key]])[shown addObject:key];
        if(shop&&[view isKindOfClass:NSClassFromString(@"TTKECAnchorLabel")])[productLabels addObject:label];
    }
    for(NSString *key in candidates)
        fields[key]=[shown containsObject:key]?QBPublicField(candidates[key],NO,[key isEqual:@"caption"]?120:48,excluded):
            @{@"status":@"not_visible"};
    fields[@"product"]=productLabels.count>1?@{@"status":@"ambiguous"}:
        QBPublicField(productLabels.anyObject,NO,80,excluded);
    return @{@"kind":@"flag",@"content":content,@"fields":fields};
}
// TikTok can populate the aggregate IDs after the compact anchor first appears.
static NSArray *QBShopNativeProductIDs(id model) {
    id ids=QBGet(model,@"productIds");
    if(QBShopProductIDsValid(ids))return ids;
    id items=QBGet(model,@"commodityModels");
    if(![items isKindOfClass:NSArray.class]||[items count]==0||[items count]>32)return nil;
    Class commodity=NSClassFromString(@"ECCommodityModel"), international=NSClassFromString(@"ECICommodityModel");
    NSMutableArray *products=[NSMutableArray array];
    for(id item in items){
        if(![item isKindOfClass:commodity]&&![item isKindOfClass:international])return nil;
        id product=QBGet(item,@"productId");
        if(![product isKindOfClass:NSString.class])return nil;
        [products addObject:product];
    }
    return QBShopProductIDsValid(products)?products:nil;
}
static void QBRecheckPresentedShopPost(NSString *postID);
static void QBTraceVisibleShopRenderer(id post, NSString *reason);
// The drama filter rejects soft promotional metadata. For the exact Shop
// renderer, require a real non-ad post and an independently non-ad model
// instead; an organic Shop photo can still carry that promotional metadata.
static NSString *QBCommercePostEligibilityReason(id post, BOOL recordedSearchPost) {
    if(![post isKindOfClass:NSClassFromString(@"AWEAwemeModel")])return @"Post model unavailable.";
    if(!QBPostID(post).length||!QBDirectTarget(QBAuthor(post)))return @"Post or creator identity unavailable.";
    if(!QBShopNativeFlag(post,@"isAds",NO)||QBGetTrue(post,NSSelectorFromString(@"isAd")))
        return @"Paid-ad status is positive or unavailable.";
    for(NSString *flag in @[@"isLive",@"isLiveRoom",@"isLiveHighlightCard",@"isLiveReplay"]){
        if(recordedSearchPost&&([flag isEqual:@"isLive"]||[flag isEqual:@"isLiveRoom"]))continue;
        if(QBGetTrue(post,NSSelectorFromString(flag)))return @"Post is a LIVE surface.";
    }
    return nil;
}
static void QBCaptureCommerceRenderer(id owner,id context,BOOL presented) {
    if(!NSThread.isMainThread||!QBFeedShoppingConfigured(QBCurrentDramaAccount()))return;
    Class configClass=NSClassFromString(@"TikTokFeedAnchorECommerceConfig");
    Class contextClass=NSClassFromString(@"TikTokFeedAnchorContext");
    Class modelClass=NSClassFromString(@"TTKECECommerceAnchorViewModel");
    if(object_getClass(owner)!=configClass||![context isKindOfClass:contextClass])return;
    id post=QBGet(context,@"awemeModel");
    NSString *postID=QBPostID(post);
    NSDictionary *target=QBDirectTarget(QBAuthor(post));
    NSString *reason=QBCommercePostEligibilityReason(post,NO);
    if(reason){
        if(presented){
            QBTraceVisibleShopRenderer(post,reason);
            if([reason hasPrefix:@"Paid-ad status"])QBTraceStage(@"For You · Shop",@"Shop paid or unknown ad status",owner);
        }
        return;
    }
    id model=QBGet(owner,@"viewModel"), modelContext=QBGet(model,@"context");
    id modelPost=[modelContext isKindOfClass:contextClass]?QBGet(modelContext,@"awemeModel"):nil;
    BOOL boundModel=[model isKindOfClass:modelClass]&&[modelPost isKindOfClass:NSClassFromString(@"AWEAwemeModel")]&&
        QBFeedbackPostMatches(postID,QBPostID(modelPost))&&[target isEqual:QBDirectTarget(QBAuthor(modelPost))];
    id anchor=QBGet(context,@"anchor");
    Class productClass=NSClassFromString(@"TikTokECFeedCommodityAnchorModel");
    id product=[anchor isKindOfClass:productClass]?anchor:QBGet(anchor,@"anchorStrongModel");
    BOOL platform=[product isKindOfClass:productClass]&&QBShopNativeFlag(product,@"isPlatformProduct",YES);
    NSString *platformID=platform?QBGet(product,@"productId"):nil;
    NSArray *ids=boundModel?QBShopNativeProductIDs(model):nil;
    BOOL closedLoop=QBShopNativeFlag(model,@"isFullClosedLoop",YES);
    if(!QBShopRendererProof(QBShopNativeFlag(model,@"isAd",NO),boundModel,closedLoop,platform,ids,platformID)){
        if(presented){
            QBTraceVisibleShopRenderer(post,boundModel?@"Commerce renderer displayed without verified first-party product data.":
                @"Commerce renderer displayed, but its model did not bind to the current post.");
            QBTraceStage(@"For You · Shop",boundModel?@"Shop proof not first-party":@"Shop anchor owner mismatch",owner);
        }
        return;
    }
    NSArray *proof=closedLoop&&QBShopProductIDsValid(ids)?ids:@[platformID];
    NSDictionary *previous=QBShopPostBindings[postID];
    BOOL firstBinding=![previous[@"renderer"] boolValue]||![target isEqual:previous[@"target"]];
    BOOL firstPresentation=presented&&![previous[@"presented"] boolValue];
    QBKeepBoundEvidence(QBShopPostBindings,postID,@{@"post":postID,@"target":target,@"products":[proof copy],
        @"presented":@(presented||[previous[@"presented"] boolValue]),@"renderer":@YES},48,CACurrentMediaTime());
    if(firstBinding||firstPresentation){
        QBTraceStage(@"For You · Shop",@"Shop anchor bound",owner);
        QBTraceVisibleShopRenderer(post,presented?@"Native renderer displayed verified Shop product data.":
            @"Native renderer configured verified Shop data without a tap.");
        QBRecheckPresentedShopPost(postID);
    }
}
static void QBCaptureFeedShopBinding(id model, id sourceContext, BOOL reconfigured) {
    if(!NSThread.isMainThread)return;
    Class modelClass=NSClassFromString(@"TTKECECommerceAnchorViewModel");
    Class contextClass=NSClassFromString(@"TikTokFeedAnchorContext");
    if(![sourceContext isKindOfClass:contextClass])return;
    id aweme=QBGet(sourceContext,@"awemeModel");
    NSString *postID=QBPostID(aweme);
    NSDictionary *target=QBDirectTarget(QBAuthor(aweme));
    if(!postID.length||!target||!QBOrganicDramaPost(aweme))return;
    NSDictionary *existing=QBShopPostBindings[postID];
    if(QBKeepShopRendererBinding(existing,postID,target))return;
    if(reconfigured)[QBShopPostBindings removeObjectForKey:postID];
    if(![model isKindOfClass:modelClass]||!QBShopNativeFlag(model,@"isFullClosedLoop",YES)||
       !QBShopNativeFlag(model,@"isAd",NO))return;
    id modelContext=QBGet(model,@"context");
    id boundPost=[modelContext isKindOfClass:contextClass]?QBGet(modelContext,@"awemeModel"):nil;
    NSArray *products=QBShopNativeProductIDs(model);
    if(!QBShopBindingMatches(target,QBDirectTarget(QBAuthor(boundPost)),postID,QBPostID(boundPost),products)){
        QBTraceStage(@"For You · Shop",@"Shop anchor owner mismatch",model);
        return;
    }
    // Successful proof replaces only the exact post's entry.
    BOOL presented=!reconfigured;
    BOOL firstPresentation=presented&&![QBShopPostBindings[postID][@"presented"] boolValue];
    QBKeepBoundEvidence(QBShopPostBindings,postID,@{@"post":postID,@"target":target,@"products":[products copy],
        @"presented":@(presented)},48,CACurrentMediaTime());
    if(firstPresentation)QBRecheckPresentedShopPost(postID);
}
static void QBHookCompactShopSetup(Class compact,NSString *name,BOOL argumentIsContext) {
    SEL selector=NSSelectorFromString(name);
    Method method=compact?class_getInstanceMethod(compact,selector):NULL;
    if(!method)return;
    const char *types=method_getTypeEncoding(method);
    NSMethodSignature *sig=[NSMethodSignature signatureWithObjCTypes:types];
    if(sig.numberOfArguments!=3||sig.methodReturnType[0]!='v'||[sig getArgumentTypeAtIndex:2][0]!='@')return;
    IMP original=method_getImplementation(method);
    class_replaceMethod(compact,selector,imp_implementationWithBlock(^(id owner,id arg){
        ((void(*)(id,SEL,id))original)(owner,selector,arg);
        id context=argumentIsContext?arg:QBGet(owner,@"context");
        if(context)QBCaptureCommerceRenderer(owner,context,NO);
    }),types);
}
static void QBHookFeedShopPresentation(Class shopClass, NSString *selectorName, BOOL commerceRenderer) {
    if(!shopClass)return;
    SEL selector=NSSelectorFromString(selectorName);
    Method method=class_getInstanceMethod(shopClass,selector);
    if(!method)return;
    const char *types=method_getTypeEncoding(method);
    NSMethodSignature *sig=[NSMethodSignature signatureWithObjCTypes:types];
    NSUInteger count=sig.numberOfArguments;
    BOOL booleanArg=count==3&&strcmp([sig getArgumentTypeAtIndex:2],@encode(BOOL))==0;
    if(sig.methodReturnType[0]!='v'||(count!=2&&count!=3)||
       (count==3&&!booleanArg&&[sig getArgumentTypeAtIndex:2][0]!='@'))return;
    IMP original=method_getImplementation(method);
    void (^capture)(id)=^(id owner){
        if(commerceRenderer){QBCaptureCommerceRenderer(owner,QBGet(owner,@"context"),YES);return;}
        id model=QBGet(owner,@"viewModel");
        id context=QBGet(model,@"context");
        QBCaptureFeedShopBinding(model,context,NO);
    };
    IMP hook=count==2?imp_implementationWithBlock(^(id owner){
        ((void(*)(id,SEL))original)(owner,selector);
        capture(owner);
    }):booleanArg?imp_implementationWithBlock(^(id owner,BOOL arg){
        ((void(*)(id,SEL,BOOL))original)(owner,selector,arg);
        if(arg)capture(owner);
    }):imp_implementationWithBlock(^(id owner,id arg){
        ((void(*)(id,SEL,id))original)(owner,selector,arg);
        capture(owner);
    });
    class_replaceMethod(shopClass,selector,hook,types);
}
static BOOL QBShopCardVisible(UIView *card, UIView *cell) {
    if(!QBVisible(card))return NO;
    CGRect rect=[card convertRect:card.bounds toView:card.window];
    for(UIView *ancestor=card.superview;ancestor;ancestor=ancestor.superview){
        if(ancestor.clipsToBounds||ancestor==cell||ancestor==card.window){
            CGRect clip=[ancestor convertRect:ancestor.bounds toView:card.window];
            if(!CGRectContainsRect(CGRectInset(clip,-1,-1),rect))return NO;
        }
        if(ancestor==cell)return YES;
        if([ancestor isKindOfClass:UITableViewCell.class]||[ancestor isKindOfClass:UICollectionViewCell.class])return NO;
    }
    return NO;
}
// Photo and video posts can present product links through the generic anchor
// stack. Require TikTok's own product exposure flag and a first-party product
// ID from the current post's typed anchor, never its displayed text or icon.
static BOOL QBShopPostExposure(id post,NSDictionary *target) {
    if(!QBShopNativeFlag(post,@"didTrackExposeProductAnchorShow",YES))return NO;
    Class cls=NSClassFromString(@"AWEI18nAnchorModel");
    id anchors=QBGet(post,@"i18nAnchors");
    if(cls&&[anchors isKindOfClass:NSArray.class]&&[anchors count]<=32){
        for(id anchor in anchors){
            if(![anchor isKindOfClass:cls])continue;
            if(QBShopExposedProductMatches(YES,QBShopNativeFlag(anchor,@"isThirdPartAnchor",NO),
                                           QBGet(anchor,@"mostRelevantProductId"))){
                QBTraceAction(@"For You · Shop",@"Native product exposure and first-party post anchor matched.",target);
                return YES;
            }
        }
    }
    QBTraceAction(@"For You · Shop",@"TikTok exposed a product link; first-party product ID was not verified.",target);
    return NO;
}
static BOOL QBLiveRoomNativeCommerce(BOOL shopRoom, BOOL goods, BOOL commerceInfo) {
    return shopRoom||(goods&&commerceInfo);
}
static BOOL QBPreviewCommerceMayBlock(BOOL exactPreview,BOOL nativeCommerceProof,BOOL liveConsent,
                                     BOOL knownPaid,NSString *room,NSString *author,NSString *host) {
    return exactPreview&&nativeCommerceProof&&liveConsent&&!knownPaid&&
        room.length&&author.length&&[author isEqual:host];
}
static UITableViewCell *QBCenteredForYouCell(id post, UIView *root) {
    if(!post||!root.window)return nil;
    UIViewController *vc=[root.nextResponder isKindOfClass:UIViewController.class]?
        (UIViewController *)root.nextResponder:nil;
    if(!QBVerifiedForYou(vc)||!QBModelsMatch(post,QBCurrentPost(vc,NO)))return nil;
    id table=QBGet(vc,@"tableView");
    if(![table isKindOfClass:UITableView.class])return nil;
    UITableView *list=table;
    if(list.tracking||list.dragging||list.decelerating)return nil;
    NSIndexPath *index=[list indexPathForRowAtPoint:CGPointMake(CGRectGetMidX(list.bounds),CGRectGetMidY(list.bounds))];
    UITableViewCell *cell=index?[list cellForRowAtIndexPath:index]:nil;
    return QBVisible(cell)&&QBCenter(cell,list)?cell:nil;
}
static UITableViewCell *QBVisibleForYouLivePreview(id post, UIView *root) {
    UITableViewCell *cell=QBCenteredForYouCell(post,root);
    Class preview=NSClassFromString(@"TTKLivePreviewPageTableViewCell");
    return preview&&[cell isKindOfClass:preview]?cell:nil;
}
static BOOL QBForYouRecordedFeedbackCell(id post, UIView *root) {
    UITableViewCell *cell=QBCenteredForYouCell(post,root);
    Class aweme=NSClassFromString(@"AWEAwemeModel");
    Class feedCell=NSClassFromString(@"AWEFeedViewCell"), template=NSClassFromString(@"AWEFeedViewTemplateCell");
    if(!aweme||![post isKindOfClass:aweme]||!QBPostID(post).length||!QBAuthor(post)||
       QBGetTrue(post,NSSelectorFromString(@"isAd"))||QBGetTrue(post,NSSelectorFromString(@"isAds"))||
       !((feedCell&&[cell isKindOfClass:feedCell])||(template&&[cell isKindOfClass:template]))||
       QBVisibleForYouLivePreview(post,root))return NO;
    id direct=QBModel(QBGet(cell,@"viewController"))?:QBModel(QBGet(cell,@"yy_viewController"))?:QBModel(cell);
    id captured=objc_getAssociatedObject(cell,&QBCellModelKey);
    if((direct&&!QBModelsMatch(direct,post))||(captured&&!QBModelsMatch(captured,post))||
       !QBModelsMatch(direct?:captured,post))return NO;
    BOOL recorded=QBGetTrue(post,NSSelectorFromString(@"isPhotoMode"));
    NSMutableArray<UIView *> *nodes=[NSMutableArray arrayWithObject:cell];
    for(NSUInteger i=0;i<nodes.count;i++){
        UIView *view=nodes[i];
        if(!QBVisible(view)||!CGRectIntersectsRect([view convertRect:view.bounds toView:cell],cell.bounds))continue;
        NSString *name=NSStringFromClass(view.class);
        if([@[@"IESLiveSecurityView",@"LyraxPlayerView",@"IESLiveRoomView",@"IESLiveRoomContainerView",
              @"TTKLivePreviewPageTableViewCell"] containsObject:name])return NO;
        if([name isEqual:@"TTPlayerView"]&&QBCenter(view,cell))recorded=YES;
        for(UIView *child in view.subviews){
            if(nodes.count>=420)return NO; // do not guess if this subtree could not be checked
            [nodes addObject:child];
        }
    }
    return recorded;
}
static BOOL QBForYouLiveCommercePreviewMatches(id post, UIView *root, NSDictionary *target) {
    if(!root.window.isKeyWindow||!QBLiveShoppingConsentMatches()||QBLivePendingExternalOpen())return NO;
    UITableViewCell *cell=QBVisibleForYouLivePreview(post,root);
    if(!cell)return NO;
    UIViewController *vc=(UIViewController *)root.nextResponder; // Verified by QBVisibleForYouLivePreview.
    // Verify the centered native preview and exact room/host. Commerce
    // may be attested by the room itself before the card finishes mounting.
    // Generic LIVE UI, host badges and arbitrary text are never proof.
    Class auction=NSClassFromString(@"TTKECUSLivePreviewAuctionCardView");
    Class surprise=NSClassFromString(@"TTKECUSLivePreviewSurpriseAuctionCardView");
    NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:cell];
    BOOL card=NO;
    for(NSUInteger i=0;i<views.count&&!card;i++){
        UIView *view=views[i];
        if(!QBVisible(view))continue;
        card=((auction&&[view isKindOfClass:auction])||(surprise&&[view isKindOfClass:surprise]))&&
            QBShopCardVisible(view,cell);
        for(UIView *child in [view.subviews reverseObjectEnumerator]){
            if(views.count>=240)break;
            [views addObject:child];
        }
    }
    id nativeRoom=QBLiveUnwrapRoom(QBGet(post,@"liveRoomModel"));
    NSDictionary *room=QBLiveRoomSnapshot(nativeRoom);
    BOOL commerce=QBLiveRoomNativeCommerce(QBGetTrue(nativeRoom,NSSelectorFromString(@"isShopLiveRoom")),
        QBGetTrue(nativeRoom,NSSelectorFromString(@"hasCommerceGoods")),
        QBGetTrue(nativeRoom,NSSelectorFromString(@"hasCommerceInfo")));
    BOOL paid=QBGetTrue(post,NSSelectorFromString(@"isAds"))||QBGetTrue(post,NSSelectorFromString(@"isAd"));
    BOOL matched=QBPreviewCommerceMayBlock(YES,card||commerce,QBLiveShoppingConsentMatches(),paid,
        room[@"room"],target[@"user_id"],room[@"owner"]);
    // These are public schema-v3 stage labels, not IDs or arbitrary UI text.
    if(QBDeepDiagnostics()){
        QBVisibleVisit *visit=QBTrackPlayback(vc,@"foryou",QBPostID(post),@"For You · Shop");
        NSString *outcome=matched?@"Shop proof observed":(!(card||commerce)?@"Native evidence missing":
            (paid?@"Shop paid or unknown ad status":@"Target no longer matches"));
        QBFlow(visit,@"For You · Shop",@"evaluated",outcome);
    }
    if(matched&&commerce&&!card)QBTraceLive(@"Shop signal: TikTok room commerce data.");
    return matched;
}
static BOOL QBVerifiedShopSignalDetail(id post, UIView *root, BOOL search, NSString **reason) {
    if(reason)*reason=@"Native evidence missing";
    if(!QBShopSupported()||!root.window)return NO;
    Class awemeClass=NSClassFromString(@"AWEAwemeModel");
    Class viewClass=NSClassFromString(@"TTKECFeedCustomAnchorView");
    Class modelClass=NSClassFromString(@"TTKECECommerceAnchorViewModel");
    Class contextClass=NSClassFromString(@"TikTokFeedAnchorContext");
    if(!awemeClass||![post isKindOfClass:awemeClass])return NO;
    NSDictionary *target=QBDirectTarget(QBGet(post,@"author"));
    NSString *postID=QBPostID(post);
    if(!target||!postID.length)return NO;
    if(!search&&QBForYouLiveCommercePreviewMatches(post,root,target)){
        QBTraceAction(@"For You · Shop",@"Native LIVE commerce preview matched the room host.",nil);
        return YES;
    }
    BOOL recordedSearchPost=NO;
    if(search){
        UIViewController *owner=[root.nextResponder isKindOfClass:UIViewController.class]?(UIViewController *)root.nextResponder:nil;
        UIView *page=owner?QBSearchDisplayedPlaybackCell(owner,QBSearchPlaybackScroll(owner,root)):nil;
        // Do not use a For You commerce binding to override a visible LIVE player.
        if(page){
            BOOL typedRoom=NO;
            id cellOwner=QBGet(page,@"viewController")?:QBGet(page,@"yy_viewController");
            for(id holder in @[page,cellOwner?:NSNull.null,post]){
                for(NSString *key in @[@"liveRoomModel",@"roomModel",@"liveRoom"]){
                    if(QBLiveUnwrapRoom(QBGet(holder,key))){typedRoom=YES;break;}
                }
                if(typedRoom)break;
            }
            recordedSearchPost=QBSearchPlaybackKind(page,post,typedRoom)==QBSearchContentPost;
            if(!recordedSearchPost){if(reason)*reason=@"Playback not centered";return NO;}
        }
    }
    NSDictionary *native=QBShopPostBindings[postID];
    BOOL bound=QBShopBindingMatches(target,native[@"target"],postID,native[@"post"],native[@"products"]);
    if(bound&&[native[@"renderer"] boolValue]){
        if(QBCommercePostEligibilityReason(post,recordedSearchPost)){if(reason)*reason=@"Shop paid or unknown ad status";return NO;}
        QBTraceAction(@"For You · Shop",[native[@"presented"] boolValue]?
            @"Native on-screen commerce renderer matched the current post.":
            @"Native commerce renderer setup matched the current post before a tap.",target);
        return YES;
    }
    if(QBCommercePostEligibilityReason(post,recordedSearchPost)){if(reason)*reason=@"Shop paid or unknown ad status";return NO;}
    BOOL organic=QBOrganicDramaPost(post)&&QBShopNativeFlag(post,@"isAdsOrPseudoAds",NO);
    if(organic&&QBShopPostExposure(post,target))return YES;
    if(organic&&bound&&(!search||[native[@"presented"] boolValue])){
        QBTraceAction(@"For You · Shop",@"Native Shop product configuration matched the current post.",target);
        return YES;
    }
    NSMutableArray *views=[NSMutableArray array];
    QBViews(root,views);
    BOOL matched=NO;
    for(UIView *card in views){
        if(![card isKindOfClass:viewClass])continue;
        UIView *scope=nil;
        for(UIView *ancestor=card.superview;ancestor&&ancestor!=root;ancestor=ancestor.superview){
            if([ancestor isKindOfClass:UITableViewCell.class]||[ancestor isKindOfClass:UICollectionViewCell.class]){
                scope=ancestor;break;
            }
            UIResponder *responder=ancestor.nextResponder;
            Class detail=NSClassFromString(@"AWEAwemeDetailCellViewController");
            if(search&&detail&&[responder isKindOfClass:detail]&&((UIViewController *)responder).viewIfLoaded==ancestor&&
                QBModelsMatch(QBModel(responder),post)){scope=ancestor;break;}
        }
        if(!scope||!QBCenter(scope,root)||!QBShopCardVisible(card,scope))continue;
        id captured=objc_getAssociatedObject(scope,&QBCellModelKey);
        id direct=QBModel(QBGet(scope,@"viewController"))?:QBModel(QBGet(scope,@"yy_viewController"))?:QBModel(scope);
        if((captured&&(!QBModelsMatch(captured,post)||![target isEqual:QBDirectTarget(QBAuthor(captured))]))||
           (direct&&(!QBModelsMatch(direct,post)||![target isEqual:QBDirectTarget(QBAuthor(direct))]))){
            if(reason)*reason=@"Shop anchor owner mismatch";
            continue;
        }
        id model=QBGet(card,@"viewModel"), context=QBGet(card,@"context");
        if(![model isKindOfClass:modelClass]||![context isKindOfClass:contextClass]){
            if(reason)*reason=@"Shop anchor owner mismatch";
            continue;
        }
        id boundPost=QBGet(context,@"awemeModel");
        id modelContext=QBGet(model,@"context"), modelPost=QBGet(modelContext,@"awemeModel");
        if(![boundPost isKindOfClass:awemeClass]||
            !QBFeedbackPostMatches(postID,QBPostID(boundPost))||![target isEqual:QBDirectTarget(QBAuthor(boundPost))]||
            (modelContext!=context&&(modelContext||!recordedSearchPost)&&
             (![modelContext isKindOfClass:contextClass]||!QBModelsMatch(boundPost,modelPost)||
                                      ![target isEqual:QBDirectTarget(QBAuthor(modelPost))]))){
            if(reason)*reason=@"Shop anchor owner mismatch";
            continue;
        }
        id anchor=QBGet(context,@"anchor");
        Class productClass=NSClassFromString(@"TikTokECFeedCommodityAnchorModel");
        id product=[anchor isKindOfClass:productClass]?anchor:QBGet(anchor,@"anchorStrongModel");
        BOOL platform=[product isKindOfClass:productClass]&&QBShopNativeFlag(product,@"isPlatformProduct",YES);
        if(!QBShopRendererProof(QBShopNativeFlag(model,@"isAd",NO),YES,QBShopNativeFlag(model,@"isFullClosedLoop",YES),
            platform,QBShopNativeProductIDs(model),platform?QBGet(product,@"productId"):nil)){
            if(reason)*reason=@"Shop proof not first-party";
            continue;
        }
        matched=YES;
    }
    return matched;
}
static BOOL QBVerifiedShopSignal(id post, UIView *root, BOOL search) {
    return QBVerifiedShopSignalDetail(post,root,search,NULL);
}
static void QBHookNativeCommerceAndDrama(void) {
    QBPineDramaModels=[NSMapTable weakToStrongObjectsMapTable];
    QBPineDramaPosts=[NSMutableDictionary dictionary];
    QBShopPostBindings=[NSMutableDictionary dictionary];

    Class bannerClass=NSClassFromString(@"TTKFeedBannerConfig");
    Class pineClass=NSClassFromString(@"TTKFeedBannerPineDramaViewModel");
    Class contextClass=NSClassFromString(@"TTKFeedBannerContext");
    SEL banner=NSSelectorFromString(@"updateWithAwemeModel:Model:context:");
    Method bm=bannerClass?class_getInstanceMethod(bannerClass,banner):NULL;
    NSMethodSignature *bs=bm?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(bm)]:nil;
    if(pineClass&&contextClass&&bs.numberOfArguments==5&&bs.methodReturnType[0]=='v'&&
       [bs getArgumentTypeAtIndex:2][0]=='@'&&[bs getArgumentTypeAtIndex:3][0]=='@'&&[bs getArgumentTypeAtIndex:4][0]=='@'){
        IMP original=method_getImplementation(bm);
        class_replaceMethod(bannerClass,banner,imp_implementationWithBlock(^(id owner,id aweme,id model,id context){
            ((void(*)(id,SEL,id,id,id))original)(owner,banner,aweme,model,context);
            if(!NSThread.isMainThread)return;
            id vm=QBGet(owner,@"viewModel");
            if(![vm isKindOfClass:pineClass])return;
            [QBPineDramaModels removeObjectForKey:vm];
            id activeContext=QBGet(owner,@"context")?:context;
            if(![activeContext isKindOfClass:contextClass]||!QBModelsMatch(aweme,QBGet(activeContext,@"awemeModel")))return;
            NSString *postID=QBPostID(aweme);
            NSDictionary *target=QBDirectTarget(QBAuthor(aweme));
            if(postID.length&&target){
                [QBPineDramaModels setObject:@{@"post":postID,@"target":target} forKey:vm];
                QBKeepBoundEvidence(QBPineDramaPosts,postID,@{@"target":target},64,CACurrentMediaTime());
            }
        }),method_getTypeEncoding(bm));
    }

    Class shopClass=NSClassFromString(@"TTKECFeedAnchorShopConfig");
    Class vmClass=NSClassFromString(@"TTKECECommerceAnchorViewModel");
    Class shopContext=NSClassFromString(@"TikTokFeedAnchorContext");
    SEL configure=NSSelectorFromString(@"configWithAnchorContext:");
    Method sm=shopClass?class_getInstanceMethod(shopClass,configure):NULL;
    NSMethodSignature *ss=sm?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(sm)]:nil;
    if(vmClass&&shopContext&&ss.numberOfArguments==3&&ss.methodReturnType[0]=='v'&&[ss getArgumentTypeAtIndex:2][0]=='@'){
        IMP original=method_getImplementation(sm);
        class_replaceMethod(shopClass,configure,imp_implementationWithBlock(^(id owner,id context){
            ((void(*)(id,SEL,id))original)(owner,configure,context);
            QBCaptureFeedShopBinding(QBGet(owner,@"viewModel"),context,YES);
        }),method_getTypeEncoding(sm));
    }
    for(NSString *name in @[@"anchorWillShowAsSingleAnchorOnSuperview",
                            @"anchorWillShowAsSingleAnchorWithAnchorView:",@"primaryAnchorWillShow:"]){
        QBHookFeedShopPresentation(shopClass,name,NO);
    }

    // Distinct native renderer for the compact commerce pill, including
    // standardized video and photo layouts. Observe display, never click it.
    Class compact=NSClassFromString(@"TikTokFeedAnchorECommerceConfig");
    QBHookCompactShopSetup(compact,@"configWithAnchorContext:",YES);
    QBHookCompactShopSetup(compact,@"setViewModel:",NO);
    for(NSString *name in @[@"anchorWillShowAsSingleAnchorOnSuperview",@"anchorWillShowAsSingleAnchorWithAnchorView:",
                            @"anchorWillShowAsPhotoAlbumFullPageOnSuperview:",@"primaryAnchorWillShow:",
                            @"anchorViewDidFullyDisplayOnSuperview",@"setIsAnchorDisplaying:"]){
        QBHookFeedShopPresentation(compact,name,YES);
    }

    Class postClass=NSClassFromString(@"AWEAwemeModel");
    SEL exposed=NSSelectorFromString(@"setDidTrackExposeProductAnchorShow:");
    Method em=postClass?class_getInstanceMethod(postClass,exposed):NULL;
    const char *types=em?method_getTypeEncoding(em):NULL;
    NSMethodSignature *es=types?[NSMethodSignature signatureWithObjCTypes:types]:nil;
    if(es.numberOfArguments==3&&es.methodReturnType[0]=='v'&&
       strcmp([es getArgumentTypeAtIndex:2],@encode(BOOL))==0){
        IMP original=method_getImplementation(em);
        class_replaceMethod(postClass,exposed,imp_implementationWithBlock(^(id owner,BOOL value){
            ((void(*)(id,SEL,BOOL))original)(owner,exposed,value);
            if(value&&NSThread.isMainThread&&QBFeedShoppingConfigured(QBCurrentDramaAccount())){
                NSString *postID=QBPostID(owner);
                if(postID.length)QBRecheckPresentedShopPost(postID);
            }
        }),types);
    }

}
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

@interface QBDiagnosticPairView : UIView
@property(nonatomic,copy) void (^refreshIndicator)(void);
@end
@implementation QBDiagnosticPairView
- (void)didMoveToWindow {[super didMoveToWindow];if(self.refreshIndicator)self.refreshIndicator();}
- (void)layoutSubviews {[super layoutSubviews];if(self.refreshIndicator)self.refreshIndicator();}
- (void)setHidden:(BOOL)hidden {
    BOOL changed=hidden!=self.hidden;
    [super setHidden:hidden];
    if(changed&&self.refreshIndicator)self.refreshIndicator();
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit=[super hitTest:point withEvent:event];
    return hit==self?nil:hit;
}
@end

static UIButton *QBMakeDiagnosticControl(NSString *symbol,QBOpacityKind kind) {
    UIButton *button=[UIButton buttonWithType:UIButtonTypeCustom];
    button.exclusiveTouch=YES;
    UIImage *glyph=QBReadableGlyph(QBDiagnosticGlyph(symbol),UIColor.whiteColor);
    QBSetCenterGlyph(button,glyph,NO);
    QBOverlayPlate(button,QBDiagnosticFaceSize).backgroundColor=QBOpacityColor(QBButtonFill(kind),kind);
    return button;
}

static BOOL QBSearchContext(UIViewController *vc);
static void QBRefreshSearchOverlay(UIViewController *vc);
@class QBController;
static __weak QBController *QBPendingFeedback;
static __weak QBController *QBActiveFeed;
static __weak QBController *QBActiveLiveHost;
static __weak QBController *QBActiveSearchPlayback;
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
@property(nonatomic,strong) UIButton *diagnosticButton;
@property(nonatomic,strong) UIButton *reportButton;
@property(nonatomic,strong) QBDiagnosticPairView *diagnosticPair;
@property(nonatomic,strong) QBOverlayPosition *diagnosticPairPosition;
@property(nonatomic) BOOL diagnosticPairDragging;
@property(nonatomic) BOOL diagnosticPairMoved;
@property(nonatomic) CGPoint diagnosticPairDragPoint;
@property(nonatomic) CGPoint diagnosticPairDragOrigin;
- (void)updateDiagnosticPair;
- (void)refreshOverlayOpacity;
- (void)refreshDiagnosticUploadIndicator;
- (void)tap:(UIButton *)sender;
@property(nonatomic,strong) QBOverlayPosition *draggedPosition;
- (void)updatePlacement;
- (void)tapFeedback:(UIButton *)sender;
- (BOOL)accessibilitySettings:(UIAccessibilityCustomAction *)action;
@property(nonatomic) NSUInteger dragTicket;
@property(nonatomic) NSInteger generation;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL feedbackActive;
@property(nonatomic) NSInteger feedbackTicket;
@property(nonatomic,copy) NSString *feedbackPostID;
- (void)nativeFeedbackObserved:(NSString *)postID;
@property(nonatomic) BOOL searchPlayback;
@property(nonatomic) BOOL liveHostPlayback;
@property(nonatomic) BOOL searchLiveTileMode;
@property(nonatomic) BOOL searchInlineLive;
@property(nonatomic) BOOL searchDiagnosticSurface;
@property(nonatomic,weak) UIView *searchControlsHost;
- (UIView *)overlayRoot;
- (void)mountSearchControlsIn:(UIView *)host;
@property(nonatomic) NSUInteger searchUserGesture;
@property(nonatomic) BOOL searchPagerPending;
@property(nonatomic,copy) NSString *searchPagerSourcePost;
@property(nonatomic,copy) NSArray *lastConfirmedFeedPage;
@property(nonatomic,copy) NSArray *lastConfirmedLivePage;
- (BOOL)pagePastConfirmedFeedCreator:(NSDictionary *)target post:(NSString *)postID actor:(NSString *)actor
                              visit:(QBVisibleVisit *)visit lane:(NSString *)lane;
- (BOOL)pagePastConfirmedLiveHost:(NSDictionary *)host actor:(NSString *)actor visit:(QBVisibleVisit *)visit;
@property(nonatomic) NSUInteger searchPagerEpoch;
- (BOOL)searchStillDisplaysConfirmedPost:(NSString *)postID target:(NSDictionary *)target cell:(UIView *)cell;
- (BOOL)advanceSearchAfterBlock:(NSString *)postID target:(NSDictionary *)target trace:(NSUInteger)trace cell:(UIView *)cell;

- (NSDictionary *)visibleLiveHost;
- (QBSearchContent)refreshSearchContentRoute;
- (void)considerSearchInlineLive;
@property(nonatomic,weak) UIView *searchLiveTile;
@property(nonatomic,copy) NSDictionary *shownSearchLiveTile;
@property(nonatomic,weak) UIScrollView *searchScroll;
@property(nonatomic) NSUInteger searchRefreshTicket;
@property(nonatomic) NSUInteger feedbackOperation,feedbackVisit;
@property(nonatomic,copy) NSString *lastSearchDiagnosticVisibility;
@property(nonatomic,copy) NSString *lastDramaNoticePost;
- (void)searchScrollChanged:(UIPanGestureRecognizer *)pan;
@property(nonatomic,weak) UIPanGestureRecognizer *livePagePan;
@property(nonatomic,copy) NSString *liveProbeRoom;
@property(nonatomic) CFTimeInterval liveProbeUntil;
@property(nonatomic) BOOL liveProbeEnded;
- (void)livePageSwiped:(UIPanGestureRecognizer *)pan;
- (BOOL)stableSearchPlayback;
- (void)watchSearchPageBinding:(UIView *)page;
@property(nonatomic,weak) UIView *searchBindingPage;
@property(nonatomic) NSUInteger searchBindingEpoch;
- (BOOL)verifiedDramaSurface;
@property(nonatomic) BOOL dragging;
@property(nonatomic) BOOL dramaCheckQueued;
@property(nonatomic) CFTimeInterval nextDramaProbeAt;
- (void)considerDrama;
@property(nonatomic) BOOL shopCheckQueued;
@property(nonatomic,strong) NSMutableArray<NSDictionary *> *verifiedFeedQueue;
@property(nonatomic,strong) NSDictionary *sendingFeedCandidate;
@property(nonatomic) BOOL feedDrainScheduled;
- (void)scheduleFeedDrain:(NSTimeInterval)delay;
- (void)drainVerifiedFeedQueue;
- (void)queueVerifiedFeedPost:(id)post target:(NSDictionary *)target actor:(NSString *)actor
                        shop:(BOOL)shop visit:(NSUInteger)visit operation:(NSUInteger)operation;
- (BOOL)readyForShopObservation:(BOOL)observation;
- (BOOL)readyForDramaObservation:(BOOL)observation;
@property(nonatomic) CFTimeInterval nextShopProbeAt;
- (void)recheckFeedAfterConfirmedBlock:(NSString *)postID actor:(NSString *)actor
    operation:(NSUInteger)operation visit:(NSUInteger)visit lane:(NSString *)lane;
- (void)retrySearchAdvanceAfterConfirmation:(NSString *)postID target:(NSDictionary *)target
    actor:(NSString *)actor gesture:(NSUInteger)gesture automatic:(BOOL)automatic shop:(BOOL)shop trace:(NSUInteger)trace cell:(UIView *)cell;
@property(nonatomic,copy) NSString *shopRenderRetryPost;
@property(nonatomic,copy) NSString *shopEvidenceRetryPost;
@property(nonatomic) NSUInteger shopEvidenceRetryTicket;
- (void)considerShop;
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic shop:(BOOL)shop;
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic shop:(BOOL)shop markedAccount:(NSString *)markedAccount;
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic shop:(BOOL)shop
       markedAccount:(NSString *)markedAccount flagOperation:(NSUInteger)flagOperation;
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic;
@property(nonatomic) BOOL dragMoved;
@property(nonatomic) CGPoint dragStartPoint;
@property(nonatomic) CGPoint dragStartOrigin;
@end
#import "BlockTokSettings.h"

@implementation QBController
- (UIView *)overlayRoot {
    return self.searchPlayback?(self.searchControlsHost?:self.feed.viewIfLoaded):self.feed.viewIfLoaded;
}
- (void)mountSearchControlsIn:(UIView *)host {
    UIButton *button=self.button;
    if(!self.searchPlayback||!host||!button||self.dragging||self.diagnosticPairDragging)return;
    self.searchControlsHost=host;
    if(button.superview!=host){
        [NSLayoutConstraint deactivateConstraints:@[self.blockPosition.top,self.blockPosition.trailing]];
        [host addSubview:button];
        self.blockPosition.top=[button.topAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.topAnchor constant:120];
        self.blockPosition.trailing=[button.trailingAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.trailingAnchor constant:-12];
        [NSLayoutConstraint activateConstraints:@[self.blockPosition.top,self.blockPosition.trailing]];
    }
    if(host.subviews.lastObject!=button)[host bringSubviewToFront:button];
}
- (void)status:(NSString *)message{
    NSLog(@"[BlockTok] %@",message);
    UIViewController *p=QBPresenter(self.window);
    if(!p || [p isKindOfClass:UIAlertController.class])return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"BlockTok" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Copy diagnostics" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action){UIPasteboard.generalPasteboard.string=QBDiagnostics(self.feed);}]];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    objc_setAssociatedObject(a,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [p presentViewController:a animated:YES completion:nil];
}
- (void)finish:(NSString *)message{
    self.generation++;self.busy=NO;self.button.enabled=YES;self.confirmedHandle=nil;
    QBSetCenterGlyph(self.button,QBReadableGlyph(QBBlockGlyph(),UIColor.whiteColor),NO);
    self.button.accessibilityLabel=self.liveHostPlayback?@"BlockTok: Block LIVE host":@"BlockTok: Block account";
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
- (BOOL)presentBlockTokSettings {
    UIView *root=self.feed.viewIfLoaded;
    UIWindow *window=root.window;
    if(self.busy||self.feedbackActive||self.searchPlayback||!QBVisible(root)||!QBVisible(self.feedbackPosition.button)||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
    UIViewController *presenter=QBPresenter(window);
    if(!presenter||[presenter isKindOfClass:UIAlertController.class]||presenter.isBeingDismissed||
       presenter.viewIfLoaded.window!=window||
       (presenter!=window.rootViewController&&![root isDescendantOfView:presenter.view]))return NO;
    self.window=window;
    QBSettingsSheet *sheet=[QBSettingsSheet new];
    UINavigationController *navigation=[[UINavigationController alloc] initWithRootViewController:sheet];
    navigation.modalPresentationStyle=UIModalPresentationPageSheet;
    navigation.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    objc_setAssociatedObject(navigation,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak QBSettingsSheet *weakSheet=sheet;
    __weak QBController *weakControl=self;
    __weak UIWindow *weakWindow=window;
    __weak UIViewController *weakPresenter=presenter;
    __weak UIView *weakRoot=root;
    sheet.loadRows=^NSArray<NSArray<NSDictionary *> *> *{
        NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
        NSString *account=QBCurrentDramaAccount();
        BOOL dramaAvailable=QBVerifiedDramaBuild()&&account.length>0;
        BOOL shopAvailable=QBShopSupported()&&account.length>0;
        BOOL shopOn=shopAvailable&&QBFeedShoppingConfigured(account);
        BOOL shopPaused=shopOn&&QBFeedShopPaused(defaults,account);
        BOOL shopCooling=shopOn&&QBShopNetworkCooling(defaults,account,NSDate.date.timeIntervalSince1970);
        NSString *unavailable=account.length?@"Unavailable on this TikTok version.":@"Sign in to change this account’s setting.";
        BOOL deep=QBDeepDiagnostics();
        BOOL opted=QBAutoReportEnabled();
        BOOL allowed=QBPolicyGrantUntil>CACurrentMediaTime();
        BOOL canSend=QBReportTrace.count||QBReportMarks.count||QBReportExternalOpens.count||
            QBReportContexts.count||QBReportNativeActions.count;
        NSString *autoHint=allowed?(opted&&!deep?@"Paused while Deep Diagnostics is off.":(QBGitHubInlineEnabled()?@"Future redacted session logs are queued for public GitHub issues.":@"Full logs are admin-only until you choose public posting.")):
            @"Unavailable until the server enables automatic uploads for this build.";
        if(allowed&&opted&&deep&&QBSessionLastUploadStatus.length)
            autoHint=[autoHint stringByAppendingFormat:@" %@",QBSessionLastUploadStatus];
        NSMutableArray<NSDictionary *> *blocking=[@[
            QBSettingRow(@"confirm",@"Confirm blocks",@"Ask before manually blocking an account.",@(QBConfirmBlock()),YES),
            QBSettingRow(@"drama",@"Auto-block Short Drama",dramaAvailable?@"Block creators when TikTok identifies a Short Drama post or account.":unavailable,
                @(dramaAvailable&&QBDramaConfigured(defaults,account)),dramaAvailable),
            QBSettingRow(@"shop",@"For You Shop blocking",shopPaused?@"Enabled, but paused after a block could not be confirmed.":shopCooling?
                @"Enabled. Waiting briefly to recover from a connection error.":(shopAvailable?
                @"Block creators on posts with a verified TikTok Shop product.":unavailable),@(shopOn),shopAvailable),
            QBSettingRow(@"live",@"LIVE Shop blocking",dramaAvailable?@"Block hosts of verified TikTok Shop livestreams.":unavailable,
                @(dramaAvailable&&QBLiveShoppingConfigured(account)),dramaAvailable)
        ] mutableCopy];
        if(shopPaused)[blocking insertObject:QBSettingRow(@"resumeShop",@"Resume Shop blocking",
            @"Check Blocked accounts and resolve any TikTok prompt before resuming.",nil,YES) atIndex:3];
        return @[
            blocking,
            @[
                QBSettingRow(@"deep",@"Deep Diagnostics",@"Record more detail about detection, feedback, and interruptions.",@(deep),YES),
                QBSettingRow(@"flag",@"Show Flag button",@"Show the floating control to log a missed detection and block.",@([defaults boolForKey:QBDiagnosticFlagVisibleKey]),deep||[defaults boolForKey:QBDiagnosticFlagVisibleKey]),
                QBSettingRow(@"quick",@"Show Quick Send button",@"Show the floating shortcut to preview and send a report.",@([defaults boolForKey:QBDiagnosticSendVisibleKey]),deep||[defaults boolForKey:QBDiagnosticSendVisibleKey]),
                QBSettingRow(@"auto",@"Automatic uploads",autoHint,@(opted),allowed||opted),
                QBSettingRow(@"send",@"Send diagnostics",canSend?@"Preview a redacted report before submitting.":@"No detailed events to send yet.",nil,canSend),
                QBSettingRow(@"copy",@"Copy diagnostics",@"Copy the local session log to your clipboard.",nil,YES),
                QBSettingRow(@"copyRejected",@"Copy last rejected upload",@"Copy the original redacted batch from this phone, without uploading it.",nil,QBSessionLastRejectedReport.length>0),
                QBSettingRow(@"clear",@"Clear session diagnostics",@"Remove local logs and marked misses, not reports already sent.",nil,canSend||QBLiveTrace.count||QBPinnedMisses.count||QBIncidentTrace.count)
            ],
            @[
                QBGlyphOpacitySliderRow(QBStoredGlyphOpacity(),QBButtonFill(QBOpacityQuickSend),QBDiagnosticGlyph(@"paperplane.fill")),
                QBOpacitySliderRow(QBOpacityBlock,@"Block",QBStoredOpacity(QBOpacityBlock),QBButtonFill(QBOpacityBlock),QBBlockGlyph()),
                QBOpacitySliderRow(QBOpacityFeedback,@"Not interested",QBStoredOpacity(QBOpacityFeedback),QBButtonFill(QBOpacityFeedback),QBDiagnosticGlyph(@"xmark")),
                QBOpacitySliderRow(QBOpacityFlag,@"Flag",QBStoredOpacity(QBOpacityFlag),QBButtonFill(QBOpacityFlag),QBDiagnosticGlyph(@"flag.fill")),
                QBOpacitySliderRow(QBOpacityQuickSend,@"Quick Send",QBStoredOpacity(QBOpacityQuickSend),QBButtonFill(QBOpacityQuickSend),QBDiagnosticGlyph(@"paperplane.fill"))
            ],
            @[QBSettingRow(@"updates",@"BlockTok updates",@"Check your version and open the official release page.",nil,YES)]
        ];
    };
    sheet.changeGlyphOpacity=^(int percent) {
        [NSUserDefaults.standardUserDefaults setInteger:QBClampGlyphOpacityPercent(percent) forKey:QBGlyphOpacityKey];
        [QBActiveFeed refreshOverlayOpacity];
        [QBActiveSearchPlayback refreshOverlayOpacity];
        [QBActiveLiveHost refreshOverlayOpacity];
    };
    sheet.changeOpacity=^(QBOpacityKind kind,int percent) {
        if(kind<0||kind>=QBOpacityKindCount)return;
        [NSUserDefaults.standardUserDefaults setInteger:QBClampOpacityPercent(percent,QBStoredOpacity(kind)) forKey:QBOpacityKeys()[kind]];
        [QBActiveFeed refreshOverlayOpacity];
        [QBActiveSearchPlayback refreshOverlayOpacity];
        [QBActiveLiveHost refreshOverlayOpacity];
    };
    sheet.runAction=^(NSString *key,BOOL on){
        QBSettingsSheet *settings=weakSheet;
        QBController *control=weakControl;
        UIWindow *currentWindow=weakWindow;
        UIViewController *original=weakPresenter;
        UIView *originalRoot=weakRoot;
        if(!settings||!control||!currentWindow||!original||!originalRoot||!settings.viewIfLoaded.window||
           UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
        NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
        if([key isEqual:@"confirm"]){
            [defaults setBool:on forKey:QBConfirmBlockKey];
        }else if([key isEqual:@"drama"]||[key isEqual:@"shop"]||[key isEqual:@"live"]){
            NSString *account=[QBCurrentDramaAccount() copy];
            BOOL drama=[key isEqual:@"drama"],live=[key isEqual:@"live"];
            if(!account.length||!(drama||live?QBVerifiedDramaBuild():QBShopSupported())){[settings refreshSettings];return;}
            void (^apply)(void)=^{
                if(![account isEqual:QBCurrentDramaAccount()]||
                   UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
                if(drama){
                    QBSaveAccountPreference(defaults,QBDramaPreferenceKey,account,on);
                    if(on)[QBDramaPausedActors removeObject:account];
                }else if(live){
                    QBSetLiveShoppingConfigured(account,on);
                }else QBSaveSeparateShop(defaults,account,NO,on);
            };
            if(on){
                [settings confirmTitle:@"Enable automatic blocking?"
                    message:@"This blocks the creator’s account, not just the post or livestream."
                    action:@"Enable" perform:apply];
            }else apply();
        }else if([key isEqual:@"resumeShop"]){
            NSString *account=[QBCurrentDramaAccount() copy];
            if(!QBShopSupported()||!QBFeedShoppingConfigured(account)||!QBFeedShopPaused(defaults,account))return;
            [settings confirmTitle:@"Resume Shop blocking?"
                message:@"Check Blocked accounts for the previous attempt and make sure any TikTok prompt has cleared. The previous account will not be retried in this session."
                action:@"Resume" perform:^{
                    if([account isEqual:QBCurrentDramaAccount()]&&QBFeedShoppingConfigured(account)&&
                       UIApplication.sharedApplication.applicationState==UIApplicationStateActive){
                        QBSetFeedShopPaused(defaults,account,NO);
                        QBTraceStage(@"For You · Shop",@"Shop transport hold cleared",nil);
                    }
                }];
        }else if([key isEqual:@"deep"]){
            [defaults setBool:on forKey:QBDeepDiagnosticsKey];
            QBUpdateInterruptionMonitor();
            QBTraceEvent(@"Diagnostics",on?@"Deep diagnostics enabled.":@"Deep diagnostics disabled.",nil);
            QBUpdateSessionReporting();
        }else if([key isEqual:@"flag"]||[key isEqual:@"quick"]){
            if(!on||QBDeepDiagnostics())
                [defaults setBool:on forKey:[key isEqual:@"flag"]?QBDiagnosticFlagVisibleKey:QBDiagnosticSendVisibleKey];
        }else if([key isEqual:@"auto"]){
            if(!on){
                [defaults setObject:@"deny" forKey:QBAutoReportChoiceKey];
                [defaults removeObjectForKey:QBGitHubInlineChoiceKey];
                QBUpdateSessionReporting();
            }else QBAskAutoReporting(currentWindow,YES);
        }else if([key isEqual:@"clear"]){
            [settings confirmTitle:@"Clear session diagnostics?" message:@"This deletes local logs only."
                action:@"Clear" perform:^{
            [QBIncidentTrace removeAllObjects];QBEarlierIncidents=0;
            QBResetDiagnosticBuffers();
            [QBPinnedMisses removeAllObjects];QBEarlierMisses=0;QBLastVisibleTrace=nil;
            [QBReportTrace removeAllObjects];[QBReportMarks removeAllObjects];
            [QBReportExternalOpens removeAllObjects];
            [QBReportNativeActions removeAllObjects];
            [QBReportContexts removeAllObjects];QBReportContextUntil=0;QBResetLiveDiagBlock();
            QBLastLiveManualTapAt=0;QBLastLiveManualTapVisit=0;QBLastLiveManualTapController=nil;
            [QBLiveTrace removeAllObjects];[QBTraceReportSources removeAllObjects];QBLiveEarlierEvents=0;
            QBLivePreviousTraceEvent=nil;QBLiveTraceEpoch=CACurrentMediaTime();
            }];
        }else if([key isEqual:@"copyRejected"]){
            NSString *batch=[[NSString alloc] initWithData:QBSessionLastRejectedReport encoding:NSUTF8StringEncoding];
            if(batch.length){
                [UIPasteboard.generalPasteboard setItems:@[@{@"public.utf8-plain-text":batch}]
                    options:@{UIPasteboardOptionLocalOnly:@YES}];
                [settings dismissViewControllerAnimated:YES completion:^{[control feedbackNotice:@"Rejected redacted batch copied. Nothing was uploaded."];}];
            }
        }else if([key isEqual:@"copy"]){
        NSString *shopStatus=!QBVerifiedDramaBuild()?@"Unsupported":
            (QBLiveShoppingConfigured(QBCurrentDramaAccount())?@"On":@"Off");
        NSString *history=QBLiveTrace.count?[QBLiveTrace componentsJoinedByString:@"\n"]:@"No session events captured.";
        if(QBLiveEarlierEvents)history=[NSString stringWithFormat:@"Earlier events omitted: %lu\n%@",(unsigned long)QBLiveEarlierEvents,history];
        NSString *report=[NSString stringWithFormat:@"BlockTok %s session diagnostics\nShop detector: native renderer setup\nTikTok %@ | iOS %@ | Device %@\nBlock confirmation: %@ | Short Drama: %@ | For You Shop: %@\nLIVE Shop: %@ | Consecutive confirmed blocks: %lu\nPublic handles may appear; room numbers are local labels.\nLast LIVE check: %@\nLast search drama check: %@\n%@",
            BLOCKTOK_VERSION,[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"?",
            UIDevice.currentDevice.systemVersion,QBLiveDeviceModel(),QBConfirmBlock()?@"On":@"Off",
            !QBVerifiedDramaBuild()?@"Unsupported":(QBDramaConsentMatches()?@"On":(QBDramaConfigured(NSUserDefaults.standardUserDefaults,QBCurrentDramaAccount())?@"Paused":@"Off or signed out")),
            !QBShopSupported()?@"Unsupported":(!QBFeedShoppingConfigured(QBCurrentDramaAccount())?@"Off or signed out":
                (QBFeedShopPaused(defaults,QBCurrentDramaAccount())?@"On, paused":@"On")),shopStatus,(unsigned long)QBLiveShopConfirmedStreak,QBLiveLastCheck,QBLastSearchDramaCheck,history];
        report=[report stringByAppendingFormat:@"\n\nDeep diagnostics: %@ | Native action timeline v3 (can include post IDs and creator account IDs; no URLs or payloads)\nMarked misses (%lu earlier omitted)\n%@\n\nOther incidents (%lu earlier omitted)\n%@",
            QBDeepDiagnostics()?@"On":@"Off",(unsigned long)QBEarlierMisses,
            QBPinnedMisses.count?[QBPinnedMisses componentsJoinedByString:@"\n"]:@"None recorded.",
            (unsigned long)QBEarlierIncidents,
            QBIncidentTrace.count?[QBIncidentTrace componentsJoinedByString:@"\n"]:@"None recorded."];
        [UIPasteboard.generalPasteboard setItems:@[@{@"public.utf8-plain-text":report}]
            options:@{UIPasteboardOptionLocalOnly:@YES}];
            UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,@"Session diagnostics copied.");
            [settings dismissViewControllerAnimated:YES completion:^{[control feedbackNotice:@"Session diagnostics copied."];}];
        }else if([key isEqual:@"send"]||[key isEqual:@"updates"]){
            [settings dismissViewControllerAnimated:YES completion:^{
                if([key isEqual:@"send"])QBPreviewReport(currentWindow,original,originalRoot);
                else QBShowUpdates(currentWindow,original,originalRoot);
            }];
        }
        [settings refreshSettings];
        [QBActiveFeed updateDiagnosticPair];
        [QBActiveSearchPlayback updateDiagnosticPair];
        [QBActiveLiveHost updateDiagnosticPair];
    };
    [presenter presentViewController:navigation animated:YES completion:nil];
    return YES;
}
- (BOOL)accessibilitySettings:(__unused UIAccessibilityCustomAction *)action {
    return !self.dragging&&[self presentBlockTokSettings];
}
// Drag and Settings share one continuous touch; movement does not restart it.
- (void)armSettingsForGesture:(UILongPressGestureRecognizer *)gesture ticket:(NSUInteger)ticket {
    __weak QBController *weakSelf=self;
    __weak UILongPressGestureRecognizer *weakGesture=gesture;
    const NSTimeInterval remaining=QBSettingsHoldDuration-QBDragHoldDelay;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(remaining*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        QBController *controller=weakSelf;
        UILongPressGestureRecognizer *held=weakGesture;
        if(!controller||!held)return;
        BOOL active=(held.state==UIGestureRecognizerStateBegan||held.state==UIGestureRecognizerStateChanged)&&held.numberOfTouches==1;
        QBOverlayPosition *position=controller.feedbackPosition;
        BOOL feedbackDrag=controller.dragging&&controller.draggedPosition==position&&held.view==position.button;
        if(!QBSettingsHoldIsCurrent(ticket,controller.dragTicket,feedbackDrag,active))return;
        UIView *root=controller.feed.viewIfLoaded;
        if(![controller presentBlockTokSettings])return;
        if(controller.dragMoved&&root.window&&!CGRectIsEmpty(root.safeAreaLayoutGuide.layoutFrame)){
            [root layoutIfNeeded];
            [controller rememberPosition:position origin:position.button.frame.origin movement:[controller movementBoundsInView:root]];
        }
        controller.dragTicket++;
        controller.dragging=NO;
        controller.draggedPosition=nil;
        position.button.highlighted=NO;
        [controller updatePlacement];
    });
}
- (void)moveButton:(UILongPressGestureRecognizer *)gesture{
    UIView *root=[self overlayRoot];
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
        NSUInteger ticket=++self.dragTicket;
        if(position==self.feedbackPosition)[self armSettingsForGesture:gesture ticket:ticket];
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
    self.dragTicket++;
    self.dragging=NO;
    self.draggedPosition=nil;
    [self updatePlacement];
}
- (BOOL)placeDiagnosticPairNear:(CGPoint)preferred safeArea:(CGRect)safe {
    CGSize size=self.diagnosticPair.bounds.size;
    if(CGRectGetWidth(safe)<size.width||CGRectGetHeight(safe)<size.height)return NO;
    CGRect occupied[2];size_t count=0;
    for(QBOverlayPosition *position in @[self.blockPosition,self.feedbackPosition?:self.blockPosition]){
        if(position.button.hidden||(count&&position==self.blockPosition))continue;
        CGRect frame=CGRectMake(CGRectGetMaxX(safe)+position.trailing.constant-QBButtonSize,
            CGRectGetMinY(safe)+position.top.constant,QBButtonSize,QBButtonSize);
        occupied[count++]=CGRectInset(frame,-4,-4);
    }
    CGPoint origin;
    if(!QBDiagnosticPairOrigin(preferred,QBPlacementBounds(safe,size),size,occupied,count,&origin))return NO;
    CGRect frame=self.diagnosticPair.frame;
    if(!CGPointEqualToPoint(frame.origin,origin)){
        frame.origin=origin;self.diagnosticPair.frame=frame;
    }
    return YES;
}
- (BOOL)resetDiagnosticPairPosition:(__unused UIAccessibilityCustomAction *)action {
    if(self.diagnosticPairDragging||self.dragging)return NO;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:QBDiagnosticPairPlacementKey];
    [self updateDiagnosticPair];return YES;
}
- (void)moveDiagnosticPair:(UILongPressGestureRecognizer *)gesture {
    UIView *root=[self overlayRoot];
    CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
    if(gesture.state==UIGestureRecognizerStateBegan){
        if(!root.window||self.diagnosticPair.hidden||self.dragging||CGRectIsEmpty(safe))return;
        self.diagnosticPairDragging=YES;
        self.diagnosticPairMoved=NO;
        self.diagnosticPairDragPoint=[gesture locationInView:root];
        self.diagnosticPairDragOrigin=self.diagnosticPair.frame.origin;
        self.diagnosticButton.highlighted=NO;self.reportButton.highlighted=NO;
        return;
    }
    if(!self.diagnosticPairDragging)return;
    if((gesture.state==UIGestureRecognizerStateChanged||gesture.state==UIGestureRecognizerStateEnded)&&
       root.window&&!CGRectIsEmpty(safe)&&!self.diagnosticPair.hidden){
        CGPoint point=[gesture locationInView:root],start=self.diagnosticPairDragPoint,origin=self.diagnosticPairDragOrigin;
        CGFloat dx=point.x-start.x,dy=point.y-start.y;
        if(hypot(dx,dy)>=4)self.diagnosticPairMoved=YES;
        if(self.diagnosticPairMoved){
            BOOL placed=[self placeDiagnosticPairNear:CGPointMake(origin.x+dx,origin.y+dy) safeArea:safe];
            if(placed&&gesture.state==UIGestureRecognizerStateEnded)
                [self rememberPosition:self.diagnosticPairPosition origin:self.diagnosticPair.frame.origin
                    movement:QBPlacementBounds(safe,self.diagnosticPair.bounds.size)];
        }
    }
    if(gesture.state==UIGestureRecognizerStateChanged)return;
    self.diagnosticPairDragging=NO;
    [self updateDiagnosticPair];
}
- (void)diagnosticMotionChanged:(NSNotification *)notice {
    if([notice.name isEqual:UIApplicationWillResignActiveNotification]||
       [notice.name isEqual:UISceneWillDeactivateNotification]){
        if(notice.object && [notice.object isKindOfClass:UIScene.class] &&
           notice.object!=self.reportButton.window.windowScene)return;
        QBDiagnosticUploadMotion(self.reportButton,QBUploadIdle,NO);
        return;
    }
    [self refreshDiagnosticUploadIndicator];
}
- (void)refreshDiagnosticUploadIndicator {
    UIButton *button=self.reportButton;
    if(!button)return;
    QBUploadPhase phase=QBUploadCurrentPhase(QBDiagnosticUploadState,CACurrentMediaTime());
    button.enabled=phase==QBUploadIdle&&(QBReportTrace.count||QBReportMarks.count||QBReportExternalOpens.count||
        QBFlagRows.count||QBManualPendingBatch||(QBMayAutoReport()&&QBSessionPendingBatch));
    UIWindow *window=button.window;
    BOOL active=window.windowScene?window.windowScene.activationState==UISceneActivationStateForegroundActive:
        UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
    QBApplyUploadIcon(button,phase,active&&!self.diagnosticPair.hidden&&!button.hidden&&window&&!window.hidden);
    if(phase==QBUploadIdle)
        button.accessibilityHint=QBMayAutoReport()?@"Appends diagnostics to the current session issue.":
            @"Opens the report preview. Hold and drag to move the diagnostics controls.";
}
- (void)refreshOverlayOpacity {
    if(self.button)QBOverlayPlate(self.button,QBButtonFaceSize).backgroundColor=QBOpacityColor(QBButtonFill(QBOpacityBlock),QBOpacityBlock);
    UIButton *feedback=self.feedbackPosition.button;
    if(feedback)QBOverlayPlate(feedback,QBButtonFaceSize).backgroundColor=QBOpacityColor(QBButtonFill(QBOpacityFeedback),QBOpacityFeedback);
    QBCenterGlyph(self.button).alpha=QBGlyphOpacity();
    QBCenterGlyph(feedback).alpha=QBGlyphOpacity();
    QBCenterGlyph(self.diagnosticButton).alpha=QBGlyphOpacity();
    [self updateDiagnosticPair];
}
- (void)traceSearchDiagnosticVisibility:(NSString *)reason flag:(BOOL)flag quick:(BOOL)quick {
    if(!self.searchPlayback)return;
    if(!QBDeepDiagnostics()){self.lastSearchDiagnosticVisibility=nil;return;}
    NSString *flags=flag?@"Search Flag enabled":@"Search Flag disabled";
    NSString *send=quick?@"Search Quick Send enabled":@"Search Quick Send disabled";
    NSString *state=[NSString stringWithFormat:@"Search | Diag: %@ | Diag: %@ | Diag: %@",reason,flags,send];
    if([state isEqual:self.lastSearchDiagnosticVisibility])return;
    self.lastSearchDiagnosticVisibility=state;
    QBVisibleVisit *visit=objc_getAssociatedObject(self.feed,&QBVisibleVisitKey);
    QBTraceRecordAt(@"Search",state,nil,visit.number,nil,CACurrentMediaTime());
}
- (void)updateDiagnosticPair {
    UIView *root=[self overlayRoot];
    BOOL surface=self.searchPlayback?self.searchDiagnosticSurface:
        (self.liveHostPlayback?QBLiveOpenedSurface(self.feed):QBVerifiedForYou(self.feed));
    CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    unsigned diagnostics=QBDiagnosticControlsVisible(QBDeepDiagnostics(),
        [defaults boolForKey:QBDiagnosticFlagVisibleKey],[defaults boolForKey:QBDiagnosticSendVisibleKey]);
    BOOL flag=(diagnostics&QBFlagControlMask)!=0;
    BOOL quick=(diagnostics&QBQuickSendControlMask)!=0;
    CGSize size=CGSizeMake(QBDiagnosticTargetSize,(flag&&quick)?2*QBDiagnosticTargetSize+QBDiagnosticPairGap:QBDiagnosticTargetSize);
    if(!diagnostics||!surface||!root.window||!self.blockPosition||(!self.searchPlayback&&self.button.hidden)||
       CGRectGetWidth(safe)<size.width||CGRectGetHeight(safe)<size.height){
        self.diagnosticPair.hidden=YES;
        if(self.searchPlayback){
            NSString *reason=!diagnostics?@"Search diagnostic controls disabled":
                !root.window?@"Search diagnostic controls detached":
                !surface?@"Search diagnostic owner or playback unsettled":
                self.button.hidden||!self.blockPosition?@"Search Block control unavailable":
                @"Search diagnostic safe area unavailable";
            [self traceSearchDiagnosticVisibility:reason flag:flag quick:quick];
        }
        [self refreshDiagnosticUploadIndicator];return;
    }
    if(!self.diagnosticPair){
        QBDiagnosticPairView *pair=[[QBDiagnosticPairView alloc] initWithFrame:CGRectMake(0,0,size.width,size.height)];
        pair.accessibilityIdentifier=@"BlockTok.diagnostics.pair";
        self.diagnosticPair=pair;
        QBOverlayPosition *position=[QBOverlayPosition new];position.key=QBDiagnosticPairPlacementKey;
        self.diagnosticPairPosition=position;
        UIAccessibilityCustomAction *reset=[[UIAccessibilityCustomAction alloc]
            initWithName:@"Reset diagnostic controls position" target:self selector:@selector(resetDiagnosticPairPosition:)];
        {
            UIButton *button=QBMakeDiagnosticControl(@"flag.fill",QBOpacityFlag);
            button.accessibilityLabel=self.liveHostPlayback?@"BlockTok: Log LIVE miss and block host":@"BlockTok: Log miss and block";
            button.accessibilityHint=self.liveHostPlayback?
                @"Records a diagnostic marker for this LIVE before using the normal manual block. Hold and drag to move the diagnostics controls.":
                @"Records this post before using the normal manual block. Hold and drag to move the diagnostics controls.";
            button.accessibilityIdentifier=@"BlockTok.diagnostics.block";
            button.accessibilityCustomActions=@[reset];
            button.frame=CGRectMake(0,0,QBDiagnosticTargetSize,QBDiagnosticTargetSize);
            [button addTarget:self action:@selector(markMissAndBlock:) forControlEvents:UIControlEventTouchUpInside];
            [pair addSubview:button];self.diagnosticButton=button;
        }
        UIButton *send=QBMakeDiagnosticControl(@"paperplane.fill",QBOpacityQuickSend);
        send.tag=-1; // Paint the idle state on the first refresh.
        send.accessibilityLabel=@"Send diagnostics";
        send.accessibilityHint=@"Opens the report preview. Hold and drag to move the diagnostics controls.";
        send.accessibilityIdentifier=@"BlockTok.diagnostics.send";
        send.accessibilityCustomActions=@[reset];
        send.frame=CGRectMake(0,flag?QBDiagnosticTargetSize+QBDiagnosticPairGap:0,QBDiagnosticTargetSize,QBDiagnosticTargetSize);
        [send addTarget:self action:@selector(openDiagnosticsReport:) forControlEvents:UIControlEventTouchUpInside];
        [pair addSubview:send];self.reportButton=send;
        UILongPressGestureRecognizer *drag=[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(moveDiagnosticPair:)];
        drag.minimumPressDuration=QBDragHoldDelay;
        drag.numberOfTouchesRequired=1;
        drag.allowableMovement=12;
        drag.cancelsTouchesInView=YES;
        [pair addGestureRecognizer:drag];
        __weak QBController *weakSelf=self;
        pair.refreshIndicator=^{[weakSelf refreshDiagnosticUploadIndicator];};
        [root addSubview:pair];
        for(NSString *name in @[UIAccessibilityReduceMotionStatusDidChangeNotification,
            UIApplicationDidBecomeActiveNotification,UIApplicationWillResignActiveNotification,
            UISceneDidActivateNotification,UISceneWillDeactivateNotification]){
            [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(diagnosticMotionChanged:)
                name:name object:nil];
        }
    }
    if(self.diagnosticPair.superview!=root)[root addSubview:self.diagnosticPair];
    self.diagnosticPair.bounds=(CGRect){CGPointZero,size};
    self.diagnosticButton.hidden=!flag;
    if(self.diagnosticButton)QBOverlayPlate(self.diagnosticButton,QBDiagnosticFaceSize).backgroundColor=
        QBOpacityColor(QBButtonFill(QBOpacityFlag),QBOpacityFlag);
    self.reportButton.hidden=!quick;
    self.reportButton.frame=CGRectMake(0,(flag&&quick)?QBDiagnosticTargetSize+QBDiagnosticPairGap:0,QBDiagnosticTargetSize,QBDiagnosticTargetSize);
    if(!self.diagnosticPairDragging){
        QBOverlayPosition *position=self.diagnosticPairPosition;
        [self restorePosition:position];
        CGRect movement=QBPlacementBounds(safe,size);
        CGPoint preferred=position.saved?QBOriginForFraction(position.fraction,movement):
            CGPointMake(CGRectGetMaxX(safe)-size.width-12,CGRectGetMinY(safe)+(flag?200:249));
        self.diagnosticPair.hidden=![self placeDiagnosticPairNear:preferred safeArea:safe];
    }
    // Recording the visible surface is independent of whether it is safe to block.
    self.diagnosticButton.enabled=self.searchPlayback?surface&&!self.dragging:
        self.button.enabled&&!self.busy&&!self.feedbackActive&&!self.dragging;
    if(self.searchPlayback)[self traceSearchDiagnosticVisibility:
        self.diagnosticPair.hidden?@"Search diagnostic placement unavailable":@"Search diagnostic controls visible" flag:flag quick:quick];
    [self refreshDiagnosticUploadIndicator];
    if(!self.diagnosticPair.hidden&&root.subviews.lastObject!=self.diagnosticPair)
        [root bringSubviewToFront:self.diagnosticPair];
}
- (void)openDiagnosticsReport:(UIButton *)sender {
    if(sender!=self.reportButton||sender.hidden||self.diagnosticPair.hidden||self.diagnosticPairDragging||!QBDeepDiagnostics()||
       QBUploadCurrentPhase(QBDiagnosticUploadState,CACurrentMediaTime())!=QBUploadIdle)return;
    if(QBQuickAppendSessionReport())return;
    UIView *root=self.feed.viewIfLoaded;
    UIWindow *window=root.window;
    UIViewController *presenter=QBPresenter(window);
    if(QBUpdateCanPresent(window,presenter,root)&&[root isDescendantOfView:presenter.viewIfLoaded])
        QBPreviewReport(window,presenter,root);
}
- (void)updatePlacement{
    UIView *root=[self overlayRoot];
    if(!root||!self.blockPosition||self.dragging)return;
    CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
    if(CGRectIsEmpty(safe))return;
    CGRect movement=[self movementBoundsInView:root];
    UIView *playback=self.feed.viewIfLoaded;
    CGRect avatar=self.liveHostPlayback?CGRectNull:QBFeedAvatarFrame(playback);
    if(!CGRectIsNull(avatar)&&playback!=root)avatar=[playback convertRect:avatar toView:root];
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
    [self updateDiagnosticPair];
}
- (void)requestConfirmation:(NSString *)handle completion:(void(^)(void))completion{
    UIViewController *p=QBPresenter(self.window);
    if(!p||[p isKindOfClass:UIAlertController.class]){[self finish:@"Could not show confirmation."];return;}
    UIAlertController *a=[UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Block %@?",handle] message:nil preferredStyle:UIAlertControllerStyleAlert];
    NSInteger generation=self.generation;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action){
        QBTraceAction(@"Block",@"Confirmation cancelled; no request sent.",@{@"handle":handle?:@""});
        // If resolution opened the profile, return only via its own navigation stack.
        UIViewController *profile=self.profile;UINavigationController *nav=profile.navigationController;
        if(profile&&nav.topViewController==profile&&nav.viewControllers.count>1)[nav popViewControllerAnimated:YES];
        else if(profile.presentingViewController&& !profile.presentedViewController)[profile dismissViewControllerAnimated:YES completion:nil];
        [self finish:nil];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Block" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{if(self.busy&&self.generation==generation)completion();});
    }]];
    objc_setAssociatedObject(a,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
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

- (void)nativeFeedbackObserved:(NSString *)postID{
    if(!self.feedbackActive||!QBFeedbackPostMatches(self.feedbackPostID,postID))return;
    QBTraceAction(@"Not interested",@"Matched TikTok’s native feedback confirmation.",nil);
    NSUInteger operation=self.feedbackOperation,visit=self.feedbackVisit;
    QBFlowAt(@"Not interested",@"success",@"BlockTok feedback",visit,operation,CACurrentMediaTime());
    // The native notification may already have removed the video. If the
    // same post is still visible after UIKit processes it, advance once.
    NSString *original=[self.feedbackPostID copy];
    NSInteger ticket=self.feedbackTicket;
    self.feedbackPostID=nil;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        if(!self.feedbackActive||self.feedbackTicket!=ticket)return;
        self.feedbackActive=NO;
        if(QBPendingFeedback==self)QBPendingFeedback=nil;
        UIViewController *feed=self.feed;
        UIView *root=feed.viewIfLoaded;
        if(!QBVisible(root)||root.window!=self.window||feed.presentedViewController)return;
        NSString *shown=QBPostID(QBCurrentPost(feed,NO));
        if(!QBFeedbackPostMatches(original,shown)){
            if(shown.length)QBFlowAt(@"Not interested",@"settled",@"Visible item changed",visit,operation,CACurrentMediaTime());
            return;
        }
        id list=QBGet(feed,@"tableView");
        if([list isKindOfClass:UIScrollView.class]){
            UIScrollView *scroll=list;
            if(scroll.tracking||scroll.dragging||scroll.decelerating)return;
            CALayer *shown=scroll.layer.presentationLayer;
            if(shown&&!CGPointEqualToPoint(shown.bounds.origin,scroll.layer.bounds.origin))return;
        }
        SEL next=NSSelectorFromString(@"scrollToNextVideo");
        NSMethodSignature *signature=[feed methodSignatureForSelector:next];
        if(signature&&signature.numberOfArguments==2&&signature.methodReturnType[0]=='v'){
            QBFlowAt(@"Not interested",@"pager_request",@"BlockTok feedback",visit,operation,CACurrentMediaTime());
            QBTraceAction(@"Not interested",@"Requested next For You video.",nil);
            ((void(*)(id,SEL))objc_msgSend)(feed,next);
        }else QBTraceAction(@"Not interested",@"No supported next-video action.",nil);
    });
}
// Dispatch only a single visible, exact per-stream native control. Do not
// infer the scope from a generic LIVE dislike action or from a creator label.
static void QBRecordExactNativeLiveChoice(NSString *choice, UIWindow *window);
static NSMapTable<UICollectionView *,id> *QBLiveNativeMenuManagers;
static NSMapTable<UITableViewCell *,id> *QBLivePreviewMenuComponents;
static NSMapTable<UIViewController *,id> *QBObservedOpenLiveSlideModels;
static NSMapTable<UICollectionView *,NSHashTable *> *QBOpenLiveModelsByPager;
static NSUInteger QBLiveFeedbackTouchGeneration;
static BOOL QBHasTypedAction(id owner,NSString *name) {
    SEL action=NSSelectorFromString(name);
    return QBTraceHookSignature([owner methodSignatureForSelector:action],@[]);
}
// Feedback concerns the current stream, not an account block. The native
// stream ID and owner ID must agree; a handle or secondary ID is not required.
static BOOL QBFeedbackRoomMatches(NSDictionary *a,NSDictionary *b) {
    NSString *aid=a[@"owner"]?:a[@"target"][@"user_id"];
    NSString *bid=b[@"owner"]?:b[@"target"][@"user_id"];
    return [a[@"room"] length]&&[b[@"room"] isEqual:a[@"room"]]&&aid.length&&[aid isEqual:bid]&&
        (!a[@"target"]||!b[@"target"]||[a[@"target"] isEqual:b[@"target"]]);
}
static NSDictionary *QBForYouFeedbackRoom(id post) {
    NSDictionary *room=QBLiveRoomSnapshot(QBGet(post,@"liveRoomModel"));
    id author=QBAuthor(post);
    Class authorType=NSClassFromString(@"AWEUserModel");
    BOOL conflict=NO;
    NSString *uid=authorType&&[author isKindOfClass:authorType]?
        QBLiveConsistentInteger(author,@[@"userID",@"userId",@"uid"],&conflict):nil;
    return !conflict&&uid.length&&[uid isEqual:room[@"owner"]]?room:nil;
}
static id QBOpenedFeedbackCellRoomWithPager(UIViewController *feed, BOOL beneathKnownSheet,
                                          UICollectionView **boundPager) {
    if(boundPager)*boundPager=nil;
    UIView *root=feed.viewIfLoaded;
    Class controller=NSClassFromString(@"IESLiveRoomSlideViewController");
    if(!controller||![feed isKindOfClass:controller]||!root.window||!QBCenter(root,root.window)||
       (!beneathKnownSheet&&!QBLiveOpenedSurface(feed))||QBLiveIsMoving(feed))return nil;
    Class type=NSClassFromString(@"IESLiveMTRoomSlideCell");
    if(!type)return nil;
    // Some rooms render in a native LIVE collection nested inside the generic
    // feed cell. Do not require the outer controller collection's center cell
    // to be an IESLiveMTRoomSlideCell.
    NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:root];
    NSUInteger matches=0;
    id nativeRoom=nil;
    UICollectionView *matchedPager=nil;
    NSDictionary *room=nil;
    for(NSUInteger i=0;i<views.count&&i<180;i++){
        UIView *view=views[i];
        if(!QBVisible(view))continue;
        if([view isKindOfClass:type]&&QBCenter(view,root)){
            UICollectionView *pager=nil;
            for(UIView *parent=view.superview;parent&&parent!=root;parent=parent.superview)
                if([parent isKindOfClass:UICollectionView.class]){pager=(UICollectionView *)parent;break;}
            UICollectionViewCell *cell=(UICollectionViewCell *)view;
            NSIndexPath *index=[pager indexPathForCell:cell];
            if(index&&[pager cellForItemAtIndexPath:index]==cell&&!pager.tracking&&!pager.dragging&&!pager.decelerating){
                nativeRoom=QBGet(cell,@"room");
                matchedPager=pager;
                room=QBLiveRoomSnapshot(nativeRoom);
                if(![room[@"owner"] length]||++matches>1)return nil;
            }
        }
        for(UIView *child in view.subviews){if(views.count>=180)break;[views addObject:child];}
    }
    if(matches!=1)return nil;
    // The centered renderer is the anchor. Also require a matching active
    // controller/model reading so a recycled cell cannot supply the target.
    BOOL agrees=NO;
    NSArray *candidates=@[QBGet(feed,@"currentRoom")?:NSNull.null,
        QBGet(feed,@"currentLiveRoomModel")?:NSNull.null,QBGet(feed,@"currentLiveRoom")?:NSNull.null,
        QBGet(QBGet(feed,@"viewModel"),@"currentShowingRoom")?:NSNull.null,
        QBGet(QBGet(feed,@"gatedViewModel"),@"currentShowingRoom")?:NSNull.null];
    for(id candidate in candidates){
        NSDictionary *other=QBLiveRoomSnapshot(candidate);
        if(!other)continue;
        if(![room[@"room"] isEqual:other[@"room"]]||
           ([other[@"owner"] length]&&![room[@"owner"] isEqual:other[@"owner"]]))return nil;
        agrees=YES;
    }
    if(agrees&&boundPager)*boundPager=matchedPager;
    return agrees?nativeRoom:nil;
}
static id QBOpenedFeedbackCellRoom(UIViewController *feed, BOOL beneathKnownSheet) {
    return QBOpenedFeedbackCellRoomWithPager(feed,beneathKnownSheet,NULL);
}
static NSDictionary *QBOpenedFeedbackRoom(UIViewController *feed) {
    NSDictionary *room=QBLiveRoomSnapshot(QBOpenedFeedbackCellRoom(feed,NO));
    return room?:QBCurrentLiveHost(feed);
}
static id QBForYouLiveDefaultOwner(UIViewController *feed,id post,NSDictionary *room) {
    UITableViewCell *cell=QBVisibleForYouLivePreview(post,feed.viewIfLoaded);
    id component=cell?[QBLivePreviewMenuComponents objectForKey:cell]:nil;
    if(!component||QBGet(component,@"currentContainCell")!=cell||
       QBGetTrue(component,NSSelectorFromString(@"isLongPressMenuShowing"))||
       QBGetTrue(component,NSSelectorFromString(@"isShowingNewSurvey")))return nil;
    id owner=QBGet(component,@"longPressViewModel");
    Class model=NSClassFromString(@"AWEMTLiveLongPressViewModel");
    if(!model||![owner isKindOfClass:model]||!QBGetTrue(owner,NSSelectorFromString(@"isFromHomepageHot")))return nil;
    NSDictionary *raw=QBLiveRoomSnapshot(QBGet(owner,@"p_roomFromCellRoomRawData"));
    NSDictionary *modelRoom=QBLiveRoomSnapshot(QBGet(owner,@"model"));
    if((raw&&!QBFeedbackRoomMatches(room,raw))||(modelRoom&&!QBFeedbackRoomMatches(room,modelRoom)))return nil;
    return (raw||modelRoom)&&QBHasTypedAction(owner,@"dislikeAction")?owner:nil;
}
static id QBOpenedLiveDefaultOwner(UIViewController *feed,NSDictionary *room) {
    UICollectionView *list=QBLiveCollection(feed);
    id manager=list?[QBLiveNativeMenuManagers objectForKey:list]:nil;
    if(!manager||QBGet(manager,@"collectionView")!=list)return nil;
    id mask=QBGet(manager,@"dislikeMaskView");
    if([mask isKindOfClass:UIView.class]&&QBVisible(mask))return nil;
    NSDictionary *bound=QBLiveRoomSnapshot(QBGet(manager,@"dislikeRoom"));
    return QBFeedbackRoomMatches(room,bound)&&QBHasTypedAction(manager,@"dislikeAction")?manager:nil;
}
// The opened audience player also exposes the same native default action
// used by the long-press row. Pass its own currently displayed room model.
static id QBOpenedLiveSlideActionOwner(UIViewController *feed,NSDictionary *expected,id *argument) {
    if(argument)*argument=nil;
    Class type=NSClassFromString(@"IESLiveRoomSlideViewModel");
    if(!type||!expected)return nil;
    SEL action=NSSelectorFromString(@"clickDislikeActionInRoom:");
    UIView *root=feed.viewIfLoaded;
    UICollectionView *centeredPager=nil;
    id cellRoom=QBOpenedFeedbackCellRoomWithPager(feed,NO,&centeredPager);
    id current=QBGet(feed,@"currentRoom");
    id live=QBGet(feed,@"currentLiveRoom");
    id roomModel=QBGet(feed,@"currentLiveRoomModel");
    id observed=[QBObservedOpenLiveSlideModels objectForKey:feed];
    NSArray *models=@[QBGet(feed,@"gatedViewModel")?:NSNull.null,
        QBGet(feed,@"viewModel")?:NSNull.null,observed?:NSNull.null];
    BOOL sawOwner=NO;
    for(id model in models){
        if(![model isKindOfClass:type]||!QBTraceHookSignature([model methodSignatureForSelector:action],@[@"@"]))continue;
        sawOwner=YES;
        id pager=QBGet(model,@"collectionView");
        if(pager&&(![pager isKindOfClass:UICollectionView.class]||![(UIView *)pager isDescendantOfView:root]))continue;
        id shown=QBGet(model,@"currentShowingRoom");
        NSDictionary *state=QBLiveRoomSnapshot(shown);
        if(state&&!QBFeedbackRoomMatches(expected,state))continue;
        // Use an existing room object, not a synthesized room or a nearby cell.
        // The controller's active model and the centered nested renderer can
        // expose different wrapper types for the same verified stream.
        for(id value in @[current?:NSNull.null,cellRoom?:NSNull.null,shown?:NSNull.null,
                          live?:NSNull.null,roomModel?:NSNull.null]){
            if(!QBFeedbackRoomMatches(expected,QBLiveRoomSnapshot(value)))continue;
            if(model==observed&&!pager&&!state)continue;
            if(argument)*argument=value;
            return model;
        }
    }
    // A nested audience model may not be exposed by either controller getter.
    // Only use a model observed on the exact centered cell's pager, with a
    // matching current room. Never manufacture a model or pick between two.
    NSArray *lifecycleModels=centeredPager?[[QBOpenLiveModelsByPager objectForKey:centeredPager] allObjects]:nil;
    id resolved=nil, resolvedRoom=nil;
    NSString *binding=@"Centered LIVE feedback pager unavailable";
    if(centeredPager&&!lifecycleModels.count)binding=@"No mounted LIVE feedback owner";
    else if(lifecycleModels.count)binding=@"Mounted LIVE feedback owner did not match";
    if(centeredPager&&QBFeedbackRoomMatches(expected,QBLiveRoomSnapshot(cellRoom))){
        for(id model in lifecycleModels){
            if(![model isKindOfClass:type]||!QBTraceHookSignature([model methodSignatureForSelector:action],@[@"@"])||
               QBGet(model,@"collectionView")!=centeredPager)continue;
            id shown=QBGet(model,@"currentShowingRoom");
            if(!QBFeedbackRoomMatches(expected,QBLiveRoomSnapshot(shown)))continue;
            if(resolved){resolved=nil;binding=@"Multiple mounted LIVE feedback owners matched";break;}
            resolved=model;
            resolvedRoom=QBLiveUnwrapRoom(shown);
        }
    }
    if(resolved){
        if(argument)*argument=resolvedRoom;
        if(QBDeepDiagnostics())QBTraceEvent(@"Native feedback",
            @"LIVE | Type: observed | Mounted LIVE feedback owner matched centered pager",nil);
        return resolved;
    }
    if(QBDeepDiagnostics())QBTraceEvent(@"Native feedback",[NSString stringWithFormat:
        @"LIVE | Type: observed | %@",binding],nil);
    QBTraceStage(@"Native feedback",sawOwner?@"Target no longer matches":@"Native evidence missing",feed);
    return nil;
}
static BOOL QBLiveOptionalReasonsVisible(UIView *root) {
    if(!root.window||!QBVisible(root))return NO;
    NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:root];
    BOOL stream=NO,creator=NO;
    for(NSUInteger i=0;i<views.count&&i<200;i++){
        UIView *v=views[i];
        if(!QBVisible(v))continue;
        NSString *label=[v isKindOfClass:UILabel.class]?[(UILabel *)v text]:v.accessibilityLabel;
        NSString *choice=QBLiveChoiceForExactLabel(label);
        stream|=[choice isEqual:@"LIVE choice: this stream"];
        creator|=[choice isEqual:@"LIVE choice: this creator"];
        if(stream&&creator)return YES;
        for(UIView *child in v.subviews){if(views.count>=200)break;[views addObject:child];}
    }
    return NO;
}
static UIButton *QBExactLiveStreamFeedbackControl(UIView *root, BOOL verifiedInitialMenu, NSString **selectedChoice) {
    if(selectedChoice)*selectedChoice=nil;
    if(!root.window)return nil;
    NSString *matched=nil;
    UIButton *found=nil;
    NSMutableArray *views=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<views.count;i++){
        UIView *view=views[i];
        if(!QBVisible(view)||!view.userInteractionEnabled)continue;
        if([view isKindOfClass:UIButton.class]){
            UIButton *button=(UIButton *)view;
            NSString *caption=button.currentTitle;
            NSString *label=button.accessibilityLabel;
            NSString *titleChoice=QBLiveShortcutChoice(caption,verifiedInitialMenu);
            NSString *labelChoice=QBLiveShortcutChoice(label,verifiedInitialMenu);
            NSString *choice=titleChoice?:labelChoice;
            if(titleChoice&&labelChoice&&![titleChoice isEqual:labelChoice])continue;
            CGPoint center=[button convertPoint:CGPointMake(CGRectGetMidX(button.bounds),
                CGRectGetMidY(button.bounds)) toView:root.window];
            UIView *hit=choice?[root.window hitTest:center withEvent:nil]:nil;
            if(choice&&button.enabled&&(!caption.length||titleChoice)&&(!label.length||labelChoice)&&
               (hit==button||[hit isDescendantOfView:button])){
                NSSet *targets=button.allTargets;
                id target=targets.anyObject;
                if(!found&&targets.count==1&&target!=NSNull.null){
                    NSString *owner=NSStringFromClass([target class]);
                    NSArray *actions=[button actionsForTarget:target forControlEvent:UIControlEventTouchUpInside];
                    if(([owner hasPrefix:@"IESLive"]||[owner hasPrefix:@"TTKLive"])&&actions.count==1&&
                       [@[@"dislikeAction",@"clickDislikeActionInRoom:",@"clickDislikeActionInSharePanel:"] containsObject:actions.firstObject]){
                        found=button;
                        matched=choice;
                    }else return nil;
                }else return nil;
            }
        }
        for(UIView *child in view.subviews){
            if(views.count>=420)return nil;
            [views addObject:child];
        }
    }
    if(selectedChoice)*selectedChoice=matched;
    return found;
}
- (BOOL)submitDefaultLiveFeedback:(NSDictionary *)room owner:(id)owner roomArgument:(id)argument preview:(BOOL)preview {
    UIViewController *feed=self.feed;
    UIWindow *window=feed.viewIfLoaded.window;
    NSString *account=QBCurrentDramaAccount();
    UIViewController *original=QBPresenter(window);
    SEL action=NSSelectorFromString(argument?@"clickDislikeActionInRoom:":@"dislikeAction");
    if(!QBVerifiedDramaBuild()||!owner||!room||!account.length||!window.isKeyWindow||self.feedbackActive||self.busy||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
       !QBTraceHookSignature([owner methodSignatureForSelector:action],argument?@[@"@"]:@[]))return NO;
    self.feedbackActive=YES;
    NSInteger ticket=++self.feedbackTicket;
    NSUInteger touchGeneration=QBLiveFeedbackTouchGeneration;
    if(!preview)QBRecordExactNativeLiveChoice(@"Not interested",window);
    QBTraceEvent(@"Native feedback",preview?@"For You | Type: requested | Diag: Not interested":
        @"LIVE | Type: requested | Diag: Not interested",nil);
    if(argument){
        QBTraceEvent(@"Native feedback",[NSString stringWithFormat:
            @"LIVE | Type: requested | Diag: Not interested | UI class: %@ | UI class: %@ | Native selector: %@",
            QBDiagClass(owner),QBDiagClass(argument),NSStringFromSelector(action)],nil);
        ((void(*)(id,SEL,id))objc_msgSend)(owner,action,argument);
    }else ((void(*)(id,SEL))objc_msgSend)(owner,action);
    // Never force a pager action or choose a reason. If the native action
    // presents a known optional sheet for this exact room, use its own dismissal.
    __weak QBController *weakSelf=self;
    __block BOOL dismissed=NO;
    for(NSNumber *sample in @[@0,@80,@180,@350,@600,@950,@1400]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,sample.longLongValue*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            QBController *control=weakSelf;
            if(!control||control.feedbackTicket!=ticket||!control.feedbackActive)return;
            if(sample.integerValue==1400){control.feedbackActive=NO;return;}
            if(dismissed||QBLiveFeedbackTouchGeneration!=touchGeneration||!window.isKeyWindow||control.feed!=feed||
               UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
               ![account isEqual:QBCurrentDramaAccount()])return;
            UIViewController *sheet=QBPresenter(window);
            Class feedSheet=NSClassFromString(@"AWEIMLongPressViewController");
            Class audienceSheet=NSClassFromString(@"AWEIMLongPressAudienceViewController");
            BOOL typedSheet=(feedSheet&&[sheet isKindOfClass:feedSheet])||
                (audienceSheet&&[sheet isKindOfClass:audienceSheet]);
            if(!typedSheet||sheet==original||sheet.isBeingDismissed||
               sheet.viewIfLoaded.window!=window||!QBLiveOptionalReasonsVisible(sheet.viewIfLoaded)||
               !QBHasTypedAction(sheet,@"dismissViewController"))return;
            NSDictionary *current=preview?QBForYouFeedbackRoom(QBCurrentPost(feed,NO)):
                QBLiveRoomSnapshot(QBOpenedFeedbackCellRoom(feed,YES));
            if(!QBFeedbackRoomMatches(room,current))return;
            dismissed=YES;
            ((void(*)(id,SEL))objc_msgSend)(sheet,NSSelectorFromString(@"dismissViewController"));
            QBTraceStage(@"Native feedback",@"Popup dismissal requested",sheet);
        });
    }
    return YES;
}
- (void)tapLiveStreamFeedback:(UIButton *)sender {
    UIViewController *vc=self.feed;
    UIWindow *window=vc.viewIfLoaded.window;
    if(sender!=self.feedbackPosition.button||sender.hidden||self!=QBActiveLiveHost||
       self.searchPlayback||self.busy||self.feedbackActive||self.dragging||
       !window.isKeyWindow||!QBLiveOpenedSurface(vc)||QBLiveIsMoving(vc)||
       QBLivePlaybackCoverVisible(vc)||QBLivePendingExternalOpen())return;
    NSDictionary *room=QBOpenedFeedbackRoom(vc);
    id argument=nil;
    id audience=QBOpenedLiveSlideActionOwner(vc,room,&argument);
    if(audience&&argument&&[self submitDefaultLiveFeedback:room owner:audience roomArgument:argument preview:NO])return;
    if([self submitDefaultLiveFeedback:room owner:QBOpenedLiveDefaultOwner(vc,room) roomArgument:nil preview:NO])return;
    NSString *choice=nil;
    NSString *account=QBCurrentDramaAccount();
    UIButton *native=room&&account.length?QBExactLiveStreamFeedbackControl(vc.viewIfLoaded,NO,&choice):nil;
    if(native&&[account isEqual:QBCurrentDramaAccount()]&&QBFeedbackRoomMatches(room,QBOpenedFeedbackRoom(vc))){
        self.feedbackActive=YES;
        NSInteger ticket=++self.feedbackTicket;
        QBRecordExactNativeLiveChoice(choice,window);
        [native sendActionsForControlEvents:UIControlEventTouchUpInside];
        __weak QBController *weakSelf=self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,1400*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            QBController *control=weakSelf;
            if(control.feedbackTicket==ticket)control.feedbackActive=NO;
        });
        return;
    }
    QBTraceEvent(@"Native feedback",@"LIVE | Type: skipped | Diag: Feedback choice unverified",nil);
    [self feedbackNotice:@"TikTok’s one-tap action wasn’t available for this LIVE."];
}
- (void)tapFeedback:(UIButton *)sender{
    if(self.liveHostPlayback){[self tapLiveStreamFeedback:sender];return;}
    QBTraceAction(@"Not interested",@"Gray button tapped.",nil);
    if(self.busy||self.feedbackActive||QBPendingFeedback.feedbackActive||self.dragging||self.searchPlayback){
        QBTraceAction(@"Not interested",@"Skipped: busy or unsupported playback surface.",nil);return;
    }
    UIView *root=self.feed.viewIfLoaded;
    UIWindow *window=root.window;
    if(!QBVisible(root)||!window.isKeyWindow||self.feed.presentedViewController||
       !QBVerifiedForYou(self.feed)||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        QBTraceAction(@"Not interested",@"Skipped: feed is not visible or has another screen open.",nil);return;
    }
    id post=QBCurrentPost(self.feed,NO);
    NSString *postID=[QBPostID(post) copy];
    BOOL nativePreview=QBVisibleForYouLivePreview(post,root)!=nil;
    if(nativePreview){
        NSDictionary *room=QBForYouFeedbackRoom(post);
        if([self submitDefaultLiveFeedback:room owner:QBForYouLiveDefaultOwner(self.feed,post,room) roomArgument:nil preview:YES])return;
        QBTraceEvent(@"Native feedback",@"For You | Type: skipped | Diag: Feedback choice unverified",nil);
        [self feedbackNotice:@"TikTok’s one-tap action wasn’t available for this LIVE preview."];
        return;
    }
    if(!postID.length||!QBFeedbackSignalInstalled){
        QBTraceAction(@"Not interested",@"Could not verify native feedback for this post.",nil);
        [self feedbackNotice:@"Could not verify native feedback for this post."];
        return;
    }
    // A creator badge is not proof that the current feed item is an opened LIVE.
    // For non-regular items, require TikTok's own eligible action bound to this
    // exact model. Never use the regular video transport as a LIVE fallback.
    BOOL liveMarked=QBGetTrue(post,NSSelectorFromString(@"isLive"))||
        QBGetTrue(post,NSSelectorFromString(@"isLiveRoom"));
    BOOL recorded=liveMarked&&QBForYouRecordedFeedbackCell(post,root);
    if(!QBFeedbackMayUsePost(liveMarked,recorded)){
        QBTraceEvent(@"Native feedback",@"For You | Type: skipped | Diag: Feedback choice unverified",nil);
        [self feedbackNotice:@"TikTok’s one-tap action wasn’t available for this LIVE preview."];
        return;
    }
    BOOL regular=QBPostIsRegularVideo(post)||recorded;
    BOOL requireBoundOwner=recorded||!regular;
    id owner=QBFeedbackOwner(post,requireBoundOwner);
    NSString *path=recorded?@"LIVE badge on verified recorded post":(owner?@"Feed video: native feedback eligible":
        (regular?@"Feed video: using native feedback fallback":@"Feed item: native feedback unavailable"));
    BOOL deep=QBDeepDiagnostics();
    NSUInteger operation=deep?++QBTimelineSequence:0;
    NSUInteger visit=QBTrackPlayback(self.feed,@"foryou",postID,@"For You").number;
    QBFlowAt(@"Not interested",owner||regular?@"evaluated":@"skipped",path,visit,operation,CACurrentMediaTime());
    if(!owner&&!regular){
        [self feedbackNotice:@"TikTok did not expose a verified Not interested action for this item."];
        return;
    }
    if(!QBFeedbackPostMatches(postID,QBPostID(QBCurrentPost(self.feed,NO))))return;
    self.window=window;
    QBTraceAction(@"Not interested",owner?@"Invoking native feed feedback.":@"Invoking TikTok feedback transport.",QBDirectTarget(QBAuthor(post)));
    self.feedbackActive=YES;
    self.feedbackPostID=postID;
    self.feedbackOperation=operation;
    self.feedbackVisit=visit;
    QBFlowAt(@"Not interested",@"requested",@"BlockTok feedback",self.feedbackVisit,self.feedbackOperation,CACurrentMediaTime());
    QBFlowAt(@"Not interested",@"observed",@"Not interested",self.feedbackVisit,self.feedbackOperation,CACurrentMediaTime());
    QBPendingFeedback=self;
    NSInteger ticket=++self.feedbackTicket;
    BOOL started=NO;
    @try{
        id current=QBCurrentPost(self.feed,NO);
        BOOL same=QBModelsMatch(current,post)&&!QBVisibleForYouLivePreview(current,root)&&
            (!recorded||QBForYouRecordedFeedbackCell(current,root));
        if(same&&owner&&owner==QBFeedbackOwner(current,requireBoundOwner)){
            ((void(*)(id,SEL,BOOL,id))objc_msgSend)(owner,QBFeedDislikeSelector(),NO,nil);
            started=YES;
        }else if(same&&!owner&&regular)started=QBSubmitDirectFeedback(current,recorded);
    }@catch(__unused NSException *exception){
        started=NO;
    }
    if(!started){
        self.feedbackPostID=nil;self.feedbackActive=NO;QBPendingFeedback=nil;
        QBTraceAction(@"Not interested",@"Native feedback could not be sent.",nil);
        QBFlowAt(@"Not interested",@"failed",@"BlockTok feedback",self.feedbackVisit,self.feedbackOperation,CACurrentMediaTime());
        [self feedbackNotice:@"Native feedback could not be sent."];
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,18*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        if(!self.feedbackActive||self.feedbackTicket!=ticket||!self.feedbackPostID.length)return;
        self.feedbackActive=NO;self.feedbackPostID=nil;
        if(QBPendingFeedback==self)QBPendingFeedback=nil;
        QBTraceAction(@"Not interested",@"Timed out waiting for matching feedback confirmation.",nil);
        QBFlowAt(@"Not interested",@"timeout",@"BlockTok feedback",self.feedbackVisit,self.feedbackOperation,CACurrentMediaTime());
        if(QBFeedbackPostMatches(postID,QBPostID(QBCurrentPost(self.feed,NO))))
            [self feedbackNotice:@"TikTok did not confirm the feedback."];
    });
}

- (QBSearchContent)refreshSearchContentRoute {
    if(!self.searchPlayback||self.busy||![self stableSearchPlayback])return QBSearchContentUnknown;
    id post=QBCurrentPost(self.feed,YES);
    BOOL room=QBSearchInlineLiveRooms(self.feed,self.searchScroll).count>0;
    QBSearchContent kind=QBSearchPlaybackKind(QBSearchDisplayedPlaybackCell(self.feed,self.searchScroll),post,room);
    self.searchInlineLive=kind==QBSearchContentRoom;
    self.liveHostPlayback=self.searchInlineLive;
    return kind;
}
- (NSDictionary *)visibleLiveHost {
    if(self.searchLiveTileMode)return QBSearchLiveTileSnapshot(self.feed,self.searchLiveTile,YES);
    if(!self.searchInlineLive)return QBCurrentLiveHost(self.feed);
    if(self!=QBActiveSearchPlayback||!self.searchDiagnosticSurface||![self stableSearchPlayback])return nil;
    NSArray *rooms=QBSearchInlineLiveRooms(self.feed,self.searchScroll);
    id post=QBCurrentPost(self.feed,YES);
    if(QBSearchPlaybackKind(QBSearchDisplayedPlaybackCell(self.feed,self.searchScroll),post,rooms.count>0)!=QBSearchContentRoom)return nil;
    return QBMatchingTypedRoom(rooms);
}
static void QBRecordFlagScreen(UIView *root, NSString *surface, NSUInteger visit, NSUInteger operation) {
    QBFlagScreenSnapshot(root,surface,visit,operation);

}
- (void)markMissAndBlock:(UIButton *)sender {
    if(!QBDeepDiagnostics()||sender!=self.diagnosticButton||!sender||sender.hidden||self.diagnosticPair.hidden||self.diagnosticPairDragging||self.dragging||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    if(self.searchPlayback){
        UIView *playback=self.feed.viewIfLoaded;
        UIWindow *window=playback.window;
        UIViewController *presenter=QBPresenter(window);
        if(self!=QBActiveSearchPlayback||!self.searchDiagnosticSurface||!window.isKeyWindow||
            !QBCenter(playback,window)||![playback isDescendantOfView:presenter.viewIfLoaded]||
            sender.window!=window||presenter.isBeingDismissed||[presenter isKindOfClass:UIAlertController.class])return;
        QBSearchContent route=[self refreshSearchContentRoute];
        if(self.busy||self.feedbackActive||![self stableSearchPlayback]||route==QBSearchContentUnknown||
            (self.searchInlineLive&&![self visibleLiveHost][@"target"])){
            NSString *reason=(self.busy||self.feedbackActive)?@"Another native action pending":
                (![self stableSearchPlayback]?@"Playback moving":@"Target no longer matches");
            NSUInteger flag=++QBTimelineSequence;
            QBTraceRecordAt(@"Marked miss", [NSString stringWithFormat:@"#%lu Search | Diag: %@",
                (unsigned long)flag,reason],nil,0,nil,CACurrentMediaTime());
            QBRecordFlagScreen(playback,@"search",0,flag);
            [self feedbackNotice:@"Miss recorded. No verified account to block."];
            return;
        }
    }else if(self.busy||self.feedbackActive)return;
    if(self.liveHostPlayback){
        NSDictionary *host=[self visibleLiveHost];
        if(self.searchLiveTileMode){
            if(!host||![host[@"room"] isEqual:self.shownSearchLiveTile[@"room"]]||
                ((host[@"target"]||self.shownSearchLiveTile[@"target"])&&
                 !QBLiveSnapshotMatches(self.shownSearchLiveTile,host)))return;
        }else if(!self.searchInlineLive&&!QBLiveOpenedSurface(self.feed))return;
        NSString *room=host[@"room"],*actor=[QBCurrentDramaAccount() copy];
        NSDictionary *target=host[@"target"];
        QBVisibleVisit *visit=room.length?QBTrackPlayback(self.feed,@"live",room,@"LIVE"):nil;
        NSUInteger operation=++QBTimelineSequence;
        BOOL same=room.length&&target.count&&QBLiveSnapshotMatches(host,[self visibleLiveHost]);
        BOOL eligible=same&&actor.length&&![actor isEqual:target[@"user_id"]];
        NSString *mark=[NSString stringWithFormat:@"#%lu %@ | %@",
            (unsigned long)operation,self.searchLiveTileMode?@"Search LIVE":@"LIVE",
            eligible?@"Marked visible host":@"Target no longer matches"];
        // A LIVE flag adds only the local operation and visit; no public post details.
        QBTraceRecordAt(@"Marked miss",mark,nil,same?visit.number:0,nil,CACurrentMediaTime());
        QBRecordFlagScreen(self.searchLiveTileMode?self.searchLiveTile:self.feed.viewIfLoaded,
            (self.searchLiveTileMode||self.searchInlineLive)?@"teaser":@"live",same?visit.number:0,operation);
        if(!eligible){[self feedbackNotice:@"Miss recorded. No verified LIVE host to block."];return;}
        [self blockTarget:target postID:room sender:self.button automatic:NO shop:NO markedAccount:actor flagOperation:operation];
        return;
    }
    if(![self verifiedDramaSurface]){
        if(self.searchPlayback&&self.searchDiagnosticSurface&&[self stableSearchPlayback]){
            NSUInteger flag=++QBTimelineSequence;
            QBTraceRecordAt(@"Marked miss", [NSString stringWithFormat:@"#%lu Search | Target no longer matches",
                (unsigned long)flag],nil,0,nil,CACurrentMediaTime());
            QBRecordFlagScreen(self.feed.viewIfLoaded,@"search",0,flag);
            [self feedbackNotice:@"Miss recorded. No verified account to block."];
        }
        return;
    }
    UIView *root=self.feed.viewIfLoaded;
    UIWindow *window=root.window;
    UIViewController *presenter=QBPresenter(window);
    if(!window||!presenter.isViewLoaded||![root isDescendantOfView:presenter.view]||
       [presenter isKindOfClass:UIAlertController.class])return;

    CFTimeInterval flaggedAt=CACurrentMediaTime();
    NSUInteger flagOperation=++QBTimelineSequence;
    // Capture before the ordinary manual block path can advance the visible post.
    id post=QBCurrentPost(self.feed,self.searchPlayback), author=QBAuthor(post);
    NSString *postID=QBPostID(post);
    NSDictionary *target=QBDirectTarget(author);
    QBFollowState follow=QBFeedFollowState(author);
    NSDictionary *binding=postID.length?QBShopPostBindings[postID]:nil;
    if(!QBShopBindingMatches(target,binding[@"target"],postID,binding[@"post"],binding[@"products"]))binding=nil;
    NSString *dramaEvidence=nil;
    BOOL drama=QBVerifiedDramaSignalDetail(post,root,&dramaEvidence);
    BOOL shop=QBVerifiedShopSignal(post,root,self.searchPlayback);
    NSString *eligibility=QBCommercePostEligibilityReason(post,NO)?:@"eligible";
    NSMutableArray *visible=[NSMutableArray arrayWithObject:root];
    NSMutableOrderedSet<NSString *> *classes=[NSMutableOrderedSet orderedSet];
    NSMutableOrderedSet<NSString *> *renderers=[NSMutableOrderedSet orderedSet];
    CGRect bounds=window.bounds;
    for(NSUInteger i=0;i<visible.count;i++){
        UIView *view=visible[i];
        if(view.hidden||view.alpha<0.02||!view.window||
           !CGRectIntersectsRect([view convertRect:view.bounds toView:window],bounds))continue;
        NSString *name=QBDiagClass(view);
        if(classes.count<28)[classes addObject:name];
        if(renderers.count<20&&([name containsString:@"Commerce"]||[name containsString:@"Shop"]||
           [name containsString:@"Product"]||[name containsString:@"Anchor"]||[name containsString:@"Drama"]||
           [name containsString:@"Series"]||[name containsString:@"Banner"]))
            [renderers addObject:name];
        for(UIView *child in [view.subviews reverseObjectEnumerator]){
            if(visible.count>=384)break;
            [visible addObject:child];
        }
    }
    NSString *uid=QBDecimalID(target[@"user_id"]);
    NSString *account=QBCurrentDramaAccount();
    BOOL observedIdentity=uid.length&&QBDecimalID(postID).length;
    BOOL attempted=uid.length&&([QBDramaAttemptedAccounts containsObject:uid]||QBHasFeedShopAttempt(QBFeedShopAttempts,account,uid)||QBManualFeedBlockKnown(account,uid));
    BOOL dramaOn=QBDramaConfigured(NSUserDefaults.standardUserDefaults,account);
    BOOL shopOn=QBFeedShoppingConfigured(account);
    BOOL budget=QBDramaAttemptedAccounts.count<8&&(QBLastDramaAttempt<=0||CACurrentMediaTime()-QBLastDramaAttempt>=QBFeedBlockCooldown);
    BOOL actorOK=account.length&&![account isEqual:uid];
    BOOL dramaReady=budget&&actorOK&&![QBDramaPausedActors containsObject:account?:@""];
    BOOL shopReady=actorOK&&QBShopConsentMatches()&&!QBDramaProfileInFlight&&QBFeedCooldownRemaining(CACurrentMediaTime(),QBLastDramaAttempt,QBFeedBlockCooldown)==0;
    NSString *dramaReason=QBMissReason(QBVerifiedDramaBuild(),dramaOn,observedIdentity,attempted,follow,drama,dramaReady,self.dramaCheckQueued);
    BOOL shopHeld=shopOn&&QBFeedShopPaused(NSUserDefaults.standardUserDefaults,account);
    NSString *shopReason=QBMissReason(QBShopSupported(),shopOn,observedIdentity,attempted,follow,shop,shopReady,self.shopCheckQueued);
    NSString *surface=self.searchPlayback?@"search":@"foryou";
    QBVisibleVisit *visit=QBTrackPlayback(self.feed,surface,postID,self.searchPlayback?@"Search":@"For You");
    id stillVisible=QBCurrentPost(self.feed,self.searchPlayback);
    id pager=QBGet(self.feed,@"tableView");
    UIScrollView *list=[pager isKindOfClass:UIScrollView.class]?pager:nil;
    BOOL stable=self.searchPlayback?[self stableSearchPlayback]:
        list&&!list.tracking&&!list.dragging&&!list.decelerating;
    BOOL same=stable&&root.window==window&&QBFlagMatches(postID,target,QBPostID(stillVisible),QBDirectTarget(QBAuthor(stillVisible)));
    if(!QBFlagEvidence)QBFlagEvidence=[NSMutableDictionary dictionary];
    if(QBFlagEvidence.count>=16){
        NSNumber *oldest=[QBFlagEvidence.allKeys valueForKeyPath:@"@min.self"];
        [QBFlagEvidence removeObjectForKey:oldest];
    }
    QBFlagEvidence[@(flagOperation)]=QBFlagPublicEvidence(root,visible,post,author,target,same,shop,drama);
    NSString *mark=[NSString stringWithFormat:
        @"#%lu %@ | postClass=%@ authorClass=%@ | follow=%@ | drama=%@ shop=%@ commerce=%@ | compact=%d configured=%d presented=%d products=%lu exposure=%d | dramaOn=%d shopOn=%d pending=%d/%d attempted=%d batch=%lu | decision at mark: Drama=%@; Shop=%@ | drama evidence: %@ | visible renderer classes: %@ | other visible classes: %@",
        (unsigned long)flagOperation,self.searchPlayback?@"Search":@"For You",
        QBDiagClass(post),QBDiagClass(author),follow==QBFollowing?@"following":(follow==QBNotFollowing?@"not following":@"unknown"),
        drama?@"matched":@"not matched",shop?@"matched":@"not matched",eligibility,
        [binding[@"renderer"] boolValue],binding!=nil,[binding[@"presented"] boolValue],(unsigned long)[binding[@"products"] count],
        QBShopNativeFlag(post,@"didTrackExposeProductAnchorShow",YES),
        dramaOn,shopOn,self.dramaCheckQueued,self.shopCheckQueued,
        attempted,(unsigned long)QBDramaAttemptedAccounts.count,dramaReason,shopReason,drama?@"verified":dramaEvidence,
        renderers.count?[renderers.array componentsJoinedByString:@", "]:@"none matched",
        [classes.array componentsJoinedByString:@", "]];
    if(shopHeld)mark=[mark stringByAppendingString:@" | Diag: Shop transport hold"];
    else if(shopOn&&QBShopNetworkCooling(NSUserDefaults.standardUserDefaults,account,NSDate.date.timeIntervalSince1970))
        mark=[mark stringByAppendingString:@" | Diag: Shop network cooldown"];
    if([dramaEvidence isEqual:@"Native Series cell matched"])
        mark=[mark stringByAppendingString:@" | Diag: Native Series cell matched"];
    QBTraceRecordAt(@"Marked miss",mark,nil,same?visit.number:0,nil,flaggedAt);
    BOOL teaser=QBGetTrue(post,NSSelectorFromString(@"isLive"))||QBGetTrue(post,NSSelectorFromString(@"isLiveRoom"));
    QBRecordFlagScreen(root,teaser?@"teaser":surface,same?visit.number:0,flagOperation);
    if(!drama)QBObserveDramaRuntime(post,renderers.array);
    if(!observedIdentity||!account.length||!same){[self feedbackNotice:@"Miss recorded. No verified account to block."];return;}
    [self blockTarget:target postID:postID sender:self.button automatic:NO shop:NO markedAccount:account flagOperation:flagOperation];
}
- (void)tap:(UIButton *)sender{
    if(self.dragging)return;
    if(self.searchPlayback){
        UIView *root=self.feed.viewIfLoaded;
        UIWindow *window=root.window;
        UIViewController *presenter=QBPresenter(window);
        if(sender!=self.button||self!=QBActiveSearchPlayback||!self.searchDiagnosticSurface||!window.isKeyWindow||
            !QBCenter(root,window)||![root isDescendantOfView:presenter.viewIfLoaded]||
            sender.window!=window||presenter.isBeingDismissed||[presenter isKindOfClass:UIAlertController.class]||
            UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
        NSString *reason=nil,*notice=nil;
        if(self.busy||self.feedbackActive){reason=@"Another native action pending";notice=@"Another BlockTok action is still in progress.";}
        else if(![self stableSearchPlayback]){reason=@"Playback moving";notice=@"Wait for the Search video to settle, then tap Block again.";}
        if(reason){
            QBTraceRecordAt(@"Search", [NSString stringWithFormat:@"#%lu Search | Type: skipped | Diag: %@",
                (unsigned long)++QBTimelineSequence,reason],nil,0,nil,CACurrentMediaTime());
            [self feedbackNotice:notice];
            return;
        }
        if([self refreshSearchContentRoute]==QBSearchContentUnknown){
            QBTraceStage(@"Search",@"Target no longer matches",self.feed);
            [self feedbackNotice:@"Could not verify the current Search result. No block was sent."];
            return;
        }
    }else if(self.busy||self.feedbackActive)return;
    self.window=self.feed.view.window;
    if(!self.window||!QBVisible(self.feed.view))return;
    if(self.liveHostPlayback){
        NSDictionary *host=[self visibleLiveHost];
        if(self.searchLiveTileMode&&!QBLiveSnapshotMatches(self.shownSearchLiveTile,host)){
            [self feedbackNotice:@"The Search LIVE tile changed. No block was sent."];
            return;
        }
        if(!host[@"target"]){QBSetLiveCheck(@"Screen detected, but host identity was incomplete or changed.");[self feedbackNotice:@"TikTok hasn’t provided a verifiable LIVE host yet. No block was sent."];return;}
        if(QBDeepDiagnostics()&&sender==self.button&&!self.searchLiveTileMode){
            QBTraceObservedLiveRoom(host);
            QBLastLiveManualTapAt=CACurrentMediaTime();
            QBLastLiveManualTapVisit=QBObservedRoom&&[QBLiveTraceRoomLabels[host[@"room"]] unsignedIntegerValue]==QBObservedRoom?QBObservedVisit:0;
            QBLastLiveManualTapController=self.feed;
        }
        [self blockTarget:host[@"target"] postID:host[@"room"] sender:sender automatic:NO];
        return;
    }
    id post=QBCurrentPost(self.feed,self.searchPlayback);
    if(self.searchPlayback&&QBSearchPlaybackKind(QBSearchDisplayedPlaybackCell(self.feed,self.searchScroll),post,
        QBSearchInlineLiveRooms(self.feed,self.searchScroll).count>0)!=QBSearchContentPost){
        QBTraceStage(@"Search",@"Target no longer matches",self.feed);
        [self feedbackNotice:@"Could not verify the current Search result. No block was sent."];
        return;
    }
    NSDictionary *target=QBDirectTarget(QBAuthor(post));
    NSString *postID=QBPostID(post);
    if(!target||!postID.length){
        if(self.searchPlayback){
            QBTraceStage(@"Search",QBSearchDisplayedPlaybackCell(self.feed,self.searchScroll)?@"Target no longer matches":@"Playback not centered",self.feed);
            [self feedbackNotice:@"TikTok hasn’t provided a verified creator for this video. No block was sent."];
        }else [self status:@"This post did not expose a verifiable account ID and username. No block was sent."];
        return;
    }
    [self blockTarget:target postID:postID sender:sender automatic:NO];
}
- (void)livePageSwiped:(UIPanGestureRecognizer *)pan {
    if(pan!=self.livePagePan||pan.state!=UIGestureRecognizerStateEnded||!QBLiveOpenedSurface(self.feed))return;
    CGPoint distance=[pan translationInView:self.feed.viewIfLoaded];
    if(fabs(distance.y)<24||fabs(distance.y)<=fabs(distance.x))return;
    // Reopen the app's own consecutive-attempt budget only. A platform
    // challenge or uncertain block still keeps the account-level pause.
    QBLiveShopConfirmedStreak=0;
    QBTraceLive(@"Manual page swipe; checking the next visible LIVE.");
    self.nextDramaProbeAt=0;
    QBRecheckSettledLive(self.feed);
}
- (void)considerSearchInlineLive {
    if(!self.searchInlineLive||self.busy||self.dragging||self.dramaCheckQueued||
        !QBVerifiedDramaBuild()||!QBLiveShoppingConsentMatches())return;
    NSDictionary *first=[self visibleLiveHost];
    NSString *room=first[@"room"], *account=[QBCurrentDramaAccount() copy];
    if(!first[@"target"]||!account.length)return;
    CFTimeInterval now=CACurrentMediaTime();
    if(![self.liveProbeRoom isEqual:room]){
        self.liveProbeRoom=room;
        self.liveProbeUntil=now+QBLiveProbeWindow(QBLiveShopConfirmedStreak);
        self.nextDramaProbeAt=0;
    }
    if(now>self.liveProbeUntil||now<self.nextDramaProbeAt)return;
    self.nextDramaProbeAt=now+0.45;
    NSArray *rooms=QBSearchInlineLiveRooms(self.feed,self.searchScroll);
    QBVisibleVisit *visit=QBTrackPlayback(self.feed,@"live",room,@"LIVE");
    BOOL proof=QBLiveShoppingEvidenceForRooms(self.searchScroll,rooms,first);
    QBFlow(visit,@"LIVE",@"evaluated",proof?@"Room Shop proof observed":@"Native evidence missing");
    NSString *uid=first[@"target"][@"user_id"];
    if(QBConfirmedPlaybackBlockKnown(account,uid)||!proof||!QBMayAutoBlockDramaProfile(account,QBCurrentDramaAccount(),uid,proof)||
       [QBLiveShopAttemptedHosts containsObject:uid]||QBLiveManualBlockKnown(account,uid)||
       QBLiveFollowStateForRooms(rooms,first)!=QBNotFollowing||QBLivePendingExternalOpen()||
       QBLivePlaybackCoverVisible(self.feed))return;
    self.dramaCheckQueued=YES;
    __weak QBController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        QBController *c=weakSelf;
        c.dramaCheckQueued=NO;
        if(!c.searchInlineLive||!QBLiveShoppingConsentMatches()||![account isEqual:QBCurrentDramaAccount()]||
           !QBLiveSnapshotMatches(first,[c visibleLiveHost]))return;
        [c blockTarget:first[@"target"] postID:room sender:c.button automatic:YES];
    });
}
- (void)searchScrollChanged:(UIPanGestureRecognizer *)pan {
    if(pan!=self.searchScroll.panGestureRecognizer)return;
    if(pan.state==UIGestureRecognizerStateBegan){
        self.searchRefreshTicket++;
        self.searchUserGesture++;
        self.searchBindingPage=nil;
        self.searchBindingEpoch++;
        self.searchPagerPending=NO;
        return;
    }
    if(pan.state!=UIGestureRecognizerStateEnded&&pan.state!=UIGestureRecognizerStateCancelled&&
       pan.state!=UIGestureRecognizerStateFailed)return;
    NSUInteger ticket=++self.searchRefreshTicket;
    __weak QBController *weakSelf=self;
    for(NSNumber *wait in @[@0.08,@0.24,@0.48,@0.90,@1.60,@2.60]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(wait.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            QBController *controller=weakSelf;
            if(controller&&controller.searchRefreshTicket==ticket&&controller.feed.viewIfLoaded.window)
                QBRefreshSearchOverlay(controller.feed);
        });
    }
}
static BOOL QBSearchNavigationOnTop(UIViewController *feed) {
    for(UIViewController *vc=feed;vc;vc=vc.parentViewController){
        UINavigationController *nav=vc.navigationController;
        if(nav&&[nav.viewControllers containsObject:vc]&&nav.topViewController!=vc)return NO;
    }
    return feed!=nil;
}
- (void)watchSearchPageBinding:(UIView *)page {
    if(!page||self.searchBindingPage==page)return;
    self.searchBindingPage=page;
    NSUInteger epoch=++self.searchBindingEpoch,gesture=self.searchUserGesture;
    __weak QBController *weakSelf=self;
    __weak UIView *weakPage=page;
    for(NSNumber *delay in @[@0.30,@0.75,@1.55,@2.80]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            QBController *c=weakSelf;
            UIView *pageNow=weakPage;
            if(!c||c!=QBActiveSearchPlayback||!pageNow||epoch!=c.searchBindingEpoch||gesture!=c.searchUserGesture||
                !c.searchDiagnosticSurface||![c stableSearchPlayback]||
                QBSearchDisplayedPlaybackCell(c.feed,c.searchScroll)!=pageNow)return;
            QBRefreshSearchOverlay(c.feed);
        });
    }
}
- (BOOL)stableSearchPlayback {
    if(!self.searchPlayback||!self.searchScroll||!QBSearchContext(self.feed)||!QBSearchNavigationOnTop(self.feed))return NO;
    UIScrollView *scroll=self.searchScroll;
    if(!scroll.window||![scroll isDescendantOfView:self.feed.viewIfLoaded])return NO;
    if(scroll.tracking||scroll.dragging||scroll.decelerating)return NO;
    CALayer *shown=scroll.layer.presentationLayer;
    CGFloat pixel=1.0/MAX(1.0,scroll.window.screen.scale);
    return !shown||(fabs(shown.bounds.origin.x-scroll.layer.bounds.origin.x)<=pixel&&
                   fabs(shown.bounds.origin.y-scroll.layer.bounds.origin.y)<=pixel);
}
- (void)traceSearchAdvance:(NSUInteger)operation originalPost:(NSString *)original
                     pager:(UIScrollView *)pager expectedIndex:(NSIndexPath *)expected {
    if(!operation||!QBDeepDiagnostics())return;
    QBVisibleVisit *visit=objc_getAssociatedObject(self.feed,&QBVisibleVisitKey);
    NSUInteger fromVisit=visit.number;
    NSUInteger gesture=self.searchUserGesture;
    QBFlowAt(@"Search",@"pager_request",@"Search next item requested",fromVisit,operation,CACurrentMediaTime());
    __weak QBController *weakSelf=self;
    __weak UIScrollView *weakPager=pager;
    for(NSNumber *delay in @[@0.45,@1.60]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            QBController *c=weakSelf;
            UIScrollView *list=weakPager;
            if(!QBDeepDiagnostics())return;
            NSString *stage=@"Search settlement unobserved";
            if(c&&gesture!=c.searchUserGesture)stage=@"Search pager skipped after item or gesture changed";
            else if(c&&c==QBActiveSearchPlayback&&list&&list==c.searchScroll&&c.feed.viewIfLoaded.window.isKeyWindow&&
               UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&[c stableSearchPlayback]){
                CGPoint center=CGPointMake(CGRectGetMidX(list.bounds),CGRectGetMidY(list.bounds));
                NSIndexPath *centered=[list isKindOfClass:UICollectionView.class]?
                    [(UICollectionView *)list indexPathForItemAtPoint:center]:[(UITableView *)list indexPathForRowAtPoint:center];
                NSString *shown=QBPostID(QBCurrentPost(c.feed,YES));
                if(shown.length&&centered){
                    if(QBFeedbackPostMatches(original,shown))stage=@"Search original post still centered";
                    else if([centered isEqual:expected])stage=@"Search expected index centered on different post";
                    else stage=@"Search other index centered on different post";
                }
            }
            BOOL settled=[stage isEqual:@"Search expected index centered on different post"]||
                [stage isEqual:@"Search other index centered on different post"];
            QBTraceRecordAt(@"Search",[NSString stringWithFormat:
                @"#%lu Search | Type: %@ | Diag: %@ | Diag: %@",
                (unsigned long)operation,settled?@"settled":@"not_verified",stage,delay.doubleValue<1?
                @"Search early settlement sample":@"Search late settlement sample"],nil,fromVisit,nil,CACurrentMediaTime());
            if(settled)QBFlowAt(@"Search",@"playback",QBPlaybackEvidence(c.feed.viewIfLoaded),fromVisit,operation,CACurrentMediaTime());
        });
    }
}
- (BOOL)searchStillDisplaysConfirmedPost:(NSString *)postID target:(NSDictionary *)target cell:(UIView *)cell {
    id visible=QBCurrentPost(self.feed,YES);
    return QBConfirmedSearchPageMatches(postID,QBPostID(visible),[target isEqual:QBDirectTarget(QBAuthor(visible))],
        QBSearchNativeDisplayingPostID(self.feed,self.searchScroll,cell),cell!=nil);
}
- (BOOL)advanceSearchAfterBlock:(NSString *)expectedPost target:(NSDictionary *)target trace:(NSUInteger)trace {
    return [self advanceSearchAfterBlock:expectedPost target:target trace:trace cell:nil];
}
- (BOOL)advanceSearchAfterBlock:(NSString *)expectedPost target:(NSDictionary *)target trace:(NSUInteger)trace cell:(UIView *)confirmedCell {
    if(![self stableSearchPlayback]||!self.button.window.isKeyWindow||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
    UIView *root=self.feed.viewIfLoaded;
    UIViewController *presenter=QBPresenter(root.window);
    if(!presenter.isViewLoaded||[presenter isKindOfClass:UIAlertController.class]||![root isDescendantOfView:presenter.view])return NO;
    if(![self searchStillDisplaysConfirmedPost:expectedPost target:target cell:confirmedCell]||
       self.searchPagerPending||self!=QBActiveSearchPlayback)return NO;
    UIScrollView *scroll=self.searchScroll;
    Class detail=NSClassFromString(@"AWENewAwemeDetailTableViewController");
    SEL nativeSelect=NSSelectorFromString(@"selectNextItem");
    BOOL native=[self.feed isKindOfClass:detail]&&QBHasBooleanGetter(self.feed,nativeSelect);
    SEL nextPage=NSSelectorFromString(@"scrollToNextVideo");
    NSMethodSignature *sig=[self.feed methodSignatureForSelector:nextPage];
    BOOL fallback=sig.numberOfArguments==2&&sig.methodReturnType[0]=='v';
    if(!native&&!fallback)return NO;
    if(!self.searchDiagnosticSurface||presenter.isBeingDismissed)return NO;
    CGPoint center=CGPointMake(CGRectGetMidX(scroll.bounds),CGRectGetMidY(scroll.bounds));
    NSIndexPath *next=nil;
    if([scroll isKindOfClass:UICollectionView.class]){
        UICollectionView *list=(UICollectionView *)scroll;
        NSIndexPath *shown=[list indexPathForItemAtPoint:center];
        if(!shown||shown.item+1>=[list numberOfItemsInSection:shown.section])return NO;
        next=[NSIndexPath indexPathForItem:shown.item+1 inSection:shown.section];
        UICollectionViewLayoutAttributes *current=[list layoutAttributesForItemAtIndexPath:shown];
        UICollectionViewLayoutAttributes *following=[list layoutAttributesForItemAtIndexPath:next];
        if(!current||!following||!QBSearchAdvanceGeometry(scroll.bounds,current.frame,following.frame))return NO;
    }else if([scroll isKindOfClass:UITableView.class]){
        UITableView *list=(UITableView *)scroll;
        UIView *page=QBSearchDisplayedPlaybackCell(self.feed,scroll);
        NSIndexPath *shown=[page isKindOfClass:UITableViewCell.class]?[list indexPathForCell:(UITableViewCell *)page]:nil;
        if(!shown||shown.section>=[list numberOfSections])return NO;
        if(shown.row+1<[list numberOfRowsInSection:shown.section])
            next=[NSIndexPath indexPathForRow:shown.row+1 inSection:shown.section];
        // On the verified detail controller, let TikTok select the next
        // result, including differently sized or not-yet-materialized rows.
        if(!native&&(!next||!QBSearchAdvanceGeometry(scroll.bounds,[list rectForRowAtIndexPath:shown],
            [list rectForRowAtIndexPath:next])))return NO;
    }else return NO;
    // The host pager, not UIKit's generic centering API, selects the next
    // playback item. Unsupported Search pagers stay put rather than half-scroll.
    self.searchPagerPending=YES;
    self.searchPagerSourcePost=expectedPost;
    NSUInteger gesture=self.searchUserGesture,epoch=++self.searchPagerEpoch;
    UIView *initial=QBSearchDisplayedPlaybackCell(self.feed,scroll);
    NSIndexPath *initialRow=[scroll isKindOfClass:UITableView.class]&&[initial isKindOfClass:UITableViewCell.class]?
        [(UITableView *)scroll indexPathForCell:(UITableViewCell *)initial]:nil;
    CGPoint initialOffset=scroll.contentOffset;
    BOOL accepted=native&&QBGetTrue(self.feed,nativeSelect);
    if(!accepted){
        // A native rejection is not an accepted scroll; never send both
        // commands if playback has already moved or the gesture is active.
        if(!fallback||![self stableSearchPlayback]||
            ![self searchStillDisplaysConfirmedPost:expectedPost target:target cell:confirmedCell]){
            self.searchPagerPending=NO;return NO;
        }
        ((void(*)(id,SEL))objc_msgSend)(self.feed,nextPage);
    }
    [self traceSearchAdvance:trace originalPost:expectedPost pager:scroll expectedIndex:next];
    __weak QBController *weakSelf=self;
    __weak UIScrollView *weakScroll=scroll;
    __weak UIView *weakInitial=initial;
    __weak UIView *weakConfirmedCell=confirmedCell;
    if(accepted&&fallback&&initialRow){
        // Some versions report that the request was accepted before the
        // table actually takes it. Retry exactly once only when the same
        // registered row is still stationary and displayed.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,800*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            QBController *c=weakSelf;
            UITableView *list=(UITableView *)weakScroll;
            UIView *original=weakInitial;
            if(!c||c!=QBActiveSearchPlayback||!c.searchDiagnosticSurface||c.searchPagerEpoch!=epoch||
                c.searchUserGesture!=gesture||!c.searchPagerPending||c.busy||list!=c.searchScroll||
                !list.window.isKeyWindow||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
                ![c stableSearchPlayback]||!original||QBSearchDisplayedPlaybackCell(c.feed,list)!=original||
                ![[list indexPathForCell:(UITableViewCell *)original] isEqual:initialRow]||
                hypot(list.contentOffset.x-initialOffset.x,list.contentOffset.y-initialOffset.y)>1.0||
                ![c searchStillDisplaysConfirmedPost:expectedPost target:target cell:weakConfirmedCell])return;
            UIViewController *top=QBPresenter(list.window);
            if(!top.isViewLoaded||top.isBeingDismissed||[top isKindOfClass:UIAlertController.class]||
                ![c.feed.viewIfLoaded isDescendantOfView:top.viewIfLoaded])return;
            NSMethodSignature *currentSig=[c.feed methodSignatureForSelector:nextPage];
            if(currentSig.numberOfArguments!=2||currentSig.methodReturnType[0]!='v')return;
            ((void(*)(id,SEL))objc_msgSend)(c.feed,nextPage);
            [c traceSearchAdvance:trace originalPost:expectedPost pager:list expectedIndex:next];
        });
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,1500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        QBController *c=weakSelf;
        if(c&&c.searchPagerEpoch==epoch)c.searchPagerPending=NO;
    });
    return YES;
}

- (void)retrySearchAdvanceAfterConfirmation:(NSString *)postID target:(NSDictionary *)target
    actor:(NSString *)actor gesture:(NSUInteger)gesture automatic:(BOOL)automatic shop:(BOOL)shop trace:(NSUInteger)trace cell:(UIView *)cell {
    if(!actor.length||!postID.length||!target.count)return;
    __weak UIView *confirmedCell=cell;
    const NSInteger generation=self.generation;
    __weak QBController *weakSelf=self;
    __block BOOL tried=NO;
    for(NSNumber *delay in @[@0.14,@0.45,@0.9,@1.5]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            QBController *c=weakSelf;
            if(tried||!c||c.generation!=generation||c.searchPagerPending)return;
            BOOL allowed=[actor isEqual:QBCurrentDramaAccount()]&&(!automatic||(shop?QBShopConsentMatches():QBDramaConsentMatches()));
            BOOL onPost=[c searchStillDisplaysConfirmedPost:postID target:target cell:confirmedCell];
            if(!QBSearchMayRetryAdvance(c==QBActiveSearchPlayback&&c.searchDiagnosticSurface,allowed,c.busy,gesture,
                c.searchUserGesture,postID,onPost?postID:nil)||![c stableSearchPlayback])return;
            tried=YES;
            [c advanceSearchAfterBlock:postID target:target trace:trace cell:confirmedCell];
        });
    }
}
- (BOOL)pagePastConfirmedFeedCreator:(NSDictionary *)target post:(NSString *)postID actor:(NSString *)actor
                              visit:(QBVisibleVisit *)visit lane:(NSString *)lane {
    NSString *creator=target[@"user_id"];
    if(!postID.length||!creator.length||![actor isEqual:QBCurrentDramaAccount()])return NO;
    if(self.lastConfirmedFeedPage&&![self.lastConfirmedFeedPage[2] isEqual:postID])
        self.lastConfirmedFeedPage=nil;
    if(self.searchPlayback&&self.searchPagerPending&&self.searchPagerSourcePost.length&&
       ![self.searchPagerSourcePost isEqual:postID]&&[self stableSearchPlayback])
        self.searchPagerPending=NO;
    if(!QBConfirmedPlaybackBlockKnown(actor,creator))return NO;
    // No block is submitted here. Do not interrupt pending actions or a gesture.
    if(!QBConfirmedRepeatMayPage(QBConfirmedPlaybackBlocks,actor,creator,postID,self.lastConfirmedFeedPage)||
       self.busy||self.feedbackActive||QBAutoSendLease||QBDramaProfileInFlight||
       (self.searchPlayback&&self.searchPagerPending))return YES;
    id visible=QBCurrentPost(self.feed,self.searchPlayback);
    if(!QBFlagMatches(postID,target,QBPostID(visible),QBDirectTarget(QBAuthor(visible))))return YES;
    NSUInteger operation=QBVisitOperation(visit,lane);
    self.lastConfirmedFeedPage=@[actor,creator,postID];
    QBFlow(visit,lane,@"observed",@"Creator block previously confirmed");
    if(self.searchPlayback){
        if(![self advanceSearchAfterBlock:postID target:target trace:operation])
            QBFlow(visit,lane,@"skipped",@"Native pager unavailable");
    }else{
        SEL next=NSSelectorFromString(@"scrollToNextVideo");
        NSMethodSignature *sig=[self.feed methodSignatureForSelector:next];
        if(sig.numberOfArguments==2&&sig.methodReturnType[0]=='v'){
            QBFlow(visit,lane,@"pager_request",@"Creator block previously confirmed");
            ((void(*)(id,SEL))objc_msgSend)(self.feed,next);
        }else QBFlow(visit,lane,@"skipped",@"Native pager unavailable");
    }
    [self recheckFeedAfterConfirmedBlock:postID actor:actor operation:operation visit:visit.number lane:lane];
    return YES;
}
- (BOOL)pagePastConfirmedLiveHost:(NSDictionary *)host actor:(NSString *)actor visit:(QBVisibleVisit *)visit {
    NSString *room=host[@"room"],*creator=host[@"target"][@"user_id"];
    if(!room.length||!creator.length||![actor isEqual:QBCurrentDramaAccount()])return NO;
    if(self.lastConfirmedLivePage&&![self.lastConfirmedLivePage[2] isEqual:room])
        self.lastConfirmedLivePage=nil;
    if(!QBConfirmedPlaybackBlockKnown(actor,creator))return NO;
    if(self!=QBActiveLiveHost||self.searchInlineLive||!QBLiveShoppingConsentMatches()||
       !QBConfirmedRepeatMayPage(QBConfirmedPlaybackBlocks,actor,creator,room,self.lastConfirmedLivePage)||
       self.busy||QBAutoSendLease||QBLivePendingExternalOpen()||QBLivePlaybackCoverVisible(self.feed)||
       !QBLiveSnapshotMatches(host,QBCurrentLiveHost(self.feed)))return YES;
    self.lastConfirmedLivePage=@[actor,creator,room];
    QBFlow(visit,@"LIVE",@"observed",@"Creator block previously confirmed");
    if(QBTraceLiveAdvance(self.feed,room,host[@"target"],QBVisitOperation(visit,@"LIVE")))
        QBLiveCheckAfterBlock(self.feed,room,QBVisitOperation(visit,@"LIVE"));
    else QBFlow(visit,@"LIVE",@"skipped",@"Native pager unavailable");
    return YES;
}
- (BOOL)verifiedDramaSurface {
    if(QBLiveOpenedSurface(QBActiveLiveHost.feed))return NO;
    if(self.searchPlayback){
        if(self!=QBActiveSearchPlayback||self.searchInlineLive||!self.searchDiagnosticSurface||![self stableSearchPlayback])return NO;
        id post=QBCurrentPost(self.feed,YES);
        return QBSearchPlaybackKind(QBSearchDisplayedPlaybackCell(self.feed,self.searchScroll),post,
            QBSearchInlineLiveRooms(self.feed,self.searchScroll).count>0)==QBSearchContentPost;
    }
    if(self!=QBActiveFeed||!QBVerifiedForYou(self.feed))return NO;
    QBController *search=QBActiveSearchPlayback;
    return !search||!QBVisible(search.feed.viewIfLoaded);
}
- (BOOL)readyForDramaCheck {
    return [self readyForDramaObservation:NO];
}
- (BOOL)readyForDramaObservation:(BOOL)observation {
    NSString *reason=nil;
    if(![self verifiedDramaSurface]||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)reason=@"Playback not visible";
    else if(!observation&&(self.busy||self.feedbackActive||QBAutoSendLease||QBDramaProfileInFlight))reason=@"Another native action pending";
    else if(self.dragging)reason=@"Playback moving";
    else if(!QBVerifiedDramaBuild())reason=@"Unsupported TikTok build";
    else if(!QBDramaConsentMatches())reason=@"Auto-block disabled";
    else if(QBDramaAttemptedAccounts.count>=8)reason=@"Short Drama session limit";
    else if(!observation&&QBFeedCooldownRemaining(CACurrentMediaTime(),QBLastDramaAttempt,QBFeedBlockCooldown)>0)reason=@"Block cooldown";
    if(reason){
        QBTraceStage(self.searchPlayback?@"Search · Short Drama":@"For You · Short Drama",reason,self.feed);
        return NO;
    }
    UIView *root=self.feed.viewIfLoaded;
    UIViewController *presenter=QBPresenter(root.window);
    if(!root.window)reason=@"Playback not visible";
    else if(!root.window.isKeyWindow)reason=@"Playback window not key";
    else if(!QBCenter(root,root.window))reason=@"Playback not centered";
    else if(!presenter||[presenter isKindOfClass:UIAlertController.class]||presenter.isBeingDismissed||
            !presenter.isViewLoaded||![root isDescendantOfView:presenter.view])reason=@"Popup visible";
    if(reason){QBTraceStage(self.searchPlayback?@"Search · Short Drama":@"For You · Short Drama",reason,presenter?:self.feed);return NO;}
    id list=QBGet(self.feed,@"tableView");
    if([list isKindOfClass:UIScrollView.class]){
        UIScrollView *scroll=list;
        if(scroll.tracking||scroll.dragging||scroll.decelerating){QBTraceStage(self.searchPlayback?@"Search · Short Drama":@"For You · Short Drama",@"Playback moving",scroll);return NO;}
    }
    return YES;
}
- (void)considerDrama {
    if(self.dramaCheckQueued||
       !QBVerifiedDramaBuild()||![self verifiedDramaSurface]||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    CFTimeInterval now=CACurrentMediaTime();
    if(now<self.nextDramaProbeAt)return;
    self.nextDramaProbeAt=now+QBFeedProbeSpacing;
    NSString *actor=[QBCurrentDramaAccount() copy];
    if(!actor.length||!QBDramaConsentMatches())return;
    self.dramaCheckQueued=YES;
    __weak QBController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,QBFeedSettleMillis*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        QBController *controller=weakSelf;
        if(![actor isEqual:QBCurrentDramaAccount()]||![controller readyForDramaObservation:YES]){
            controller.dramaCheckQueued=NO;
            return;
        }
        id post=QBCurrentPost(controller.feed,controller.searchPlayback);
        NSString *postID=[QBPostID(post) copy];
        NSDictionary *target=QBDirectTarget(QBAuthor(post));
        NSString *uid=target[@"user_id"];
        NSString *scope=controller.searchPlayback?@"Search · Short Drama":@"For You · Short Drama";
        NSString *lane=controller.searchPlayback?@"Search":scope;
        BOOL search=controller.searchPlayback;
        QBVisibleVisit *visit=QBTrackPlayback(controller.feed,search?@"search":@"foryou",postID,lane);
        if([controller pagePastConfirmedFeedCreator:target post:postID actor:actor visit:visit lane:lane]){
            controller.dramaCheckQueued=NO;return;
        }
        NSString *evidence=nil;
        BOOL dramaProof=QBVerifiedDramaSignalDetail(post,controller.feed.viewIfLoaded,&evidence);
        if(dramaProof){
            QBFlow(visit,lane,@"signal",@"Drama proof observed");
            if([evidence isEqual:@"Native Series cell matched"])QBTraceStage(scope,evidence,controller.feed);
        }
        QBFlow(visit,lane,@"evaluated",dramaProof?@"Drama proof observed":@"Native evidence missing");
        QBTraceAction(scope,dramaProof?@"Native drama evidence detected.":
            [NSString stringWithFormat:@"No qualifying native drama signal: %@.",evidence],target);
        if(controller.searchPlayback)
            QBLastSearchDramaCheck=dramaProof?@"Native Short Drama evidence found.":evidence;
        BOOL attempted=uid.length&&[QBDramaAttemptedAccounts containsObject:uid];
        NSString *activeAccount=QBCurrentDramaAccount();
        if(attempted||!QBMayAutoBlockDrama(actor,activeAccount,uid,postID,postID,dramaProof)){
            NSString *reason=attempted?@"Target already attempted":
                (!uid.length||!postID.length||[uid isEqual:activeAccount]?@"Target no longer matches":
                (![actor isEqual:activeAccount]?@"Auto-block disabled":@"Native evidence missing"));
            QBFlow(visit,lane,@"skipped",reason);
            controller.dramaCheckQueued=NO;return;
        }
        QBFollowState relationship=QBFeedFollowState(QBAuthor(post));
        if(relationship!=QBNotFollowing){
            QBFlow(visit,lane,@"skipped",relationship==QBFollowing?@"Creator protected":@"Follow status unavailable");
            controller.dramaCheckQueued=NO;
            NSString *reason=relationship==QBFollowing?@"Short Drama skipped: you follow this creator.":
                @"Short Drama skipped: follow status unavailable.";
            QBTraceAction(scope,reason,target);
            if(controller.searchPlayback)QBLastSearchDramaCheck=reason;
            if(![controller.lastDramaNoticePost isEqual:postID]&&(controller.searchPlayback||relationship==QBFollowing)){
                controller.lastDramaNoticePost=postID;
                [controller feedbackNotice:reason];
            }
            return;
        }
        QBFlow(visit,lane,@"eligible",nil);
        controller.dramaCheckQueued=NO;
        [controller queueVerifiedFeedPost:post target:target actor:actor shop:NO visit:visit.number
            operation:QBVisitOperation(visit,lane)];
    });
}

- (BOOL)readyForShopCheck {
    return [self readyForShopObservation:NO];
}
- (BOOL)readyForShopObservation:(BOOL)observation {
    NSString *reason=nil;
    NSString *scope=self.searchPlayback?@"Search · Shop":@"For You · Shop";
    if(![self verifiedDramaSurface]||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)reason=@"Playback not visible";
    else if(!observation&&(QBDramaProfileInFlight||self.busy||self.feedbackActive||QBAutoSendLease))reason=@"Another native action pending";
    else if(self.dragging)reason=@"Playback moving";
    else if(!QBShopSupported())reason=@"Unsupported TikTok build";
    else {
        NSString *account=QBCurrentDramaAccount();
        if(!account.length)reason=@"Shop account unverified";
        else if(!QBFeedShoppingConfigured(account))reason=@"Shop setting off";
        else if(QBFeedShopPaused(NSUserDefaults.standardUserDefaults,account))reason=@"Shop transport hold";
        else if(QBShopNetworkCooling(NSUserDefaults.standardUserDefaults,account,NSDate.date.timeIntervalSince1970))
            reason=@"Shop network cooldown";
    }
    if(reason){QBTraceStage(scope,reason,self.feed);return NO;}
    UIView *root=self.feed.viewIfLoaded;
    UIViewController *presenter=QBPresenter(root.window);
    if(!root.window)reason=@"Playback not visible";
    else if(!root.window.isKeyWindow)reason=@"Playback window not key";
    else if(!QBCenter(root,root.window))reason=@"Playback not centered";
    else if(!presenter||[presenter isKindOfClass:UIAlertController.class]||presenter.isBeingDismissed||
            !presenter.isViewLoaded||![root isDescendantOfView:presenter.view])reason=@"Popup visible";
    if(reason){QBTraceStage(scope,reason,presenter?:self.feed);return NO;}
    id list=self.searchPlayback?self.searchScroll:QBGet(self.feed,@"tableView");
    if(![list isKindOfClass:UIScrollView.class])return NO;
    UIScrollView *scroll=list;
    if(scroll.tracking||scroll.dragging||scroll.decelerating){QBTraceStage(scope,@"Playback moving",scroll);return NO;}
    return YES;
}
// Some native commerce cards finish configuring after the first settled
// playback check. Re-observe only the same visible item, never promote UI
// classes or text to Shop proof, and let the ordinary send guards run again.
- (void)recheckMissingShopEvidence:(NSString *)postID target:(NSDictionary *)target
                          account:(NSString *)account generation:(NSInteger)generation {
    if(!postID.length||!target.count||!account.length||[self.shopEvidenceRetryPost isEqual:postID])return;
    self.shopEvidenceRetryPost=postID;
    NSUInteger ticket=++self.shopEvidenceRetryTicket;
    __weak QBController *weakSelf=self;
    for(NSNumber *delay in @[@0.30,@0.75,@1.6]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            QBController *active=weakSelf;
            if(!active||active.shopEvidenceRetryTicket!=ticket||![active readyForShopCheck])return;
            id shown=QBCurrentPost(active.feed,active.searchPlayback);
            if(!QBShopEvidenceRetryMatches(account,QBCurrentDramaAccount(),postID,QBPostID(shown),target,
                QBDirectTarget(QBAuthor(shown)),generation,active.generation))return;
            if(active.shopCheckQueued)return;
            active.nextShopProbeAt=0;
            [active considerShop];
        });
    }
}
- (void)considerShop {
    if(self.shopCheckQueued||!QBShopSupported()||self!=(self.searchPlayback?QBActiveSearchPlayback:QBActiveFeed)||
       !QBFeedShoppingConfigured(QBCurrentDramaAccount())||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    CFTimeInterval now=CACurrentMediaTime();
    if(now<self.nextShopProbeAt)return;
    self.nextShopProbeAt=now+(self.searchPlayback?0.17:0.25);
    NSInteger generation=self.generation;
    NSString *actor=[QBCurrentDramaAccount() copy];
    if(!actor.length)return;
    self.shopCheckQueued=YES;
    __weak QBController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(self.searchPlayback?40:90)*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        QBController *controller=weakSelf;
        controller.shopCheckQueued=NO;
        if(!controller||![actor isEqual:QBCurrentDramaAccount()]||![controller readyForShopObservation:YES])return;
        BOOL search=controller.searchPlayback;
        id post=QBCurrentPost(controller.feed,search);
        NSString *postID=[QBPostID(post) copy];
        NSDictionary *target=QBDirectTarget(QBAuthor(post));
        NSString *uid=target[@"user_id"];
        NSString *lane=search?@"Search · Shop":@"For You · Shop";
        NSString *proof=@"Shop proof observed";
        QBVisibleVisit *visit=QBTrackPlayback(controller.feed,search?@"search":@"foryou",postID,lane);
        if([controller pagePastConfirmedFeedCreator:target post:postID actor:actor visit:visit lane:lane])return;
        NSString *missing=nil;
        BOOL shopDetected=QBVerifiedShopSignalDetail(post,controller.feed.viewIfLoaded,search,&missing);
        if(shopDetected)QBFlow(visit,lane,@"signal",proof);
        QBFlow(visit,lane,@"evaluated",shopDetected?proof:missing);
        QBTraceAction(lane,shopDetected?@"Native Shop product card verified.":(target?@"No native Shop product binding for the current post.":@"No verified post or creator."),target);
        BOOL attempted=uid.length&&([QBDramaAttemptedAccounts containsObject:uid]||
            QBHasFeedShopAttempt(QBFeedShopAttempts,actor,uid)||QBManualFeedBlockKnown(actor,uid));
        NSString *activeAccount=QBCurrentDramaAccount();
        if(attempted||!QBMayAutoBlockDrama(actor,activeAccount,uid,postID,postID,shopDetected)){
            NSString *reason=attempted?@"Target already attempted":
                (!uid.length||!postID.length||[uid isEqual:activeAccount]?@"Target no longer matches":
                (![actor isEqual:activeAccount]?@"Auto-block disabled":missing));
            QBFlow(visit,lane,@"skipped",reason);
            if(!attempted&&!shopDetected&&([missing isEqual:@"Native evidence missing"]||
                [missing isEqual:@"Shop anchor owner mismatch"]||[missing isEqual:@"Playback not centered"]))
                [controller recheckMissingShopEvidence:postID target:target account:actor generation:generation];
            return;
        }
        QBFollowState follow=QBFeedFollowState(QBAuthor(post));
        if(follow!=QBNotFollowing){
            QBFlow(visit,lane,@"skipped",follow==QBFollowing?@"Creator protected":@"Follow status unavailable");
            QBTraceAction(lane,follow==QBFollowing?@"Protected: you follow this creator.":@"Protected: follow status unavailable.",target);
            return;
        }
        QBFlow(visit,lane,@"eligible",nil);
        double remaining=QBFeedCooldownRemaining(CACurrentMediaTime(),QBLastDramaAttempt,QBFeedBlockCooldown);
        if(remaining>0){
            QBFlow(visit,lane,@"skipped",@"Block cooldown");
            QBTraceAction(lane,@"Shop matched; waiting for block cooldown.",target);
        }
        [controller queueVerifiedFeedPost:post target:target actor:actor shop:YES visit:visit.number
            operation:QBVisitOperation(visit,lane)];
    });
}
- (void)scheduleFeedDrain:(NSTimeInterval)delay {
    if(self.feedDrainScheduled||!self.verifiedFeedQueue.count)return;
    self.feedDrainScheduled=YES;
    __weak QBController *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        QBController *c=weakSelf;
        c.feedDrainScheduled=NO;
        [c drainVerifiedFeedQueue];
    });
}
- (void)queueVerifiedFeedPost:(id)post target:(NSDictionary *)target actor:(NSString *)actor
                        shop:(BOOL)shop visit:(NSUInteger)visit operation:(NSUInteger)operation {
    NSString *postID=[QBPostID(post) copy],*uid=target[@"user_id"];
    if(!postID.length||!uid.length||!actor.length||[uid isEqual:actor]||self.liveHostPlayback)return;
    if(!self.verifiedFeedQueue)self.verifiedFeedQueue=[NSMutableArray array];
    for(NSDictionary *row in self.verifiedFeedQueue)
        if([row[@"actor"] isEqual:actor]&&[row[@"target"][@"user_id"] isEqual:uid])return;
    NSString *lane=self.searchPlayback?(shop?@"Search · Shop":@"Search"):(shop?@"For You · Shop":@"For You · Short Drama");
    if(self.verifiedFeedQueue.count>=4){
        QBFlowAt(lane,@"skipped",@"Another native action pending",visit,operation,CACurrentMediaTime());return;
    }
    // This method is called only after native proof and an explicit
    // not-following result on the displayed post.
    BOOL liveCommercePreview=shop&&!self.searchPlayback&&QBForYouLiveCommercePreviewMatches(post,self.feed.viewIfLoaded,target);
    NSDictionary *row=@{@"post":post,@"postID":postID,@"target":[target copy],@"actor":actor,
        @"shop":@(shop),@"liveCommercePreview":@(liveCommercePreview),@"visit":@(visit),@"operation":@(operation),
        @"expires":@(CACurrentMediaTime()+15.0)};
    [self.verifiedFeedQueue addObject:row];
    QBTraceEvent(lane,@"Verified post queued",nil);
    if(QBFeedCooldownRemaining(CACurrentMediaTime(),QBLastDramaAttempt,QBFeedBlockCooldown)>0)
        QBFlowAt(lane,@"observed",@"Block cooldown",visit,operation,CACurrentMediaTime());
    [self scheduleFeedDrain:0.05];
}
- (void)drainVerifiedFeedQueue {
    UIWindow *window=self.feed.viewIfLoaded.window;
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||!window.isKeyWindow||
        self!=(self.searchPlayback?QBActiveSearchPlayback:QBActiveFeed)||!QBVisible(self.feed.viewIfLoaded)){
        [self.verifiedFeedQueue removeAllObjects];
        return;
    }
    NSString *actor=QBCurrentDramaAccount();
    CFTimeInterval now=CACurrentMediaTime();
    for(NSUInteger i=self.verifiedFeedQueue.count;i>0;i--){
        NSDictionary *row=self.verifiedFeedQueue[i-1];
        BOOL shop=[row[@"shop"] boolValue];
        if(![row[@"actor"] isEqual:actor]||QBConfirmedPlaybackBlockKnown(actor,row[@"target"][@"user_id"])||now>=[row[@"expires"] doubleValue]||
           !(shop?QBShopConsentMatches():QBDramaConsentMatches()))
            [self.verifiedFeedQueue removeObjectAtIndex:i-1];
    }
    if(!self.verifiedFeedQueue.count)return;
    if(self.busy||self.dragging||self.feedbackActive||QBAutoSendLease||QBDramaProfileInFlight){
        [self scheduleFeedDrain:0.20];return;
    }
    double cooldown=QBFeedCooldownRemaining(now,QBLastDramaAttempt,QBFeedBlockCooldown);
    if(cooldown>0){[self scheduleFeedDrain:cooldown+0.025];return;}
    while(self.verifiedFeedQueue.count){
        NSString *visible=QBPostID(QBCurrentPost(self.feed,self.searchPlayback));
        NSUInteger index=QBFeedQueuePreferredIndex(self.verifiedFeedQueue,visible,CACurrentMediaTime());
        NSDictionary *next=self.verifiedFeedQueue[index];
        BOOL shop=[next[@"shop"] boolValue];
        if(!shop&&QBDramaAttemptedAccounts.count>=8){[self.verifiedFeedQueue removeObjectAtIndex:index];continue;}
        if(!(shop?[self readyForShopCheck]:[self readyForDramaCheck])){
            [self scheduleFeedDrain:0.25];return;
        }
        [self.verifiedFeedQueue removeObjectAtIndex:index];
        self.sendingFeedCandidate=next;
        [self blockTarget:next[@"target"] postID:next[@"postID"] sender:self.button automatic:YES shop:shop];
        self.sendingFeedCandidate=nil;
        break;
    }
    [self scheduleFeedDrain:0.20];
}

- (void)recheckFeedAfterConfirmedBlock:(NSString *)postID actor:(NSString *)actor
    operation:(NSUInteger)operation visit:(NSUInteger)visit lane:(NSString *)lane {
    if(!actor.length||!postID.length)return;
    __weak QBController *weakSelf=self;
    __block BOOL seenNext=NO;
    NSArray *delays=self.searchPlayback?@[@0.12,@0.32,@0.65,@1.15,@2.1,@3.15]:@[@0.25,@0.65,@1.15,@2.1];
    for(NSNumber *delay in delays){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            QBController *active=weakSelf;
            if(seenNext||!active||![actor isEqual:QBCurrentDramaAccount()]||![active verifiedDramaSurface])return;
            if(active.searchPlayback&&(active.shopCheckQueued||active.busy||QBAutoSendLease))return;
            NSString *next=QBPostID(QBCurrentPost(active.feed,active.searchPlayback));
            if(next.length&&![next isEqual:postID]){
                if(active.shopCheckQueued||active.dramaCheckQueued)return;
                seenNext=YES;
                active.nextShopProbeAt=0;
                active.nextDramaProbeAt=0;
                if(!active.searchPlayback){
                    QBFlowAt(lane,@"settled",@"Visible item changed",visit,operation,CACurrentMediaTime());
                    QBFlowAt(lane,@"playback",QBPlaybackEvidence(active.feed.viewIfLoaded),visit,operation,CACurrentMediaTime());
                }
                [active considerDrama];
                [active considerShop];
            }
        });
    }
}
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic {
    [self blockTarget:target postID:postID sender:sender automatic:automatic shop:NO];
}
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic shop:(BOOL)shop {
    [self blockTarget:target postID:postID sender:sender automatic:automatic shop:shop markedAccount:nil];
}
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic shop:(BOOL)shop markedAccount:(NSString *)markedAccount {
    [self blockTarget:target postID:postID sender:sender automatic:automatic shop:shop markedAccount:markedAccount flagOperation:0];
}
- (void)blockTarget:(NSDictionary *)target postID:(NSString *)postID sender:(UIButton *)sender automatic:(BOOL)automatic shop:(BOOL)shop
       markedAccount:(NSString *)markedAccount flagOperation:(NSUInteger)flagOperation {
    if(automatic&&self.searchLiveTileMode)return;
    NSDictionary *queued=automatic&&!self.liveHostPlayback?self.sendingFeedCandidate:nil;
    if(queued&&(![queued[@"postID"] isEqual:postID]||![queued[@"target"] isEqual:target]||
               [queued[@"shop"] boolValue]!=shop))return;
    if(automatic&&QBAutoSendLease){
        if(QBDeepDiagnostics())QBTraceAction(self.liveHostPlayback?@"LIVE · Shop":(shop?@"For You · Shop":@"Short Drama"),
            @"Automatic candidate blocked by playback: busy=1 | another verified block is awaiting reply.",target);
        return;
    }
    if(QBDramaProfileInFlight||self.busy||self.dragging||self.feedbackActive||
       (QBActiveLiveHost!=self&&QBActiveLiveHost.busy)||
       (self.liveHostPlayback&&(QBActiveFeed.busy||QBActiveFeed.feedbackActive||QBActiveSearchPlayback.busy))||
       (shop&&(!automatic||![self readyForShopCheck]||
        QBFeedCooldownRemaining(CACurrentMediaTime(),QBLastDramaAttempt,QBFeedBlockCooldown)>0)))return;
    BOOL liveAuto=automatic&&self.liveHostPlayback;
    BOOL inlineLive=self.searchInlineLive;
    NSString *traceScope=self.liveHostPlayback?(liveAuto?@"LIVE · Shop":@"LIVE · Block"):
        (self.searchPlayback?(automatic?(shop?@"Search · Shop":@"Search · Short Drama"):@"Search · Block"):
         (automatic?(shop?@"For You · Shop":@"For You · Short Drama"):@"For You · Block"));
    NSString *lane=self.liveHostPlayback?@"LIVE":(self.searchPlayback&&!shop?@"Search":traceScope);
    NSString *surface=self.liveHostPlayback?@"live":(self.searchPlayback?@"search":@"foryou");
    QBVisibleVisit *seen=objc_getAssociatedObject(self.feed,&QBVisibleVisitKey);
    if(![seen.identity isEqual:postID])seen=nil;
    NSUInteger originalVisit=queued?[queued[@"visit"] unsignedIntegerValue]:seen.number;
    NSUInteger recordedOperation=[queued[@"operation"] unsignedIntegerValue];
    NSUInteger operation=QBDeepDiagnostics()?(flagOperation?:recordedOperation?:((automatic?QBVisitOperation(seen,lane):0)?:++QBTimelineSequence)):0;
    QBTraceAction(traceScope,automatic?@"Automatic block candidate.":@"Manual block requested.",target);
    NSString *liveActor=self.liveHostPlayback?[QBCurrentDramaAccount() copy]:nil;
    NSString *feedActor=automatic&&!self.liveHostPlayback?[QBCurrentDramaAccount() copy]:nil;
    if(self.liveHostPlayback&&(!liveActor.length||[liveActor isEqual:target[@"user_id"]])){
        if(!automatic)[self feedbackNotice:@"Could not verify a different LIVE host account. No block was sent."];
        return;
    }
    self.window=self.feed.viewIfLoaded.window;
    NSString *reason=liveAuto?@"Shopping Ranking":(shop?@"TikTok Shop":@"Drama");
    void (^pauseAutomatic)(NSString *)=^(NSString *message){
        if(shop){
            QBSetFeedShopPaused(NSUserDefaults.standardUserDefaults,feedActor,YES);
            QBFlowAt(lane,@"state",@"Shop transport hold",originalVisit,operation,CACurrentMediaTime());
            [self feedbackNotice:[NSString stringWithFormat:@"Shop blocking is paused; your setting is still on. %@",message]];
            return;
        }else if(liveAuto){
            if(!QBLiveShopAttemptedHosts)QBLiveShopAttemptedHosts=[NSMutableSet set];
            [QBLiveShopAttemptedHosts addObject:target[@"user_id"]];
            QBSetLiveCheck(@"LIVE block was not confirmed; no automatic retry for this host.");
            [self feedbackNotice:@"LIVE block not confirmed. This host will not be retried automatically."];
            return;
        }
        else QBPauseDramaFor(feedActor);
        [self feedbackNotice:[NSString stringWithFormat:@"%@ auto-block paused. %@",reason,message]];
    };
    id manager=QBDirectManager();SEL sel=QBDirectSelector(manager);
    if(!sel){
        QBFlowAt(lane,@"skipped",@"Block bridge unavailable",originalVisit,operation,CACurrentMediaTime());
        QBTraceStage(traceScope,@"Block bridge unavailable",self.feed);
        if(automatic)pauseAutomatic(@"Native block is unavailable.");
        else [self status:@"Native iOS block transport is unavailable on this build. No block was sent."];
        return;
    }
    self.busy=YES;self.generation++;sender.enabled=NO;
    self.confirmedHandle=target[@"handle"];self.profile=nil;
    NSInteger generation=self.generation;
    void (^sendVerifiedBlock)(void)=^{
        id current=self.liveHostPlayback?nil:QBCurrentPost(self.feed,self.searchPlayback);
        BOOL queuedOffscreen=queued&&!QBFeedbackPostMatches(postID,QBPostID(current));
        if([queued[@"liveCommercePreview"] boolValue]&&(queuedOffscreen||
           !QBForYouLiveCommercePreviewMatches(current,self.feed.viewIfLoaded,target))){
            [self finish:nil];return;
        }
        id queuedPost=queued[@"post"];
        if(queuedOffscreen)current=queuedPost;
        BOOL same=self.liveHostPlayback?
            ([liveActor isEqual:QBCurrentDramaAccount()]&&QBLiveSnapshotMatches(@{@"room":postID,@"target":target},
                [self visibleLiveHost])):
            [postID isEqual:QBPostID(current)]&&[target isEqual:QBDirectTarget(QBAuthor(current))];
        if(queued){
            same=same&&QBFeedQueueStillValid([self verifiedDramaSurface],shop?QBShopConsentMatches():QBDramaConsentMatches(),
                CACurrentMediaTime(),[queued[@"expires"] doubleValue],queued[@"actor"],QBCurrentDramaAccount(),
                postID,QBPostID(queuedPost),target,QBDirectTarget(QBAuthor(queuedPost)));
        }
        if(self.searchPlayback&&!self.searchInlineLive){
            UIView *root=self.feed.viewIfLoaded;
            UIWindow *window=root.window;
            UIViewController *top=QBPresenter(window);
            BOOL ownConfirmation=top.isBeingDismissed&&[objc_getAssociatedObject(top,&QBOwnedPresentationKey) boolValue]&&
                [root isDescendantOfView:top.presentingViewController.viewIfLoaded];
            same=same&&self==QBActiveSearchPlayback&&window.isKeyWindow&&[self stableSearchPlayback]&&
                UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&QBCenter(root,window)&&
                (ownConfirmation||(![top isKindOfClass:UIAlertController.class]&&
                    !top.isBeingDismissed&&[root isDescendantOfView:top.viewIfLoaded]));
        }
        if(markedAccount&&self.liveHostPlayback){
            same=same&&[markedAccount isEqual:liveActor]; // The room, host, and current account are already rechecked above.
        }else if(markedAccount){
            UIView *root=self.feed.viewIfLoaded;
            UIViewController *presenter=QBPresenter(root.window);
            id list=QBGet(self.feed,@"tableView");
            UIScrollView *scroll=[list isKindOfClass:UIScrollView.class]?list:nil;
            same=same&&[markedAccount isEqual:QBCurrentDramaAccount()]&&
                ![markedAccount isEqual:target[@"user_id"]]&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
                [self verifiedDramaSurface]&&root.window==self.window&&QBCenter(root,root.window)&&
                !scroll.tracking&&!scroll.dragging&&!scroll.decelerating&&presenter.isViewLoaded&&
                ([root isDescendantOfView:presenter.view]||
                 (presenter.isBeingDismissed&&[objc_getAssociatedObject(presenter,&QBOwnedPresentationKey) boolValue]&&
                  [root isDescendantOfView:presenter.presentingViewController.viewIfLoaded]));
        }
        if(!same){
            QBFlowAt(lane,@"skipped",@"Target no longer matches",originalVisit,operation,CACurrentMediaTime());
            QBTraceAction(traceScope,@"Target changed before sending; no block sent. | Diag: Target no longer matches",target);
            [self finish:self.liveHostPlayback?@"The LIVE room or host changed. No block was sent.":
                @"The visible post changed. No block was sent."];return;
        }
        if(QBDirectSelector(manager)!=sel){[self finish:automatic?nil:@"Native transport changed. No block was sent."];return;}
        NSString *manualFeedActor=!automatic&&!self.liveHostPlayback?[QBCurrentDramaAccount() copy]:nil;
        if(automatic){
            if(liveAuto&&!self.feed.viewIfLoaded.window.isKeyWindow){
                QBTraceAction(traceScope,@"Automatic LIVE block deferred: playback window does not have focus.",target);
                [self finish:nil];
                return;
            }
            if(liveAuto&&(QBLivePendingExternalOpen()||QBLivePlaybackCoverVisible(self.feed))){
                QBTraceAction(traceScope,@"Automatic LIVE block deferred: external open pending or playback cover visible.",target);
                [self finish:nil];
                return;
            }
            QBFollowState follow=QBFeedFollowState(QBAuthor(current));
            if(!self.liveHostPlayback&&follow!=QBNotFollowing){
                QBTraceAction(traceScope,follow==QBFollowing?@"Protected: you follow this creator. | Diag: Creator protected":
                    @"Protected: follow status unavailable. | Diag: Follow status unavailable",target);
                [self finish:nil];return;
            }
            NSString *account=QBCurrentDramaAccount(),*uid=target[@"user_id"];
            if(QBConfirmedPlaybackBlockKnown(account,uid)){
                if(QBDeepDiagnostics())QBTraceAction(traceScope,@"Skipped: creator block already confirmed this session.",target);
                [self finish:nil];
                return;
            }
            NSDictionary *roomHost=liveAuto?@{@"room":postID,@"target":target}:nil;
            NSArray *inlineRooms=liveAuto&&inlineLive?QBSearchInlineLiveRooms(self.feed,self.searchScroll):nil;
            BOOL approved=liveAuto?
                (QBLiveShoppingConsentMatches()&&
                 (inlineLive?QBLiveFollowStateForRooms(inlineRooms,roomHost):QBLiveFollowState(self.feed,roomHost))==QBNotFollowing&&
                 QBMayAutoBlockDramaProfile(liveActor,account,uid,inlineLive?
                     QBLiveShoppingEvidenceForRooms(self.searchScroll,inlineRooms,roomHost):QBLiveShoppingEvidence(self.feed,roomHost))):
                ([self verifiedDramaSurface]&&(shop?QBShopConsentMatches():QBDramaConsentMatches())&&
                 QBMayAutoBlockDrama(feedActor,account,uid,postID,QBPostID(current),
                     queuedOffscreen||(shop?QBVerifiedShopSignal(current,self.feed.viewIfLoaded,self.searchPlayback):
                                            QBVerifiedDramaSignal(current,self.feed.viewIfLoaded))));
            BOOL exhausted=liveAuto?([QBLiveShopAttemptedHosts containsObject:uid]||QBLiveManualBlockKnown(liveActor,uid)):
                (QBFeedAttemptRejected(shop,QBDramaAttemptedAccounts,QBFeedShopAttempts,account,uid)||
                 QBShopUnconfirmedCreator(NSUserDefaults.standardUserDefaults,account,uid));
            if(!approved||exhausted||
               UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
                QBTraceStage(traceScope,exhausted?@"Target already attempted":
                    (UIApplication.sharedApplication.applicationState!=UIApplicationStateActive?@"Playback not visible":@"Native evidence missing"),self.feed);
                [self finish:nil];return;
            }
            if(liveAuto){
                if(!QBLiveShopAttemptedHosts)QBLiveShopAttemptedHosts=[NSMutableSet set];
                [QBLiveShopAttemptedHosts addObject:uid];
                QBSetLiveCheck(@"Verified Shop host; automatic block requested.");
                QBLastLiveShopAttempt=CACurrentMediaTime();
            }else{
                if(shop){
                    if(!QBFeedShopAttempts)QBFeedShopAttempts=[NSMutableSet set];
                    [QBFeedShopAttempts addObject:@[account,uid]];
                }else{
                    if(!QBDramaAttemptedAccounts)QBDramaAttemptedAccounts=[NSMutableSet set];
                    [QBDramaAttemptedAccounts addObject:uid];
                }
                QBLastDramaAttempt=CACurrentMediaTime();
            }
        }
        QBSetCenterGlyph(sender,QBReadableGlyph(QBDiagnosticGlyph(@"hourglass"),UIColor.whiteColor),NO);
        sender.accessibilityLabel=@"BlockTok: Blocking account";
        // Freeze proof before the native call. The callback never classifies the newly visible item.
        NSDictionary *manifestRecord=nil;
        BOOL mayBacktrackShop=NO,mayBacktrackSeries=NO;
        NSDate *manifestObservedAt=nil;
        if(QBManifestAvailableInBuild()){
            BOOL manifestShop=automatic&&(shop||liveAuto),manifestSeries=automatic&&!shop&&!liveAuto;
            if(!automatic&&self.liveHostPlayback){
                NSDictionary *boundRoom=@{@"room":postID,@"target":target};
                manifestShop=inlineLive?QBLiveShoppingEvidenceForRooms(self.searchScroll,
                    QBSearchInlineLiveRooms(self.feed,self.searchScroll),boundRoom):QBLiveShoppingEvidence(self.feed,boundRoom);
            }else if(!automatic){
                manifestShop=QBVerifiedShopSignal(current,self.feed.viewIfLoaded,self.searchPlayback);
                manifestSeries=QBVerifiedDramaSignal(current,self.feed.viewIfLoaded);
                // Save eligibility before a scroll; do not ask the new cell.
                mayBacktrackShop=!manifestShop&&!manifestSeries&&!QBCommercePostEligibilityReason(current,NO);
                mayBacktrackSeries=!manifestShop&&!manifestSeries&&QBOrganicDramaPost(current);
            }
            manifestObservedAt=NSDate.date;
            manifestRecord=QBManifestRecord(target[@"handle"],manifestShop,manifestSeries,automatic,manifestObservedAt);
        }
        QBTraceAction(traceScope,@"Sending native block request.",target);
        BOOL deep=QBDeepDiagnostics();
        NSUInteger traceID=deep?operation:0;
        NSUInteger searchMotionAtSend=self.searchUserGesture;
        __weak UIView *sentSearchCell=self.searchPlayback&&!self.liveHostPlayback&&!queuedOffscreen?
            QBSearchDisplayedPlaybackCell(self.feed,self.searchScroll):nil;
        NSUInteger visitAtSend=queuedOffscreen?originalVisit:QBTrackPlayback(self.feed,surface,postID,lane).number;
        CFTimeInterval sentAt=CACurrentMediaTime();
        if(traceID&&self.liveHostPlayback){
            QBLiveDiagBlock=traceID;QBLiveDiagController=self.feed;QBLiveDiagRoom=[postID copy];
            QBLiveDiagSent=sentAt;QBLiveDiagAuto=automatic;QBLiveDiagReply=nil;QBLiveDiagPager=nil;
            QBLiveDiagReplyAt=0;QBLiveDiagPagerAt=0;QBLiveDiagPagerResultAt=0;
        }
        if(deep)QBTraceRecordAt(@"Block timing",[NSString stringWithFormat:@"#%lu | Type: sent | sent on %@",
            (unsigned long)traceID,traceScope],nil,visitAtSend,nil,sentAt);
        QBFlowAt(lane,@"sent",nil,visitAtSend,traceID,sentAt);
        __block BOOL pagerRequested=NO;
        NSUInteger lease=automatic?++QBAutoSendSequence:0;
        if(lease)QBAutoSendLease=lease;
        BOOL started=QBSubmitBlock(manager,sel,target,^(NSError *error,id response){
            NSInteger status=0;BOOL known=QBExplicitStatus(response,&status);
            BOOL success=!error&&known&&status==0;
            dispatch_async(dispatch_get_main_queue(),^{
                if(deep&&QBDeepDiagnostics()){
                    NSString *result=error?([error.domain isEqualToString:NSURLErrorDomain]?
                        [NSString stringWithFormat:@"network error %ld",(long)error.code]:@"native error"):
                        (known?[NSString stringWithFormat:@"status %ld",(long)status]:@"no explicit status");
                    NSString *stage=error?@"Native reply transport error":(!known?@"Native reply missing status":
                        (success?@"Native reply confirmed":@"Native reply refused"));
                    if(self.liveHostPlayback&&traceID==QBLiveDiagBlock){QBLiveDiagReply=stage;QBLiveDiagReplyAt=CACurrentMediaTime();}
                    BOOL current=self.busy&&self.generation==generation;
                    QBTraceRecordAt(@"Block timing",[NSString stringWithFormat:@"#%lu | Type: %@ | callback after %.0f ms (%@); appState=%ld acceptedByController=%d on %@ | Diag: %@%@",
                        (unsigned long)traceID,success?@"success":@"failed",(CACurrentMediaTime()-sentAt)*1000,result,
                        (long)UIApplication.sharedApplication.applicationState,current,traceScope,stage,
                        current?@"":@" | Diag: Native reply arrived late"],nil,visitAtSend,nil,CACurrentMediaTime());
                }
                if(lease&&QBAutoSendLease==lease)QBAutoSendLease=0;
                if(!self.busy||self.generation!=generation)return;
                if(shop&&self.searchPlayback)QBFlowAt(lane,success?@"success":@"failed",
                    success?@"Native reply confirmed":@"Search Shop block not confirmed",visitAtSend,traceID,CACurrentMediaTime());
                QBTraceAction(traceScope,success?@"TikTok confirmed the block.":(known&&status!=0?@"TikTok declined the block.":@"TikTok block response was not confirmed."),target);
                if(!success){
                    NSString *message=known&&status!=0?[NSString stringWithFormat:@"TikTok declined the block (status %ld). No automatic retry.",(long)status]:@"TikTok did not return a verifiable success response. Check Blocked accounts before retrying.";
                    if(automatic){
                        [self finish:nil];
                        if(shop&&QBShopTransientNetworkError(error)&&
                           QBShopRecordNetworkCooldown(NSUserDefaults.standardUserDefaults,feedActor,
                               target[@"user_id"],NSDate.date.timeIntervalSince1970)){
                            QBFlowAt(lane,@"state",@"Native reply transport error",visitAtSend,traceID,CACurrentMediaTime());
                            QBTraceStage(traceScope,@"Shop network cooldown",self.feed);
                            [self feedbackNotice:@"Shop blocking will retry on other creators after a short connection cooldown."];
                        }else pauseAutomatic(@"Check Blocked accounts before retrying.");
                    }else [self finish:message];
                    return;
                }
                // Explicit native success plus the original target's captured proof only.
                NSDictionary *provedManifestRecord=manifestRecord;
                if(!provedManifestRecord&&(mayBacktrackShop||mayBacktrackSeries)){
                    // Cache entries are independent of diagnostics, keyed to the original post and target.
                    NSDictionary *commerce=QBShopPostBindings[postID];
                    NSDictionary *drama=QBPineDramaPosts[postID];
                    CFTimeInterval now=CACurrentMediaTime();
                    CFTimeInterval commerceTime=[commerce[@"time"] doubleValue],dramaTime=[drama[@"time"] doubleValue];
                    BOOL cachedShop=mayBacktrackShop&&commerceTime>=sentAt&&commerceTime<=now&&now-commerceTime<=30&&
                        [commerce[@"renderer"] boolValue]&&
                        QBShopBindingMatches(target,commerce[@"target"],postID,commerce[@"post"],commerce[@"products"]);
                    BOOL cachedSeries=mayBacktrackSeries&&dramaTime>=sentAt&&dramaTime<=now&&now-dramaTime<=30&&
                        [drama[@"target"] isEqual:target];
                    provedManifestRecord=QBManifestRecord(target[@"handle"],cachedShop,cachedSeries,NO,manifestObservedAt);
                }
                QBManifestEnqueue(provedManifestRecord);
                NSString *confirmedActor=liveActor?:feedActor?:manualFeedActor;
                NSString *confirmedCreator=target[@"user_id"];
                QBRecordConfirmedPlaybackBlock(confirmedActor,confirmedCreator);
                if(confirmedActor.length&&confirmedCreator.length&&postID.length){
                    NSArray *origin=@[confirmedActor,confirmedCreator,postID];
                    if(self.liveHostPlayback)self.lastConfirmedLivePage=origin;
                    else if(!queuedOffscreen)self.lastConfirmedFeedPage=origin;
                }
                if(manualFeedActor.length&&[target[@"user_id"] length]){
                    if(!QBConfirmedManualFeedBlocks)QBConfirmedManualFeedBlocks=[NSMutableOrderedSet orderedSet];
                    [QBConfirmedManualFeedBlocks addObject:@[manualFeedActor,target[@"user_id"]]];
                    if(QBConfirmedManualFeedBlocks.count>128)[QBConfirmedManualFeedBlocks removeObjectAtIndex:0];
                }
                if(!automatic&&liveActor.length&&[target[@"user_id"] length]){
                    if(!QBLiveConfirmedManualBlocks)QBLiveConfirmedManualBlocks=[NSMutableOrderedSet orderedSet];
                    [QBLiveConfirmedManualBlocks addObject:@[liveActor,target[@"user_id"]]];
                    if(QBLiveConfirmedManualBlocks.count>128)[QBLiveConfirmedManualBlocks removeObjectAtIndex:0];
                }
                // Never advance a different post that appeared during the request.
                id visible=self.liveHostPlayback?nil:QBCurrentPost(self.feed,self.searchPlayback);
                 BOOL canAutoAdvance=(!queuedOffscreen||self.searchPlayback)&&(!automatic||([feedActor isEqual:QBCurrentDramaAccount()]&&
                     (shop?QBShopConsentMatches():QBDramaConsentMatches())&&
                     UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
                     ![QBPresenter(self.window) isKindOfClass:UIAlertController.class]));
                if(!pagerRequested&&canAutoAdvance&&!self.liveHostPlayback&&!self.searchPlayback&&[postID isEqual:QBPostID(visible)]&&[target isEqual:QBDirectTarget(QBAuthor(visible))]){
                    SEL next=NSSelectorFromString(@"scrollToNextVideo");NSMethodSignature *sig=[self.feed methodSignatureForSelector:next];
                    if(sig.numberOfArguments==2&&sig.methodReturnType[0]=='v'){
                        QBFlowAt(lane,@"pager_request",nil,visitAtSend,traceID,CACurrentMediaTime());
                        ((void(*)(id,SEL))objc_msgSend)(self.feed,next);
                    }
                }
                [self finish:nil];
                if(!self.liveHostPlayback&&canAutoAdvance)
                    [self recheckFeedAfterConfirmedBlock:postID actor:automatic?feedActor:manualFeedActor
                        operation:traceID visit:visitAtSend lane:lane];
                if(automatic){
                    // A swipe or surface change can finish while the transport is busy.
                    // Wake only current UI detectors: they must prove the new target again.
                    [QBActiveFeed considerDrama];
                    [QBActiveFeed considerShop];
                    [QBActiveSearchPlayback considerDrama];
                    [QBActiveSearchPlayback considerShop];
                    if(QBActiveLiveHost!=self)QBRecheckSettledLive(QBActiveLiveHost.feed);
                }
                 NSString *type=self.liveHostPlayback?(liveAuto?@"LIVE Shop":@"LIVE"):
                     (automatic?(shop?@"TikTok Shop":@"Short Drama"):(flagOperation?@"Flag":@"Manual"));
                 BOOL sameConfirmedPost=self.searchPlayback&&!self.liveHostPlayback?
                     [self searchStillDisplaysConfirmedPost:postID target:target
                        cell:(self.searchUserGesture==searchMotionAtSend?sentSearchCell:nil)]:
                     (QBFeedbackPostMatches(postID,QBPostID(visible))&&[target isEqual:QBDirectTarget(QBAuthor(visible))]);
                 BOOL prior=queued&&(queuedOffscreen||(!sameConfirmedPost&&!pagerRequested));
                 if(prior)type=[NSString stringWithFormat:@"%@, earlier post",type?:@"Automatic"];
                 NSString *notice=QBBlockConfirmationText(target,type);
                 if(self.searchLiveTileMode||inlineLive){
                     [self feedbackNotice:notice];
                }else if(self.liveHostPlayback){
                    QBTraceLiveRoom(@{@"room":postID,@"target":target});
                    if(liveAuto&&!QBLiveShoppingConsentMatches()){
                        QBTraceLive(@"TikTok confirmed the earlier block; playback or LIVE Shop is no longer active.");
                        return;
                    }
                    if(liveAuto){
                        if(QBLiveShopConfirmedStreak<NSUIntegerMax)QBLiveShopConfirmedStreak++;
                        QBSetLiveCheck(@"Shop block confirmed. Checking for the next LIVE.");
                    }
                    else QBTraceLive(@"Manual LIVE block confirmed.");
                    if([liveActor isEqual:QBCurrentDramaAccount()]&&QBLiveShoppingConsentMatches())
                        QBLiveCheckAfterBlock(self.feed,postID,traceID);
                     [self feedbackNotice:notice];
                     if(!pagerRequested&&[liveActor isEqual:QBCurrentDramaAccount()]&&
                       !QBTraceLiveAdvance(self.feed,postID,target,traceID)){
                        __weak UIViewController *weakVC=self.feed;
                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                            UIViewController *vc=weakVC;
                            if(vc&&[liveActor isEqual:QBCurrentDramaAccount()]&&
                               (!liveAuto||QBLiveShoppingConsentMatches()))QBTraceLiveAdvance(vc,postID,target,traceID);
                        });
                    }
                }
                else if(self.searchPlayback){
                     [self feedbackNotice:notice];
                    BOOL sameGesture=self.searchUserGesture==searchMotionAtSend;
                    BOOL eligible=canAutoAdvance&&sameConfirmedPost;
                    UIView *confirmedCell=sameGesture?sentSearchCell:nil;
                    BOOL moved=pagerRequested||(eligible&&sameGesture&&
                        [self advanceSearchAfterBlock:postID target:target trace:traceID cell:confirmedCell]);
                    if(!moved&&eligible)
                        [self retrySearchAdvanceAfterConfirmation:postID target:target actor:(automatic?feedActor:manualFeedActor)
                            gesture:self.searchUserGesture automatic:automatic shop:shop trace:traceID cell:confirmedCell];
                    if(!pagerRequested&&!sameConfirmedPost)QBFlowAt(@"Search",@"skipped",
                        @"Visible item changed",visitAtSend,traceID,CACurrentMediaTime());
                    QBTraceAction(traceScope,moved?@"Requested next search video.":@"No safe next search video was available.",target);
                    if(!shop)QBLastSearchDramaCheck=moved?@"Block confirmed; next search video requested.":
                        @"Block confirmed; no safe next search video was available.";
                }
                 else [self feedbackNotice:notice];
                UINotificationFeedbackGenerator *feedback=[UINotificationFeedbackGenerator new];[feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
            });
        });
        if(!started){
            if(self.liveHostPlayback&&traceID&&traceID==QBLiveDiagBlock)QBLiveDiagReply=@"Block bridge threw or changed";
            if(lease&&QBAutoSendLease==lease)QBAutoSendLease=0;
            QBFlowAt(lane,@"failed",@"Block bridge threw or changed",visitAtSend,traceID,CACurrentMediaTime());
            QBTraceAction(traceScope,@"Block transport did not start. | Diag: Block bridge threw or changed",target);
            if(automatic){[self finish:nil];pauseAutomatic(@"Check Blocked accounts before retrying.");}
            else [self finish:@"Native request could not be started. Check Blocked accounts before retrying."];
            return;
        }
        if(deep)QBTraceEvent(@"Block timing",[NSString stringWithFormat:@"#%lu bridge returned on %@ | Diag: Block send accepted by bridge",
            (unsigned long)traceID,traceScope],nil);
        // Navigation is independent of the native reply but only starts after
        // the request did, while the exact original surface is still visible.
        if(!queuedOffscreen&&![queued[@"liveCommercePreview"] boolValue]&&!self.searchPlayback&&QBMayNavigateInFlight(started,automatic,
              UIApplication.sharedApplication.applicationState==UIApplicationStateActive,QBLivePendingExternalOpen(),
              self.busy&&self.generation==generation)){
            if(liveAuto&&QBLiveShoppingConsentMatches()){
                pagerRequested=QBTraceLiveAdvance(self.feed,postID,target,traceID);
            }else if(!self.liveHostPlayback&&[feedActor isEqual:QBCurrentDramaAccount()]&&
                     (shop?QBShopConsentMatches():QBDramaConsentMatches())&&[self verifiedDramaSurface]){
                UIView *root=self.feed.viewIfLoaded;
                UIViewController *top=QBPresenter(root.window);
                id shown=QBCurrentPost(self.feed,self.searchPlayback);
                if(root.window.isKeyWindow&&QBCenter(root,root.window)&&top.isViewLoaded&&
                   ![top isKindOfClass:UIAlertController.class]&&[root isDescendantOfView:top.view]&&
                   QBFeedbackPostMatches(postID,QBPostID(shown))&&[target isEqual:QBDirectTarget(QBAuthor(shown))]){
                    if(self.searchPlayback)pagerRequested=[self advanceSearchAfterBlock:postID target:target trace:traceID];
                    else{
                        id list=QBGet(self.feed,@"tableView");
                        UIScrollView *scroll=[list isKindOfClass:UIScrollView.class]?list:nil;
                        SEL next=NSSelectorFromString(@"scrollToNextVideo");
                        NSMethodSignature *sig=[self.feed methodSignatureForSelector:next];
                        if(scroll&&!scroll.tracking&&!scroll.dragging&&!scroll.decelerating&&
                           sig.numberOfArguments==2&&sig.methodReturnType[0]=='v'){
                            ((void(*)(id,SEL))objc_msgSend)(self.feed,next);
                            pagerRequested=YES;
                            QBFlowAt(lane,@"pager_request",nil,visitAtSend,traceID,CACurrentMediaTime());
                        }
                    }
                }
            }
        }
        if(deep&&pagerRequested)QBTraceEvent(@"Block timing",
            [NSString stringWithFormat:@"#%lu pager accepted while awaiting block reply on %@ | Diag: Pager advanced before reply",(unsigned long)traceID,traceScope],nil);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{
            if(lease&&QBAutoSendLease==lease)QBAutoSendLease=0;
            if(!self.busy||self.generation!=generation)return;
            if(self.liveHostPlayback&&traceID&&traceID==QBLiveDiagBlock)QBLiveDiagReply=@"Reply timed out";
            QBTraceAction(traceScope,@"Timed out waiting for block confirmation.",target);
            QBFlowAt(@"Block timing",@"timeout",@"Reply timed out",visitAtSend,traceID,CACurrentMediaTime());
            if(automatic){[self finish:nil];pauseAutomatic(@"Check Blocked accounts before retrying.");}
            else [self finish:@"Block request timed out. Check Blocked accounts before retrying."];
        });
    };
    if(!automatic&&QBConfirmBlock())[self requestConfirmation:target[@"handle"] completion:sendVerifiedBlock];
    else sendVerifiedBlock();
}

@end

static void QBRefreshDiagnosticUploadIndicator(void) {
    [QBActiveFeed refreshDiagnosticUploadIndicator];
    [QBActiveSearchPlayback refreshDiagnosticUploadIndicator];
    [QBActiveLiveHost refreshDiagnosticUploadIndicator];
    for(QBController *tile in QBSearchLiveTileControls.allObjects)[tile refreshDiagnosticUploadIndicator];
}
static char QBKey;
static QBOverlayPosition *QBMakeOverlay(QBController *c, UIView *root, BOOL feedback){
    QBOverlayPosition *position=[QBOverlayPosition new];
    UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];
    position.button=b;
    position.key=feedback?QBFeedbackPlacementKey:QBPlacementKey;
    b.translatesAutoresizingMaskIntoConstraints=NO;
    QBOpacityKind kind=feedback?QBOpacityFeedback:QBOpacityBlock;
    QBOverlayPlate(b,QBButtonFaceSize).backgroundColor=QBOpacityColor(QBButtonFill(kind),kind);
    UIImage *glyph=QBReadableGlyph(feedback?QBDiagnosticGlyph(@"xmark"):QBBlockGlyph(),UIColor.whiteColor);
    QBSetCenterGlyph(b,glyph,NO);
    b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentCenter;
    b.contentVerticalAlignment=UIControlContentVerticalAlignmentCenter;
    b.accessibilityLabel=feedback?@"BlockTok: Not interested":@"BlockTok: Block account";
    b.accessibilityHint=feedback?@"Mark this post not interested. Hold for five seconds to open settings. Dragging does not cancel the hold.":@"Block this account. Touch and hold, then drag to move.";
    SEL reset=feedback?@selector(resetFeedbackPosition:):@selector(resetPosition:);
    b.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc] initWithName:@"Reset button position" target:c selector:reset]];
    [b addTarget:c action:(feedback?@selector(tapFeedback:):@selector(tap:)) forControlEvents:UIControlEventTouchUpInside];
    UILongPressGestureRecognizer *drag=[[UILongPressGestureRecognizer alloc] initWithTarget:c action:@selector(moveButton:)];
    drag.minimumPressDuration=QBDragHoldDelay;
    drag.numberOfTouchesRequired=1;
    drag.allowableMovement=12;
    drag.cancelsTouchesInView=YES;
    [b addGestureRecognizer:drag];
    if(feedback){
        b.accessibilityCustomActions=[b.accessibilityCustomActions arrayByAddingObject:
            [[UIAccessibilityCustomAction alloc] initWithName:@"BlockTok Settings" target:c selector:@selector(accessibilitySettings:)]];
    }
    [root addSubview:b];
    position.top=[b.topAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.topAnchor constant:(feedback?160:120)];
    position.trailing=[b.trailingAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.trailingAnchor constant:-12];
    [NSLayoutConstraint activateConstraints:@[position.trailing,position.top,[b.widthAnchor constraintEqualToConstant:QBButtonSize],[b.heightAnchor constraintEqualToConstant:QBButtonSize]]];
    [c restorePosition:position];
    return position;
}
static CFTimeInterval QBUpdateNoticeUntil;
// Passive banner on the verified For You surface only; never presents a modal by itself.
static void QBMaybeShowUpdateNotice(void) {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    NSString *version=QBAvailableUpdate[@"version"];
    if(!QBUpdateNoticeEligible(QBUpdateNoticesEnabled(defaults),version,QBUpdateLastNotice))return;
    QBController *control=QBActiveFeed;
    UIView *root=control.feed.viewIfLoaded;
    UIWindow *window=root.window;
    UIViewController *presenter=QBPresenter(window);
    if(!control||control.busy||control.feedbackActive||!QBVerifiedForYou(control.feed)||
       !QBUpdateCanPresent(window,presenter,root)||![root isDescendantOfView:presenter.viewIfLoaded]||
       !QBCenter(root,window)||[presenter isKindOfClass:UIAlertController.class])return;
    NSString *title=[NSString stringWithFormat:@"BlockTok %@ available · View update",version];
    UIButton *notice=[UIButton buttonWithType:UIButtonTypeSystem];
    [notice setTitle:title forState:UIControlStateNormal];
    [notice setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    notice.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    notice.titleLabel.adjustsFontForContentSizeCategory=YES;
    notice.titleLabel.adjustsFontSizeToFitWidth=YES;
    notice.backgroundColor=[UIColor colorWithRed:0.04 green:0.34 blue:0.20 alpha:0.98];
    notice.layer.cornerRadius=10;
    notice.accessibilityHint=@"Opens the official GitHub release page";
    NSString *releasePage=QBAvailableUpdate[@"page"];
    notice.translatesAutoresizingMaskIntoConstraints=NO;
    __weak UIWindow *weakWindow=window;
    __weak UIView *weakRoot=root;
    __weak UIButton *weakNotice=notice;
    [notice addAction:[UIAction actionWithHandler:^(__unused UIAction *action){
        [weakNotice removeFromSuperview];
        UIWindow *currentWindow=weakWindow;
        UIView *currentRoot=weakRoot;
        UIViewController *currentPresenter=QBPresenter(currentWindow);
        if(QBUpdateCanPresent(currentWindow,currentPresenter,currentRoot)&&
           [currentRoot isDescendantOfView:currentPresenter.viewIfLoaded])
            QBOpenUpdatePage(releasePage);
    }] forControlEvents:UIControlEventTouchUpInside];
    [root addSubview:notice];
    UILayoutGuide *safe=root.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [notice.topAnchor constraintEqualToAnchor:safe.topAnchor constant:10],
        [notice.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:18],
        [notice.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-18],
        [notice.heightAnchor constraintGreaterThanOrEqualToConstant:44]
    ]];
    QBUpdateLastNotice=[version copy];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification,title);
    QBUpdateNoticeUntil=CACurrentMediaTime()+15;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        [weakNotice removeFromSuperview];
        QBUpdateNoticeUntil=0;
        QBMaybeAskLaunchReporting();
    });
}

static void QBMaybeAskLaunchReporting(void) {
    QBController *control=QBActiveFeed;
    if(!control||control.busy||control.feedbackActive||!QBVerifiedForYou(control.feed))return;
    // Let the release toast finish first, so the consent alert does not hide it.
    if(QBUpdateNoticesEnabled(NSUserDefaults.standardUserDefaults)&&QBAvailableUpdate.count&&
       CACurrentMediaTime()<QBUpdateNoticeUntil)return;
    QBAskAutoReporting(control.feed.viewIfLoaded.window,NO);
}
static void QBInstall(UIViewController *vc, BOOL searchPlayback){
    if(!vc.isViewLoaded||!vc.view.window)return;
    QBController *existing=objc_getAssociatedObject(vc,&QBKey);
    if(existing){
        if(!searchPlayback)QBActiveFeed=existing;
        [vc.view bringSubviewToFront:existing.button];
        if(existing.feedbackPosition)[vc.view bringSubviewToFront:existing.feedbackPosition.button];
        if(!existing.dragging){
            [existing restorePosition:existing.blockPosition];
            [existing restorePosition:existing.feedbackPosition];
        }
        [existing updatePlacement];
        if(!searchPlayback){QBMaybeShowUpdateNotice();QBMaybeAskLaunchReporting();}
        return;
    }
    QBController *c=[QBController new];c.feed=vc;c.window=vc.view.window;c.searchPlayback=searchPlayback;
    c.blockPosition=QBMakeOverlay(c,vc.view,NO);c.button=c.blockPosition.button;
    QBTraceAction(searchPlayback?@"Search":@"For You",@"Playback controls installed.",nil);
    if(!searchPlayback){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,800*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            QBMaybeAskLaunchReporting();
        });
    }
    if(searchPlayback)c.button.accessibilityIdentifier=@"BlockTok.search.block";
    if(!searchPlayback){c.feedbackPosition=QBMakeOverlay(c,vc.view,YES);QBActiveFeed=c;}
    objc_setAssociatedObject(vc,&QBKey,c,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [c updatePlacement];
    if(!searchPlayback)QBMaybeShowUpdateNotice();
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
static UIScrollView *QBSearchPlaybackScroll(UIViewController *vc, UIView *root) {
    for(NSString *key in @[@"tableView",@"wrapper_tableView",@"collectionView",@"scrollView"]){
        id candidate=QBGet(vc,key);
        if(([candidate isKindOfClass:UITableView.class]||[candidate isKindOfClass:UICollectionView.class])&&
            [(UIView *)candidate isDescendantOfView:root]&&QBCenter(candidate,root))return candidate;
    }
    NSMutableArray *views=[NSMutableArray array];QBViews(root,views);
    UIScrollView *match=nil;
    for(UIView *view in views){
        if(![view isKindOfClass:UITableView.class]&&![view isKindOfClass:UICollectionView.class])continue;
        if(!QBCenter(view,root))continue;
        if(match&&![view isDescendantOfView:match]&&![match isDescendantOfView:view])return nil;
        // Keep the outer paging list, not an inner horizontally scrolling album.
        if(!match||[match isDescendantOfView:view])match=(UIScrollView *)view;
    }
    return match;
}
static void QBRefreshSearchOverlay(UIViewController *vc){
    QBController *existing=objc_getAssociatedObject(vc,&QBKey);
    UIView *root=vc.viewIfLoaded;
    BOOL surface=QBVisible(root)&&QBCenter(root,root.window)&&QBSearchContext(vc);
    UIScrollView *scroll=surface?QBSearchPlaybackScroll(vc,root):nil;
    BOOL eligible=surface&&scroll!=nil;
    if(eligible&&existing&&existing.searchScroll!=scroll){
        [existing.searchScroll.panGestureRecognizer removeTarget:existing action:@selector(searchScrollChanged:)];
        existing.searchScroll=scroll;
        [scroll.panGestureRecognizer addTarget:existing action:@selector(searchScrollChanged:)];
    }
    if(eligible){
        // The first eligible visible owner wins; do not stack controls across
        // parent/child playback controllers of the same screen.
        for(UIView *p=root.superview;p&&eligible;p=p.superview){
            for(UIView *s in p.subviews){
                if(s!=root&&s!=existing.button&&[s isKindOfClass:UIButton.class]&&QBVisible(s)&&
                   [s.accessibilityIdentifier isEqualToString:@"BlockTok.search.block"]){eligible=NO;break;}
            }
        }
    }
    if(eligible&&!existing){
        NSMutableArray *views=[NSMutableArray array];QBViews(root,views);
        for(UIView *v in views)if([v.accessibilityIdentifier isEqualToString:@"BlockTok.search.block"]){eligible=NO;break;}
        if(eligible){
            QBInstall(vc,YES);existing=objc_getAssociatedObject(vc,&QBKey);
            existing.searchScroll=scroll;
            [scroll.panGestureRecognizer addTarget:existing action:@selector(searchScrollChanged:)];
        }
    }
    if(existing.searchPlayback){
        UIViewController *presenter=QBPresenter(root.window);
        BOOL browsing=surface&&QBSearchNavigationOnTop(vc)&&root.window.isKeyWindow&&presenter.isViewLoaded&&!presenter.isBeingDismissed&&
            ![presenter isKindOfClass:UIAlertController.class]&&[root isDescendantOfView:presenter.viewIfLoaded]&&
            UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
            !QBLiveOpenedSurface(QBActiveLiveHost.feed);
        BOOL stable=browsing&&eligible&&[existing stableSearchPlayback];
        NSArray *rooms=stable?QBSearchInlineLiveRooms(vc,scroll):nil;
        NSDictionary *inlineHost=QBMatchingTypedRoom(rooms);
        id opened=stable?QBCurrentPost(vc,YES):nil;
        QBSearchContent kind=stable?QBSearchPlaybackKind(QBSearchDisplayedPlaybackCell(vc,scroll),opened,rooms.count>0):QBSearchContentUnknown;
        eligible=(kind==QBSearchContentRoom&&inlineHost[@"target"])||
            (kind==QBSearchContentPost&&QBDirectTarget(QBAuthor(opened))!=nil);
        QBController *winner=QBActiveSearchPlayback;
        UIView *winnerRoot=winner.feed.viewIfLoaded;
        if(winner&&winner!=existing&&winner.button.window==root.window&&winner.searchDiagnosticSurface&&
           QBVisible(winnerRoot)&&QBSearchNavigationOnTop(winner.feed)&&[winnerRoot isDescendantOfView:presenter.viewIfLoaded]&&
           ([winnerRoot isDescendantOfView:root]||
            ([winner stableSearchPlayback]&&QBSearchDisplayedPlaybackCell(winner.feed,winner.searchScroll)&&
             (!eligible||![root isDescendantOfView:winnerRoot])))){
            eligible=NO;browsing=NO;
        }
        if(browsing&&winner!=existing){
            winner.searchDiagnosticSurface=NO;
            winner.button.hidden=YES;
            [winner updateDiagnosticPair];
        }
        if(browsing){
            QBActiveSearchPlayback=existing;
            [existing mountSearchControlsIn:presenter.viewIfLoaded];
        }
        existing.searchDiagnosticSurface=browsing;
        if(!existing.busy&&stable){
            existing.searchInlineLive=kind==QBSearchContentRoom;
            existing.liveHostPlayback=existing.searchInlineLive;
            existing.button.accessibilityLabel=existing.searchInlineLive?@"BlockTok: Block LIVE host":@"BlockTok: Block account";
        }
        existing.button.hidden=!browsing;
        // Catch the tap even while the native page model is incomplete.
        // The action revalidates the visible surface and creator before sending.
        existing.button.enabled=browsing;
        existing.button.accessibilityHint=eligible?@"Block this account. Touch and hold, then drag to move.":
            @"Checks whether TikTok has identified the current creator before blocking.";
        if(browsing){
            [existing updatePlacement];
            if(stable)[existing watchSearchPageBinding:QBSearchDisplayedPlaybackCell(vc,existing.searchScroll)];
        }else [existing updateDiagnosticPair];
        if(eligible){
            if(existing.searchInlineLive)[existing considerSearchInlineLive];
            else if(kind==QBSearchContentPost){
                QBTrackPlayback(vc,@"search",QBPostID(opened),@"Search");
                [existing considerDrama];
                [existing considerShop];
            }
        }
    }
}
static IMP QBOrig,QBLayoutOrig;
static void QBLayout(UIViewController *self,SEL cmd){
    ((void(*)(id,SEL))QBLayoutOrig)(self,cmd);
    QBController *c=objc_getAssociatedObject(self,&QBKey);
    if(c.searchPlayback)QBRefreshSearchOverlay(self);else if(c){[c updatePlacement];[c considerDrama];[c considerShop];}
}
static void QBViewDidAppear(UIViewController *self,SEL cmd,BOOL animated){
    ((void(*)(id,SEL,BOOL))QBOrig)(self,cmd,animated);
    if(QBSearchContext(self))QBRefreshSearchOverlay(self);else QBInstall(self,NO);
}
static IMP QBCellConfigOrig,QBCellConfigureOrig,QBCellReuseOrig;
static void QBConsiderDramaCell(id cell){
    if(![cell isKindOfClass:UIView.class])return;
    QBController *controller=QBActiveFeed;
    UIView *root=controller.feed.viewIfLoaded;
    if(root&&[(UIView *)cell isDescendantOfView:root]){
        if(QBDeepDiagnostics()&&QBCenter(cell,root)){
            id model=objc_getAssociatedObject(cell,&QBCellModelKey);
            if(QBGetTrue(model,NSSelectorFromString(@"isLive"))){
                QBVisibleVisit *visit=QBTrackPlayback(controller.feed,@"teaser",QBPostID(model),@"For You");
                QBFlow(visit,@"For You",@"observed",@"LIVE feed teaser");
            }else{
                QBTrackPlayback(controller.feed,@"foryou",QBPostID(model),@"For You · Short Drama");
                QBTrackPlayback(controller.feed,@"foryou",QBPostID(model),@"For You · Shop");
            }
        }
        [controller considerDrama];[controller considerShop];
    }
}
static void QBCellConfig(id self,SEL cmd,id model){((void(*)(id,SEL,id))QBCellConfigOrig)(self,cmd,model);objc_setAssociatedObject(self,&QBCellModelKey,QBAuthor(model)?model:nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);QBConsiderDramaCell(self);}
static void QBCellConfigure(id self,SEL cmd,id model){((void(*)(id,SEL,id))QBCellConfigureOrig)(self,cmd,model);objc_setAssociatedObject(self,&QBCellModelKey,QBAuthor(model)?model:nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);QBConsiderDramaCell(self);}
static void QBCellReuse(id self,SEL cmd){objc_setAssociatedObject(self,&QBCellModelKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);((void(*)(id,SEL))QBCellReuseOrig)(self,cmd);}
static void QBHookCellMethod(Class cls,SEL sel,IMP hook,IMP *original,BOOL objectArg){
    Method m=class_getInstanceMethod(cls,sel);if(!m)return;
    NSMethodSignature *sig=[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(m)];
    if(sig.methodReturnType[0]!='v'||sig.numberOfArguments!=(objectArg?3:2))return;
    if(objectArg&&[sig getArgumentTypeAtIndex:2][0]!='@')return;
    *original=method_getImplementation(m);
    if(!class_addMethod(cls,sel,hook,method_getTypeEncoding(m)))method_setImplementation(m,hook);
}
// Presentation can arrive inside the normal probe cooldown. Give the same
// settled post a single later opportunity; never carry it over to the next one.
static void QBTraceVisibleShopRenderer(id post, NSString *reason) {
    QBController *active=QBActiveFeed;
    id current=active&&!active.searchPlayback?QBCurrentPost(active.feed,NO):nil;
    if(!QBModelsMatch(post,current)||!QBVerifiedForYou(active.feed))return;
    static NSString *lastPost,*lastReason;
    NSString *postID=QBPostID(post);
    if([lastPost isEqualToString:postID]&&[lastReason isEqualToString:reason])return;
    lastPost=[postID copy];lastReason=[reason copy];
    QBTraceAction(@"For You · Shop",reason,QBDirectTarget(QBAuthor(post)));
}
static void QBRecheckPresentedShopPost(NSString *postID) {
    QBController *search=QBActiveSearchPlayback;
    QBController *c=search.searchDiagnosticSurface&&!search.searchInlineLive&&[search stableSearchPlayback]&&
        QBFeedbackPostMatches(postID,QBPostID(QBCurrentPost(search.feed,YES)))?search:QBActiveFeed;
    BOOL isSearch=c.searchPlayback;
    if(!c||!QBFeedShoppingConfigured(QBCurrentDramaAccount())||
       !QBFeedbackPostMatches(postID,QBPostID(QBCurrentPost(c.feed,isSearch))))return;
    if([c.shopRenderRetryPost isEqual:postID])return;
    c.shopRenderRetryPost=postID;
    c.nextShopProbeAt=0;
    [c considerShop];
    __weak QBController *weakController=c;
    NSInteger generation=c.generation;
    NSString *actor=[QBCurrentDramaAccount() copy];
    for(NSNumber *delay in @[@0.42,@0.86,@1.35]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            QBController *active=weakController;
            if(![active.shopRenderRetryPost isEqual:postID])return;
            if(delay.doubleValue>=1.35)active.shopRenderRetryPost=nil;
            if(active!=(isSearch?QBActiveSearchPlayback:QBActiveFeed)||active.generation!=generation||
               ![actor isEqual:QBCurrentDramaAccount()]||
               !QBFeedbackPostMatches(postID,QBPostID(QBCurrentPost(active.feed,isSearch))))return;
            [active considerShop];
        });
    }
}
static IMP QBShopAnchorUpdateOrig;
static void QBShopAnchorUpdate(UIView *card, SEL sel, id model) {
    ((void(*)(id,SEL,id))QBShopAnchorUpdateOrig)(card,sel,model);
    if(!NSThread.isMainThread||!QBFeedShoppingConfigured(QBCurrentDramaAccount()))return;
    QBController *controller=QBActiveFeed;
    UIView *root=controller.feed.viewIfLoaded;
    if(root&&[card isDescendantOfView:root]){
        QBCaptureFeedShopBinding(model,QBGet(card,@"context"),NO);
        [controller considerShop];
    }
    QBController *search=QBActiveSearchPlayback;
    UIView *searchRoot=search.feed.viewIfLoaded;
    if(searchRoot&&[card isDescendantOfView:searchRoot]&&[search stableSearchPlayback]){
        QBCaptureFeedShopBinding(model,QBGet(card,@"context"),NO);
        search.nextShopProbeAt=0;
        [search considerShop];
    }
}

static BOOL QBSearchResultsOwner(UIViewController *vc) {
    if(QBIsClassNamed(vc,@[@"AWENewAwemeDetailTableViewController",@"AWEFeedCollectionViewForSearchController",
        @"TTKSearchMultiVideoDetailViewController",@"SearchMultiVideoDetailViewController"]))return NO;
    return QBIsClassNamed(vc,@[@"AWESearchViewController",@"AWESearchResultViewController",@"AWEGeneralSearchViewController",
        @"TTKGeneralSearchViewController",@"AWESearchVideoViewController",@"AWESearchVideoListDataViewController"]);
}
static char QBSearchLiveTileKey,QBSearchLiveTilesTimerKey;
static NSDictionary *QBSearchLiveTileSnapshot(UIViewController *owner, UIView *cell, BOOL settled) {
    UIView *root=owner.viewIfLoaded;
    UIWindow *window=root.window;
    if(!window.isKeyWindow||!QBSearchResultsOwner(owner)||!QBVisible(cell)||![cell isDescendantOfView:root]||
       (![cell isKindOfClass:UICollectionViewCell.class]&&![cell isKindOfClass:UITableViewCell.class])||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return nil;
    UIViewController *presenter=QBPresenter(window);
    if(!presenter.isViewLoaded||[presenter isKindOfClass:UIAlertController.class]||
       presenter.isBeingDismissed||![root isDescendantOfView:presenter.viewIfLoaded])return nil;
    if(settled){
        CGPoint center=CGPointMake(CGRectGetMidX(cell.bounds),CGRectGetMidY(cell.bounds));
        UIView *hit=[window hitTest:[cell convertPoint:center toView:window] withEvent:nil];
        if(![hit isDescendantOfView:cell])return nil;
    }
    UIScrollView *list=nil;
    for(UIView *v=cell.superview;v&&v!=root.superview;v=v.superview)
        if([v isKindOfClass:UICollectionView.class]||[v isKindOfClass:UITableView.class]){list=(UIScrollView *)v;break;}
    if(!list||(settled&&(list.dragging||list.tracking||list.decelerating)))return nil;
    if([list isKindOfClass:UICollectionView.class]){
        UICollectionView *grid=(UICollectionView *)list;
        NSIndexPath *path=[grid indexPathForCell:(UICollectionViewCell *)cell];
        if(!path||[grid cellForItemAtIndexPath:path]!=cell)return nil;
    }else{
        UITableView *table=(UITableView *)list;
        NSIndexPath *path=[table indexPathForCell:(UITableViewCell *)cell];
        if(!path||[table cellForRowAtIndexPath:path]!=cell)return nil;
    }
    return QBMatchingTypedRoom(QBTypedRoomsForSearchCell(cell));
}
static NSArray *QBTypedRoomsForSearchCell(UIView *cell) {
    id cellModel=QBModel(cell);
    id captured=objc_getAssociatedObject(cell,&QBCellModelKey);
    if(cellModel&&captured&&!QBModelsMatch(cellModel,captured))return nil;
    if(QBGetTrue(cellModel,NSSelectorFromString(@"isLiveReplay"))||
       QBGetTrue(cellModel,NSSelectorFromString(@"isLiveHighlightCard")))return nil;
    // A LIVE badge, title, generic model or post author does not identify the
    // host. Only accept a typed room bound to this displayed cell.
    id vm=QBGet(cell,@"viewModel");
    id owner=QBGet(cell,@"viewController")?:QBGet(cell,@"yy_viewController");
    id ownerModel=QBModel(owner);
    if(cellModel&&ownerModel&&!QBModelsMatch(cellModel,ownerModel))return nil;
    NSArray *holders=@[cell,vm?:NSNull.null,cellModel?:NSNull.null,owner?:NSNull.null,ownerModel?:NSNull.null];
    NSMutableArray *rooms=[NSMutableArray array];
    for(id holder in holders){
        if(QBLiveUnwrapRoom(holder))[rooms addObject:holder];
        for(NSString *key in @[@"liveRoom",@"liveRoomModel",@"roomModel",@"currentLiveRoomModel",@"room"]){
            id candidate=QBGet(holder,key);
            if(QBLiveUnwrapRoom(candidate)&&![rooms containsObject:candidate])[rooms addObject:candidate];
        }
    }
    return rooms;
}
static NSArray *QBSearchInlineLiveRooms(UIViewController *vc, UIScrollView *pager) {
    UIView *root=vc.viewIfLoaded;
    UIWindow *window=pager.window;
    if(!window.isKeyWindow||!QBSearchContext(vc)||![pager isDescendantOfView:root]||
       !QBCenter(pager,root)||pager.dragging||pager.tracking||pager.decelerating)return nil;
    CGPoint mid=CGPointMake(CGRectGetMidX(pager.bounds),CGRectGetMidY(pager.bounds));
    UIView *cell=QBSearchDisplayedPlaybackCell(vc,pager);
    CGPoint point=[pager convertPoint:mid toView:window];
    if(!QBCenter(cell,pager)||![[window hitTest:point withEvent:nil] isDescendantOfView:cell])return nil;
    return QBTypedRoomsForSearchCell(cell);
}
static NSDictionary *QBMatchingTypedRoom(NSArray *rooms) {
    NSDictionary *match=nil;
    NSString *host=nil;
    for(id room in rooms){
        NSDictionary *state=QBLiveRoomSnapshot(room);
        if(!state||(match&&![match[@"room"] isEqual:state[@"room"]])||
           (state[@"owner"]&&host&&![host isEqual:state[@"owner"]])||
           (state[@"target"]&&match[@"target"]&&![match[@"target"] isEqual:state[@"target"]]))return nil;
        host=state[@"owner"]?:host;
        if(!match||(!match[@"target"]&&state[@"target"]))match=state;
    }
    return match;
}
static void QBRefreshSearchLiveTiles(UIViewController *owner) {
    UIView *root=owner.viewIfLoaded;
    if(!QBVerifiedDramaBuild()||!QBSearchResultsOwner(owner)||!QBVisible(root))return;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<queue.count&&i<200;i++){
        UIView *view=queue[i];
        if(!QBVisible(view))continue;
        if([view isKindOfClass:UICollectionViewCell.class]||[view isKindOfClass:UITableViewCell.class]){
            QBController *tile=objc_getAssociatedObject(view,&QBSearchLiveTileKey);
            NSDictionary *snapshot=QBSearchLiveTileSnapshot(owner,view,NO);
            if(!snapshot||CGRectGetWidth(view.bounds)<58||CGRectGetHeight(view.bounds)<58){
                tile.shownSearchLiveTile=nil;
                tile.button.hidden=YES;
                tile.diagnosticPair.hidden=YES;
                for(UIView *child in view.subviews){
                    if(queue.count>=200)break;
                    if(child!=tile.button&&child!=tile.diagnosticPair)[queue addObject:child];
                }
                continue;
            }
            if(!tile){
                if(!QBSearchLiveTileControls)QBSearchLiveTileControls=[NSHashTable weakObjectsHashTable];
                tile=[QBController new];
                tile.feed=owner;tile.window=root.window;tile.liveHostPlayback=YES;
                tile.searchLiveTileMode=YES;tile.searchLiveTile=view;
                tile.button=QBMakeDiagnosticControl(@"hand.raised.fill",QBOpacityBlock);
                QBSetCenterGlyph(tile.button,QBReadableGlyph(QBBlockGlyph(),UIColor.whiteColor),NO);
                tile.button.accessibilityIdentifier=@"BlockTok.search.live.block";
                tile.button.accessibilityLabel=@"BlockTok: Block LIVE host";
                [tile.button addTarget:tile action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
                [view addSubview:tile.button];
                tile.diagnosticPair=[[QBDiagnosticPairView alloc] initWithFrame:CGRectZero];
                tile.diagnosticPair.accessibilityIdentifier=@"BlockTok.search.live.diagnostics";
                tile.diagnosticButton=QBMakeDiagnosticControl(@"flag.fill",QBOpacityFlag);
                tile.diagnosticButton.accessibilityLabel=@"BlockTok: Log LIVE miss and block host";
                [tile.diagnosticButton addTarget:tile action:@selector(markMissAndBlock:) forControlEvents:UIControlEventTouchUpInside];
                [tile.diagnosticPair addSubview:tile.diagnosticButton];
                tile.reportButton=QBMakeDiagnosticControl(@"paperplane.fill",QBOpacityQuickSend);
                tile.reportButton.tag=-1;
                tile.reportButton.accessibilityLabel=@"Send diagnostics";
                [tile.reportButton addTarget:tile action:@selector(openDiagnosticsReport:) forControlEvents:UIControlEventTouchUpInside];
                [tile.diagnosticPair addSubview:tile.reportButton];[view addSubview:tile.diagnosticPair];
                [QBSearchLiveTileControls addObject:tile];
                objc_setAssociatedObject(view,&QBSearchLiveTileKey,tile,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            if(!tile.busy){
                tile.feed=owner;
                tile.shownSearchLiveTile=snapshot;
            }
            CGRect b=view.bounds;
            CGFloat side=QBDiagnosticTargetSize,gap=4;
            NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
            unsigned mask=QBDiagnosticControlsVisible(QBDeepDiagnostics(),[defaults boolForKey:QBDiagnosticFlagVisibleKey],
                                                       [defaults boolForKey:QBDiagnosticSendVisibleKey]);
            BOOL flag=(mask&QBFlagControlMask)!=0,send=(mask&QBQuickSendControlMask)!=0;
            NSUInteger count=flag+send;
            CGFloat pairWidth=count?side*count+gap*(count-1):0;
            BOOL horizontal=pairWidth+side+gap+8<=CGRectGetWidth(b);
            BOOL roomForPair=pairWidth+8<=CGRectGetWidth(b)&&(horizontal||side*2+gap+8<=CGRectGetHeight(b));
            tile.button.frame=CGRectMake(CGRectGetMaxX(b)-side-4,CGRectGetMinY(b)+4,side,side);
            tile.button.hidden=NO;
            tile.button.enabled=!tile.busy&&snapshot[@"target"]!=nil;
            tile.diagnosticPair.frame=CGRectMake(CGRectGetMaxX(b)-pairWidth-4-(horizontal?side+gap:0),
                CGRectGetMinY(b)+4+(horizontal?0:side+gap),pairWidth,side);
            tile.diagnosticPair.hidden=!count||!roomForPair;
            tile.diagnosticButton.frame=CGRectMake(0,0,side,side);
            tile.reportButton.frame=CGRectMake(flag?side+gap:0,0,side,side);
            tile.diagnosticButton.hidden=!flag;
            tile.reportButton.hidden=!send;
            tile.diagnosticButton.enabled=!tile.busy;
            [tile refreshDiagnosticUploadIndicator];
            [view bringSubviewToFront:tile.button];
            if(!tile.diagnosticPair.hidden)[view bringSubviewToFront:tile.diagnosticPair];
            continue;
        }
        for(UIView *child in view.subviews){
            if(queue.count>=200)break;
            [queue addObject:child];
        }
    }
}

static void QBWatchVisibleSearchLiveTiles(UIViewController *owner) {
    UIWindow *window=owner.viewIfLoaded.window;
    UIViewController *presenter=QBPresenter(window);
    if(!window.isKeyWindow||!presenter.isViewLoaded||![owner.viewIfLoaded isDescendantOfView:presenter.viewIfLoaded]||
       objc_getAssociatedObject(owner,&QBSearchLiveTilesTimerKey))return;
    __weak UIViewController *weakOwner=owner;
    NSTimer *timer=[NSTimer timerWithTimeInterval:0.35 repeats:YES block:^(NSTimer *clock){
        UIViewController *active=weakOwner;
        UIView *root=active.viewIfLoaded;
        if(!active||!QBVisible(root)){
            [clock invalidate];
            if(active)objc_setAssociatedObject(active,&QBSearchLiveTilesTimerKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return;
        }
        UIViewController *top=QBPresenter(root.window);
        if(root.window.isKeyWindow&&top.isViewLoaded&&[root isDescendantOfView:top.viewIfLoaded])
            QBRefreshSearchLiveTiles(active);
    }];
    objc_setAssociatedObject(owner,&QBSearchLiveTilesTimerKey,timer,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
}
static void QBHookSearchPlayback(void){
    Class cellClass=NSClassFromString(@"AWEAwemeDetailTableViewCell");
    SEL displayed=NSSelectorFromString(@"containerDidFullyDisplayWithReason:");
    Method callback=cellClass?class_getInstanceMethod(cellClass,displayed):NULL;
    NSMethodSignature *sig=callback?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(callback)]:nil;
    if(sig.numberOfArguments==3&&sig.methodReturnType[0]=='v'&&strcmp([sig getArgumentTypeAtIndex:2],@encode(NSInteger))==0){
        IMP original=method_getImplementation(callback);
        class_replaceMethod(cellClass,displayed,imp_implementationWithBlock(^(UIView *cell,NSInteger reason){
            ((void(*)(id,SEL,NSInteger))original)(cell,displayed,reason);
            if(!NSThread.isMainThread)return;
            __weak UIView *weakCell=cell;
            dispatch_async(dispatch_get_main_queue(),^{
                UIView *visible=weakCell;
                QBController *search=QBActiveSearchPlayback;
                if(!visible||!search.searchDiagnosticSurface||
                    QBSearchDisplayedPlaybackCell(search.feed,search.searchScroll)!=visible)return;
                search.nextShopProbeAt=0;
                QBRefreshSearchOverlay(search.feed);
            });
        }),method_getTypeEncoding(callback));
    }
    NSArray *names=@[@"AWENewAwemeDetailTableViewController",@"AWEFeedCollectionViewForSearchController",
        @"TTKSearchMultiVideoDetailViewController",@"SearchMultiVideoDetailViewController",
        @"AWESearchViewController",@"AWESearchResultViewController",@"AWEGeneralSearchViewController",@"TTKGeneralSearchViewController",
        @"AWESearchVideoViewController",@"AWESearchVideoListDataViewController"];
    SEL appear=@selector(viewDidAppear:),layout=@selector(viewDidLayoutSubviews),disappear=@selector(viewDidDisappear:);
    NSMutableArray<void (^)(void)> *install=[NSMutableArray array];
    // Capture all inherited implementations before installing any hooks.
    for(NSString *name in names){
        Class cls=NSClassFromString(name);
        if(!cls||![cls isSubclassOfClass:UIViewController.class])continue;
        Method am=class_getInstanceMethod(cls,appear),lm=class_getInstanceMethod(cls,layout);
        Method dm=class_getInstanceMethod(cls,disappear);
        if(!am||!lm||!dm)continue;
        IMP a=method_getImplementation(am),l=method_getImplementation(lm),d=method_getImplementation(dm);
        const char *at=method_getTypeEncoding(am),*lt=method_getTypeEncoding(lm),*dt=method_getTypeEncoding(dm);
        [install addObject:[^{
            IMP newA=imp_implementationWithBlock(^(UIViewController *vc,BOOL animated){
                ((void(*)(id,SEL,BOOL))a)(vc,appear,animated);
                if(QBSearchResultsOwner(vc)){
                    QBRefreshSearchLiveTiles(vc);
                    QBWatchVisibleSearchLiveTiles(vc);
                }
                else if(QBSearchContext(vc))QBRefreshSearchOverlay(vc);
            });
            IMP newL=imp_implementationWithBlock(^(UIViewController *vc){
                ((void(*)(id,SEL))l)(vc,layout);
                if(QBSearchResultsOwner(vc)){
                    QBRefreshSearchLiveTiles(vc);
                    QBWatchVisibleSearchLiveTiles(vc);
                }
                else if(QBSearchContext(vc))QBRefreshSearchOverlay(vc);
            });
            IMP newD=imp_implementationWithBlock(^(UIViewController *vc,BOOL animated){
                ((void(*)(id,SEL,BOOL))d)(vc,disappear,animated);
                QBController *controller=objc_getAssociatedObject(vc,&QBKey);
                if(!controller.searchPlayback)return;
                controller.searchDiagnosticSurface=NO;
                [controller.verifiedFeedQueue removeAllObjects];
                controller.searchBindingPage=nil;
                controller.searchBindingEpoch++;
                controller.button.hidden=YES;
                controller.diagnosticPair.hidden=YES;
                [controller.diagnosticPair removeFromSuperview];
                if(QBActiveSearchPlayback==controller)QBActiveSearchPlayback=nil;
            });
            class_replaceMethod(cls,disappear,newD,dt);
            class_replaceMethod(cls,appear,newA,at);
            class_replaceMethod(cls,layout,newL,lt);
        } copy]];
    }
    for(void (^block)(void) in install)block();
}
static char QBDramaProfileProbeKey;
static NSUInteger QBDramaProfileGeneration;

static NSDictionary *QBVerifiedOpenDramaProfile(UIViewController *vc) {
    UIView *root=vc.viewIfLoaded;
    UIWindow *window=root.window;
    if(!window||!QBCenter(root,window)||!QBIsClassNamed(vc,@[@"TTKProfileOtherViewController"])||
       ![QBProfiles(window) containsObject:vc]||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return nil;
    UIViewController *presenter=QBPresenter(window);
    if(!presenter||[presenter isKindOfClass:UIAlertController.class]||presenter.isBeingDismissed||
       !presenter.isViewLoaded||![root isDescendantOfView:presenter.view])return nil;
    id user=QBProfileUser(vc);
    NSDictionary *target=QBDirectTarget(user);
    UIViewController *visibleProfile=QBProfile(window,nil,@[]);
    if(!target||!QBHasNativeDramaCategory(user)||!visibleProfile||
       QBFeedFollowState(user)!=QBNotFollowing||QBFeedFollowState(QBProfileUser(visibleProfile))!=QBNotFollowing||
       ![target isEqual:QBDirectTarget(QBProfileUser(visibleProfile))])return nil;
    for(NSString *key in @[@"user",@"userModel",@"profileUser",@"targetUser",@"userInfo"]){
        id other=QBGet(vc,key);
        if(QBIdentity(other).count&&!QBMatches(QBIdentity(user),other))return nil;
    }
    return target;
}
static BOOL QBDramaProfileAvailable(void) {
    return QBVerifiedDramaBuild()&&QBDramaConsentMatches()&&!QBDramaProfileInFlight&&!QBAutoSendLease&&
        !QBActiveFeed.busy&&!QBActiveFeed.feedbackActive&&!QBActiveSearchPlayback.busy&&!QBActiveLiveHost.busy&&QBDramaAttemptedAccounts.count<8&&
        (QBLastDramaAttempt<=0||CACurrentMediaTime()-QBLastDramaAttempt>=QBFeedBlockCooldown);
}
static void QBConsiderOpenedDramaProfile(UIViewController *vc) {
    if(!QBVerifiedDramaBuild()||!vc.viewIfLoaded.window)return;
    CFTimeInterval now=CACurrentMediaTime();
    if(now<[objc_getAssociatedObject(vc,&QBDramaProfileProbeKey) doubleValue])return;
    objc_setAssociatedObject(vc,&QBDramaProfileProbeKey,@(now+1.25),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSDictionary *first=QBVerifiedOpenDramaProfile(vc);
    NSString *uid=first[@"user_id"];
    NSString *actor=[QBCurrentDramaAccount() copy];
    if(!actor.length||!uid.length||!QBDramaProfileAvailable()||[QBDramaAttemptedAccounts containsObject:uid])return;
    __weak UIViewController *weak=vc;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,900*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        NSDictionary *current=QBVerifiedOpenDramaProfile(weak);
        if(!QBDramaProfileAvailable()||![first isEqual:current]||[QBDramaAttemptedAccounts containsObject:uid]||
           !QBMayAutoBlockDramaProfile(actor,QBCurrentDramaAccount(),uid,current!=nil))return;
        id manager=QBDirectManager();
        SEL action=QBDirectSelector(manager);
        if(!action){QBPauseDramaFor(actor);return;}
        if(!QBDramaAttemptedAccounts)QBDramaAttemptedAccounts=[NSMutableSet set];
        [QBDramaAttemptedAccounts addObject:uid];
        QBLastDramaAttempt=CACurrentMediaTime();
        NSUInteger ticket=++QBDramaProfileGeneration;
        QBDramaProfileInFlight=ticket;
        NSDictionary *manifestRecord=QBManifestAvailableInBuild()?
            QBManifestRecord(current[@"handle"],NO,YES,YES,NSDate.date):nil;
        void (^done)(BOOL)=^(BOOL accepted){
            if(QBDramaProfileInFlight!=ticket)return;
            QBDramaProfileInFlight=0;
            QBTraceAction(@"Profile · Short Drama",accepted?@"TikTok confirmed the block.":@"Block unconfirmed; profile auto-block paused.",current);
            if(accepted)QBManifestEnqueue(manifestRecord);
            if(!accepted)QBPauseDramaFor(actor);
        };
        QBTraceAction(@"Profile · Short Drama",@"Sending native block for the verified profile.",current);
        if(!QBSubmitBlock(manager,action,current,^(NSError *error,id response){
            dispatch_async(dispatch_get_main_queue(),^{
                NSInteger status=-1;
                done(!error&&QBExplicitStatus(response,&status)&&status==0);
            });
        }))done(NO);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,20*NSEC_PER_SEC),dispatch_get_main_queue(),^{done(NO);});
    });
}
static void QBHookOpenedDramaProfile(void){
    Class cls=NSClassFromString(@"TTKProfileOtherViewController");
    if(!cls||![cls isSubclassOfClass:UIViewController.class])return;
    SEL appear=@selector(viewDidAppear:),layout=@selector(viewDidLayoutSubviews);
    Method am=class_getInstanceMethod(cls,appear),lm=class_getInstanceMethod(cls,layout);
    if(!am||!lm)return;
    IMP a=method_getImplementation(am),l=method_getImplementation(lm);
    class_replaceMethod(cls,appear,imp_implementationWithBlock(^(UIViewController *vc,BOOL animated){
        ((void(*)(id,SEL,BOOL))a)(vc,appear,animated);
        QBConsiderOpenedDramaProfile(vc);
    }),method_getTypeEncoding(am));
    class_replaceMethod(cls,layout,imp_implementationWithBlock(^(UIViewController *vc){
        ((void(*)(id,SEL))l)(vc,layout);
        QBConsiderOpenedDramaProfile(vc);
    }),method_getTypeEncoding(lm));
}
static char QBLiveHostKey,QBLiveClosingKey;
static __weak UIViewController *QBLiveAppearedController;
static BOOL QBStartEmbeddedSearchLive(UIViewController *vc) {
    if(objc_getAssociatedObject(vc,&QBLiveAppearanceKey)||objc_getAssociatedObject(vc,&QBLiveClosingKey)||
       !QBSearchContext(vc)||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
       !(QBGetTrue(vc,NSSelectorFromString(@"roomHasLoaded"))||
         QBGetTrue(vc,NSSelectorFromString(@"liveEnterRoomFullSuccess"))))return NO;
    Class nativeRoom=NSClassFromString(@"IESLiveRoomSlideViewController");
    UIView *root=vc.viewIfLoaded;
    UIWindow *window=root.window;
    UIViewController *presenter=QBPresenter(window);
    if(!nativeRoom||![vc isKindOfClass:nativeRoom]||!window.isKeyWindow||!QBCenter(root,window)||
       !presenter.isViewLoaded||[presenter isKindOfClass:UIAlertController.class]||
       presenter.isBeingDismissed||![root isDescendantOfView:presenter.viewIfLoaded])return NO;
    NSDictionary *first=nil;
    for(id value in QBLiveRoomCandidates(vc)){
        if(!QBLiveUnwrapRoom(value))continue;
        NSDictionary *state=QBLiveRoomSnapshot(value);
        if(!state||(first&&![first[@"room"] isEqual:state[@"room"]])||
           (first[@"owner"]&&state[@"owner"]&&![first[@"owner"] isEqual:state[@"owner"]]))return NO;
        if(!first||(!first[@"owner"]&&state[@"owner"]))first=state;
    }
    if(!first[@"room"]||!first[@"owner"])return NO;
    objc_setAssociatedObject(vc,&QBLiveAppearanceKey,[NSObject new],OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    QBLiveAppearedController=vc;
    return YES;
}
static void QBRefreshLiveHost(UIViewController *vc) {
    BOOL embedded=QBStartEmbeddedSearchLive(vc);
    QBController *control=objc_getAssociatedObject(vc,&QBLiveHostKey);
    BOOL eligible=QBVerifiedDramaBuild()&&QBLiveOpenedSurface(vc);
    if(!control&&eligible){
        QBTraceLive(@"Opened LIVE; installed host controls.");
        control=[QBController new];control.feed=vc;control.window=vc.view.window;control.liveHostPlayback=YES;
        control.blockPosition=QBMakeOverlay(control,vc.view,NO);
        control.blockPosition.key=@"com.itschase.blocktok.live-position.v1";
        control.blockPosition.saved=NO;
        [control restorePosition:control.blockPosition];
        control.button=control.blockPosition.button;
        control.button.accessibilityIdentifier=@"BlockTok.live.block";
        control.button.accessibilityLabel=@"BlockTok: Block LIVE host";
        control.feedbackPosition=QBMakeOverlay(control,vc.view,YES);
        control.feedbackPosition.key=@"com.itschase.blocktok.live-feedback-position.v1";
        control.feedbackPosition.saved=NO;
        [control restorePosition:control.feedbackPosition];
        UIButton *feedback=control.feedbackPosition.button;
        feedback.accessibilityIdentifier=@"BlockTok.live.not-interested";
        feedback.accessibilityLabel=@"BlockTok: Not interested in this LIVE";
        feedback.accessibilityHint=@"Uses the current LIVE’s native feedback control when available. Otherwise use TikTok’s LIVE menu.";
        feedback.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc] initWithName:@"Reset button position" target:control selector:@selector(resetFeedbackPosition:)]];
        objc_setAssociatedObject(vc,&QBLiveHostKey,control,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if(eligible&&QBLiveLastCheck.length==0)QBSetLiveCheck(@"Opened LIVE detected; Block button shown.");
    if(!control)return;
    control.button.hidden=!eligible;
    UIButton *feedback=control.feedbackPosition.button;
    feedback.hidden=!eligible;
    if(!eligible)[control updateDiagnosticPair];
    if(eligible){
        control.window=vc.viewIfLoaded.window;
        if(control.button.superview!=vc.viewIfLoaded)[vc.viewIfLoaded addSubview:control.button];
        if(vc.view.subviews.lastObject!=control.button)[vc.view bringSubviewToFront:control.button];
        if(feedback)[vc.view bringSubviewToFront:feedback];
        [control updatePlacement];
        QBActiveLiveHost=control;
        if(embedded){
            NSDictionary *host=QBCurrentLiveHost(vc);
            QBVisibleVisit *visit=QBTrackPlayback(vc,@"live",host[@"room"],@"LIVE");
            QBFlow(visit,@"LIVE",@"observed",@"Search");
            QBRecheckSettledLive(vc);
        }
        UIPanGestureRecognizer *pan=QBLiveCollection(vc).panGestureRecognizer;
        if(pan!=control.livePagePan){
            [control.livePagePan removeTarget:control action:@selector(livePageSwiped:)];
            control.livePagePan=pan;
            [pan addTarget:control action:@selector(livePageSwiped:)];
        }
        NSString *account=QBCurrentDramaAccount();
        if(!QBLiveShoppingConfigured(account)){
            QBSetLiveCheck(@"LIVE Shop is off.");
            return;
        }
        if(!control.busy&&!control.dragging&&!QBLiveIsMoving(vc)){
            CFTimeInterval now=CACurrentMediaTime();
            if(now<control.nextDramaProbeAt||control.dramaCheckQueued)return;
            control.nextDramaProbeAt=now+0.45;
            NSDictionary *first=QBCurrentLiveHost(vc);
            if(!control.liveProbeUntil)control.liveProbeUntil=now+QBLiveProbeWindow(QBLiveShopConfirmedStreak);
            NSString *room=first[@"room"];
            QBVisibleVisit *visit=QBTrackPlayback(vc,@"live",room,@"LIVE");
            if(room&&![control.liveProbeRoom isEqual:room]){
                control.liveProbeRoom=room;
                control.liveProbeEnded=NO;
                double seconds=QBLiveProbeWindow(QBLiveShopConfirmedStreak);
                control.liveProbeUntil=now+seconds;
                QBTraceLiveRoom(first);
                QBTraceObservedLiveRoom(first);
                QBTraceLive(seconds>10?@"New host: extended Shop detection window.":@"New host: standard Shop detection window.");
                if(QBDeepDiagnostics())QBTraceEvent(@"LIVE",[NSString stringWithFormat:@"Room visit observed | Type: changed | %@",QBLiveLabels(0)],nil);
                QBRecheckSettledLive(vc);
            }
            if(now>=control.liveProbeUntil){
                if(!control.liveProbeEnded){
                    control.liveProbeEnded=YES;
                    QBLiveShopConfirmedStreak=0;
                    QBTraceLiveRoom(first);
                    QBSetLiveCheck(@"Shop detection window finished. Checking restarts on the next LIVE.");
                }
                return;
            }
            QBTraceLiveRoom(first);
            if(!first){QBSetLiveCheck(@"Waiting for a stable LIVE host.");return;}
            if([control pagePastConfirmedLiveHost:first actor:account visit:visit])return;
            BOOL shopDetected=QBLiveShoppingEvidence(vc,first);
            if(shopDetected)QBFlow(visit,@"LIVE",@"signal",@"Room Shop proof observed");
            QBFlow(visit,@"LIVE",@"evaluated",shopDetected?@"Room Shop proof observed":@"Native evidence missing");
            // Detection is local and independent of permission to send.
            // Opening a different host does not clear an interrupted request.
            if(!QBLiveShoppingConsentMatches()){
                QBFlow(visit,@"LIVE",@"skipped",@"Auto-block disabled");
                QBSetLiveCheck(@"LIVE Shop could not send because playback or the setting is inactive.");
                return;
            }
            if(QBLiveManualBlockKnown(account,first[@"target"][@"user_id"])){
                QBFlow(visit,@"LIVE",@"skipped",@"Target already attempted");
                QBSetLiveCheck(@"Manual LIVE block already confirmed for this host.");
                return;
            }
            if([QBLiveShopAttemptedHosts containsObject:first[@"target"][@"user_id"]]){
                QBFlow(visit,@"LIVE",@"skipped",@"Target already attempted");
                QBSetLiveCheck(@"This LIVE host already had a block attempt.");
                return;
            }
            if(!shopDetected){
                QBFlow(visit,@"LIVE",@"skipped",@"Native evidence missing");
                QBSetLiveCheck(@"LIVE host verified; no Shop signal for this room yet.");
                return;
            }
            QBFollowState follow=QBLiveFollowState(vc,first);
            if(follow!=QBNotFollowing){
                QBFlow(visit,@"LIVE",@"skipped",follow==QBFollowing?@"Creator protected":@"Follow status unavailable");
                QBSetLiveCheck(follow==QBFollowing?@"Shop LIVE skipped: you follow this host.":
                    @"Shop LIVE skipped: TikTok did not verify whether you follow this host.");
                return;
            }
            if(QBLastLiveShopAttempt>0&&now-QBLastLiveShopAttempt<2.0){
                QBFlow(visit,@"LIVE",@"skipped",@"Block cooldown");
                QBSetLiveCheck(@"Shop LIVE detected; waiting for the next eligible check.");
                return;
            }
            if(!vc.viewIfLoaded.window.isKeyWindow||QBLivePendingExternalOpen()||QBLivePlaybackCoverVisible(vc)){
                QBFlow(visit,@"LIVE",@"skipped",!vc.viewIfLoaded.window.isKeyWindow?@"Playback window not key":@"Popup visible");
                QBSetLiveCheck(@"Shop LIVE detected; waiting for playback to regain focus after a cover or external open.");
                return;
            }
            QBSetLiveCheck(@"LIVE host and Shop signal verified.");
            QBFlow(visit,@"LIVE",@"eligible",nil);
            control.dramaCheckQueued=YES;
            __weak QBController *weakControl=control;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,500*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                QBController *c=weakControl;c.dramaCheckQueued=NO;
                if(c!=QBActiveLiveHost||![account isEqual:QBCurrentDramaAccount()]||!QBLiveShoppingConsentMatches()||CACurrentMediaTime()>c.liveProbeUntil||
                   !QBLiveSnapshotMatches(first,QBCurrentLiveHost(c.feed)))return;
                [c blockTarget:first[@"target"] postID:first[@"room"] sender:c.button automatic:YES];
            });
        }
    }
}
static char QBLiveAfterBlockKey;
static void QBLiveCheckAfterBlock(UIViewController *vc, NSString *previousRoom, NSUInteger trace) {
    id appearance=objc_getAssociatedObject(vc,&QBLiveAppearanceKey);
    if(!vc||!appearance||!previousRoom.length)return;
    NSObject *ticket=[NSObject new];
    objc_setAssociatedObject(vc,&QBLiveAfterBlockKey,ticket,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIViewController *weakVC=vc;
    // Native paging may not deliver a room-change event. Use a bounded
    // follow-up independently of the ordinary room and shopping callbacks.
    BOOL extended=QBLiveShopConfirmedStreak>=4;
    NSArray *times=extended?@[@0.45,@0.95,@1.65,@2.5,@3.5,@5.0,@7.0,@9.0,@12.0,@15.0,@17.0]:
                            @[@0.45,@0.95,@1.65,@2.5,@3.5,@5.0,@7.0,@9.0,@12.0];
    double finalTime=[times.lastObject doubleValue];
    __block BOOL observedNext=NO;
    QBVisibleVisit *visit=objc_getAssociatedObject(vc,&QBVisibleVisitKey);
    NSUInteger fromVisit=[visit.identity isEqual:previousRoom]?visit.number:0;
    for(NSNumber *delay in times){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            UIViewController *current=weakVC;
            if(observedNext||!current||objc_getAssociatedObject(current,&QBLiveAppearanceKey)!=appearance||
               objc_getAssociatedObject(current,&QBLiveAfterBlockKey)!=ticket||
               !QBLiveOpenedSurface(current)||!QBLiveShoppingConsentMatches())return;
            NSDictionary *room=QBCurrentLiveHost(current);
            QBTraceLiveRoom(room);
            if([previousRoom isEqual:room[@"room"]]){
                if(delay.doubleValue>=finalTime){
                    if(trace&&QBDeepDiagnostics())QBTraceEvent(@"Block timing",[NSString stringWithFormat:
                        @"#%lu LIVE | Diag: Pager stayed on original item",(unsigned long)trace],nil);
                    QBSetLiveCheck(@"Shop block confirmed, but TikTok still shows the same room.");
                }
                return;
            }
            if(room&&!observedNext){
                observedNext=YES;
                QBFlowAt(@"LIVE",@"settled",@"Visible item changed",fromVisit,trace,CACurrentMediaTime());
                QBFlowAt(@"LIVE",@"playback",QBPlaybackEvidence(current.viewIfLoaded),fromVisit,trace,CACurrentMediaTime());
                if(trace&&QBDeepDiagnostics())QBTraceEvent(@"Block timing",[NSString stringWithFormat:
                    @"#%lu LIVE | Diag: Pager reached next item",(unsigned long)trace],nil);
            }
            QBRefreshLiveHost(current);
            if(!room&&delay.doubleValue>=finalTime)
                QBSetLiveCheck(@"After blocking, TikTok did not expose a stable next LIVE host.");
        });
    }
}
static char QBLiveRecheckKey;
static void QBRecheckSettledLive(UIViewController *vc) {
    if(!vc||!objc_getAssociatedObject(vc,&QBLiveAppearanceKey))return;
    NSObject *ticket=[NSObject new];
    objc_setAssociatedObject(vc,&QBLiveRecheckKey,ticket,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIViewController *weakVC=vc;
    NSArray *times=QBLiveShopConfirmedStreak>=4?@[@0.25,@0.65,@1.25,@2.1,@3.8,@6.5,@9.0,@11.0,@13.0,@15.0,@16.3]:
                                                @[@0.25,@0.65,@1.25,@2.1,@3.8,@6.5,@9.0,@10.3];
    for(NSNumber *delay in times){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            UIViewController *current=weakVC;
            if(current&&objc_getAssociatedObject(current,&QBLiveRecheckKey)==ticket&&
               objc_getAssociatedObject(current,&QBLiveAppearanceKey))QBRefreshLiveHost(current);
        });
    }
}
static NSDictionary *QBLiveShoppingBagBinding(id value) {
    NSDictionary *snapshot=QBLiveRoomSnapshot(value);
    if(snapshot[@"room"]&&snapshot[@"owner"])return snapshot;
    Class wrapper=NSClassFromString(@"TikTokLiveRoomModel");
    Class userClass=NSClassFromString(@"TikTokLiveUserModel");
    if(!wrapper||![value isKindOfClass:wrapper])return nil;
    id owner=QBGet(value,@"owner");
    NSString *roomID=QBLivePositiveInteger(value,@"roomID");
    NSString *ownerID=userClass&&[owner isKindOfClass:userClass]?QBLivePositiveInteger(owner,@"userID"):nil;
    return roomID&&ownerID?@{@"room":roomID,@"owner":ownerID}:nil;
}
static void QBHookLiveShopSignal(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *notification){
        BOOL pending=QBLivePendingExternalOpen();
        QBLiveRecentExternalAccount=nil;
        QBLiveRecentExternalAt=0;
        if(pending)QBTraceLive(@"LIVE external handoff observed; recheck after playback returns.");
    }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *notification){
        QBLiveRecentExternalAccount=nil;
        QBLiveRecentExternalAt=0;
        UIViewController *vc=QBLiveAppearedController;
        if(!vc||!objc_getAssociatedObject(vc,&QBLiveAppearanceKey))return;
        // Manual controls have their own lifecycle; Shop can be off.
        QBRefreshLiveHost(vc);
        NSString *account=QBCurrentDramaAccount();
        if(!QBLiveShoppingConfigured(account))return;
        if(!QBLiveOpenedSurface(vc))return;
        QBTraceLive(@"TikTok returned to the foreground; checking the current LIVE.");
        QBActiveLiveHost.liveProbeRoom=nil;
        QBActiveLiveHost.liveProbeUntil=0;
        QBRecheckSettledLive(vc);
    }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *notification){
        UIViewController *vc=QBLiveAppearedController;
        if(vc.viewIfLoaded.window!=notification.object||!objc_getAssociatedObject(vc,&QBLiveAppearanceKey))return;
        QBRefreshLiveHost(vc);
    }];
    QBLiveShoppingBagViews=[NSMapTable weakToStrongObjectsMapTable];
    Class fragment=NSClassFromString(@"ECLiveShoppingBagAudienceItemFragment");
    SEL update=NSSelectorFromString(@"updateBagButton");
    Method method=fragment?class_getInstanceMethod(fragment,update):NULL;
    NSMethodSignature *sig=method?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)]:nil;
    if(sig.numberOfArguments==2&&sig.methodReturnType[0]=='v'){
        IMP original=method_getImplementation(method);
        class_replaceMethod(fragment,update,imp_implementationWithBlock(^(id object){
            ((void(*)(id,SEL))original)(object,update);
            void (^capture)(void)=^{
                id bag=QBGet(object,@"bagComponent");
                if(![bag isKindOfClass:UIView.class])return;
                [QBLiveShoppingBagViews removeObjectForKey:bag];
                id model=QBGet(object,@"viewModel");
                Class vm=NSClassFromString(@"ECLiveShoppingBagViewModel"), alternate=NSClassFromString(@"ECILiveShoppingBagViewModel");
                if(!((vm&&[model isKindOfClass:vm])||(alternate&&[model isKindOfClass:alternate]))||
                   !QBGetTrue(object,NSSelectorFromString(@"shouldShowShoppingBag")))return;
                NSDictionary *binding=QBLiveShoppingBagBinding(QBGet(model,@"liveRoomModel"));
                if(!binding[@"room"]||!binding[@"owner"])return;
                [QBLiveShoppingBagViews setObject:binding forKey:bag];
                UIViewController *vc=QBActiveLiveHost.feed;
                if(vc&&[bag isDescendantOfView:vc.viewIfLoaded])QBRecheckSettledLive(vc);
            };
            if(NSThread.isMainThread)capture();else dispatch_async(dispatch_get_main_queue(),capture);
        }),method_getTypeEncoding(method));
    }
    Class model=NSClassFromString(@"IESLiveRoomSlideViewModel");
    for(NSString *name in @[@"setCurrentShowingRoom:",@"scrollViewWillBeginDragging:",@"scrollViewDidEndDecelerating:",@"scrollViewDidEndScrollingAnimation:"]){
        SEL event=NSSelectorFromString(name);
        Method m=model?class_getInstanceMethod(model,event):NULL;
        NSMethodSignature *signature=m?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(m)]:nil;
        if(signature.numberOfArguments!=3||signature.methodReturnType[0]!='v'||[signature getArgumentTypeAtIndex:2][0]!='@')continue;
        IMP previous=method_getImplementation(m);
        class_replaceMethod(model,event,imp_implementationWithBlock(^(id object,id payload){
            ((void(*)(id,SEL,id))previous)(object,event,payload);
            dispatch_async(dispatch_get_main_queue(),^{
                UIViewController *vc=QBActiveLiveHost.feed;
                if(vc&&QBGet(vc,@"viewModel")==object){
                    if(event==@selector(scrollViewWillBeginDragging:)&&payload==QBLiveCollection(vc)&&QBLiveOpenedSurface(vc)){
                        QBLiveShopConfirmedStreak=0;
                        QBTraceLive(@"LIVE pager drag; checking the next visible LIVE.");
                    }else if(event==NSSelectorFromString(@"setCurrentShowingRoom:"))
                        {QBTraceLiveRoom(nil);QBTraceLive(@"TikTok reported a change to the shown LIVE room.");}
                    else
                        QBTraceLive(@"LIVE pager settled; rechecking the visible host.");
                    QBRecheckSettledLive(vc);
                }
            });
        }),method_getTypeEncoding(m));
    }
    SEL displayed=NSSelectorFromString(@"collectionView:cellDidFullyDisplay:indexPath:");
    Method displayMethod=model?class_getInstanceMethod(model,displayed):NULL;
    NSMethodSignature *displaySig=displayMethod?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(displayMethod)]:nil;
    if(displaySig.numberOfArguments==5&&displaySig.methodReturnType[0]=='v'&&
       [displaySig getArgumentTypeAtIndex:2][0]=='@'&&[displaySig getArgumentTypeAtIndex:3][0]=='@'&&[displaySig getArgumentTypeAtIndex:4][0]=='@'){
        IMP previous=method_getImplementation(displayMethod);
        class_replaceMethod(model,displayed,imp_implementationWithBlock(^(id object,id list,id cell,id index){
            ((void(*)(id,SEL,id,id,id))previous)(object,displayed,list,cell,index);
            dispatch_async(dispatch_get_main_queue(),^{
                UIViewController *vc=QBActiveLiveHost.feed;
                if(vc&&QBGet(vc,@"viewModel")==object&&QBLiveCollection(vc)==list)QBRecheckSettledLive(vc);
            });
        }),method_getTypeEncoding(displayMethod));
    }
}
static char QBLiveOpenBudgetKey;
static void QBHookLiveHost(void) {
    Class cls=NSClassFromString(@"IESLiveRoomSlideViewController");
    if(!cls||![cls isSubclassOfClass:UIViewController.class]||!QBVerifiedDramaBuild())return;
    SEL appear=@selector(viewDidAppear:),layout=@selector(viewDidLayoutSubviews),exit=@selector(viewWillDisappear:),gone=@selector(viewDidDisappear:);
    Method am=class_getInstanceMethod(cls,appear),lm=class_getInstanceMethod(cls,layout),em=class_getInstanceMethod(cls,exit),gm=class_getInstanceMethod(cls,gone);
    if(!am||!lm||!em||!gm)return;
    IMP a=method_getImplementation(am),l=method_getImplementation(lm),e=method_getImplementation(em),g=method_getImplementation(gm);
    class_replaceMethod(cls,appear,imp_implementationWithBlock(^(UIViewController *vc,BOOL animated){
        ((void(*)(id,SEL,BOOL))a)(vc,appear,animated);
        objc_setAssociatedObject(vc,&QBLiveClosingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if(!objc_getAssociatedObject(vc,&QBLiveOpenBudgetKey)){
            QBLiveShopConfirmedStreak=0;
            QBController *known=objc_getAssociatedObject(vc,&QBLiveHostKey);
            known.liveProbeRoom=nil;
            known.liveProbeUntil=0;
            QBTraceLiveRoom(nil);
            QBTraceLive(@"New LIVE session reset the chain.");
            objc_setAssociatedObject(vc,&QBLiveOpenBudgetKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        NSObject *ticket=[NSObject new];
        objc_setAssociatedObject(vc,&QBLiveAppearanceKey,ticket,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        QBLiveAppearedController=vc;
        QBRefreshLiveHost(vc);
        __weak UIViewController *weakVC=vc;
        for(NSNumber *delay in @[@0.25,@0.75,@1.5,@3.0,@6.0,@10.0,@13.0]){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
                UIViewController *current=weakVC;
                if(current&&objc_getAssociatedObject(current,&QBLiveAppearanceKey)==ticket)QBRefreshLiveHost(current);
            });
        }
    }),method_getTypeEncoding(am));
    SEL update=NSSelectorFromString(@"roomDataDidUpdate:");
    Method um=class_getInstanceMethod(cls,update);
    NSMethodSignature *signature=um?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(um)]:nil;
    if(signature.numberOfArguments==3&&signature.methodReturnType[0]=='v'&&[signature getArgumentTypeAtIndex:2][0]=='@'){
        IMP u=method_getImplementation(um);
        class_replaceMethod(cls,update,imp_implementationWithBlock(^(UIViewController *vc,id room){
            ((void(*)(id,SEL,id))u)(vc,update,room);
            __weak UIViewController *weakVC=vc;
            dispatch_async(dispatch_get_main_queue(),^{UIViewController *current=weakVC;if(current)QBRefreshLiveHost(current);});
        }),method_getTypeEncoding(um));
    }
    class_replaceMethod(cls,gone,imp_implementationWithBlock(^(UIViewController *vc,BOOL animated){
        ((void(*)(id,SEL,BOOL))g)(vc,gone,animated);
        __weak UIViewController *weakVC=vc;
        dispatch_async(dispatch_get_main_queue(),^{
            UIViewController *closed=weakVC;
            if(closed&&!closed.viewIfLoaded.window&&!objc_getAssociatedObject(closed,&QBLiveAppearanceKey)){
                objc_setAssociatedObject(closed,&QBLiveOpenBudgetKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(closed,&QBLiveClosingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        });
    }),method_getTypeEncoding(gm));
    class_replaceMethod(cls,exit,imp_implementationWithBlock(^(UIViewController *vc,BOOL animated){
        objc_setAssociatedObject(vc,&QBLiveClosingKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(vc,&QBLiveAppearanceKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if(QBLiveAppearedController==vc)QBLiveAppearedController=nil;
        QBRefreshLiveHost(vc);
        ((void(*)(id,SEL,BOOL))e)(vc,exit,animated);
    }),method_getTypeEncoding(em));
    class_replaceMethod(cls,layout,imp_implementationWithBlock(^(UIViewController *vc){
        ((void(*)(id,SEL))l)(vc,layout);
        QBRefreshLiveHost(vc);
    }),method_getTypeEncoding(lm));
}
static void QBHookFeedbackOwner(NSString *className,NSMapTable<id,NSString *> *owners){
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
static QBController *QBDiagPlayback(UIWindow *window) {
    for(id candidate in @[(id)QBActiveLiveHost?:NSNull.null,(id)QBActiveSearchPlayback?:NSNull.null,(id)QBActiveFeed?:NSNull.null]){
        if(candidate==NSNull.null)continue;
        QBController *control=candidate;
        UIView *root=control.feed.viewIfLoaded;
        if(!root.window||(window&&root.window!=window)||!QBVisible(root)||!QBCenter(root,root.window))continue;
        if(control.liveHostPlayback&&!control.searchPlayback&&!QBLiveOpenedSurface(control.feed))continue;
        if(!control.liveHostPlayback&&!control.searchPlayback&&!QBVerifiedForYou(control.feed))continue;
        if(control.searchPlayback&&!control.searchDiagnosticSurface)continue;
        return control;
    }
    return nil;
}
static NSString *QBDiagSurface(QBController *control) {
    if(!control)return @"surface unverified";
    return control.liveHostPlayback?@"LIVE":(control.searchPlayback?@"Search":@"For You");
}
static NSDictionary *QBDiagPlaybackState(QBController *control) {
    if(!control)return @{};
    UIViewController *vc=control.feed;
    NSString *identity=nil;
    if(control.liveHostPlayback)identity=[control visibleLiveHost][@"room"];
    else identity=QBPostID(QBCurrentPost(vc,control.searchPlayback));
    UIViewController *presenter=QBPresenter(vc.viewIfLoaded.window);
    return @{@"surface":QBDiagSurface(control),@"id":identity?:@"",
        @"presenter":QBDiagClass(presenter),@"state":@(UIApplication.sharedApplication.applicationState)};
}
static NSString *QBDiagTransition(NSDictionary *before,NSDictionary *after) {
    if(![after[@"state"] isEqual:@(UIApplicationStateActive)]||![after[@"surface"] length])
        return @"playback no longer observable";
    if(![before[@"surface"] isEqual:after[@"surface"]])return @"playback surface changed";
    if(![before[@"id"] length]||![after[@"id"] length])return @"post or room identity unverified";
    return [before[@"id"] isEqual:after[@"id"]]?@"same post or room":@"post or room changed";
}
static NSUInteger QBInteractionSequence,QBFeedbackSequence,QBPresentationSequence;
static NSString *QBLastNativeLiveChoice;
static NSUInteger QBLastNativeLiveChoiceOperation;
static CFTimeInterval QBLastNativeLiveChoiceAt;
static NSDictionary *QBLastNativeLiveChoiceBefore;
#import "BlockTokFeedbackObservation.h"

static void QBTraceLiveFeedbackSample(NSUInteger ticket, NSDictionary *before, BOOL finalSample) {
    NSDictionary *after=QBDiagPlaybackState(QBDiagPlayback(nil));
    NSString *beforeRoom=before[@"id"],*afterRoom=after[@"id"];
    BOOL live=[after[@"surface"] isEqual:@"LIVE"]&&
        [after[@"state"] isEqual:@(UIApplicationStateActive)]&&afterRoom.length>0;
    QBFeedbackRoomObservation comparison=QBFeedbackCompareRoom(beforeRoom.length>0,live,
        live&&[beforeRoom isEqual:afterRoom]);
    NSString *nav=comparison==QBFeedbackRoomSame?@"Feedback same LIVE room":
        comparison==QBFeedbackRoomChanged?@"Feedback different LIVE room":@"Feedback LIVE room unobserved";
    QBTraceEvent(@"Native feedback",[NSString stringWithFormat:
        @"#%lu LIVE | Type: observed | Diag: %@%@",
        (unsigned long)ticket,nav,finalSample?@" | Diag: Feedback acceptance unconfirmed at timeout":@""],nil);
}
static NSUInteger QBRecentLiveFeedbackOperation(NSDictionary *before) {
    CFTimeInterval age=CACurrentMediaTime()-QBLastNativeLiveChoiceAt;
    NSString *room=before[@"id"],*startingRoom=QBLastNativeLiveChoiceBefore[@"id"];
    BOOL activeRoom=[before[@"surface"] isEqual:@"LIVE"]&&[before[@"state"] isEqual:@(UIApplicationStateActive)];
    if(!QBFeedbackCouldLinkNativeStage(QBLastNativeLiveChoiceOperation!=0,age,activeRoom,
        room.length>0&&startingRoom.length>0&&[room isEqual:startingRoom]))return 0;
    return QBLastNativeLiveChoiceOperation;
}
static void QBObserveLiveFeedbackAfterCall(NSUInteger operation, NSString *selector, BOOL hasCompletion, BOOL isRequest) {
    if(!operation||!QBDeepDiagnostics())return;
    // A returned method or local pager deletion does not prove the server
    // accepted an action. Do not inspect or substitute the completion block.
    QBTraceEvent(@"Native feedback",[NSString stringWithFormat:
        @"#%lu LIVE | Type: observed | Native selector: %@ | %@",
        (unsigned long)operation,selector,isRequest?(hasCompletion?
           @"Request API returned; completion supplied, result not observed":
           @"Request API returned; no completion supplied"):@"Native handler returned; acceptance not established"],nil);
}
static void QBTraceFeedbackStage(NSString *stage, id model, BOOL sampleOutcome, BOOL liveHint) {
    if(!NSThread.isMainThread||!QBDeepDiagnostics())return;
    QBController *control=QBDiagPlayback(nil);
    NSDictionary *before=(sampleOutcome||liveHint)?QBDiagPlaybackState(control):nil;
    NSUInteger linked=liveHint?QBRecentLiveFeedbackOperation(before):0;
    NSString *selector=nil;
    BOOL request=NO;
    if(linked){
        if([stage hasPrefix:@"IESLiveMTDislikeApi.dislikeRoomWithEnterFrom:"]){
            selector=@"dislikeRoomWithEnterFrom:enterMethod:completion:";
            request=YES;
        }else if([stage hasPrefix:@"IESLiveRoomSlideViewModel.clickDislikeActionInRoom:"])
            selector=@"clickDislikeActionInRoom:";
        else if([stage hasPrefix:@"IESLiveRoomSlideViewModel.clickDislikeActionInSharePanel:"])
            selector=@"clickDislikeActionInSharePanel:";
        else if([stage hasPrefix:@"IESLiveRoomSlideViewController.dislikeService:didDeleteIndexPath:"])
            selector=@"dislikeService:didDeleteIndexPath:";
        else if([stage hasPrefix:@"IESLiveMTLongPressManager.dislikeAction"])
            selector=@"dislikeAction";
        else if([stage hasPrefix:@"IESLiveMTLongPressFragment.trackLongPressDislikeClick"])
            selector=@"trackLongPressDislikeClick";
        if(selector)QBTraceEvent(@"Native feedback",[NSString stringWithFormat:
            @"#%lu LIVE | Type: %@ | Diag: %@ | Native selector: %@",
            (unsigned long)linked,request?@"requested":@"observed",QBLastNativeLiveChoice,selector],nil);
    }
    if(liveHint&&linked)return;
    NSUInteger ticket=sampleOutcome?++QBFeedbackSequence:0;
    NSString *scope=liveHint?@"LIVE":QBDiagSurface(control);
    NSString *post=QBDecimalID(QBPostID(model));
    NSString *label=ticket?[NSString stringWithFormat:@"#%lu ",(unsigned long)ticket]:@"";
    BOOL pendingMatch=post.length&&QBFeedbackPostMatches(post,QBPendingFeedback.feedbackPostID);
    if(liveHint&&sampleOutcome){
        // These existing callbacks identify an entry surface, not one of the
        // choices in TikTok's menu, and do not carry a verifiable receipt.
        NSString *source=[stage containsString:@"InSharePanel"]?@"Feedback LIVE share panel":
            [stage containsString:@"InRoom"]?@"Feedback LIVE room action":@"Feedback LIVE long press";
        BOOL bound=control.liveHostPlayback&&[before[@"id"] length]>0&&
            [before[@"state"] isEqual:@(UIApplicationStateActive)];
        QBIncident(@"Native feedback",[NSString stringWithFormat:
            @"#%lu LIVE | Type: observed | Diag: %@ | Diag: %@ | Diag: Feedback choice unverified",
            (unsigned long)ticket,source,bound?@"Feedback starting LIVE room observed":@"Feedback starting LIVE room unverified"],nil);
        if(!bound)return;
        for(NSNumber *delay in @[@0.45,@2.0]){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
                if(QBDeepDiagnostics())QBTraceLiveFeedbackSample(ticket,before,delay.doubleValue==2.0);
            });
        }
        return;
    }
    QBIncident(@"Native feedback",[NSString stringWithFormat:@"%@%@ | %@ | origin=%@%@",
        label,scope,stage,pendingMatch?@"matches pending gray × post":@"unverified",
        post?[NSString stringWithFormat:@" | post=%@",post]:@""],nil);
    if(!sampleOutcome||!control)return;
    for(NSNumber *delay in @[@0.45,@2.0]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            if(!QBDeepDiagnostics())return;
            NSDictionary *after=QBDiagPlaybackState(QBDiagPlayback(nil));
            QBTraceEvent(@"Native feedback",[NSString stringWithFormat:@"#%lu after %.2fs: %@; presenter=%@. Navigation alone is not confirmation.",
                (unsigned long)ticket,delay.doubleValue,QBDiagTransition(before,after),after[@"presenter"]?:@"none"],nil);
        });
    }
}
static void QBObserveNativeFeedback(void){
    Class manager=NSClassFromString(@"AWEAwemeInteractionManager");
    SEL sel=NSSelectorFromString(@"postDislikeNotificationWithAweme:");
    Method m=manager?class_getClassMethod(manager,sel):NULL;
    if(!m)return;
    const char *types=method_getTypeEncoding(m);
    NSMethodSignature *sig=[NSMethodSignature signatureWithObjCTypes:types];
    if(!sig||sig.numberOfArguments!=3||sig.methodReturnType[0]!='v'||[sig getArgumentTypeAtIndex:2][0]!='@')return;
    IMP original=method_getImplementation(m);
    IMP hook=imp_implementationWithBlock(^(id cls,id model){
        NSString *postID=[QBPostID(model) copy];
        ((void(*)(id,SEL,id))original)(cls,sel,model);
        if(postID.length)dispatch_async(dispatch_get_main_queue(),^{
            if(QBDeepDiagnostics())QBIncident(@"Native feedback",
                [NSString stringWithFormat:@"AWEAwemeInteractionManager.postDislikeNotificationWithAweme: | origin=%@",
                [QBPendingFeedback.feedbackPostID isEqual:postID]?@"BlockTok gray button":@"TikTok or another caller"],nil);
            [QBPendingFeedback nativeFeedbackObserved:postID];
        });
    });
    class_replaceMethod(object_getClass(manager),sel,hook,types);
    QBFeedbackSignalInstalled=YES;
}
static NSString *QBInterruptionSnapshot(void) {
    QBController *control=QBDiagPlayback(nil);
    if(!control){
        if(!QBLastVisibleTrace)return @"No visible playback surface.";
        return [NSString stringWithFormat:@"No visible playback surface | last observed %.1fs ago: %@",
            MAX(0,CACurrentMediaTime()-[QBLastVisibleTrace[@"time"] doubleValue]),QBLastVisibleTrace[@"summary"]];
    }
    UIView *root=control.feed.viewIfLoaded;
    UIWindow *window=root.window;
    UIViewController *presenter=QBPresenter(window);
    NSString *cover=@"none";
    if(presenter.viewIfLoaded&&![root isDescendantOfView:presenter.view])
        cover=QBDiagClass(presenter);
    NSString *center=@"unavailable";
    NSMutableOrderedSet<NSString *> *uiClasses=[NSMutableOrderedSet orderedSet];
    if(control.feed)[uiClasses addObject:QBDiagClass(control.feed)];
    if(presenter)[uiClasses addObject:QBDiagClass(presenter)];
    if(window)[uiClasses addObject:QBDiagClass(window)];
    double alpha=0;
    // Observe the hit target without delivering a touch. Do not dismiss or hide anything.
    if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&window){
        CGPoint point=CGPointMake(CGRectGetMidX(window.bounds),CGRectGetMidY(window.bounds));
        UIView *hit=[window hitTest:point withEvent:nil];
        NSMutableArray *layers=[NSMutableArray array];
        for(UIView *v=hit;v&&v!=window&&layers.count<6;v=v.superview){
            NSString *name=QBDiagClass(v);
            [layers addObject:name];
            [uiClasses addObject:name];
        }
        center=layers.count?[layers componentsJoinedByString:@">"]:QBDiagClass(hit);
        alpha=hit?hit.alpha:0;
    }
    UIWindow *keyWindow=nil;
    for(UIWindow *candidate in window.windowScene.windows)if(candidate.isKeyWindow){keyWindow=candidate;break;}
    NSString *snapshot=[NSString stringWithFormat:@"%@ controller=%@ presenter=%@ blockTokDialog=%d cover=%@ center=%@ alpha=%.2f keyWindow=%@ sameWindow=%d | Block hidden=%d busy=%d probes queued=%d/%d | %@",
        control.liveHostPlayback?@"LIVE":(control.searchPlayback?@"Search":@"For You"),
        QBDiagClass(control.feed),QBDiagClass(presenter),[objc_getAssociatedObject(presenter,&QBOwnedPresentationKey) boolValue],cover,center,alpha,
        QBDiagClass(keyWindow),keyWindow==window,control.button.hidden,control.busy,control.dramaCheckQueued,control.shopCheckQueued,
        control.liveHostPlayback?(QBLiveTraceContext?:@"room unverified"):@"feed"];
    if(control.liveHostPlayback){
        NSDictionary *visible=QBCurrentLiveHost(control.feed);
        if(visible){QBTraceLiveRoom(visible);QBTraceObservedLiveRoom(visible);}
        snapshot=[snapshot stringByAppendingFormat:@" | %@ | latest action type: %@",
            visible?QBLiveLabels(0):@"LIVE labels: v0 r0 h0 prior0 b0",
            CACurrentMediaTime()-QBLastActionAt<=5.0?(QBLastActionType?:@"unknown"):@"unknown"];
    }
    if(keyWindow)[uiClasses addObject:QBDiagClass(keyWindow)];
    if(keyWindow.rootViewController)[uiClasses addObject:QBDiagClass(keyWindow.rootViewController)];
    for(NSString *name in uiClasses)
        snapshot=[snapshot stringByAppendingFormat:@" | UI class: %@",name];
    if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive)
        QBLastVisibleTrace=@{@"time":@(CACurrentMediaTime()),@"summary":snapshot};
    return snapshot;
}
// Nearby activity is context, not proof that a block caused the interruption.
static void QBTraceLiveInterruptionLink(NSString *event, NSUInteger incident, QBController *control) {
    UIViewController *live=QBLiveDiagController;
    CFTimeInterval age=CACurrentMediaTime()-QBLiveDiagSent;
    if(!control.liveHostPlayback)return;
    BOOL opening=[event hasSuffix:@"request;"];
    NSString *scope=opening?@"External open":@"LIVE Block context";
    CFTimeInterval now=CACurrentMediaTime();
    NSString *entry=QBObservedEntryAt>0?[NSString stringWithFormat:@"verified room entry %.0f ms ago",(now-QBObservedEntryAt)*1000]:
        @"room entry unobserved";
    NSString *action=now-QBLastActionAt<=5.0?(QBLastActionType?:@"unknown"):@"unknown";
    NSString *prelude=[NSString stringWithFormat:@"%@ | %@ | nearby action type: %@ (timing only)",
        opening?@"Handoff prelude":@"Popup context",entry,action];
    if(opening&&QBLastLiveManualTapController==control.feed&&QBLastLiveManualTapAt>0&&now-QBLastLiveManualTapAt<=5.0)
        prelude=[prelude stringByAppendingFormat:@" | Last BlockTok LIVE Block tap %.0f ms ago, visit %@ (timing only) | Native selector: tap:",
            (now-QBLastLiveManualTapAt)*1000,QBLastLiveManualTapVisit?[@(QBLastLiveManualTapVisit) stringValue]:@"unknown"];
    if(opening&&QBLiveDiagPresentationAt>0&&now-QBLiveDiagPresentationAt<=5.0)
        prelude=[prelude stringByAppendingFormat:@" | presentation requested %.0f ms ago; visibility independent | UI class: %@",
            (now-QBLiveDiagPresentationAt)*1000,QBLiveDiagPresentationClass];
    if(!QBLiveDiagBlock||!live||live!=control.feed||age<0||age>8.0){
        QBIncident(scope,[NSString stringWithFormat:@"#%lu | Type: observed | %@ | no nearby block send observed; reply and pager unknown | %@ | %@",
            (unsigned long)incident,event,QBLiveLabels(0),prelude],nil);
        return;
    }
    NSString *room=QBCurrentLiveHost(live)[@"room"];
    NSString *relation=!room.length?@"room unverified":
        ([room isEqual:QBLiveDiagRoom]?@"same room":@"post or room changed");
    NSString *reply=QBLiveDiagReply?[NSString stringWithFormat:@" | Diag: %@",QBLiveDiagReply]:@" | busy=1";
    if(QBLiveDiagPagerAt>0)prelude=[prelude stringByAppendingFormat:@" | pager call %.0f ms after send",(QBLiveDiagPagerAt-QBLiveDiagSent)*1000];
    if(QBLiveDiagPagerResultAt>0)prelude=[prelude stringByAppendingFormat:@" | pager result %.0f ms after send",(QBLiveDiagPagerResultAt-QBLiveDiagSent)*1000];
    if(QBLiveDiagReplyAt>0)prelude=[prelude stringByAppendingFormat:@" | reply observed %.0f ms after send",(QBLiveDiagReplyAt-QBLiveDiagSent)*1000];
    QBIncident(scope,[NSString stringWithFormat:@"#%lu | Type: observed | %@ | %@ | %@ | %.0f ms after send; pager %@; %@%@ | %@",
        (unsigned long)incident,event,QBLiveLabels(QBLiveDiagBlock),QBLiveDiagAuto?@"Automatic block candidate":@"Manual block requested",
        age*1000,QBLiveDiagPager?:@"request or result unobserved",relation,reply,prelude],nil);
}
static NSUInteger QBExternalTraceSequence,QBExternalTraceOperation;
static NSUInteger QBWindowIncident;
static CFTimeInterval QBWindowIncidentAt;
static CFTimeInterval QBExternalTraceRequestedAt,QBExternalTraceReturnedAt;
static BOOL QBExternalTraceBackgrounded;
static NSUInteger QBExternalReturnVisit;
static BOOL QBExternalKeyObserved;
static NSString *QBExternalPlatformCallers(NSArray<NSNumber *> *frames);
static void QBTraceExternalLifecycle(NSString *name, NSString *snapshot) {
    if(!QBExternalTraceOperation)return;
    CFTimeInterval now=CACurrentMediaTime();
    if([name isEqual:UIApplicationDidEnterBackgroundNotification]&&now-QBExternalTraceRequestedAt<=2.0){
        QBExternalTraceBackgrounded=YES;
        QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: background | Entered background after open request | %@",
            (unsigned long)QBExternalTraceOperation,snapshot],nil);
    }else if([name isEqual:UIApplicationDidBecomeActiveNotification]&&QBExternalTraceBackgrounded){
        QBExternalTraceBackgrounded=NO;
        QBExternalTraceReturnedAt=now;
        QBExternalReturnVisit=[snapshot containsString:@"LIVE labels: v0 "]?0:QBObservedVisit;
        QBExternalKeyObserved=NO;
        QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: foreground | Became active after open request | %@",
            (unsigned long)QBExternalTraceOperation,snapshot],nil);
    }
}
static void QBObserveInterruptions(void) {
    NSNotificationCenter *center=NSNotificationCenter.defaultCenter;
    NSArray *names=@[UIApplicationWillResignActiveNotification,UIApplicationDidEnterBackgroundNotification,
        UIApplicationWillEnterForegroundNotification,UIApplicationDidBecomeActiveNotification,
        UIWindowDidBecomeKeyNotification,UIWindowDidResignKeyNotification,
        UISceneDidActivateNotification,UISceneWillDeactivateNotification];
    NSArray *labels=@[@"Will resign active",@"Entered background; destination not known",@"Will enter foreground",
        @"Became active",@"Window became key",@"Window resigned key",
        @"Scene became active",@"Scene will deactivate"];
    for(NSUInteger i=0;i<names.count;i++){
        NSString *label=labels[i];
        [center addObserverForName:names[i] object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
            if(!QBDeepDiagnostics())return;
            UIWindow *changed=[note.object isKindOfClass:UIWindow.class]?note.object:nil;
            NSString *windowDetails=changed?[NSString stringWithFormat:@" | eventWindow=%@ root=%@ level=%.1f",
                QBDiagClass(changed),QBDiagClass(changed.rootViewController),changed.windowLevel]:@"";
            NSString *snapshot=QBInterruptionSnapshot();
            if(changed)windowDetails=[windowDetails stringByAppendingFormat:@" | UI class: %@ | UI class: %@",
                QBDiagClass(changed),QBDiagClass(changed.rootViewController)];
            BOOL windowEvent=changed!=nil;
            if(windowEvent&&(!QBWindowIncident||CACurrentMediaTime()-QBWindowIncidentAt>1.0)){
                QBWindowIncident=++QBExternalTraceSequence;
                QBWindowIncidentAt=CACurrentMediaTime();
            }
            NSString *code=i==1||i==7?@"background":i==3||i==6?@"foreground":
                i==4?@"window_key":i==5?@"window_resigned":@"observed";
            QBIncident(@"Interruption",[NSString stringWithFormat:@"#%lu | Type: %@ | %@%@ | %@",
                (unsigned long)(windowEvent?QBWindowIncident:QBExternalTraceOperation),code,label,windowDetails,snapshot],nil);
            QBTraceExternalLifecycle(note.name,snapshot);
        }];
    }
    QBUpdateInterruptionMonitor();
}
static NSTimer *QBInterruptionTimer;
static NSString *QBPreviousInterruptionSnapshot;
static BOOL QBPreviousLiveCover;
static void QBUpdateInterruptionMonitor(void) {
    [QBInterruptionTimer invalidate];QBInterruptionTimer=nil;
    QBPreviousInterruptionSnapshot=nil;
    QBPreviousLiveCover=NO;
    if(!QBDeepDiagnostics()){
        QBLastVisibleTrace=nil;QBExternalTraceOperation=0;QBExternalTraceBackgrounded=NO;QBResetLiveDiagBlock();
        return;
    }
    QBInterruptionTimer=[NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(__unused NSTimer *tick){
        if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
            QBPreviousInterruptionSnapshot=nil;return;
        }
        UIView *live=QBActiveLiveHost.feed.viewIfLoaded;
        if(!live.window||!QBCenter(live,live.window)){
            if(QBExternalTraceOperation&&QBExternalTraceReturnedAt>0&&CACurrentMediaTime()-QBExternalTraceReturnedAt>8.0){
                QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: not_verified | recovery unobserved | Diag: Playback not visible",
                    (unsigned long)QBExternalTraceOperation],nil);
                QBExternalTraceOperation=0;
            }
            QBPreviousInterruptionSnapshot=nil;QBPreviousLiveCover=NO;return;
        }
        NSString *snapshot=QBInterruptionSnapshot();
        BOOL snapshotChanged=![snapshot isEqual:QBPreviousInterruptionSnapshot];
        QBPreviousInterruptionSnapshot=snapshot;
        BOOL cover=[snapshot containsString:@"center=GBLStreamMediaCoverView"];
        BOOL linked=QBExternalTraceOperation&&QBExternalTraceReturnedAt>0;
        NSUInteger visit=[snapshot containsString:@"LIVE labels: v0 "]?0:QBObservedVisit;
        if(linked&&!QBExternalReturnVisit)QBExternalReturnVisit=visit;
        BOOL key=live.window.isKeyWindow;
        BOOL player=[snapshot containsString:@"UI class: LyraxPlayerView"]||[snapshot containsString:@"UI class: TTPlayerView"];
        NSString *recovery=linked?QBExternalRecovery(YES,QBExternalReturnVisit,visit,key,cover,player,
            CACurrentMediaTime()-QBExternalTraceReturnedAt>8.0):nil;
        if(linked&&[recovery isEqual:@"changed"]){
            QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: changed | recovery unknown; new room observed | %@",
                (unsigned long)QBExternalTraceOperation,snapshot],nil);
            QBExternalTraceOperation=0;linked=NO;
        }
        if(cover!=QBPreviousLiveCover){
            QBVisibleVisit *visible=objc_getAssociatedObject(QBActiveLiveHost.feed,&QBVisibleVisitKey);
            QBQueueStructure(QBActiveLiveHost.feed,visible,QBExternalTraceOperation);
            QBPreviousLiveCover=cover;
            NSString *event=cover?@"Native LIVE stream cover appeared":@"Native LIVE stream cover cleared";
            if(linked){
                QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: %@ | %@ | %@",
                    (unsigned long)QBExternalTraceOperation,cover?@"stream_cover":@"visible",event,snapshot],nil);
            }else QBIncident(@"Interruption",[NSString stringWithFormat:@"%@ | %@",event,snapshot],nil);
        }
        if(linked&&key&&!QBExternalKeyObserved){
            QBExternalKeyObserved=YES;
            QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: window_key | LIVE playback window is key | %@",
                (unsigned long)QBExternalTraceOperation,snapshot],nil);
        }
        if(linked&&recovery){
            QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: %@ | %@ | %@",
                (unsigned long)QBExternalTraceOperation,recovery,[recovery isEqual:@"success"]?
                @"player observed with key LIVE window and no cover":@"recovery not verified before observation expired",snapshot],nil);
            QBExternalTraceOperation=0;
        }
        if(snapshotChanged)QBTraceEvent(@"LIVE UI",snapshot,nil);
    }];
    [NSRunLoop.mainRunLoop addTimer:QBInterruptionTimer forMode:NSDefaultRunLoopMode];
}
// These are observational hooks. The original implementation gets the original arguments once.
static void QBObserveLiveMenuOpener(void) {
    QBLiveNativeMenuManagers=[NSMapTable weakToWeakObjectsMapTable];
    QBLivePreviewMenuComponents=[NSMapTable weakToWeakObjectsMapTable];
    QBObservedOpenLiveSlideModels=[NSMapTable weakToWeakObjectsMapTable];
    Class manager=NSClassFromString(@"IESLiveMTLongPressManager");
    Class component=NSClassFromString(@"TTKLivePreviewPageLongPressComponent");
    Class preview=NSClassFromString(@"TTKLivePreviewPageTableViewCell");
    // Use only the native owner's existing bindings. Never create a gesture
    // recognizer or modify the manager's selected room.
    void (^record)(id,BOOL)=^(id owner,BOOL forPreview){
        if(!NSThread.isMainThread)return;
        if(forPreview){
            id cell=QBGet(owner,@"currentContainCell");
            if(preview&&[cell isKindOfClass:preview])[QBLivePreviewMenuComponents setObject:owner forKey:cell];
        }else{
            id list=QBGet(owner,@"collectionView");
            if([list isKindOfClass:UICollectionView.class])[QBLiveNativeMenuManagers setObject:owner forKey:list];
        }
    };
    SEL mount=NSSelectorFromString(@"componentDidMount");
    Method mounted=component?class_getInstanceMethod(component,mount):NULL;
    if(mounted&&QBTraceHookSignature([NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(mounted)],@[])){
        IMP original=method_getImplementation(mounted);
        class_replaceMethod(component,mount,imp_implementationWithBlock(^(id owner){
            ((void(*)(id,SEL))original)(owner,mount);
            record(owner,YES);
        }),method_getTypeEncoding(mounted));
    }
    for(NSArray *row in @[@[manager?:NSNull.null,@"setDislikeRoom:",@NO],
                           @[component?:NSNull.null,@"setCurrentContainCell:",@YES],
                           @[component?:NSNull.null,@"setLongPressViewModel:",@YES],
                           @[component?:NSNull.null,@"showLongPressMenuOnCard:",@YES]]){
        if(row[0]==NSNull.null)continue;
        Class ownerClass=row[0];
        SEL selector=NSSelectorFromString(row[1]);
        Method method=class_getInstanceMethod(ownerClass,selector);
        if(!method||!QBTraceHookSignature([NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)],@[@"@"]))continue;
        IMP original=method_getImplementation(method);
        BOOL forPreview=[row[2] boolValue];
        class_replaceMethod(ownerClass,selector,imp_implementationWithBlock(^(id owner,id value){
            ((void(*)(id,SEL,id))original)(owner,selector,value);
            record(owner,forPreview);
        }),method_getTypeEncoding(method));
    }
}
// Observe an actual pager binding during native setup, before the user ever
// opens a menu. This does not invoke feedback or change the model/pager.
static void QBRememberOpenLiveModel(id owner,id pager) {
    if(!NSThread.isMainThread||![pager isKindOfClass:UICollectionView.class])return;
    NSHashTable *models=[QBOpenLiveModelsByPager objectForKey:pager];
    if(!models){
        models=[NSHashTable weakObjectsHashTable];
        [QBOpenLiveModelsByPager setObject:models forKey:pager];
    }
    [models addObject:owner];
}
static void QBObserveOpenLivePagerBinding(void) {
    QBOpenLiveModelsByPager=[NSMapTable weakToStrongObjectsMapTable];
    Class cls=NSClassFromString(@"IESLiveRoomSlideViewModel");
    if(!cls)return;
    SEL getter=NSSelectorFromString(@"collectionView");
    Method gm=class_getInstanceMethod(cls,getter);
    NSMethodSignature *gs=gm?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(gm)]:nil;
    if(gs.numberOfArguments==2&&gs.methodReturnType[0]=='@'&&gs.methodReturnType[1]!='?'){
        IMP original=method_getImplementation(gm);
        class_replaceMethod(cls,getter,imp_implementationWithBlock(^id(id owner){
            id pager=((id(*)(id,SEL))original)(owner,getter);
            QBRememberOpenLiveModel(owner,pager);
            return pager;
        }),method_getTypeEncoding(gm));
    }
    SEL setter=NSSelectorFromString(@"setCollectionView:");
    Method sm=class_getInstanceMethod(cls,setter);
    NSMethodSignature *ss=sm?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(sm)]:nil;
    if(QBTraceHookSignature(ss,@[@"@"])){
        IMP original=method_getImplementation(sm);
        class_replaceMethod(cls,setter,imp_implementationWithBlock(^(id owner,id pager){
            ((void(*)(id,SEL,id))original)(owner,setter,pager);
            QBRememberOpenLiveModel(owner,pager);
        }),method_getTypeEncoding(sm));
    }
}
static void QBObserveFeedbackSelectors(void) {
    QBObserveLiveMenuOpener();
    QBObserveOpenLivePagerBinding();
    Class interaction=NSClassFromString(@"AWEAwemeInteractionManager");
    SEL dislike=NSSelectorFromString(@"dislikeAweme:withMethodType:enterFrom:enterMethod:completion:");
    Method dm=interaction?class_getClassMethod(interaction,dislike):NULL;
    NSMethodSignature *ds=dm?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(dm)]:nil;
    if(ds.numberOfArguments==7&&ds.methodReturnType[0]=='v'&&[ds getArgumentTypeAtIndex:2][0]=='@'&&
       !strcmp([ds getArgumentTypeAtIndex:3],@encode(NSUInteger))&&
       [ds getArgumentTypeAtIndex:4][0]=='@'&&[ds getArgumentTypeAtIndex:5][0]=='@'&&
       !strcmp([ds getArgumentTypeAtIndex:6],"@?")){
        IMP orig=method_getImplementation(dm);
        IMP observe=imp_implementationWithBlock(^(id owner,id model,NSUInteger type,id from,id method,id completion){
            QBTraceFeedbackStage(@"AWEAwemeInteractionManager.dislikeAweme called",model,YES,NO);
            ((void(*)(id,SEL,id,NSUInteger,id,id,id))orig)(owner,dislike,model,type,from,method,completion);
        });
        class_replaceMethod(object_getClass(interaction),dislike,observe,method_getTypeEncoding(dm));
    }
    Class panel=NSClassFromString(@"TTKFeedInteractionLongPressPanelManager");
    SEL panelAction=QBFeedDislikeSelector();
    Method pm=panel?class_getInstanceMethod(panel,panelAction):NULL;
    NSMethodSignature *ps=pm?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(pm)]:nil;
    if(ps.numberOfArguments==4&&ps.methodReturnType[0]=='v'&&
       !strcmp([ps getArgumentTypeAtIndex:2],@encode(BOOL))&&[ps getArgumentTypeAtIndex:3][0]=='@'){
        IMP orig=method_getImplementation(pm);
        IMP observe=imp_implementationWithBlock(^(id owner,BOOL filter,id error){
            QBTraceFeedbackStage(@"TTKFeedInteractionLongPressPanelManager.longPressDislikeVideo called",nil,YES,NO);
            ((void(*)(id,SEL,BOOL,id))orig)(owner,panelAction,filter,error);
        });
        class_replaceMethod(panel,panelAction,observe,method_getTypeEncoding(pm));
    }
    // Known iOS 48.1.0 LIVE selectors from the existing runtime inventory.
    const NSArray *stages=@[
        @[@"IESLiveMTLongPressFragment",@"trackLongPressDislikeClick",@NO,@[]],
        @[@"IESLiveMTLongPressManager",@"dislikeAction",@YES,@[]],
        @[@"IESLiveRoomSlideViewModel",@"clickDislikeActionInRoom:",@YES,@[@"@"]],
        @[@"IESLiveRoomSlideViewModel",@"clickDislikeActionInSharePanel:",@YES,@[@"@"]],
        @[@"IESLiveRoomSlideViewController",@"dislikeService:didDeleteIndexPath:",@NO,@[@"@",@"@"]],
        @[@"IESLiveMTDislikeApi",@"dislikeRoomWithEnterFrom:enterMethod:completion:",@NO,@[@"@",@"@",@"@?"]]
    ];
    for(NSArray *row in stages){
        Class cls=NSClassFromString(row[0]);SEL sel=NSSelectorFromString(row[1]);
        Method method=cls?class_getInstanceMethod(cls,sel):NULL;
        NSMethodSignature *sig=method?[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)]:nil;
        if(!QBTraceHookSignature(sig,row[3]))continue;
        NSString *stage=[NSString stringWithFormat:@"%@.%@ called",row[0],row[1]];
        BOOL sample=[row[2] boolValue];IMP original=method_getImplementation(method),observe=NULL;
        if(sig.numberOfArguments==2)
            observe=imp_implementationWithBlock(^(id owner){
                QBTraceFeedbackStage(stage,nil,sample,YES);
                ((void(*)(id,SEL))original)(owner,sel);
            });
        else if(sig.numberOfArguments==3&&[sig getArgumentTypeAtIndex:2][0]=='@')
            observe=imp_implementationWithBlock(^(id owner,id value){
                if(NSThread.isMainThread&&sel==NSSelectorFromString(@"clickDislikeActionInRoom:")){
                    QBController *active=QBActiveLiveHost;
                    UIViewController *feed=active.feed;
                    // Learn only from the actual native audience action; keep
                    // neither its arguments nor identifiers. A popup can cover
                    // the viewport as the action fires, so use the owned pager.
                    id pager=QBGet(owner,@"collectionView");
                    if(feed)QBTraceEvent(@"Native feedback",[NSString stringWithFormat:
                        @"LIVE | Type: observed | Diag: Native feedback source | UI class: %@ | UI class: %@ | Native selector: %@",
                        QBDiagClass(owner),QBDiagClass(value),NSStringFromSelector(sel)],nil);
                    if(feed&&[pager isKindOfClass:UICollectionView.class]&&
                       [(UIView *)pager isDescendantOfView:feed.viewIfLoaded])
                        [QBObservedOpenLiveSlideModels setObject:owner forKey:feed];
                }
                QBTraceFeedbackStage(stage,nil,sample,YES);
                ((void(*)(id,SEL,id))original)(owner,sel,value);
            });
        else if(sig.numberOfArguments==4&&[sig getArgumentTypeAtIndex:2][0]=='@'&&[sig getArgumentTypeAtIndex:3][0]=='@')
            observe=imp_implementationWithBlock(^(id owner,id service,id index){
                NSUInteger operation=NSThread.isMainThread&&QBDeepDiagnostics()?
                    QBRecentLiveFeedbackOperation(QBDiagPlaybackState(QBDiagPlayback(nil))):0;
                QBTraceFeedbackStage(stage,nil,sample,YES);
                ((void(*)(id,SEL,id,id))original)(owner,sel,service,index);
                if(operation)QBObserveLiveFeedbackAfterCall(operation,NSStringFromSelector(sel),NO,NO);
            });
        else if(sig.numberOfArguments==5&&[sig getArgumentTypeAtIndex:2][0]=='@'&&
                [sig getArgumentTypeAtIndex:3][0]=='@'&&!strcmp([sig getArgumentTypeAtIndex:4],"@?"))
            observe=imp_implementationWithBlock(^(id owner,id from,id enterMethod,id completion){
                NSUInteger operation=NSThread.isMainThread&&QBDeepDiagnostics()?
                    QBRecentLiveFeedbackOperation(QBDiagPlaybackState(QBDiagPlayback(nil))):0;
                QBTraceFeedbackStage(stage,nil,sample,YES);
                ((void(*)(id,SEL,id,id,id))original)(owner,sel,from,enterMethod,completion);
                if(operation)QBObserveLiveFeedbackAfterCall(operation,NSStringFromSelector(sel),completion!=nil,YES);
                else if(!NSThread.isMainThread)dispatch_async(dispatch_get_main_queue(),^{
                    if(QBDeepDiagnostics())QBTraceEvent(@"Native feedback",[NSString stringWithFormat:
                        @"LIVE | Type: observed | Native selector: %@ | Request API returned off main thread; no room attribution",
                        NSStringFromSelector(sel)],nil);
                });
            });
        if(observe)class_replaceMethod(cls,sel,observe,method_getTypeEncoding(method));
    }
}
static BOOL QBDiagEditableView(UIView *view) {
    for(UIView *v=view;v;v=v.superview)
        if([v conformsToProtocol:@protocol(UITextInput)]||[v isKindOfClass:UISearchBar.class])return YES;
    return NO;
}
static BOOL QBDiagPlaybackInteraction(UIView *view, QBController *control) {
    UIView *root=control.feed.viewIfLoaded;
    if(!root||!view.window||QBDiagEditableView(view))return NO;
    if([view isDescendantOfView:root])return YES;
    UIViewController *presenter=QBPresenter(view.window);
    if(presenter.presentingViewController&&presenter.viewIfLoaded.window==view.window&&
        [view isDescendantOfView:presenter.viewIfLoaded]&&
        [root isDescendantOfView:presenter.presentingViewController.viewIfLoaded])return YES;
    if(!control.liveHostPlayback||view.window.windowScene!=root.window.windowScene)return NO;
    for(UIView *node=view;node&&node!=view.window;node=node.superview){
        NSString *name=QBDiagClass(node);
        if([name hasPrefix:@"IESLive"]||[name hasPrefix:@"HTSLive"]||[name hasPrefix:@"GBL"])return YES;
    }
    return NO;
}
static QBController *QBDiagInteractionPlayback(UIWindow *window) {
    QBController *control=window?QBDiagPlayback(window):nil;
    if(control||!window.windowScene)return control;
    QBController *live=QBDiagPlayback(nil);
    return live.liveHostPlayback&&live.feed.viewIfLoaded.window.windowScene==window.windowScene?live:nil;
}
static NSString *QBExternalCallerKind(void) {
    Dl_info own={0};
    dladdr((const void *)&QBExternalCallerKind,&own);
    NSString *bundle=[NSBundle.mainBundle.bundlePath stringByAppendingString:@"/"];
    NSString *executable=NSBundle.mainBundle.executablePath;
    NSArray<NSNumber *> *frames=NSThread.callStackReturnAddresses;
    NSString *first=nil;
    NSMutableOrderedSet<NSString *> *known=[NSMutableOrderedSet orderedSet];
    for(NSUInteger i=1;i<MIN(frames.count,40);i++){
        Dl_info info={0};
        if(!dladdr((const void *)(uintptr_t)frames[i].unsignedLongLongValue,&info)||!info.dli_fname||
           (own.dli_fbase&&info.dli_fbase==own.dli_fbase))continue;
        NSString *path=[NSString stringWithUTF8String:info.dli_fname];
        if(!path.length||[path hasPrefix:@"/System/"]||[path hasPrefix:@"/usr/lib/"])continue;
        NSString *name=path.lastPathComponent.lowercaseString;
        if([name isEqual:@"asjtok.dylib"]||[name isEqual:@"asjtiktok.dylib"])[known addObject:@"Stack frame: ASJTok"];
        if([name isEqual:@"infinitok.dylib"])[known addObject:@"Stack frame: Infinitok"];
        if([name isEqual:@"gtok.dylib"])[known addObject:@"Stack frame: GTok"];
        if([name isEqual:@"loadcontrol.dylib"])[known addObject:@"Stack frame: LoadControl"];
        if([name isEqual:@"zxpluginsinject.dylib"])[known addObject:@"Stack frame: zxPluginsInject"];
        if(!first)first=[path isEqual:executable]?@"Caller frame: app executable":
            ([path hasPrefix:bundle]?@"Caller frame: bundled module":@"Caller frame: outside app bundle");
    }
    return known.count?[NSString stringWithFormat:@"%@ | %@",first?:@"Caller frame: unverified",
        [known.array componentsJoinedByString:@" | "]]:(first?:@"Caller frame: unverified");
}

// These contexts exist only while UIKit is dispatching on the main thread.
static NSString *QBExternalTouchDispatch,*QBExternalControlDispatch;

static NSString *QBExternalPlatformCallers(NSArray<NSNumber *> *frames) {
    static NSRegularExpression *methodPattern;
    static dispatch_once_t once;
    dispatch_once(&once,^{
        methodPattern=[NSRegularExpression regularExpressionWithPattern:
            @"\\A[+-]\\[([A-Za-z_$][A-Za-z0-9_.$]{0,159})(?:\\([A-Za-z0-9_]+\\))? ([A-Za-z_][A-Za-z0-9_:]{0,119})\\]\\z"
            options:0 error:NULL];
    });
    NSMutableArray<NSString *> *symbols=[NSMutableArray array],*methods=[NSMutableArray array];
    for(NSUInteger i=1;i<MIN(frames.count,40)&&symbols.count<8;i++){
        uintptr_t pc=(uintptr_t)frames[i].unsignedLongLongValue;
        Dl_info info={0};
        if(!pc||!dladdr((const void *)(pc-1),&info)||!info.dli_fname||!info.dli_fbase)continue;
        NSString *path=[NSString stringWithUTF8String:info.dli_fname];
        if(![path hasPrefix:@"/System/Library/"]&&![path hasPrefix:@"/usr/lib/"])continue;
        NSString *symbol=info.dli_sname?([NSString stringWithUTF8String:info.dli_sname]?:@""):@"";
        NSTextCheckingResult *match=[methodPattern firstMatchInString:symbol options:0 range:NSMakeRange(0,symbol.length)];
        if(match&&methods.count<4){
            [methods addObject:[@"UI class: " stringByAppendingString:[symbol substringWithRange:[match rangeAtIndex:1]]]];
            [methods addObject:[@"Native selector: " stringByAppendingString:[symbol substringWithRange:[match rangeAtIndex:2]]]];
        }
        BOOL named=match||[symbol hasPrefix:@"_dispatch_"]||[symbol hasPrefix:@"__CFRUNLOOP_"]||
           [symbol hasPrefix:@"__CFRunLoop"]||[symbol isEqual:@"UIApplicationMain"];
        [symbols addObject:[NSString stringWithFormat:@"Platform frame: f%lu %@ +0x%llx%@%@",(unsigned long)i,path.lastPathComponent,
            (unsigned long long)(pc-(uintptr_t)info.dli_fbase),named?@" ":@"",named?symbol:@""]];
    }
    [methods addObjectsFromArray:symbols];
    return methods.count?[methods componentsJoinedByString:@" | "]:@"Platform symbols unobserved";
}

static void QBObserveExternalOpenRequests(void) {
    SEL selector=@selector(openURL:options:completionHandler:);
    Method method=class_getInstanceMethod(UIApplication.class,selector);
    if(!method)return;
    const char *types=method_getTypeEncoding(method);
    if(!QBTraceHookSignature([NSMethodSignature signatureWithObjCTypes:types],@[@"@",@"@",@"@?"]))return;
    IMP original=method_getImplementation(method);
    IMP observe=imp_implementationWithBlock(^(UIApplication *app, NSURL *url, NSDictionary *options, id completion){
        if(NSThread.isMainThread&&QBLiveOpenedSurface(QBActiveLiveHost.feed)&&QBLiveShoppingConsentMatches()){
            QBLiveRecentExternalAccount=[QBCurrentDramaAccount() copy];
            QBLiveRecentExternalAt=CACurrentMediaTime();
        }
        NSUInteger observedOperation=0;
        if(NSThread.isMainThread&&QBDeepDiagnostics()&&(QBDiagPlayback(nil)||QBLastVisibleTrace)){
            BOOL overlapping=QBExternalTraceRequestedAt>0&&CACurrentMediaTime()-QBExternalTraceRequestedAt<=2.0;
            observedOperation=++QBExternalTraceSequence;
            QBExternalTraceOperation=overlapping?0:observedOperation;
            QBExternalTraceRequestedAt=CACurrentMediaTime();
            QBExternalTraceReturnedAt=0;
            QBExternalTraceBackgrounded=NO;
            NSString *route=QBExternalURLRoute(url);
            BOOL web=[route isEqual:@"https"]||[route isEqual:@"http"]||[route hasPrefix:@"x-safari-"];
            NSString *kind=web?@"web":([route isEqual:@"unverified"]?@"unverified":@"other scheme");
            id universalOnly=[options isKindOfClass:NSDictionary.class]?options[UIApplicationOpenURLOptionUniversalLinksOnly]:nil;
            NSString *universal=[universalOnly isKindOfClass:NSNumber.class]?
                ([universalOnly boolValue]?@"yes":@"no"):@"not supplied";
            QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: requested | %@ request; destination unverified | lifecycle attribution %@ | %@ | %@",
                (unsigned long)observedOperation,kind,overlapping?@"ambiguous":@"unconfirmed",
                QBExternalCallerKind(),QBInterruptionSnapshot()],nil);
            QBIncident(@"External open",[NSString stringWithFormat:
                @"#%lu | Type: observed | Handoff prelude: open origin | URL route: %@ | Universal-link-only option: %@ | Native selector: openURL:options:completionHandler: | %@ | %@ | %@",
                (unsigned long)observedOperation,route,universal,
                QBExternalControlDispatch?:@"No observed synchronous control dispatch",
                QBExternalTouchDispatch?:@"No observed synchronous touch dispatch",
                QBExternalPlatformCallers(NSThread.callStackReturnAddresses)],nil);
            QBTraceLiveInterruptionLink([kind isEqual:@"web"]?@"web request;":
                ([kind isEqual:@"other scheme"]?@"other scheme request;":@"external request;"),
                observedOperation,QBDiagPlayback(nil));
            dispatch_async(dispatch_get_main_queue(),^{ QBFlushSessionReport(YES); });
        }
        if(!observedOperation){
            ((void(*)(id,SEL,id,id,id))original)(app,selector,url,options,completion);
            return;
        }
        void (^callback)(BOOL)=completion;
        ((void(*)(id,SEL,id,id,id))original)(app,selector,url,options,^(BOOL accepted){
            if(callback)callback(accepted);
            dispatch_async(dispatch_get_main_queue(),^{
                QBIncident(@"External open",[NSString stringWithFormat:@"#%lu | Type: %@ | Diag: %@",
                    (unsigned long)observedOperation,accepted?@"success":@"failed",
                    accepted?@"External open accepted by iOS":@"External open declined by iOS"],nil);
            });
        });
    });
    class_replaceMethod(UIApplication.class,selector,observe,types);
}
static void QBObserveNativeLiveMenuTouch(UIView *view, UIWindow *window) {
    UIViewController *menu=QBPresenter(window);
    Class previewMenuClass=NSClassFromString(@"IESLiveMTFeedLongPressMenuView");
    Class previewRowClass=NSClassFromString(@"IESLiveMTFeedLongPressMenuItemView");
    Class roomMenuClass=NSClassFromString(@"IESLiveMTLongPressMenuView");
    Class roomRowClass=NSClassFromString(@"IESLiveMTLongPressMenuItem");
    UIView *nativeMenu=nil,*nativeRow=nil,*standardRow=nil;
    for(UIView *v=view;v&&v!=window;v=v.superview){
        if(!nativeRow&&((previewRowClass&&[v isKindOfClass:previewRowClass])||
                        (roomRowClass&&[v isKindOfClass:roomRowClass])))nativeRow=v;
        if(!standardRow&&([v isKindOfClass:UITableViewCell.class]||[v isKindOfClass:UIControl.class]))standardRow=v;
        if((previewMenuClass&&[v isKindOfClass:previewMenuClass])||
           (roomMenuClass&&[v isKindOfClass:roomMenuClass])){nativeMenu=v;break;}
    }
    BOOL inTypedMenu=nativeRow&&nativeMenu&&[nativeRow isDescendantOfView:nativeMenu];
    UIView *row=inTypedMenu?nativeRow:standardRow;
    if(!row||(!inTypedMenu&&(!menu.isViewLoaded||![row isDescendantOfView:menu.viewIfLoaded])))return;
    UIViewController *feed=QBActiveFeed.feed;
    id post=QBCurrentPost(feed,NO);
    UIWindow *feedWindow=feed.viewIfLoaded.window;
    UIWindow *roomWindow=QBActiveLiveHost.feed.viewIfLoaded.window;
    Class audience=NSClassFromString(@"AWEIMLongPressAudienceViewController");
    BOOL liveRoom=QBActiveLiveHost&&QBLiveOpenedSurface(QBActiveLiveHost.feed)&&
        (roomWindow==window||(audience&&[menu isKindOfClass:audience]&&
            roomWindow.windowScene&&roomWindow.windowScene==window.windowScene));
    BOOL preview=QBActiveFeed&&!liveRoom&&feedWindow.windowScene&&feedWindow.windowScene==window.windowScene&&
        ((inTypedMenu&&previewMenuClass&&[nativeMenu isKindOfClass:previewMenuClass])||
         [menu isKindOfClass:NSClassFromString(@"AWEIMLongPressViewController")])&&
        QBVisibleForYouLivePreview(post,feed.viewIfLoaded)!=nil;
    if(!liveRoom&&!preview)return;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:row];
    NSMutableSet<NSString *> *choices=[NSMutableSet set];
    if(inTypedMenu){
        Class itemClass=NSClassFromString(@"IESLiveMTFeedLongPressMenuItem");
        id item=previewRowClass&&[nativeRow isKindOfClass:previewRowClass]?QBGet(nativeRow,@"item"):nil;
        NSString *label=itemClass&&[item isKindOfClass:itemClass]?QBString(item,@"itemTitle"):nil;
        NSString *choice=QBLiveChoiceForExactLabel(label)?:QBLiveShortcutChoice(label,YES);
        if(choice)[choices addObject:choice];
    }
    for(NSUInteger i=0;i<queue.count&&i<36;i++){
        UIView *v=queue[i];
        if(!QBVisible(v))continue;
        NSString *label=[v isKindOfClass:UILabel.class]?[(UILabel *)v text]:v.accessibilityLabel;
        NSString *choice=QBLiveChoiceForExactLabel(label)?:QBLiveShortcutChoice(label,liveRoom||preview);
        if(choice)[choices addObject:choice];
        for(UIView *child in v.subviews){if(queue.count>=36)break;[queue addObject:child];}
    }
    if(choices.count!=1)return;
    // Observed user touch on the exact native option; a dismissal is not a
    // server receipt. No native callback, user identity or arbitrary UI text.
    if(preview){
        QBVisibleVisit *visit=QBTrackPlayback(feed,@"foryou",QBPostID(post),@"For You");
        QBFlowAt(@"Not interested",@"native_menu",choices.anyObject,visit.number,++QBFeedbackSequence,CACurrentMediaTime());
        return;
    }
    QBRecordExactNativeLiveChoice(choices.anyObject,window);
}
static void QBRecordExactNativeLiveChoice(NSString *choice, UIWindow *window) {
    if(!QBDeepDiagnostics()||!choice.length||!window)return;
    QBLastNativeLiveChoice=choice;
    NSUInteger operation=++QBFeedbackSequence;
    QBLastNativeLiveChoiceOperation=operation;
    QBLastNativeLiveChoiceAt=CACurrentMediaTime();
    NSDictionary *before=QBDiagPlaybackState(QBDiagPlayback(window));
    QBLastNativeLiveChoiceBefore=before;
    BOOL bound=[before[@"surface"] isEqual:@"LIVE"]&&[before[@"id"] length]>0&&
        [before[@"state"] isEqual:@(UIApplicationStateActive)];
    QBIncident(@"Native feedback",[NSString stringWithFormat:
        @"#%lu LIVE | Type: observed | Diag: %@ | Diag: %@",
        (unsigned long)operation,QBLastNativeLiveChoice,bound?@"Feedback starting LIVE room observed":
            @"Feedback starting LIVE room unverified"],nil);
    if(bound)for(NSNumber *delay in @[@0.12,@0.45,@1.2,@2.0]){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
            if(QBDeepDiagnostics()&&QBLastNativeLiveChoiceOperation==operation)
                QBTraceLiveFeedbackSample(operation,before,delay.doubleValue==2.0);
        });
    }

}

static void QBObservePlaybackActions(void) {
    SEL send=@selector(sendAction:to:from:forEvent:);
    Method am=class_getInstanceMethod(UIApplication.class,send);
    if(am){
        IMP orig=method_getImplementation(am);
        IMP observer=imp_implementationWithBlock(^BOOL(UIApplication *app,SEL action,id target,id sender,UIEvent *event){
            NSUInteger operation=0;
            NSString *surface=nil,*dispatchContext=nil;
            if(NSThread.isMainThread&&QBDeepDiagnostics()&&[sender isKindOfClass:UIControl.class]&&
               (!event||event.type==UIEventTypeTouches)){
                UIView *view=sender;
                QBController *control=QBDiagInteractionPlayback(view.window);
                if(QBDiagPlaybackInteraction(view,control)){
                    NSString *selector=action?NSStringFromSelector(action):@"none";
                    NSString *presenter=QBDiagClass(QBPresenter(view.window));
                    dispatchContext=[NSString stringWithFormat:
                        @"Open nested in control dispatch (%@) | Native selector: sendAction:to:from:forEvent: | UI class: %@ | UI class: %@ | Native selector: %@",
                        event?@"touch event":@"no event supplied",QBDiagClass(view),QBDiagClass(target),selector];
                    operation=++QBInteractionSequence;
                    surface=QBDiagSurface(control);
                    QBTraceEvent(@"Playback action",[NSString stringWithFormat:@"#%lu %@ | UI class: %@ | UI class: %@ | Native selector: %@ | presenter=%@",
                        (unsigned long)operation,surface,QBDiagClass(view),QBDiagClass(target),selector,presenter],nil);
                    NSString *lower=selector.lowercaseString;
                    if(control.liveHostPlayback&&([lower containsString:@"dislike"]||
                       [lower containsString:@"notinterested"]||[lower containsString:@"feedback"])){
                        QBIncident(@"Native feedback",[NSString stringWithFormat:@"LIVE | Menu candidate only | UI class: %@ | Native selector: %@",
                            QBDiagClass(target),selector],nil);
                    }
                }
            }
            if(!NSThread.isMainThread||(!dispatchContext&&!QBExternalControlDispatch))
                return ((BOOL(*)(id,SEL,SEL,id,id,id))orig)(app,send,action,target,sender,event);
            NSString *previous=QBExternalControlDispatch;
            QBExternalControlDispatch=dispatchContext;
            BOOL handled=NO;
            @try {
                handled=((BOOL(*)(id,SEL,SEL,id,id,id))orig)(app,send,action,target,sender,event);
            } @finally {
                QBExternalControlDispatch=previous;
            }
            if(operation)QBTraceEvent(@"Playback action",[NSString stringWithFormat:@"#%lu %@ | Diag: %@",
                (unsigned long)operation,surface,handled?@"Native control handled":@"Native control not handled"],nil);
            return handled;
        });
        class_replaceMethod(UIApplication.class,send,observer,method_getTypeEncoding(am));
    }
    SEL sendEvent=@selector(sendEvent:);
    Method em=class_getInstanceMethod(UIWindow.class,sendEvent);
    if(em){
        IMP orig=method_getImplementation(em);
        IMP observer=imp_implementationWithBlock(^(UIWindow *window,UIEvent *event){
            NSString *dispatchContext=nil;
            if(NSThread.isMainThread&&event.type==UIEventTypeTouches){
                for(UITouch *touch in [event touchesForWindow:window]){
                    if(touch.phase==UITouchPhaseBegan){++QBLiveFeedbackTouchGeneration;break;}
                }
            }
            if(NSThread.isMainThread&&QBDeepDiagnostics()&&event.type==UIEventTypeTouches){
                NSSet<UITouch *> *touches=[event touchesForWindow:window];
                UITouch *touch=touches.count==1?touches.anyObject:nil;
                UIView *view=touch.view;
                if(touch.phase==UITouchPhaseEnded&&view)QBObserveNativeLiveMenuTouch(view,window);
                QBController *control=touch.phase==UITouchPhaseEnded&&view?QBDiagInteractionPlayback(window):nil;
                if(QBDiagPlaybackInteraction(view,control)){
                    NSMutableArray *parents=[NSMutableArray array];
                    for(UIView *v=view;v&&v!=window&&parents.count<5;v=v.superview)
                        [parents addObject:[@"UI class: " stringByAppendingString:QBDiagClass(v)]];
                    dispatchContext=[NSString stringWithFormat:
                        @"Open nested in completed touch dispatch | Native selector: sendEvent: | %@",
                        [parents componentsJoinedByString:@" | "]];
                    NSUInteger ticket=++QBInteractionSequence;
                    NSDictionary *before=QBDiagPlaybackState(control);
                    QBTraceEvent(@"Playback touch",[NSString stringWithFormat:@"#%lu %@ touch ended | %@",
                        (unsigned long)ticket,QBDiagSurface(control),[parents componentsJoinedByString:@" | "]],nil);
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,550*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                        if(!QBDeepDiagnostics()||ticket!=QBInteractionSequence)return;
                        NSDictionary *after=QBDiagPlaybackState(QBDiagPlayback(nil));
                        NSString *transition=QBDiagTransition(before,after);
                        if([transition isEqual:@"same post or room"]&&[before[@"presenter"] isEqual:after[@"presenter"]])return;
                        QBTraceEvent(@"Playback after touch",[NSString stringWithFormat:@"#%lu %@; presenter %@ -> %@",
                            (unsigned long)ticket,transition,before[@"presenter"],after[@"presenter"]?:@"none"],nil);
                    });
                }
            }
            if(!NSThread.isMainThread||(!dispatchContext&&!QBExternalTouchDispatch)){
                ((void(*)(id,SEL,id))orig)(window,sendEvent,event);
                return;
            }
            NSString *previous=QBExternalTouchDispatch;
            QBExternalTouchDispatch=dispatchContext;
            @try {
                ((void(*)(id,SEL,id))orig)(window,sendEvent,event);
            } @finally {
                QBExternalTouchDispatch=previous;
            }
        });
        class_replaceMethod(UIWindow.class,sendEvent,observer,method_getTypeEncoding(em));
    }
    SEL present=@selector(presentViewController:animated:completion:);
    Method vm=class_getInstanceMethod(UIViewController.class,present);
    if(vm){
        IMP orig=method_getImplementation(vm);
        IMP observer=imp_implementationWithBlock(^(UIViewController *source,UIViewController *popup,BOOL animated,id completion){
            // PROTECTED (restored in 1.2.74): Efficiency & Dispatch Pacing Module
            // presentation guard. Do not modify, remove, or adjust without 
            // explicit permission. See AGENTS.md.
            if(QBCoordinatePresentationFilter(popup,present,&QBPresentationSequence))return;
            if(NSThread.isMainThread&&QBDeepDiagnostics()&&source.viewIfLoaded.window){
                QBController *control=QBDiagPlayback(source.viewIfLoaded.window);
                if(control&&popup){
                    NSUInteger ticket=++QBPresentationSequence;
                    NSString *destination=QBDiagClass(popup);
                    if(control.liveHostPlayback){QBLiveDiagPresentationAt=CACurrentMediaTime();QBLiveDiagPresentationClass=destination;}
                    QBIncident(@"Presentation",[NSString stringWithFormat:@"#%lu | Type: requested | %@ | %@ requested %@ | BlockTok dialog=%d",
                        (unsigned long)ticket,QBDiagSurface(control),QBDiagClass(source),destination,
                        [objc_getAssociatedObject(popup,&QBOwnedPresentationKey) boolValue]],nil);
                    if(control.liveHostPlayback&&![objc_getAssociatedObject(popup,&QBOwnedPresentationKey) boolValue])
                        QBTraceLiveInterruptionLink(@"Popup presentation requested",ticket,control);
                    __weak UIViewController *weakPopup=popup;
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,750*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                        if(!QBDeepDiagnostics())return;
                        UIViewController *candidate=weakPopup;
                        UIWindow *window=candidate.viewIfLoaded.window;
                        BOOL shown=UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
                            candidate.presentingViewController&&window&&QBVisible(candidate.viewIfLoaded)&&
                            !candidate.isBeingPresented&&!candidate.isBeingDismissed;
                        QBIncident(@"Presentation",[NSString stringWithFormat:@"#%lu | Type: %@ | UI class: %@",
                            (unsigned long)ticket,shown?@"shown":@"not_verified",destination],nil);
                        if(shown){
                            QBVisibleVisit *visit=objc_getAssociatedObject(control.feed,&QBVisibleVisitKey);
                            QBVisibleVisit *presentation=[QBVisibleVisit new];
                            presentation.number=visit.number;
                            if([destination hasPrefix:@"OECTuring"])
                                QBRecordStructure(presentation,@"presentation",@"container_only",@[],ticket);
                            else QBSampleStructure(presentation,candidate.viewIfLoaded,@"presentation",ticket);
                        }
                    });
                }
            }
            ((void(*)(id,SEL,id,BOOL,id))orig)(source,present,popup,animated,completion);
        });
        class_replaceMethod(UIViewController.class,present,observer,method_getTypeEncoding(vm));
    }
    SEL dismiss=@selector(dismissViewControllerAnimated:completion:);
    Method dm=class_getInstanceMethod(UIViewController.class,dismiss);
    if(dm){
        IMP orig=method_getImplementation(dm);
        IMP observer=imp_implementationWithBlock(^(UIViewController *source,BOOL animated,id completion){
            if(NSThread.isMainThread&&QBDeepDiagnostics()){
                UIWindow *window=source.viewIfLoaded.window;
                QBController *control=window?QBDiagPlayback(window):nil;
                UIViewController *candidate=source.presentedViewController?: (source.presentingViewController?source:nil);
                if(control&&candidate){
                    NSUInteger ticket=++QBPresentationSequence;
                    NSString *kind=QBDiagClass(candidate);
                    NSString *lane=QBDiagSurface(control);
                    QBIncident(@"Presentation",[NSString stringWithFormat:@"#%lu %@ | Diag: Popup dismissal requested | UI class: %@",
                        (unsigned long)ticket,lane,kind],nil);
                    __weak UIViewController *weakCandidate=candidate;
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,650*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                        if(!QBDeepDiagnostics())return;
                        UIViewController *old=weakCandidate;
                        BOOL visible=old.presentingViewController&&old.viewIfLoaded.window&&QBVisible(old.viewIfLoaded);
                        QBIncident(@"Presentation",[NSString stringWithFormat:@"#%lu %@ | Diag: %@ | UI class: %@",
                            (unsigned long)ticket,lane,visible?@"Popup still visible":@"Popup no longer visible",kind],nil);
                    });
                }
            }
            ((void(*)(id,SEL,BOOL,id))orig)(source,dismiss,animated,completion);
        });
        class_replaceMethod(UIViewController.class,dismiss,observer,method_getTypeEncoding(dm));
    }
}
static void QBHook(void){
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
        queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note){
        // The user or TikTok has already returned to the active app. Do not
        // interact with any overlay or challenge; normal surface checks still apply.
        for(NSNumber *delay in @[@0.22,@0.80]){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
                if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
                [QBActiveFeed considerShop];
                [QBActiveFeed considerDrama];
                [QBActiveSearchPlayback considerDrama];
                [QBActiveSearchPlayback considerShop];
            });
        }
    }];
    if(!QBVerifiedDramaBuild()){
        QBLiveLastCheck=@"LIVE host controls are unavailable on this TikTok version.";
        QBLastSearchDramaCheck=@"Automatic Search Drama detection is unavailable on this TikTok version.";
    }
    QBInstallManifestObserver();
    QBInstallUpdateObserver();
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
        queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note){ QBUpdateSessionReporting(); }];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil
        queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *note){ QBUpdateSessionReporting(); }];
    dispatch_async(dispatch_get_main_queue(),^{ QBUpdateSessionReporting(); });
    QBObserveInterruptions();
    QBFeedbackOwners=[NSMapTable weakToStrongObjectsMapTable];
    QBHookFeedbackOwner(@"TTKFeedInteractionLongPressPanelManager",QBFeedbackOwners);
    QBObserveNativeFeedback();
    QBObservePlaybackActions();
    QBObserveExternalOpenRequests();
    // PROTECTED (restored in 1.2.74): Efficiency & Dispatch Pacing Module
    // installation. Do not modify, remove, or adjust without explicit
    // permission. See AGENTS.md.
    QBInstallEfficiencyDiagnostics(^(NSString *context){
        if(!QBDeepDiagnostics())return;
        dispatch_async(dispatch_get_main_queue(),^{
            QBIncident(@"Presentation",context,nil);
            QBFlushSessionReport(YES);
        });
    });
    QBPacingWindowHandlers();
    QBTrackUserCadence();
    if(QBVerifiedDramaBuild())QBObserveFeedbackSelectors();
    Class cell=NSClassFromString(@"AWEFeedViewTemplateCell");
    if(cell){
        QBHookCellMethod(cell,NSSelectorFromString(@"configWithModel:"),(IMP)QBCellConfig,&QBCellConfigOrig,YES);
        QBHookCellMethod(cell,NSSelectorFromString(@"configureWithModel:"),(IMP)QBCellConfigure,&QBCellConfigureOrig,YES);
        QBHookCellMethod(cell,@selector(prepareForReuse),(IMP)QBCellReuse,&QBCellReuseOrig,NO);
    }
    if(QBShopSupported()){
        Class shop=NSClassFromString(@"TTKECFeedCustomAnchorView");
        QBHookCellMethod(shop,NSSelectorFromString(@"updateViewModel:"),(IMP)QBShopAnchorUpdate,&QBShopAnchorUpdateOrig,YES);
    }
    if(QBVerifiedDramaBuild())QBHookNativeCommerceAndDrama();
    QBHookSearchPlayback();
    QBHookOpenedDramaProfile();
    QBHookLiveHost();
    if(QBVerifiedDramaBuild())QBHookLiveShopSignal();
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

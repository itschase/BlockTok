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
static BOOL QBCenter(UIView *v,UIView *root){
    if(!QBVisible(v))return NO;
    CGRect r=[v convertRect:v.bounds toView:root];
    return CGRectContainsPoint(r,CGPointMake(CGRectGetMidX(root.bounds),CGRectGetMidY(root.bounds)))&&CGRectGetHeight(r)>=CGRectGetHeight(root.bounds)*0.4&&CGRectGetWidth(r)>=CGRectGetWidth(root.bounds)*0.55;
}
static id QBCurrentPost(UIViewController *feed){
    if(!feed.isViewLoaded||!QBVisible(feed.view))return nil;
    NSMutableArray *views=[NSMutableArray array],*models=[NSMutableArray array];QBViews(feed.view,views);
    for(UIView *v in views){
        NSString *name=NSStringFromClass(v.class);
        if(![name containsString:@"Feed"]||(![name containsString:@"Cell"]&&![name containsString:@"Template"])||!QBCenter(v,feed.view))continue;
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
        if(![name containsString:@"FeedCell"]&&![name containsString:@"PlayInteraction"]&&![name containsString:@"PhotoAlbumFeed"])continue;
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
    id direct=QBModel(feed);
    if(models.count){id first=models.firstObject;for(id m in models)if(!QBModelsMatch(first,m))return nil;if(direct&&!QBModelsMatch(first,direct))return nil;return first;}
    return direct;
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
@interface QBController:NSObject
@property(nonatomic,weak) UIViewController *feed;
@property(nonatomic,weak) UIWindow *window;
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,copy) NSDictionary *identity;
@property(nonatomic,copy) NSString *postID;
@property(nonatomic,weak) UIView *menuBlock;
@property(nonatomic,weak) UIViewController *profile;
@property(nonatomic,copy) NSString *confirmedHandle;
@property(nonatomic,strong) NSLayoutConstraint *buttonTop;
@property(nonatomic,strong) NSLayoutConstraint *buttonTrailing;
- (void)updatePlacement;
@property(nonatomic) NSInteger generation;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL dragging;
@property(nonatomic) BOOL dragMoved;
@property(nonatomic) BOOL hasSavedPosition;
@property(nonatomic) CGPoint positionFraction;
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
- (void)applyOrigin:(CGPoint)origin inView:(UIView *)root{
    CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
    self.buttonTop.constant=origin.y-CGRectGetMinY(safe);
    self.buttonTrailing.constant=origin.x+QBButtonSize-CGRectGetMaxX(safe);
}
- (void)restorePosition{
    self.hasSavedPosition=NO;
    NSDictionary *saved=[NSUserDefaults.standardUserDefaults dictionaryForKey:QBPlacementKey];
    NSNumber *x=saved[@"x"], *y=saved[@"y"];
    if(![x isKindOfClass:NSNumber.class]||![y isKindOfClass:NSNumber.class])return;
    double horizontal=x.doubleValue, vertical=y.doubleValue;
    if(!isfinite(horizontal)||!isfinite(vertical)||horizontal<0||vertical<0||horizontal>1||vertical>1)return;
    self.positionFraction=CGPointMake(horizontal,vertical);
    self.hasSavedPosition=YES;
}
- (BOOL)resetPosition:(__unused UIAccessibilityCustomAction *)action{
    if(self.busy||self.dragging)return NO;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:QBPlacementKey];
    self.hasSavedPosition=NO;
    [self updatePlacement];
    return YES;
}
- (void)moveButton:(UILongPressGestureRecognizer *)gesture{
    UIView *root=self.feed.viewIfLoaded;
    if(!root)return;
    if(gesture.state==UIGestureRecognizerStateBegan){
        if(self.busy||!root.window||CGRectIsEmpty(root.safeAreaLayoutGuide.layoutFrame))return;
        [root layoutIfNeeded];
        self.dragging=YES;
        self.dragMoved=NO;
        self.button.highlighted=NO;
        self.dragStartPoint=[gesture locationInView:root];
        self.dragStartOrigin=self.button.frame.origin;
        return;
    }
    if(!self.dragging)return;
    if(gesture.state==UIGestureRecognizerStateChanged||gesture.state==UIGestureRecognizerStateEnded){
        CGPoint point=[gesture locationInView:root];
        CGFloat dx=point.x-self.dragStartPoint.x, dy=point.y-self.dragStartPoint.y;
        if(hypot(dx,dy)>=4)self.dragMoved=YES;
        CGRect movement=[self movementBoundsInView:root];
        CGPoint origin=QBClampOrigin(CGPointMake(self.dragStartOrigin.x+dx,self.dragStartOrigin.y+dy),movement);
        if(self.dragMoved){
            [self applyOrigin:origin inView:root];
            [root layoutIfNeeded];
        }
        if(gesture.state==UIGestureRecognizerStateEnded){
            if(self.dragMoved&&root.window&&!CGRectIsEmpty(root.safeAreaLayoutGuide.layoutFrame)){
                CGPoint fraction=QBPositionFraction(origin,movement);
                if(movement.size.width<=0&&self.hasSavedPosition)fraction.x=self.positionFraction.x;
                if(movement.size.height<=0&&self.hasSavedPosition)fraction.y=self.positionFraction.y;
                self.positionFraction=fraction;
                self.hasSavedPosition=YES;
                [NSUserDefaults.standardUserDefaults setObject:@{@"x":@(fraction.x),@"y":@(fraction.y)} forKey:QBPlacementKey];
            }
            self.dragging=NO;
            [self updatePlacement];
        }
    }else if(gesture.state==UIGestureRecognizerStateCancelled||gesture.state==UIGestureRecognizerStateFailed){
        self.dragging=NO;
        [self updatePlacement];
    }
}
- (void)updatePlacement{
    if(!self.feed.isViewLoaded||!self.buttonTop||self.dragging)return;
    if(self.hasSavedPosition){
        UIView *root=self.feed.view;
        if(CGRectIsEmpty(root.safeAreaLayoutGuide.layoutFrame))return;
        CGPoint origin=QBOriginForFraction(self.positionFraction,[self movementBoundsInView:root]);
        CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
        if(fabs(self.buttonTop.constant-(origin.y-CGRectGetMinY(safe)))>0.25||
           fabs(self.buttonTrailing.constant-(origin.x+QBButtonSize-CGRectGetMaxX(safe)))>0.25)[self applyOrigin:origin inView:root];
        return;
    }
    if(self.busy)return;
    UIView *root=self.feed.view;
    CGRect safe=root.safeAreaLayoutGuide.layoutFrame;
    if(CGRectIsEmpty(safe))return;
    CGRect movement=[self movementBoundsInView:root];
    CGRect avatar=QBFeedAvatarFrame(root);
    CGPoint origin=CGRectIsNull(avatar)
        ? QBClampOrigin(CGPointMake(CGRectGetMaxX(safe)-QBButtonSize-12,
                                    fmax(CGRectGetMinY(safe)+78,CGRectGetHeight(root.bounds)*0.21)),movement)
        : QBOriginAboveAvatar(avatar,QBButtonSize,QBVisibleAvatarGap(6,QBButtonSize,QBButtonFaceSize),movement);
    CGFloat y=origin.y-CGRectGetMinY(safe);
    CGFloat x=origin.x+QBButtonSize-CGRectGetMaxX(safe);
    if(fabs(self.buttonTop.constant-y)>0.25||fabs(self.buttonTrailing.constant-x)>0.25)[self applyOrigin:origin inView:root];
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

- (void)tap:(UIButton *)sender{
    if(self.busy||self.dragging)return;
    self.window=self.feed.view.window;
    if(!self.window||!QBVisible(self.feed.view))return;
    id post=QBCurrentPost(self.feed);
    NSDictionary *target=QBDirectTarget(QBAuthor(post));
    NSString *postID=QBPostID(post);
    if(!target||!postID.length){[self status:@"This post did not expose a verifiable account ID and username. No block was sent."];return;}
    id manager=QBDirectManager();SEL sel=QBDirectSelector(manager);
    if(!sel){[self status:@"Native iOS block transport is unavailable on this build. No block was sent."];return;}
    self.busy=YES;self.generation++;sender.enabled=NO;
    self.confirmedHandle=target[@"handle"];self.profile=nil;
    NSInteger generation=self.generation;
    [self requestConfirmation:target[@"handle"] completion:^{
        id current=QBCurrentPost(self.feed);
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
                id visible=QBCurrentPost(self.feed);
                if([postID isEqual:QBPostID(visible)]&&[target isEqual:QBDirectTarget(QBAuthor(visible))]){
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
static void QBInstall(UIViewController *vc){
    if(!vc.isViewLoaded || !vc.view.window)return;
    QBController *existing=objc_getAssociatedObject(vc,&QBKey);
    if(existing){[vc.view bringSubviewToFront:existing.button];if(!existing.dragging)[existing restorePosition];[existing updatePlacement];return;}
    QBController *c=[QBController new];c.feed=vc;c.window=vc.view.window;[c restorePosition];
    UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];c.button=b;
    b.translatesAutoresizingMaskIntoConstraints=NO;
    UIView *face=[UIView new];
    face.translatesAutoresizingMaskIntoConstraints=NO;
    face.userInteractionEnabled=NO;
    face.accessibilityElementsHidden=YES;
    face.backgroundColor=[UIColor colorWithRed:0.92 green:0.025 blue:0.14 alpha:0.50];
    face.layer.cornerRadius=QBButtonFaceSize/2.0;
    face.layer.borderWidth=1.0;
    face.layer.borderColor=[UIColor colorWithRed:1 green:0.62 blue:0.66 alpha:0.48].CGColor;
    [b insertSubview:face atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [face.centerXAnchor constraintEqualToAnchor:b.centerXAnchor],
        [face.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],
        [face.widthAnchor constraintEqualToConstant:QBButtonFaceSize],
        [face.heightAnchor constraintEqualToConstant:QBButtonFaceSize]
    ]];
    [b setImage:QBBlockGlyph() forState:UIControlStateNormal];b.tintColor=UIColor.whiteColor;
    [b sendSubviewToBack:face];
    b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentCenter;
    b.contentVerticalAlignment=UIControlContentVerticalAlignmentCenter;
    b.adjustsImageWhenHighlighted=NO;
    b.adjustsImageWhenDisabled=NO;
    b.accessibilityLabel=@"BlockTok: Block account";
    b.accessibilityHint=@"Confirm a block. Touch and hold, then drag to move this button.";
    b.accessibilityCustomActions=@[[[UIAccessibilityCustomAction alloc] initWithName:@"Reset button position" target:c selector:@selector(resetPosition:)]];
    [b addTarget:c action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
    UILongPressGestureRecognizer *drag=[[UILongPressGestureRecognizer alloc] initWithTarget:c action:@selector(moveButton:)];
    drag.minimumPressDuration=0.30;
    drag.allowableMovement=12;
    drag.cancelsTouchesInView=YES;
    [b addGestureRecognizer:drag];
    [vc.view addSubview:b];
    c.buttonTop=[b.topAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.topAnchor constant:120];
    c.buttonTrailing=[b.trailingAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.trailingAnchor constant:-12];
    [NSLayoutConstraint activateConstraints:@[c.buttonTrailing,c.buttonTop,[b.widthAnchor constraintEqualToConstant:QBButtonSize],[b.heightAnchor constraintEqualToConstant:QBButtonSize]]];
    [c updatePlacement];
    objc_setAssociatedObject(vc,&QBKey,c,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static IMP QBOrig,QBLayoutOrig;
static void QBLayout(UIViewController *self,SEL cmd){((void(*)(id,SEL))QBLayoutOrig)(self,cmd);QBController *c=objc_getAssociatedObject(self,&QBKey);if(c)[c updatePlacement];}
static void QBViewDidAppear(UIViewController *self,SEL cmd,BOOL animated){
    ((void(*)(id,SEL,BOOL))QBOrig)(self,cmd,animated);QBInstall(self);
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
static void QBHook(void){
    Class cell=NSClassFromString(@"AWEFeedViewTemplateCell");
    if(cell){
        QBHookCellMethod(cell,NSSelectorFromString(@"configWithModel:"),(IMP)QBCellConfig,&QBCellConfigOrig,YES);
        QBHookCellMethod(cell,NSSelectorFromString(@"configureWithModel:"),(IMP)QBCellConfigure,&QBCellConfigureOrig,YES);
        QBHookCellMethod(cell,@selector(prepareForReuse),(IMP)QBCellReuse,&QBCellReuseOrig,NO);
    }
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

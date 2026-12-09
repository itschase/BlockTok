#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#import <math.h>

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
// Only semantic profile controls are activated. Coordinates are used for placement, not account selection.
static UIView *QBAuthorControl(UIView *root,NSString *handle,UIView *exclude){
    NSMutableArray *views=[NSMutableArray array],*hits=[NSMutableArray array],*names=[NSMutableArray array];QBViews(root,views);
    NSMutableArray *labels=[NSMutableArray array];if(handle.length){[labels addObject:handle];[labels addObject:[handle substringFromIndex:1]];}
    UIView *exact=labels.count?QBFind(views,labels,exclude):nil;if(exact)return exact;
    for(UIView *v in views){
        if(v==exclude||(exclude&&[v isDescendantOfView:exclude]))continue;
        NSString *l=QBNorm(v.accessibilityLabel),*n=NSStringFromClass(v.class).lowercaseString,*i=QBNorm(v.accessibilityIdentifier);
        if([l isEqual:@"follow"]||[l hasPrefix:@"follow "]||[l hasPrefix:@"unfollow"])continue;
        BOOL username=[n containsString:@"authorusernamebutton"];
        BOOL semantic=username||[l hasPrefix:@"view profile"]||[l hasPrefix:@"view creator profile"]||[l isEqual:@"author profile"]||[l isEqual:@"creator profile"]||[n containsString:@"authoravatar"]||[n containsString:@"feedavatar"]||[n containsString:@"playinteractionavatar"]||[n containsString:@"playinteractionuseravatarelement"]||[n containsString:@"authorhead"]||[i containsString:@"author_avatar"]||[i containsString:@"author_profile"];
        if(!semantic)continue;
        CGRect r=[v convertRect:v.bounds toView:root];if(!username&&(CGRectGetMidX(r)<CGRectGetWidth(root.bounds)*0.68||CGRectGetWidth(r)>100||CGRectGetHeight(r)>100))continue;
        if(username&&(CGRectGetWidth(r)>CGRectGetWidth(root.bounds)*0.9||CGRectGetHeight(r)>80))continue;
        UIView *c=v;while(c&&c!=root&&![c isKindOfClass:UIControl.class]&&!(c.accessibilityTraits&UIAccessibilityTraitButton))c=c.superview;
        if(!c||c==root||!QBVisible(c)||!c.userInteractionEnabled)continue;
        if([c isKindOfClass:UIControl.class]&&!((UIControl *)c).enabled)continue;
        NSString *cl=QBNorm(c.accessibilityLabel);if([cl isEqual:@"follow"]||[cl hasPrefix:@"follow "]||[cl hasPrefix:@"unfollow"])continue;
        NSMutableArray *bucket=username?names:hits;
        if(c==exclude||[bucket containsObject:c])continue;[bucket addObject:c];
    }
    if(handle.length&&names.count==1)return names.firstObject;
    if(hits.count==1)return hits.firstObject;
    return names.count==1?names.firstObject:nil;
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
    return [NSString stringWithFormat:@"BlockTok preview 2.1; TikTok %@; iOS %@; feed %@; getters %@; visible classes %@",[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"?",UIDevice.currentDevice.systemVersion,NSStringFromClass(feed.class),[selectors componentsJoinedByString:@", "],[[classes.allObjects sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "]];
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
    [self.button setImage:[UIImage systemImageNamed:@"nosign"] forState:UIControlStateNormal];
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
- (void)updatePlacement{
    if(!self.feed.isViewLoaded||!self.buttonTop||self.busy)return;
    UIView *root=self.feed.view;UIView *avatar=QBAuthorControl(root,nil,self.button);
    if(avatar){CGRect r=[avatar convertRect:avatar.bounds toView:root];if(CGRectGetMidX(r)<CGRectGetWidth(root.bounds)*0.68||CGRectGetWidth(r)>100)avatar=nil;}
    CGFloat top=MAX(78,CGRectGetHeight(root.bounds)*0.21-root.safeAreaInsets.top),right=-12;
    if(avatar){CGRect r=[avatar convertRect:avatar.bounds toView:root];top=CGRectGetMinY(r)-42-root.safeAreaInsets.top;right=CGRectGetMidX(r)+18-(CGRectGetWidth(root.bounds)-root.safeAreaInsets.right);}
    top=MAX(54,top);right=MIN(-5,MAX(-35,right));
    if(fabs(self.buttonTop.constant-top)>1)self.buttonTop.constant=top;
    if(fabs(self.buttonTrailing.constant-right)>1)self.buttonTrailing.constant=right;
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

- (void)verifiedBlock{
    UIViewController *p=self.profile;UINavigationController *nav=p.navigationController;
    if(nav && nav.topViewController==p && [nav.viewControllers containsObject:self.feed])[nav popToViewController:self.feed animated:YES];
    else if(nav && nav.topViewController==p && nav.viewControllers.count>1)[nav popViewControllerAnimated:YES];
    else if(p.presentingViewController && !p.presentedViewController)[p dismissViewControllerAnimated:YES completion:nil];
    else{[self finish:@"TikTok displays Unblock. Return to the feed manually."];return;}
    [self waitFor:^BOOL{return self.feed.isViewLoaded && QBVisible(self.feed.view) && !QBVisible(p.view);} then:^{
        id current=QBCurrentPost(self.feed);
        NSString *post=QBPostID(current);
        SEL next=NSSelectorFromString(@"scrollToNextVideo");NSMethodSignature *sig=[self.feed methodSignatureForSelector:next];
        if(self.postID && [self.postID isEqual:post] && sig.numberOfArguments==2 && sig.methodReturnType[0]=='v')((void(*)(id,SEL))objc_msgSend)(self.feed,next);
        [self finish:nil];
    } failure:@"TikTok displays Unblock, but automatic return to feed could not be verified."];
}
- (void)confirmBlock{
    [self waitFor:^BOOL{
        if(![self verifiedProfile])return NO;
        return QBFind(QBWindowViews(self.window),@[@"Block"],self.menuBlock)!=nil || QBFind(QBWindowViews(self.window),@[@"Unblock"],nil)!=nil;
    } then:^{
        if(QBFind(QBWindowViews(self.window),@[@"Unblock"],nil)){[self verifiedBlock];return;}
        UIView *confirm=QBFind(QBWindowViews(self.window),@[@"Block"],self.menuBlock);
        if(![self verifiedProfile] || !confirm || QBVisible(self.menuBlock) || !QBActivate(confirm)){[self finish:@"Could not safely activate TikTok's confirmation. No further action taken."];return;}
        [self waitFor:^BOOL{return [self verifiedProfile] && QBFind(QBWindowViews(self.window),@[@"Unblock"],nil)!=nil;} then:^{[self verifiedBlock];} failure:@"TikTok did not expose a verified blocked state. Check the profile before retrying."];
    } failure:@"Could not identify the native block confirmation."];
}
- (void)openMenu{
    if(![self verifiedProfile]){[self finish:@"Profile identity changed. Stopped."];return;}
    if(QBFind(QBWindowViews(self.window),@[@"Unblock"],nil)){[self verifiedBlock];return;}
    NSMutableArray *views=[NSMutableArray array];QBViews(self.profile.view,views);
    UIView *share=QBFind(views,@[@"Share",@"Share profile",@"More options"],nil);
    if(!QBActivate(share)){[self finish:@"Could not identify the native profile menu. No automatic block attempted."];return;}
    [self waitFor:^BOOL{return [self verifiedProfile] && QBFind(QBWindowViews(self.window),@[@"Block"],nil)!=nil;} then:^{
        self.menuBlock=QBFind(QBWindowViews(self.window),@[@"Block"],nil);
        if(![self verifiedProfile] || !QBActivate(self.menuBlock)){[self finish:@"Could not activate native Block."];return;}
        [self confirmBlock];
    } failure:@"The profile menu did not expose a unique Block action."];
}
- (void)tap:(UIButton *)sender{
    if(self.busy)return;
    self.window=self.feed.view.window;
    if(!self.window||!QBVisible(self.feed.view))return;
    id post=QBCurrentPost(self.feed),user=QBAuthor(post);
    self.identity=QBIdentity(user);self.postID=QBPostID(post);self.confirmedHandle=nil;self.profile=nil;
    NSString *handle=QBHandle(user);
    UIView *author=QBAuthorControl(self.feed.view,handle,sender);
    if(!author){[self status:@"No unique creator profile control was found for this item. No account was blocked. Use Copy diagnostics to report the layout."];return;}
    NSArray *previousProfiles=QBProfiles(self.window);
    self.busy=YES;self.generation++;sender.enabled=NO;
    [sender setImage:[UIImage systemImageNamed:@"hourglass"] forState:UIControlStateNormal];
    sender.accessibilityLabel=@"BlockTok: Resolving account";
    // Prefer a verified feed identity. If missing, open only an explicitly identified
    // native creator control, then require confirmation of a newly opened profile handle.
    if(handle.length&&self.identity.count){
        self.confirmedHandle=handle;
        [self requestConfirmation:handle completion:^{
            if(!QBModelsMatch(post,QBCurrentPost(self.feed))||![QBHandle(QBAuthor(QBCurrentPost(self.feed))) isEqual:handle]){[self finish:@"Feed changed. No account was blocked."];return;}
            UIView *target=QBAuthorControl(self.feed.view,handle,sender);
            if(!target||!QBActivate(target)){[self finish:@"Could not open the creator profile."];return;}
            [self waitFor:^BOOL{self.profile=QBProfile(self.window,self.identity,previousProfiles);return [self verifiedProfile];} then:^{[self openMenu];} failure:@"Could not verify the opened profile. No block attempted."];
        }];
    }else{
        if(!QBActivate(author)){[self finish:@"Could not open the creator profile."];return;}
        [self waitFor:^BOOL{self.profile=QBProfile(self.window,nil,previousProfiles);return self.profile!=nil;} then:^{
            id resolved=QBProfileUser(self.profile);NSString *resolvedHandle=QBHandle(resolved);
            if(!resolvedHandle.length||!QBIdentity(resolved).count){[self finish:@"Could not verify the opened account. No block attempted."];return;}
            self.identity=QBIdentity(resolved);self.confirmedHandle=resolvedHandle;
            [self requestConfirmation:resolvedHandle completion:^{if(![self verifiedProfile]){[self finish:@"Profile changed. No block attempted."];return;}[self openMenu];}];
        } failure:@"This item did not open a verifiable creator profile. No account was blocked."];
    }
}

@end
static char QBKey;
static void QBInstall(UIViewController *vc){
    if(!vc.isViewLoaded || !vc.view.window)return;
    QBController *existing=objc_getAssociatedObject(vc,&QBKey);
    if(existing){[vc.view bringSubviewToFront:existing.button];[existing updatePlacement];return;}
    QBController *c=[QBController new];c.feed=vc;c.window=vc.view.window;
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];c.button=b;
    b.translatesAutoresizingMaskIntoConstraints=NO;b.backgroundColor=[UIColor colorWithRed:0.92 green:0.025 blue:0.14 alpha:1];
    [b setImage:[UIImage systemImageNamed:@"nosign" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];b.tintColor=UIColor.whiteColor;
    b.layer.cornerRadius=18;b.layer.borderWidth=1.2;b.layer.borderColor=[UIColor colorWithRed:1 green:0.62 blue:0.66 alpha:1].CGColor;
    b.layer.shadowColor=[UIColor colorWithRed:1 green:0.04 blue:0.15 alpha:1].CGColor;b.layer.shadowOpacity=0.75;b.layer.shadowRadius=6;b.layer.shadowOffset=CGSizeZero;b.layer.masksToBounds=NO;
    b.accessibilityLabel=@"BlockTok: Block account";
    [b addTarget:c action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
    [vc.view addSubview:b];
    c.buttonTop=[b.topAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.topAnchor constant:120];
    c.buttonTrailing=[b.trailingAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.trailingAnchor constant:-12];
    [NSLayoutConstraint activateConstraints:@[c.buttonTrailing,c.buttonTop,[b.widthAnchor constraintEqualToConstant:36],[b.heightAnchor constraintEqualToConstant:36]]];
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
    NSLog(@"[BlockTok] Preview 2.1 feed hook installed");
}
__attribute__((constructor)) static void QBLoad(void){
    @autoreleasepool{
        NSString *bundle=NSBundle.mainBundle.bundleIdentifier;
        NSString *lower=bundle.lowercaseString;
        if(![lower containsString:@"musically"] && ![lower containsString:@"tiktok"] && ![lower containsString:@"com.ss.iphone.ugc.ame"]){NSLog(@"[BlockTok] Non-TikTok bundle; disabled");return;}
        dispatch_async(dispatch_get_main_queue(),^{QBHook();});
    }
}

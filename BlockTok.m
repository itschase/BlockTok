#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

// Experimental, English UI only. Uses native TikTok controls.
static id QBGet(id o, NSString *name) {
    SEL s=NSSelectorFromString(name);
    if (!o || ![o respondsToSelector:s]) return nil;
    NSMethodSignature *sig=[o methodSignatureForSelector:s];
    if (!sig || sig.numberOfArguments!=2 || sig.methodReturnType[0]!='@') return nil;
    return ((id(*)(id,SEL))objc_msgSend)(o,s);
}
static NSString *QBString(id o, NSString *key) {
    id x=QBGet(o,key);
    if ([x isKindOfClass:NSString.class]) return [x length]?x:nil;
    if ([x isKindOfClass:NSNumber.class]) return [x stringValue];
    return nil;
}
static NSArray<NSString *> *QBIdentityKeys(void) { return @[@"secUid",@"secUserID",@"userID",@"uid",@"uniqueID",@"uniqueId",@"userUniqueId"]; }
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
    for(NSString *k in @[@"uniqueID",@"uniqueId",@"userUniqueId"]){NSString *v=QBString(user,k);if(v.length)return [v hasPrefix:@"@"]?v:[@"@" stringByAppendingString:v];}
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
static NSString *QBPostID(id model){return QBString(model,@"awemeId")?:QBString(model,@"itemID")?:QBString(model,@"awemeID");}
// Only select a model in the center of the visible feed, never preloaded neighbors.
static id QBCurrentPost(UIViewController *feed){
    if(!feed.isViewLoaded || !QBVisible(feed.view))return nil;
    id direct=QBGet(feed,@"currentAweme");
    NSMutableArray *views=[NSMutableArray array];QBViews(feed.view,views);
    NSMutableDictionary *matches=[NSMutableDictionary dictionary];
    CGPoint center=CGPointMake(CGRectGetMidX(feed.view.bounds),CGRectGetMidY(feed.view.bounds));
    Class cls=NSClassFromString(@"AWEFeedViewTemplateCell");
    for(UIView *v in views){
        if(!cls || ![v isKindOfClass:cls])continue;
        CGRect r=[v convertRect:v.bounds toView:feed.view];
        if(!CGRectContainsPoint(r,center) || CGRectGetHeight(r)<CGRectGetHeight(feed.view.bounds)*0.45)continue;
        id m=QBGet(QBGet(v,@"viewController"),@"model");NSString *key=QBPostID(m);
        if(key.length && QBGet(m,@"author"))matches[key]=m;
    }
    if(matches.count>1)return nil;
    if(matches.count==1){
        id m=matches.allValues.firstObject;
        if(QBPostID(direct).length && ![QBPostID(direct) isEqual:QBPostID(m)])return nil;
        return m;
    }
    return QBPostID(direct).length && QBGet(direct,@"author")?direct:nil;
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
static UIViewController *QBProfile(UIWindow *window,NSDictionary *identity){
    NSMutableArray *a=[NSMutableArray array];QBControllers(window.rootViewController,a);
    NSMutableArray *matches=[NSMutableArray array];
    for(UIViewController *vc in a){
        if(![NSStringFromClass(vc.class) containsString:@"Profile"] || !vc.isViewLoaded || !QBVisible(vc.view))continue;
        if(QBMatches(identity,QBGet(vc,@"user")))[matches addObject:vc];
    }
    return matches.count==1?matches.firstObject:nil;
}
static UIViewController *QBPresenter(UIWindow *w){
    UIViewController *p=w.rootViewController;
    while(p.presentedViewController)p=p.presentedViewController;
    return p;
}
@interface QBController:NSObject
@property(nonatomic,weak) UIViewController *feed;
@property(nonatomic,weak) UIWindow *window;
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,copy) NSDictionary *identity;
@property(nonatomic,copy) NSString *postID;
@property(nonatomic,weak) UIView *menuBlock;
@property(nonatomic,weak) UIViewController *profile;
@property(nonatomic) NSInteger generation;
@property(nonatomic) BOOL busy;
@end
@implementation QBController
- (void)status:(NSString *)message{
    NSLog(@"[BlockTok] %@",message);
    UIViewController *p=QBPresenter(self.window);
    if(!p || [p isKindOfClass:UIAlertController.class])return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"BlockTok" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
- (void)finish:(NSString *)message{
    self.generation++;self.busy=NO;self.button.enabled=YES;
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
- (BOOL)verifiedProfile{return self.profile && QBVisible(self.profile.view) && QBMatches(self.identity,QBGet(self.profile,@"user"));}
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
    if(!QBActivate(share)){[self finish:@"Could not identify a unique native profile menu button."];return;}
    [self waitFor:^BOOL{return [self verifiedProfile] && QBFind(QBWindowViews(self.window),@[@"Block"],nil)!=nil;} then:^{
        self.menuBlock=QBFind(QBWindowViews(self.window),@[@"Block"],nil);
        if(![self verifiedProfile] || !QBActivate(self.menuBlock)){[self finish:@"Could not activate native Block."];return;}
        [self confirmBlock];
    } failure:@"The profile menu did not expose a unique Block action."];
}
- (void)tap:(UIButton *)sender{
    if(self.busy)return;
    self.window=self.feed.view.window;
    if(!self.window || !QBVisible(self.feed.view))return;
    id post=QBCurrentPost(self.feed);id user=QBGet(post,@"author");
    self.identity=QBIdentity(user);self.postID=QBPostID(post);
    NSString *handle=QBHandle(user);
    if(!handle || !self.identity.count || !self.postID.length){[self status:@"This TikTok build did not expose the current author's identity."];return;}
    NSMutableArray *views=[NSMutableArray array];QBViews(self.feed.view,views);
    UIView *author=QBFind(views,@[handle],sender);
    if(!author){[self status:@"Could not identify a unique native author button. No block attempted."];return;}
    if(![self.postID isEqual:QBPostID(QBCurrentPost(self.feed))]){[self status:@"Feed changed. No block attempted."];return;}
    self.busy=YES;self.generation++;sender.enabled=NO;
    [sender setImage:[UIImage systemImageNamed:@"hourglass"] forState:UIControlStateNormal];sender.accessibilityLabel=@"BlockTok: Blocking account";
    if(!QBActivate(author)){[self finish:@"Could not open the author's native profile."];return;}
    [self waitFor:^BOOL{self.profile=QBProfile(self.window,self.identity);return self.profile!=nil;} then:^{[self openMenu];} failure:@"Could not verify that the opened profile belongs to the current video author."];
}
@end
static char QBKey;
static void QBInstall(UIViewController *vc){
    if(!vc.isViewLoaded || !vc.view.window)return;
    QBController *existing=objc_getAssociatedObject(vc,&QBKey);
    if(existing){[vc.view bringSubviewToFront:existing.button];return;}
    QBController *c=[QBController new];c.feed=vc;c.window=vc.view.window;
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];c.button=b;
    b.translatesAutoresizingMaskIntoConstraints=NO;b.backgroundColor=[UIColor colorWithRed:0.65 green:0.08 blue:0.13 alpha:0.92];
    [b setImage:[UIImage systemImageNamed:@"nosign"] forState:UIControlStateNormal];b.tintColor=UIColor.whiteColor;
    b.layer.cornerRadius=22;b.layer.borderWidth=1;b.layer.borderColor=[UIColor colorWithRed:1 green:0.55 blue:0.58 alpha:1].CGColor;
    b.accessibilityLabel=@"BlockTok: Block account";
    [b addTarget:c action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
    [vc.view addSubview:b];
    [NSLayoutConstraint activateConstraints:@[[b.trailingAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.trailingAnchor constant:-12],[b.bottomAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.bottomAnchor constant:-96],[b.widthAnchor constraintEqualToConstant:44],[b.heightAnchor constraintEqualToConstant:44]]];
    objc_setAssociatedObject(vc,&QBKey,c,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static IMP QBOrig;
static void QBViewDidAppear(UIViewController *self,SEL cmd,BOOL animated){
    ((void(*)(id,SEL,BOOL))QBOrig)(self,cmd,animated);QBInstall(self);
}
static void QBHook(void){
    Class cls=NSClassFromString(@"AWENewFeedTableViewController");
    if(!cls){NSLog(@"[BlockTok] Feed class missing; disabled");return;}
    SEL sel=@selector(viewDidAppear:);Method m=class_getInstanceMethod(cls,sel);if(!m)return;
    QBOrig=method_getImplementation(m);
    if(!class_addMethod(cls,sel,(IMP)QBViewDidAppear,method_getTypeEncoding(m)))method_setImplementation(m,(IMP)QBViewDidAppear);
    NSLog(@"[BlockTok] Feed hook installed");
}
__attribute__((constructor)) static void QBLoad(void){
    @autoreleasepool{
        NSString *bundle=NSBundle.mainBundle.bundleIdentifier;
        NSString *lower=bundle.lowercaseString;
        if(![lower containsString:@"musically"] && ![lower containsString:@"tiktok"] && ![lower containsString:@"com.ss.iphone.ugc.ame"]){NSLog(@"[BlockTok] Non-TikTok bundle; disabled");return;}
        dispatch_async(dispatch_get_main_queue(),^{QBHook();});
    }
}

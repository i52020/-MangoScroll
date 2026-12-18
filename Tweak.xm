// Copyright (c) 2023 Dega (UIScroller); modifications by Mango. MIT.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <math.h>
#import <AVFoundation/AVFoundation.h>
static NSString *const Domain=@"com.mango.scroll.settings";
static __weak UIScrollView *active;
static CADisplayLink *mangoDisplayLink;
static CGFloat direction, speed, interval;
static NSInteger mode;
static CFTimeInterval last, nextPage, startedAt, stalledSince, lastVideoSeen;
static CGFloat lastPageTarget;
static NSInteger pageFailures;
static BOOL horizontal;
static __weak UIScrollView *lastTouchedScroll;
static NSUInteger gestureGeneration;
static char installed;
static __weak AVPlayer *observedPlayer;
static __weak AVPlayerItem *observedItem;
static BOOL videoEnded, videoSeen;
static double previousProgress;
static CFTimeInterval lastProgressCheck;
static void resetVideo(void){observedPlayer=nil; observedItem=nil; videoEnded=NO; videoSeen=NO; previousProgress=-1; lastProgressCheck=0;lastVideoSeen=0;}
static void findPlayers(UIView *view, NSMutableSet<AVPlayer *> *players, NSUInteger depth){
 if(depth>24 || view.hidden || view.alpha<0.01 || !view.window)return;
 CGRect r=[view convertRect:view.bounds toView:view.window];
 if(!CGRectIntersectsRect(r,view.window.bounds))return;
 if([view.layer isKindOfClass:AVPlayerLayer.class]){AVPlayer *p=((AVPlayerLayer *)view.layer).player;if(p.currentItem)[players addObject:p];}
 for(CALayer *layer in view.layer.sublayers)if([layer isKindOfClass:AVPlayerLayer.class]){AVPlayer *p=((AVPlayerLayer *)layer).player;if(p.currentItem)[players addObject:p];}
 for(UIView *child in view.subviews)findPlayers(child,players,depth+1);
}
static BOOL readyForVideoPage(UIScrollView *v, CFTimeInterval now){
 if(now-lastProgressCheck<0.20)return NO;lastProgressCheck=now;
 NSMutableSet<AVPlayer *> *players=[NSMutableSet set];findPlayers(v,players,0);
 AVPlayer *p=players.count==1?players.anyObject:nil;
 if(!p){return now>=nextPage && (!videoSeen || now-lastVideoSeen>=MAX(2.0,MIN(5.0,(double)interval)));}
 AVPlayerItem *item=p.currentItem;
 if(p!=observedPlayer || item!=observedItem){observedPlayer=p;observedItem=item;videoEnded=NO;previousProgress=-1;}
 double duration=CMTimeGetSeconds(item.duration), progress=CMTimeGetSeconds(p.currentTime);
 if(!isfinite(duration)||duration<=0||!isfinite(progress))return now>=nextPage && (!videoSeen || now-lastVideoSeen>=5.0);
 videoSeen=YES;lastVideoSeen=now;
 BOOL ended=videoEnded || (previousProgress>=0 && previousProgress>=duration-0.35 && progress<0.5 && p.rate>0) || (p.rate>0 && progress>=duration-0.12);
 previousProgress=progress;return ended;
}
static void stop(void){ [mangoDisplayLink invalidate]; mangoDisplayLink=nil; active=nil; last=0; nextPage=0; startedAt=0; stalledSince=0; pageFailures=0; lastPageTarget=NAN; resetVideo(); }
static NSDictionary *config(void){
 CFPreferencesAppSynchronize((__bridge CFStringRef)Domain);
 NSDictionary *all=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Apps"),(__bridge CFStringRef)Domain));
 id enabled=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Enabled"),(__bridge CFStringRef)Domain));
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 BOOL video=[@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif"] containsObject:bid];
 NSMutableDictionary *d=[@{@"enabled":@YES,@"mode":@(video?1:0),@"speed":@65,@"interval":@10,@"sensitivity":@1} mutableCopy];
 if (bid.length && [all isKindOfClass:NSDictionary.class] && [all[bid] isKindOfClass:NSDictionary.class]) {
  NSDictionary *stored=all[bid];for(NSString *key in d.allKeys){id value=stored[key];if([value isKindOfClass:NSNumber.class]&&isfinite([value doubleValue]))d[key]=value;}
 }
 if([enabled isKindOfClass:NSNumber.class] && ![enabled boolValue]) d[@"enabled"]=@NO;
 id localMode=[NSUserDefaults.standardUserDefaults objectForKey:@"com.mango.scroll.localMode"]; if([localMode isKindOfClass:NSNumber.class])d[@"mode"]=localMode;
 id local=[NSUserDefaults.standardUserDefaults objectForKey:@"com.mango.scroll.localInterval"]; if([local isKindOfClass:NSNumber.class])d[@"interval"]=local;
 return d;
}
// Restrict selection to visible native scrolling surfaces, including read-only UITextView and WKWebView scroll views.
static BOOL usable(UIScrollView *v, BOOL axisX){
 if(!v || !v.window || v.hidden || v.alpha<0.01 || !v.scrollEnabled || v.bounds.size.width<60 || v.bounds.size.height<60)return NO;
 if([v isKindOfClass:UITextView.class]&&(((UITextView *)v).editable||v.isFirstResponder))return NO;
 UIEdgeInsets i=v.adjustedContentInset;
 CGFloat range=axisX?v.contentSize.width+i.left+i.right-v.bounds.size.width:v.contentSize.height+i.top+i.bottom-v.bounds.size.height;
 return isfinite(range)&&range>2;
}
static UIScrollView *scrollAncestor(UIView *view, BOOL axisX, BOOL allowPaging){
 for(UIView *v=view;v;v=v.superview)if([v isKindOfClass:UIScrollView.class]){
  UIScrollView *candidate=(UIScrollView *)v;
  if(usable(candidate,axisX)&&(allowPaging||!candidate.pagingEnabled))return candidate;
 }
 return nil;
}
static void findSurface(UIView *view, BOOL axisX, BOOL allowPaging, NSUInteger depth, UIScrollView *__strong *best, CGFloat *score){
 if(!view||depth>30||view.hidden||view.alpha<0.01||!view.window)return;
 CGRect visible=CGRectIntersection([view convertRect:view.bounds toView:view.window],view.window.bounds);
 if(CGRectIsNull(visible)||CGRectIsEmpty(visible))return;
 if([view isKindOfClass:UIScrollView.class]){
  UIScrollView *v=(UIScrollView *)view;
  if(usable(v,axisX)&&(allowPaging||!v.pagingEnabled)){
   CGFloat area=visible.size.width*visible.size.height;
   if(area>*score){*best=v;*score=area;}
  }
 }
 for(UIView *child in view.subviews)findSurface(child,axisX,allowPaging,depth+1,best,score);
}
@interface MangoScrollDriver:NSObject
- (BOOL)startIn:(UIScrollView *)v axisX:(BOOL)axisX direction:(CGFloat)sign velocity:(CGFloat)velocity;
- (BOOL)startFromWindow:(UIWindow *)window direction:(CGFloat)sign;
@end
@implementation MangoScrollDriver
- (BOOL)startIn:(UIScrollView *)v axisX:(BOOL)axisX direction:(CGFloat)sign velocity:(CGFloat)velocity{
 NSDictionary *c=config();NSInteger m=[c[@"mode"] integerValue];
 if(![c[@"enabled"] boolValue]||m<0||m==3||m>4||!usable(v,axisX))return NO;
 stop();active=v;horizontal=axisX;direction=sign;mode=(v.pagingEnabled&&m!=4)?1:m;
 speed=MAX(10,MIN(400,[c[@"speed"] doubleValue]));
 if(m==2)speed=MAX(10,MIN(400,speed*fmax(0.5,fabs(velocity)/150)));
 interval=MAX(2,MIN(4000,[c[@"interval"] doubleValue]));
 startedAt=CACurrentMediaTime();nextPage=startedAt+interval;
 mangoDisplayLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
 [mangoDisplayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];return YES;
}
- (BOOL)startFromWindow:(UIWindow *)window direction:(CGFloat)sign{
 if(!window)return NO;UIScrollView *candidate=lastTouchedScroll;BOOL axisX=NO;
 if(candidate.window!=window||(!usable(candidate,NO)&&!usable(candidate,YES)))candidate=nil;
 if(candidate)axisX=!usable(candidate,NO);
 if(!candidate){CGFloat score=0;findSurface(window,NO,YES,0,&candidate,&score);}
 if(!candidate){CGFloat score=0;axisX=YES;findSurface(window,YES,YES,0,&candidate,&score);}
 return [self startIn:candidate axisX:axisX direction:sign velocity:150];
}
- (void)tick:(CADisplayLink *)s{
 UIScrollView *v=active;
 if(!v||!usable(v,horizontal)||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){stop();return;}
 // A display-link tick can arrive before UIKit clears tracking after gesture end.
 if(v.tracking||v.dragging||v.decelerating){
  if(s.timestamp-startedAt>5.0 && (v.tracking||v.dragging)){stop();return;}
  last=0;return;
 }
 UIEdgeInsets i=v.adjustedContentInset;
 CGFloat lo=horizontal?-i.left:-i.top;
 CGFloat hi=horizontal?MAX(lo,v.contentSize.width-v.bounds.size.width+i.right):MAX(lo,v.contentSize.height-v.bounds.size.height+i.bottom);
 CGPoint p=v.contentOffset;CGFloat current=horizontal?p.x:p.y;
 if(!isfinite(current)||!isfinite(hi)){stop();return;}
 if(mode==1||mode==4){
  if(mode==4 ? !readyForVideoPage(v,s.timestamp) : s.timestamp<nextPage)return;
  if(isfinite(lastPageTarget)){
   if(fabs(current-lastPageTarget)>MAX(12.0,(horizontal?v.bounds.size.width:v.bounds.size.height)*0.35))pageFailures++;else pageFailures=0;
   if(pageFailures>=2){stop();return;}
  }
  CGFloat step=horizontal?v.bounds.size.width-i.left-i.right:v.bounds.size.height-i.top-i.bottom;
  if(step<1){stop();return;}
  CGFloat target=MAX(lo,MIN(hi,current+direction*step));
  if(fabs(target-current)<1){stop();return;}
  lastPageTarget=target;
  if(horizontal)p.x=target;else p.y=target;
  [v setContentOffset:p animated:YES];nextPage=s.timestamp+interval;resetVideo();return;
 }
 CGFloat dt=last?MIN(s.timestamp-last,0.05):s.duration;last=s.timestamp;
 CGFloat target=MAX(lo,MIN(hi,current+direction*speed*dt));
 if(fabs(target-current)<0.001){stop();return;}
 if(horizontal)p.x=target;else p.y=target;
 [v setContentOffset:p animated:NO];
 CGFloat actual=horizontal?v.contentOffset.x:v.contentOffset.y;
 if(fabs(actual-current)<0.001){if(!stalledSince)stalledSince=s.timestamp;if(s.timestamp-stalledSince>0.8)stop();}
 else stalledSince=0;
}
- (void)pan:(UIPanGestureRecognizer *)g{
 UIScrollView *v=(UIScrollView *)g.view;
 if(g.state!=UIGestureRecognizerStateEnded||!v.window||!v.scrollEnabled)return;
 NSDictionary *c=config();NSInteger m=[c[@"mode"] integerValue];
 if(![c[@"enabled"] boolValue]||m<0||m==3||m>4)return;
 CGPoint d=[g translationInView:v],vel=[g velocityInView:v];
 CGFloat sensitivity=MAX(0.5,MIN(2,[c[@"sensitivity"] doubleValue]));
 BOOL axisX=fabs(d.x)>fabs(d.y)*1.35;
 CGFloat distance=axisX?d.x:d.y,other=axisX?d.y:d.x,velocity=axisX?vel.x:vel.y;
 if(fabs(distance)<12/sensitivity||fabs(distance)>180*sensitivity||fabs(distance)<1.35*fabs(other)||fabs(velocity)>800*sensitivity)return;
 if(!usable(v,axisX))return;
 lastTouchedScroll=v;
 NSUInteger generation=gestureGeneration;
 __weak UIScrollView *weakView=v;
 dispatch_async(dispatch_get_main_queue(),^{if(generation==gestureGeneration)[self startIn:weakView axisX:axisX direction:distance<0?1:-1 velocity:velocity];});
}
- (void)videoEnd:(NSNotification *)n{if(active && mode==4 && n.object==observedItem)videoEnded=YES;}
- (void)inactive:(NSNotification *)n{stop();}
@end
static MangoScrollDriver *driver;
// In-app edge control; position stored per app in persistent defaults.
@interface MangoEdge : NSObject
@property(nonatomic,strong) UIButton *button;
@end
@implementation MangoEdge
- (NSString *)positionKey { return @"com.mango.scroll.edge.position"; }
- (void)place:(UIWindow *)w {
 CGRect r=UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets);
 CGFloat h=MAX(0,r.size.height-44);
 NSDictionary *p=[NSUserDefaults.standardUserDefaults dictionaryForKey:[self positionKey]];
 CGFloat f=p?MAX(0,MIN(1,[p[@"y"] doubleValue])):0.5;
 BOOL left=[p[@"left"] boolValue];
 self.button.frame=CGRectMake(left?CGRectGetMinX(r):MAX(CGRectGetMinX(r),CGRectGetMaxX(r)-36),CGRectGetMinY(r)+h*f,36,44);
}
- (void)refresh {
 NSDictionary *c=config(); UIWindow *w=nil;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(scene.activationState!=UISceneActivationStateForegroundActive || ![scene isKindOfClass:UIWindowScene.class])continue;
  for(UIWindow *candidate in ((UIWindowScene *)scene).windows)if(candidate.isKeyWindow && candidate.windowLevel==UIWindowLevelNormal){w=candidate;break;}
  if(w)break;
 }
 if(!w || ![c[@"enabled"] boolValue] || [c[@"mode"] integerValue]==3){[self.button removeFromSuperview];return;}
 if(!self.button){
  self.button=[UIButton buttonWithType:UIButtonTypeSystem];
  self.button.backgroundColor=[UIColor colorWithRed:.73 green:.30 blue:.70 alpha:.86];
  self.button.tintColor=UIColor.whiteColor; self.button.layer.cornerRadius=15;
  [self.button setImage:[UIImage systemImageNamed:@"timer"] forState:UIControlStateNormal];
  self.button.accessibilityLabel=@"芒果自动滚动";
  [self.button addTarget:self action:@selector(edit) forControlEvents:UIControlEventTouchUpInside];
  UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(drag:)];
  [self.button addGestureRecognizer:pan];
 }
 if(self.button.superview!=w){[w addSubview:self.button];[self place:w];}
 else if(self.button.gestureRecognizers.firstObject.state!=UIGestureRecognizerStateChanged && self.button.gestureRecognizers.firstObject.state!=UIGestureRecognizerStateBegan){[self place:w];}
 [w bringSubviewToFront:self.button];
}
- (void)drag:(UIPanGestureRecognizer *)g {
 UIWindow *w=self.button.window;if(!w)return;
 CGRect r=UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets);
 CGPoint t=[g translationInView:w], c=self.button.center;
 c.x=MAX(CGRectGetMinX(r)+18,MIN(CGRectGetMaxX(r)-18,c.x+t.x));
 c.y=MAX(CGRectGetMinY(r)+22,MIN(CGRectGetMaxY(r)-22,c.y+t.y));
 self.button.center=c;[g setTranslation:CGPointZero inView:w];
 if(g.state==UIGestureRecognizerStateEnded || g.state==UIGestureRecognizerStateCancelled){
  CGFloat f=(c.y-CGRectGetMinY(r)-22)/MAX(1,r.size.height-44);
  [NSUserDefaults.standardUserDefaults setObject:@{@"left":@(c.x<CGRectGetMidX(r)),@"y":@(MAX(0,MIN(1,f)))} forKey:[self positionKey]];
  [self place:w];
 }
}
- (void)edit {
 UIViewController *vc=self.button.window.rootViewController;
 while(vc.presentedViewController)vc=vc.presentedViewController;
 if(!vc || [vc isKindOfClass:UIAlertController.class])return;
 stop();
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"芒果自动滚动" message:@"可直接启动当前页面；翻页间隔 2–4000 秒。若应用使用自定义翻页且没有可滚动视图，需单独适配。" preferredStyle:UIAlertControllerStyleAlert];
 __weak UIWindow *weakWindow=self.button.window;
 for(NSNumber *sign in @[@1,@(-1)]){
  NSString *title=sign.integerValue>0?@"开始向前滚动 / 翻页":@"开始反向滚动 / 翻页";
  [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{UIWindow *w=weakWindow;if(w&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive)[driver startFromWindow:w direction:sign.doubleValue];});
  }]];
 }
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeNumberPad;f.text=[config()[@"interval"] description];}];
 for(NSNumber *m in @[@4,@1,@0,@2]){
 NSString *title=[m integerValue]==4?@"智能视频识别":[m integerValue]==1?@"定时翻页":[m integerValue]==2?@"智能滚动":@"连续滚动";
 [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[NSUserDefaults.standardUserDefaults setObject:m forKey:@"com.mango.scroll.localMode"];}]];
 }
 [a addAction:[UIAlertAction actionWithTitle:@"跟随系统设置" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[NSUserDefaults.standardUserDefaults removeObjectForKey:@"com.mango.scroll.localMode"];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 __weak UIAlertController *weakAlert=a;
 [a addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
  NSString *value=weakAlert.textFields.firstObject.text; NSScanner *scanner=[NSScanner scannerWithString:value?:@""]; NSInteger n=0;
  if(![scanner scanInteger:&n] || !scanner.isAtEnd)return;
  n=MAX(2,MIN(4000,n));
  CFPreferencesAppSynchronize((__bridge CFStringRef)Domain);
  id old=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Apps"),(__bridge CFStringRef)Domain));
  NSMutableDictionary *all=[old isKindOfClass:NSDictionary.class]?[old mutableCopy]:[NSMutableDictionary dictionary];
  NSString *bid=NSBundle.mainBundle.bundleIdentifier;
  NSMutableDictionary *d=[all[bid] isKindOfClass:NSDictionary.class]?[all[bid] mutableCopy]:[NSMutableDictionary dictionary];
  d[@"interval"]=@(n);all[bid]=d;
  CFPreferencesSetAppValue(CFSTR("Apps"),(__bridge CFPropertyListRef)all,(__bridge CFStringRef)Domain);
  BOOL saved=CFPreferencesAppSynchronize((__bridge CFStringRef)Domain);
  // Local fallback for sandboxed app preference writes.
  if(saved)[NSUserDefaults.standardUserDefaults removeObjectForKey:@"com.mango.scroll.localInterval"];
  else [NSUserDefaults.standardUserDefaults setObject:@(n) forKey:@"com.mango.scroll.localInterval"];
 }]];
 [vc presentViewController:a animated:YES completion:nil];
}
@end
static MangoEdge *edge;
%hook UIScrollView
- (void)didMoveToWindow{
 %orig;
 if(!self.window){if(active==self)stop();return;}
 if(!objc_getAssociatedObject(self,&installed)){
 [self.panGestureRecognizer addTarget:driver action:@selector(pan:)];
 objc_setAssociatedObject(self,&installed,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
}
%end
%hook UIApplication
- (void)sendEvent:(UIEvent *)event{
 if(event.type==UIEventTypeTouches){
 for(UITouch *t in event.allTouches)if(t.phase==UITouchPhaseBegan){
  gestureGeneration++;if(active)stop();
  UIScrollView *candidate=scrollAncestor(t.view,NO,YES)?:scrollAncestor(t.view,YES,YES);
  if(candidate)lastTouchedScroll=candidate;
  break;
 }
}
 %orig;
}
%end
%ctor{
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 if(!bid || [bid isEqualToString:@"com.apple.springboard"] || [bid isEqualToString:@"com.apple.Preferences"] || ![NSBundle.mainBundle.bundlePath hasSuffix:@".app"])return;
 driver=[MangoScrollDriver new]; %init;
 dispatch_async(dispatch_get_main_queue(), ^{
 edge=[MangoEdge new];
 [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *timer){if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive)[edge refresh];}];
 });
 [[NSNotificationCenter defaultCenter] addObserver:driver selector:@selector(videoEnd:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
 [[NSNotificationCenter defaultCenter] addObserver:driver selector:@selector(inactive:) name:UIApplicationWillResignActiveNotification object:nil];
}

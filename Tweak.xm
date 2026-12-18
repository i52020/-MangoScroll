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
static CFTimeInterval last, nextPage;
static char installed;
static __weak AVPlayer *observedPlayer;
static __weak AVPlayerItem *observedItem;
static BOOL videoEnded, videoSeen;
static double previousProgress;
static CFTimeInterval lastProgressCheck;
static void resetVideo(void){observedPlayer=nil; observedItem=nil; videoEnded=NO; videoSeen=NO; previousProgress=-1; lastProgressCheck=0;}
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
 if(!p){return !videoSeen && now>=nextPage;}
 AVPlayerItem *item=p.currentItem;
 if(p!=observedPlayer || item!=observedItem){observedPlayer=p;observedItem=item;videoEnded=NO;previousProgress=-1;}
 double duration=CMTimeGetSeconds(item.duration), progress=CMTimeGetSeconds(p.currentTime);
 if(!isfinite(duration)||duration<=0||!isfinite(progress))return !videoSeen && now>=nextPage;
 videoSeen=YES;
 BOOL ended=videoEnded || (previousProgress>=0 && previousProgress>=duration-0.35 && progress<0.5 && p.rate>0) || (p.rate>0 && progress>=duration-0.12);
 previousProgress=progress;return ended;
}
static void stop(void){ [mangoDisplayLink invalidate]; mangoDisplayLink=nil; active=nil; last=0; nextPage=0; resetVideo(); }
static NSDictionary *config(void){
 CFPreferencesAppSynchronize((__bridge CFStringRef)Domain);
 NSDictionary *all=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Apps"),(__bridge CFStringRef)Domain));
 id enabled=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Enabled"),(__bridge CFStringRef)Domain));
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 BOOL video=[@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif"] containsObject:bid];
 NSMutableDictionary *d=[@{@"enabled":@YES,@"mode":@(video?1:0),@"speed":@65,@"interval":@10,@"sensitivity":@1} mutableCopy];
 if ([all isKindOfClass:NSDictionary.class] && [all[bid] isKindOfClass:NSDictionary.class]) [d addEntriesFromDictionary:all[bid]];
 if(enabled && ![enabled boolValue]) d[@"enabled"]=@NO;
 id localMode=[NSUserDefaults.standardUserDefaults objectForKey:@"com.mango.scroll.localMode"]; if(localMode)d[@"mode"]=localMode;
 id local=[NSUserDefaults.standardUserDefaults objectForKey:@"com.mango.scroll.localInterval"]; if(local)d[@"interval"]=local;
 return d;
}
@interface MangoScrollDriver:NSObject
@end
@implementation MangoScrollDriver
- (void)tick:(CADisplayLink *)s {
 UIScrollView *v=active;
 if(!v || !v.window || !v.scrollEnabled || v.tracking || v.dragging || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){stop();return;}
 if(v.decelerating){last=0;return;}
 UIEdgeInsets i=v.adjustedContentInset;
 CGFloat lo=-i.top, hi=MAX(lo,v.contentSize.height-v.bounds.size.height+i.bottom);
 CGPoint p=v.contentOffset;
 if(mode==1 || mode==4){
  if(mode==4 ? !readyForVideoPage(v,s.timestamp) : s.timestamp<nextPage)return;
  CGFloat step=v.bounds.size.height-i.top-i.bottom;
  if(step<1){stop();return;}
  CGFloat target=MAX(lo,MIN(hi,p.y+direction*step));
  if(fabs(target-p.y)<1){stop();return;}
  p.y=target; [v setContentOffset:p animated:YES]; nextPage=s.timestamp+interval; resetVideo();
  if((direction>0 && target>=hi)||(direction<0 && target<=lo))stop();
  return;
 }
 CGFloat dt=last?MIN(s.timestamp-last,0.05):s.duration;last=s.timestamp;
 p.y=MAX(lo,MIN(hi,p.y+direction*speed*dt)); [v setContentOffset:p animated:NO];
 if((direction>0 && p.y>=hi)||(direction<0 && p.y<=lo))stop();
}
- (void)pan:(UIPanGestureRecognizer *)g {
 UIScrollView *v=(UIScrollView *)g.view;
 if(g.state==UIGestureRecognizerStateBegan){stop();return;}
 if(g.state!=UIGestureRecognizerStateEnded || !v.window || !v.scrollEnabled || [v isKindOfClass:UITextView.class])return;
 NSDictionary *c=config(); NSInteger m=[c[@"mode"] integerValue];
 if(![c[@"enabled"] boolValue] || m<0 || m==3 || m>4 || (v.pagingEnabled && m!=1 && m!=4))return;
 CGPoint d=[g translationInView:v], vel=[g velocityInView:v];
 CGFloat sensitivity=MAX(0.5,MIN(2,[c[@"sensitivity"] doubleValue]));
 if(fabs(d.y)<18/sensitivity || fabs(d.y)>100*sensitivity || fabs(d.y)<1.8*fabs(d.x) || fabs(vel.y)>450*sensitivity || fabs(vel.x)>250)return;
 UIEdgeInsets i=v.adjustedContentInset;
 if(v.contentSize.height+i.top+i.bottom<=v.bounds.size.height+1)return;
 stop();active=v;direction=d.y<0?1:-1;mode=m;
 speed=MAX(10,MIN(400,[c[@"speed"] doubleValue]));
 if(m==2)speed=MAX(10,MIN(400,speed*fmax(0.5,fabs(vel.y)/150)));
 interval=MAX(2,MIN(4000,[c[@"interval"] doubleValue]));
 nextPage=CACurrentMediaTime()+interval;
 mangoDisplayLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
 [mangoDisplayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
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
 if(!w || ![c[@"enabled"] boolValue] || ([c[@"mode"] integerValue]!=1 && [c[@"mode"] integerValue]!=4 && [c[@"mode"] integerValue]!=0)){[self.button removeFromSuperview];return;}
 if(!self.button){
  self.button=[UIButton buttonWithType:UIButtonTypeSystem];
  self.button.backgroundColor=[UIColor colorWithRed:.73 green:.30 blue:.70 alpha:.86];
  self.button.tintColor=UIColor.whiteColor; self.button.layer.cornerRadius=15;
  [self.button setImage:[UIImage systemImageNamed:@"timer"] forState:UIControlStateNormal];
  self.button.accessibilityLabel=@"芒果翻页间隔";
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
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"翻页间隔" message:@"输入 2–4000 秒，仅修改当前 App" preferredStyle:UIAlertControllerStyleAlert];
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeNumberPad;f.text=[config()[@"interval"] description];}];
 for(NSNumber *m in @[@4,@1,@0]){
 NSString *title=[m integerValue]==4?@"智能视频识别":[m integerValue]==1?@"定时翻页":@"连续滚动";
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
 if(active && event.type==UIEventTypeTouches){for(UITouch *t in event.allTouches)if(t.phase==UITouchPhaseBegan){stop();break;}}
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

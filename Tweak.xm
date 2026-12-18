// Copyright (c) 2023 Dega (UIScroller); modifications by Mango. MIT.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>
#import <AVFoundation/AVFoundation.h>
#import <dlfcn.h>
static NSString *MangoMirrorPath(void){
 Dl_info info={0};
 if(dladdr((const void *)&MangoMirrorPath,&info)&&info.dli_fname){
  NSString *image=[NSString stringWithUTF8String:info.dli_fname];
  for(NSString *marker in @[@"/Library/PreferenceBundles/",@"/Library/MobileSubstrate/DynamicLibraries/",@"/usr/lib/TweakInject/"]){
   NSRange r=[image rangeOfString:marker];
   if(r.location!=NSNotFound){
    NSString *prefix=[image substringToIndex:r.location];
    return [prefix stringByAppendingString:@"/var/mobile/Library/Preferences/com.mango.scroll.shared.plist"];
   }
  }
 }
 return nil;
}
static NSDictionary *MangoValidSnapshot(id obj){
 if(![obj isKindOfClass:NSDictionary.class])return nil;
 return [obj[@"Apps"] isKindOfClass:NSDictionary.class]&&[obj[@"Enabled"] isKindOfClass:NSNumber.class]?obj:nil;
}
static NSDictionary *MangoSharedSnapshot(NSString *domain){
 CFStringRef app=(__bridge CFStringRef)domain;
 CFPreferencesSynchronize(app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
 CFPreferencesAppSynchronize(app);
 id direct=CFBridgingRelease(CFPreferencesCopyValue(CFSTR("MangoSnapshot"),app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost));
 id normal=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("MangoSnapshot"),app));
 NSDictionary *best=MangoValidSnapshot(direct)?:MangoValidSnapshot(normal);
 NSDictionary *other=MangoValidSnapshot(normal);
 if(other&&[other[@"Revision"] doubleValue]>[best[@"Revision"] doubleValue])best=other;
 NSDictionary *disk=[NSDictionary dictionaryWithContentsOfFile:@"/var/mobile/Library/Preferences/com.mango.scroll.settings.plist"];
 NSDictionary *diskSnapshot=MangoValidSnapshot(disk[@"MangoSnapshot"]);
 if(diskSnapshot&&(!best||[diskSnapshot[@"Revision"] doubleValue]>[best[@"Revision"] doubleValue]))best=diskSnapshot;
 NSString *path=MangoMirrorPath();
 NSDictionary *mirror=path?MangoValidSnapshot([NSDictionary dictionaryWithContentsOfFile:path]):nil;
 if(mirror&&(!best||[mirror[@"Revision"] doubleValue]>[best[@"Revision"] doubleValue]))best=mirror;
 if(best)return best;
 id apps=CFBridgingRelease(CFPreferencesCopyValue(CFSTR("Apps"),app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost));
 if(![apps isKindOfClass:NSDictionary.class])apps=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Apps"),app));
 if(![apps isKindOfClass:NSDictionary.class])apps=disk[@"Apps"];
 id enabled=CFBridgingRelease(CFPreferencesCopyValue(CFSTR("Enabled"),app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost));
 if(![enabled isKindOfClass:NSNumber.class])enabled=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Enabled"),app));
 if(![enabled isKindOfClass:NSNumber.class])enabled=disk[@"Enabled"];
 if(![apps isKindOfClass:NSDictionary.class]&&![enabled isKindOfClass:NSNumber.class])return nil;
 return @{@"Apps":[apps isKindOfClass:NSDictionary.class]?apps:@{},@"Enabled":[enabled isKindOfClass:NSNumber.class]?enabled:@YES,@"Revision":@0};
}



static NSString *const Domain=@"com.mango.scroll.settings";
static BOOL mangoSessionOptIn=NO;
static NSInteger mangoSessionMode=-1;
static double mangoSessionInterval=0;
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
static NSUInteger mangoStartedGeneration=NSUIntegerMax;
static CGPoint mangoTouchOrigin;
static CFTimeInterval mangoTouchTime;
static __weak UITouch *mangoTrackedTouch;
static __weak UIView *mangoTouchView;
static __weak UIWindow *mangoTouchWindow;
static __weak UIView *mangoTouchPage;
static BOOL mangoGestureAllowed;
static NSString *mangoGestureStatus=@"尚未检测滑动";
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
 id legacyApps=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Apps"),(__bridge CFStringRef)Domain));
 id legacyEnabled=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Enabled"),(__bridge CFStringRef)Domain));
 NSDictionary *snapshot=MangoSharedSnapshot(Domain);
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 NSDictionary *apps=[snapshot[@"Apps"] isKindOfClass:NSDictionary.class]?snapshot[@"Apps"]:nil;
 id stored=bid.length?apps[bid]:nil;
 if(![stored isKindOfClass:NSDictionary.class]&&[legacyApps isKindOfClass:NSDictionary.class]&&bid.length)stored=legacyApps[bid];
 id enabled=snapshot[@"Enabled"]?:legacyEnabled;
 BOOL video=[@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif",@"com.kuaishou.nebula",@"com.smile.gifmaker",@"com.tencent.weishi"] containsObject:bid?:@""];
 BOOL hasSelection=[stored isKindOfClass:NSDictionary.class];
 BOOL knownConfig=snapshot!=nil||[legacyApps isKindOfClass:NSDictionary.class]||[legacyEnabled isKindOfClass:NSNumber.class];
 NSMutableDictionary *d=[@{@"enabled":@NO,@"mode":@(video?1:0),@"speed":@65,@"interval":@10,@"sensitivity":@3.0} mutableCopy];
 if(hasSelection){
  if(!stored[@"enabled"])d[@"enabled"]=@YES;
  for(NSString *key in d.allKeys){id value=stored[key];if([value isKindOfClass:NSNumber.class]&&isfinite([value doubleValue]))d[key]=value;}
 }
 BOOL globalOff=[enabled isKindOfClass:NSNumber.class]&&![enabled boolValue];
 if(!hasSelection&&mangoSessionOptIn&&!globalOff)d[@"enabled"]=@YES;
 if(globalOff)d[@"enabled"]=@NO;
 if([d[@"sensitivity"] doubleValue]==1.0||[d[@"sensitivity"] doubleValue]==1.8)d[@"sensitivity"]=@3.0;
 d[@"selectionMissing"]=@(!hasSelection&&!globalOff);
 d[@"configStatus"]=globalOff?@"总开关关闭":hasSelection?([d[@"enabled"] boolValue]?@"已读取应用启用配置":@"已读取应用关闭配置"):knownConfig?@"未读到当前应用的勾选记录":@"未读到共享配置";
 // Discard persisted local overrides left by experimental versions. Use only current-session adjustments.
 if(mangoSessionMode>=0)d[@"mode"]=@(mangoSessionMode);
 if(mangoSessionInterval>=2)d[@"interval"]=@(mangoSessionInterval);
 return d;
}
static BOOL MangoIsSettings(void){return [NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.Preferences"];}
static BOOL MangoOwnPanel(UIView *view){
 if(!MangoIsSettings())return NO;
 Class cls=NSClassFromString(@"MangoScrollPrefsController");if(!cls)return NO;
 for(UIResponder *r=view;r;r=r.nextResponder)if([r isKindOfClass:cls])return YES;
 return NO;
}
static BOOL MangoPanelVisible(UIView *view,NSUInteger depth){
 if(!MangoIsSettings()||!view||!view.window||view.hidden||view.alpha<0.01||depth>25)return NO;
 if(view.superview&&!CGRectIntersectsRect([view convertRect:view.bounds toView:view.window],view.window.bounds))return NO;
 if(MangoOwnPanel(view))return YES;
 for(UIView *child in view.subviews)if(MangoPanelVisible(child,depth+1))return YES;
 return NO;
}
// Resolve the current navigation leaf on every new gesture, not the first page of the app.
static UIView *MangoPageView(UIWindow *w){
 if(!w)return nil;
 UIViewController *vc=w.rootViewController;
 for(NSUInteger i=0;vc&&i<32;i++){
  UIViewController *next=nil;
  if(vc.presentedViewController&&!vc.presentedViewController.isBeingDismissed)next=vc.presentedViewController;
  else if([vc isKindOfClass:UINavigationController.class])next=((UINavigationController *)vc).visibleViewController;
  else if([vc isKindOfClass:UITabBarController.class])next=((UITabBarController *)vc).selectedViewController;
  if(!next||next==vc)break;vc=next;
 }
 UIView *page=vc.viewIfLoaded;
 return page.window==w?page:w;
}
static BOOL MangoVisibleOnPage(UIView *v){
 if(!v.window)return NO;
 UIView *page=MangoPageView(v.window);
 if(!page||!(v==page||[v isDescendantOfView:page]))return NO;
 CGRect visible=[v convertRect:v.bounds toView:v.window];
 for(UIView *p=v;p;p=p.superview){
  if(p.hidden||p.alpha<.01)return NO;
  if(p.clipsToBounds)visible=CGRectIntersection(visible,[p convertRect:p.bounds toView:v.window]);
  if(CGRectIsEmpty(visible)||CGRectIsNull(visible))return NO;
  if(p==page)break;
 }
 return CGRectIntersectsRect(visible,v.window.bounds);
}
static BOOL MangoBlockedTouch(UIView *v){
 for(UIView *p=v;p;p=p.superview){
  if(MangoOwnPanel(p)||[p isKindOfClass:UITextField.class]||
   ([p isKindOfClass:UITextView.class]&&((UITextView *)p).editable)||
   [p isKindOfClass:UIButton.class]||[p isKindOfClass:UISlider.class]||
   [p isKindOfClass:UISwitch.class]||[p isKindOfClass:UISegmentedControl.class])return YES;
  if([p isKindOfClass:UIScrollView.class])break;
 }
 return NO;
}
// Restrict selection to visible native scrolling surfaces, including read-only UITextView and WKWebView scroll views.
static BOOL usable(UIScrollView *v, BOOL axisX){
 if(!v || !v.window || v.hidden || v.alpha<0.01 || !v.scrollEnabled || v.bounds.size.width<60 || v.bounds.size.height<60||MangoOwnPanel(v)||!MangoVisibleOnPage(v))return NO;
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
// Only search the visible page and the actual swipe location when ancestry is insufficient.
static void MangoFindAtPoint(UIView *view,UIWindow *w,CGPoint p,BOOL axisX,NSUInteger depth,NSUInteger *count,UIScrollView *__strong *best,CGFloat *score){
 if(!view||depth>32||(*count)++>=2000||view.hidden||view.alpha<.01||view.window!=w)return;
 CGRect r=[view convertRect:view.bounds toView:w];
 if(view.clipsToBounds&&!CGRectContainsPoint(r,p))return;
 if([view isKindOfClass:UIScrollView.class]&&CGRectContainsPoint(r,p)){
  UIScrollView *sv=(UIScrollView *)view;
  if(usable(sv,axisX)){
   CGRect visible=CGRectIntersection(r,w.bounds);
   CGFloat area=visible.size.width*visible.size.height;
   if(isfinite(area)&&area>*score){*best=sv;*score=area;}
  }
 }
 for(UIView *child in view.subviews.reverseObjectEnumerator)MangoFindAtPoint(child,w,p,axisX,depth+1,count,best,score);
}
static UIScrollView *MangoResolveTouch(UIView *touched,UIWindow *w,UIView *page,CGPoint p,BOOL axisX){
 if(!w||!page||MangoPageView(w)!=page||MangoPanelVisible(page,0))return nil;
 UIScrollView *candidate=scrollAncestor(touched,axisX,YES);
 if(candidate&&candidate.window==w)return candidate;
 UIView *hit=[w hitTest:p withEvent:nil];
 candidate=scrollAncestor(hit,axisX,YES);
 if(candidate&&candidate.window==w)return candidate;
 CGFloat score=0;NSUInteger count=0;candidate=nil;
 MangoFindAtPoint(page,w,p,axisX,0,&count,&candidate,&score);
 return candidate;
}
static BOOL MangoAdvanceCollection(UIScrollView *v, BOOL axisX, CGFloat sign){
 if(![v isKindOfClass:UICollectionView.class])return NO;
 UICollectionView *cv=(UICollectionView *)v;
 @try{
  CGFloat viewport=axisX?cv.bounds.size.width:cv.bounds.size.height;
  if(viewport<60)return NO;
  CGPoint center=CGPointMake(CGRectGetMidX(cv.bounds),CGRectGetMidY(cv.bounds));
  NSIndexPath *current=nil;CGFloat best=CGFLOAT_MAX;
  for(NSIndexPath *ip in cv.indexPathsForVisibleItems){
   UICollectionViewLayoutAttributes *attr=[cv layoutAttributesForItemAtIndexPath:ip];if(!attr)continue;
   CGFloat length=axisX?attr.size.width:attr.size.height;
   if(length<viewport*0.70)continue;
   CGFloat distance=fabs((axisX?attr.center.x:attr.center.y)-(axisX?center.x:center.y));
   if(distance<best){best=distance;current=ip;}
  }
  if(!current)return NO;
  NSInteger section=current.section,item=current.item+(sign>0?1:-1);
  NSInteger sections=cv.numberOfSections;
  if(sign>0){while(section<sections&&item>=[cv numberOfItemsInSection:section]){section++;item=0;}}
  else{while(section>=0&&item<0){section--;if(section>=0)item=[cv numberOfItemsInSection:section]-1;}}
  if(section<0||section>=sections||item<0||item>=[cv numberOfItemsInSection:section])return NO;
  NSIndexPath *next=[NSIndexPath indexPathForItem:item inSection:section];
  UICollectionViewScrollPosition pos=axisX?UICollectionViewScrollPositionCenteredHorizontally:UICollectionViewScrollPositionCenteredVertically;
  [cv scrollToItemAtIndexPath:next atScrollPosition:pos animated:YES];return YES;
 }@catch(NSException *e){NSLog(@"MangoScroll collection page: %@",e.name);return NO;}
}

@interface MangoScrollDriver:NSObject
- (BOOL)startIn:(UIScrollView *)v axisX:(BOOL)axisX direction:(CGFloat)sign velocity:(CGFloat)velocity;
- (BOOL)startFromWindow:(UIWindow *)window direction:(CGFloat)sign;
- (void)requestStart:(UIScrollView *)v translation:(CGPoint)d velocity:(CGPoint)vel generation:(NSUInteger)generation;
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
 UIView *page=MangoPageView(window);if(!page||MangoPanelVisible(page,0))return NO;UIScrollView *candidate=lastTouchedScroll;BOOL axisX=NO;
 if(candidate.window!=window||(!usable(candidate,NO)&&!usable(candidate,YES)))candidate=nil;
 if(candidate)axisX=!usable(candidate,NO);
 if(!candidate){CGFloat score=0;findSurface(page,NO,YES,0,&candidate,&score);}
 if(!candidate){CGFloat score=0;axisX=YES;findSurface(page,YES,YES,0,&candidate,&score);}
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
  if(MangoAdvanceCollection(v,horizontal,direction)){lastPageTarget=NAN;nextPage=s.timestamp+interval;resetVideo();return;}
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
- (void)requestStart:(UIScrollView *)v translation:(CGPoint)d velocity:(CGPoint)vel generation:(NSUInteger)generation{
 if(generation!=gestureGeneration||generation==mangoStartedGeneration||!mangoGestureAllowed)return;
 UIWindow *window=mangoTouchWindow;UIView *page=mangoTouchPage;
 if(!window||!page||MangoPageView(window)!=page)return;
 NSDictionary *c=config();NSInteger m=[c[@"mode"] integerValue];
 if(![c[@"enabled"] boolValue]||m<0||m==3||m>4)return;
 CGFloat sensitivity=MAX(0.5,MIN(5,[c[@"sensitivity"] doubleValue]));
 BOOL ultra=sensitivity>=3.0;
 BOOL axisX=fabs(d.x)>fabs(d.y)*(ultra?1.0:1.15);
 CGFloat distance=axisX?d.x:d.y,other=axisX?d.y:d.x,velocity=axisX?vel.x:vel.y;
 // Ultra mode: any intentional directional swipe of 2 pt or more; no speed or maximum-distance ceiling.
 if(!isfinite(distance)||!isfinite(other)||!isfinite(velocity))return;
 if(ultra){
  if(fabs(distance)<(sensitivity>=4.5?1.5:2.0)||fabs(distance)<fabs(other))return;
 }else if(fabs(distance)<MAX(4.0,8.0/sensitivity)||fabs(distance)>260*sensitivity||fabs(distance)<1.15*fabs(other)||fabs(velocity)>1300*sensitivity)return;
 UIScrollView *candidate=MangoResolveTouch(mangoTouchView,window,page,mangoTouchOrigin,axisX);
 if(!candidate&&v.window==window&&usable(v,axisX))candidate=v;
 if(!candidate){mangoGestureStatus=@"识别手势，但当前页面未找到可滚动区域";return;}
 mangoGestureStatus=[NSString stringWithFormat:@"已识别：%@ · %@",NSStringFromClass(candidate.class),axisX?@"横向":@"纵向"];
 lastTouchedScroll=candidate;
 __weak UIScrollView *weakView=candidate;
 dispatch_async(dispatch_get_main_queue(),^{
  if(generation!=gestureGeneration||generation==mangoStartedGeneration)return;
  if([self startIn:weakView axisX:axisX direction:distance<0?1:-1 velocity:velocity]){mangoStartedGeneration=generation;mangoGestureStatus=[NSString stringWithFormat:@"已启动：%@",NSStringFromClass(weakView.class)];}
  else mangoGestureStatus=@"容器已识别，但启动未成功";
 });
}
- (void)pan:(UIPanGestureRecognizer *)g{
 if(g.state!=UIGestureRecognizerStateEnded||![g.view isKindOfClass:UIScrollView.class])return;
 UIScrollView *v=(UIScrollView *)g.view;
 if(!mangoGestureAllowed||v.window!=mangoTouchWindow)return;
 CGPoint end=[g locationInView:v.window],d=CGPointMake(end.x-mangoTouchOrigin.x,end.y-mangoTouchOrigin.y);
 [self requestStart:v translation:d velocity:[g velocityInView:v.window] generation:gestureGeneration];
}
- (void)videoEnd:(NSNotification *)n{if(active && mode==4 && n.object==observedItem)videoEnded=YES;}
- (void)inactive:(NSNotification *)n{stop();}
@end
static MangoScrollDriver *driver;
@interface MangoGlassButton : UIButton
@property(nonatomic,strong) UIVisualEffectView *mangoBlur;
@property(nonatomic,strong) CAGradientLayer *mangoShine;
@end
@implementation MangoGlassButton
- (instancetype)initWithFrame:(CGRect)frame{
 if((self=[super initWithFrame:frame])){
  self.backgroundColor=UIColor.clearColor;self.clipsToBounds=YES;self.layer.cornerRadius=22;
  self.layer.cornerCurve=kCACornerCurveContinuous;self.layer.borderWidth=1;
  self.layer.borderColor=[UIColor colorWithWhite:1 alpha:.65].CGColor;
  self.mangoBlur=[[UIVisualEffectView alloc]initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
  self.mangoBlur.userInteractionEnabled=NO;[self insertSubview:self.mangoBlur atIndex:0];
  self.mangoShine=[CAGradientLayer layer];self.mangoShine.colors=@[(__bridge id)[UIColor colorWithRed:1 green:.84 blue:.92 alpha:.64].CGColor,(__bridge id)[UIColor colorWithRed:.72 green:.64 blue:1 alpha:.34].CGColor,(__bridge id)[UIColor colorWithRed:1 green:.95 blue:.85 alpha:.20].CGColor];
  self.mangoShine.startPoint=CGPointMake(0,0);self.mangoShine.endPoint=CGPointMake(1,1);
  [self.mangoBlur.contentView.layer addSublayer:self.mangoShine];
  [self setTitle:@"🥭" forState:UIControlStateNormal];self.titleLabel.font=[UIFont systemFontOfSize:23 weight:UIFontWeightMedium];
  self.accessibilityLabel=@"芒果自动滑动";
 }
 return self;
}
- (void)layoutSubviews{
 [super layoutSubviews];self.mangoBlur.frame=self.bounds;self.mangoShine.frame=self.bounds;
 self.layer.cornerRadius=MIN(self.bounds.size.width,self.bounds.size.height)*.5;
}
@end

@interface MangoOverlayWindow : UIWindow
@property(nonatomic,weak) UIView *mangoControl;
@end
@implementation MangoOverlayWindow
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)event{
 UIView *control=self.mangoControl;if(!control||control.hidden||control.alpha<.01)return nil;
 CGPoint q=[self convertPoint:p toView:control];
 return [control pointInside:q withEvent:event]?[control hitTest:q withEvent:event]:nil;
}
- (BOOL)canBecomeKeyWindow{return NO;}
@end
static UIWindow *MangoContentWindow(void){
 UIWindow *fallback=nil;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(![scene isKindOfClass:UIWindowScene.class]||scene.activationState!=UISceneActivationStateForegroundActive)continue;
  for(UIWindow *w in ((UIWindowScene *)scene).windows){
   if([w isKindOfClass:MangoOverlayWindow.class]||w.hidden||w.alpha<.01||!w.rootViewController)continue;
   if(w.windowLevel!=UIWindowLevelNormal)continue;
   if(w.isKeyWindow)return w;if(!fallback)fallback=w;
  }
 }
 return fallback;
}
// The desktop uses a separate SpringBoard instance, never the application scrolling hooks.
static BOOL MangoDesktopProcess(void){return [NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"];}
static BOOL MangoDesktopVisible(void){
 @try{
  UIApplication *app=UIApplication.sharedApplication;
  SEL front=NSSelectorFromString(@"_accessibilityFrontMostApplication");
  Class lockClass=NSClassFromString(@"SBLockScreenManager");SEL shared=NSSelectorFromString(@"sharedInstance"),locked=NSSelectorFromString(@"isUILocked");
  if(![app respondsToSelector:front]||![lockClass respondsToSelector:shared])return NO;
  id lock=((id(*)(id,SEL))objc_msgSend)(lockClass,shared);
  if(![lock respondsToSelector:locked]||((BOOL(*)(id,SEL))objc_msgSend)(lock,locked))return NO;
  if(((id(*)(id,SEL))objc_msgSend)(app,front))return NO;
  Class icons=NSClassFromString(@"SBIconController");
  if(![icons respondsToSelector:shared])return NO;
  id iconController=((id(*)(id,SEL))objc_msgSend)(icons,shared);
  SEL home=NSSelectorFromString(@"isShowingHomescreen");
  if([iconController respondsToSelector:home]){
   if(!((BOOL(*)(id,SEL))objc_msgSend)(iconController,home))return NO;
  }else{
   // If this iOS build lacks the home-state selector, require a visible home-screen view.
   UIWindow *w=MangoContentWindow();if(!w)return NO;
   Class homeClass=NSClassFromString(@"SBHomeScreenView");
   if(!homeClass)return NO;
   NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:w];BOOL found=NO;NSUInteger scanned=0;
   while(queue.count&&scanned++<1500){
    UIView *v=queue.lastObject;[queue removeLastObject];if(v.hidden||v.alpha<.01||!v.window)continue;
    if([v isKindOfClass:homeClass]&&CGRectIntersectsRect([v convertRect:v.bounds toView:w],w.bounds)){found=YES;break;}
    [queue addObjectsFromArray:v.subviews];
   }
   if(!found)return NO;
  }
  Class switcher=NSClassFromString(@"SBMainSwitcherController");
  SEL visible=NSSelectorFromString(@"isVisible");
  id sw=[switcher respondsToSelector:shared]?((id(*)(id,SEL))objc_msgSend)(switcher,shared):nil;
  if([sw respondsToSelector:visible]&&((BOOL(*)(id,SEL))objc_msgSend)(sw,visible))return NO;
  return YES;
 }@catch(NSException *e){return NO;}
}

// Retain the tested in-app glass button, use an independent touch-through window only on the desktop.
@interface MangoEdge : NSObject
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,strong) MangoOverlayWindow *desktopWindow;
@property(nonatomic) BOOL desktopExpanded;
@property(nonatomic) NSUInteger collapseToken;
@end
@implementation MangoEdge
- (NSString *)positionKey { return @"com.mango.scroll.edge.position"; }
- (void)place:(UIWindow *)w {
 CGRect r=UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets);
 BOOL compact=MangoDesktopProcess()&&!self.desktopExpanded;
 CGFloat width=compact?30:48,height=compact?54:48;
 CGFloat h=MAX(0,r.size.height-height);
 NSDictionary *p=[NSUserDefaults.standardUserDefaults dictionaryForKey:[self positionKey]];
 CGFloat f=p?MAX(0,MIN(1,[p[@"y"] doubleValue])):0.5;
 BOOL left=[p[@"left"] boolValue];
 self.button.frame=CGRectMake(left?CGRectGetMinX(r):MAX(CGRectGetMinX(r),CGRectGetMaxX(r)-width),CGRectGetMinY(r)+h*f,width,height);
 if(MangoDesktopProcess()){
  [self.button setTitle:compact?(left?@"›":@"‹"):@"🥭" forState:UIControlStateNormal];
  self.button.titleLabel.font=[UIFont systemFontOfSize:compact?18:23 weight:UIFontWeightMedium];
  self.button.accessibilityLabel=compact?@"展开芒果自动滑动":@"芒果自动滑动";
 }
}
- (void)ensureButton{
 if(self.button)return;
 self.button=[[MangoGlassButton alloc]initWithFrame:CGRectMake(0,0,48,48)];
 [self.button addTarget:self action:@selector(edit) forControlEvents:UIControlEventTouchUpInside];
 UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(drag:)];
 [self.button addGestureRecognizer:pan];
}
- (void)refresh {
 BOOL desktop=MangoDesktopProcess();
 if(desktop){
  NSDictionary *snapshot=MangoSharedSnapshot(Domain);
  if(([snapshot[@"Enabled"] isKindOfClass:NSNumber.class]&&![snapshot[@"Enabled"] boolValue])||!MangoDesktopVisible()){
   self.desktopWindow.hidden=YES;self.desktopExpanded=NO;self.collapseToken++;return;
  }
  UIWindow *content=MangoContentWindow();
  if(!content||!content.windowScene){self.desktopWindow.hidden=YES;return;}
  [self ensureButton];
  if(!self.desktopWindow||self.desktopWindow.windowScene!=content.windowScene){
   self.desktopWindow.hidden=YES;
   self.desktopWindow=[[MangoOverlayWindow alloc]initWithWindowScene:content.windowScene];
   self.desktopWindow.frame=content.windowScene.coordinateSpace.bounds;
   self.desktopWindow.backgroundColor=UIColor.clearColor;self.desktopWindow.windowLevel=UIWindowLevelStatusBar+1;
   UIViewController *vc=[UIViewController new];vc.view.backgroundColor=UIColor.clearColor;
   self.desktopWindow.rootViewController=vc;[vc.view addSubview:self.button];self.desktopWindow.mangoControl=self.button;
  }
  self.desktopWindow.frame=content.windowScene.coordinateSpace.bounds;
  if(self.desktopWindow.hidden)self.desktopWindow.hidden=NO;
  UIGestureRecognizerState state=self.button.gestureRecognizers.firstObject.state;
  if(state!=UIGestureRecognizerStateBegan&&state!=UIGestureRecognizerStateChanged)[self place:self.desktopWindow];
  return;
 }
 NSDictionary *c=config();UIWindow *w=MangoContentWindow();
 if(![c[@"enabled"] boolValue]&&![c[@"selectionMissing"] boolValue]){if(mangoDisplayLink)stop();[self.button removeFromSuperview];return;}
 if(!w)return; // Preserve the current button through temporary key-window transitions.
 if(MangoPanelVisible(MangoPageView(w),0)){if(mangoDisplayLink)stop();[self.button removeFromSuperview];return;}
 [self ensureButton];
 if(self.button.superview!=w){[w addSubview:self.button];[self place:w];}
 else if(self.button.gestureRecognizers.firstObject.state!=UIGestureRecognizerStateChanged && self.button.gestureRecognizers.firstObject.state!=UIGestureRecognizerStateBegan)[self place:w];
 [w bringSubviewToFront:self.button];
}
- (void)drag:(UIPanGestureRecognizer *)g {
 UIWindow *w=self.button.window;if(!w)return;
 CGRect r=UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets);
 CGPoint t=[g translationInView:w], c=self.button.center;
 CGFloat hw=self.button.bounds.size.width*.5,hh=self.button.bounds.size.height*.5;
 if(g.state==UIGestureRecognizerStateBegan)self.collapseToken++;
 c.x=MAX(CGRectGetMinX(r)+hw,MIN(CGRectGetMaxX(r)-hw,c.x+t.x));
 c.y=MAX(CGRectGetMinY(r)+hh,MIN(CGRectGetMaxY(r)-hh,c.y+t.y));
 self.button.center=c;[g setTranslation:CGPointZero inView:w];
 if(g.state==UIGestureRecognizerStateEnded || g.state==UIGestureRecognizerStateCancelled){
  CGFloat f=(c.y-CGRectGetMinY(r)-hh)/MAX(1,r.size.height-2*hh);
  [NSUserDefaults.standardUserDefaults setObject:@{@"left":@(c.x<CGRectGetMidX(r)),@"y":@(MAX(0,MIN(1,f)))} forKey:[self positionKey]];
  if(MangoDesktopProcess())self.desktopExpanded=NO;
  [self place:w];
 }
}
- (void)mangoStartFromWindow:(UIWindow *)w direction:(CGFloat)sign{
 if(!w||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
 if([driver startFromWindow:w direction:sign])return;
 UIViewController *vc=w.rootViewController;while(vc.presentedViewController)vc=vc.presentedViewController;
 if(!vc||[vc isKindOfClass:UIAlertController.class])return;
 NSString *msg=[NSString stringWithFormat:@"%@。未找到可用滚动容器，或当前模式为原生模式。",[config() objectForKey:@"configStatus"]];
 UIAlertController *note=[UIAlertController alertControllerWithTitle:@"启动未成功" message:msg preferredStyle:UIAlertControllerStyleAlert];
 [note addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleCancel handler:nil]];
 [vc presentViewController:note animated:YES completion:nil];
}
- (void)edit {
 if(MangoDesktopProcess()){
  self.desktopExpanded=!self.desktopExpanded;NSUInteger token=++self.collapseToken;
  [UIView animateWithDuration:.22 animations:^{[self place:self.desktopWindow];}];
  if(self.desktopExpanded)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(4*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(token==self.collapseToken){self.desktopExpanded=NO;[self place:self.desktopWindow];}});
  return;
 }
 UIWindow *window=self.button.window;UIViewController *vc=window.rootViewController;
 while(vc.presentedViewController)vc=vc.presentedViewController;
 if(!vc||[vc isKindOfClass:UIAlertController.class]||MangoPanelVisible(MangoPageView(window),0))return;
 stop();NSDictionary *c=config();
 NSString *msg=[NSString stringWithFormat:@"1.1beta7.7 · %@\n%@\n当前模式：%@",NSBundle.mainBundle.bundleIdentifier,c[@"configStatus"],@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"智能视频"][MAX(0,MIN(4,[c[@"mode"] integerValue]))]];
 msg=[msg stringByAppendingFormat:@"\n手势诊断：%@",mangoGestureStatus];
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"芒果自动滑动" message:msg preferredStyle:UIAlertControllerStyleAlert];
 __weak UIWindow *weakWindow=window;__weak typeof(self) weakSelf=self;
 if([c[@"selectionMissing"] boolValue]&&![c[@"enabled"] boolValue]){
  [a addAction:[UIAlertAction actionWithTitle:@"本次运行启用并启动" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
   mangoSessionOptIn=YES;
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[weakSelf mangoStartFromWindow:weakWindow direction:1];});
  }]];
 }else if([c[@"enabled"] boolValue]){
  for(NSNumber *sign in @[@1,@(-1)]){
   [a addAction:[UIAlertAction actionWithTitle:sign.integerValue>0?@"开始向前滚动":@"开始反向滚动" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[weakSelf mangoStartFromWindow:weakWindow direction:sign.doubleValue];});
   }]];
  }
 }
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeDecimalPad;f.text=[c[@"interval"] description];f.placeholder=@"翻页间隔（秒）";}];
 __weak UIAlertController *weakAlert=a;
 for(NSNumber *m in @[@0,@1,@2,@4]){
  NSString *title=@[@"连续滚动并启动",@"定时翻页并启动",@"智能滚动并启动",@"原生模式",@"智能视频并启动"][m.integerValue];
  [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
   mangoSessionMode=m.integerValue;
   if([c[@"selectionMissing"] boolValue])mangoSessionOptIn=YES;
   double n=weakAlert.textFields.firstObject.text.doubleValue;
   if(isfinite(n)&&n>=2&&n<=4000)mangoSessionInterval=n;
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.5*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[weakSelf mangoStartFromWindow:weakWindow direction:1];});
  }]];
 }
 [a addAction:[UIAlertAction actionWithTitle:@"跟随系统设置" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){mangoSessionMode=-1;mangoSessionInterval=0;mangoSessionOptIn=NO;}]];
 [a addAction:[UIAlertAction actionWithTitle:@"复制诊断信息" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){UIPasteboard.generalPasteboard.string=msg;}]];
 [a addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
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
 // Record raw touch coordinates before UIKit consumes or recycles the touch.
 BOOL ended=NO;CGPoint delta=CGPointZero,velocity=CGPointZero;NSUInteger generation=gestureGeneration;
 if(event.type==UIEventTypeTouches){
  NSSet<UITouch *> *touches=event.allTouches;
  if(touches.count>1){mangoGestureAllowed=NO;mangoTrackedTouch=nil;gestureGeneration++;if(active)stop();}
  else for(UITouch *t in touches){
   if(t.phase==UITouchPhaseBegan){
    gestureGeneration++;if(active)stop();lastTouchedScroll=nil;mangoTrackedTouch=nil;mangoGestureAllowed=NO;
    mangoTouchView=nil;mangoTouchPage=nil;mangoTouchWindow=nil;
    if(!t.window||MangoBlockedTouch(t.view))break;
    UIView *page=MangoPageView(t.window);
    if(!page||MangoPanelVisible(page,0))break;
    mangoTouchWindow=t.window;mangoTouchPage=page;mangoTouchView=t.view;
    mangoTrackedTouch=t;mangoTouchOrigin=[t locationInView:t.window];mangoTouchTime=t.timestamp;
    mangoGestureAllowed=YES;mangoGestureStatus=@"已记录当前页面手势";
   }else if(t==mangoTrackedTouch){
    if(t.phase==UITouchPhaseCancelled){mangoGestureAllowed=NO;mangoTrackedTouch=nil;}
    else if(t.phase==UITouchPhaseEnded){
     CGPoint p=[t locationInView:mangoTouchWindow];
     delta=CGPointMake(p.x-mangoTouchOrigin.x,p.y-mangoTouchOrigin.y);
     CFTimeInterval elapsed=t.timestamp-mangoTouchTime;
     CGFloat dt=MAX(.03,elapsed);velocity=CGPointMake(delta.x/dt,delta.y/dt);
     ended=mangoGestureAllowed&&elapsed>=0&&elapsed<5.0;generation=gestureGeneration;
     mangoTrackedTouch=nil;
    }
   }
  }
 }
 %orig;
 if(ended)[driver requestStart:nil translation:delta velocity:velocity generation:generation];
}
%end
%ctor{
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 if(!bid||(!MangoDesktopProcess()&&![NSBundle.mainBundle.bundlePath hasSuffix:@".app"]))return;
 if(!MangoDesktopProcess()){
  driver=[MangoScrollDriver new]; %init;
  [[NSNotificationCenter defaultCenter] addObserver:driver selector:@selector(videoEnd:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:driver selector:@selector(inactive:) name:UIApplicationWillResignActiveNotification object:nil];
 }
 dispatch_async(dispatch_get_main_queue(), ^{
  edge=[MangoEdge new];
  NSTimer *timer=[NSTimer timerWithTimeInterval:.5 repeats:YES block:^(NSTimer *t){[edge refresh];}];
  [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
  for(NSString *name in @[UIApplicationDidBecomeActiveNotification,UIApplicationWillResignActiveNotification,UIWindowDidBecomeKeyNotification,UIWindowDidBecomeVisibleNotification,UISceneDidActivateNotification,UISceneWillDeactivateNotification]){
   [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
    if([n.object isKindOfClass:MangoOverlayWindow.class])return;
    dispatch_async(dispatch_get_main_queue(),^{[edge refresh];});
   }];
  }
  [edge refresh];
 });
}

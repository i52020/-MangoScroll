#pragma once
// Geometry-only synchronization for Mango-owned windows. Never request
// orientation changes on the system or a foreground application's scene.
static NSString *MangoCareFront(void);
static BOOL MangoSwitcherVisible(void);
static BOOL MangoUIExternalSplitPresent(void);
static NSDictionary *MangoReturnRead(NSString *key);
static BOOL MangoReturnWrite(NSString *key,NSDictionary *record);
static NSString *MangoReminderKeyboardScope(void);
static BOOL MangoReminderOwnKeyboard(void);
static char mangoUIOrientationKey,mangoUIExtraInsetsKey,mangoUIPanelWindowKey,mangoUIPanelDiagnosticKey;
static BOOL MangoUIRectOK(CGRect r){
 return !CGRectIsNull(r)&&!CGRectIsInfinite(r)&&!CGRectIsEmpty(r)&&isfinite(r.origin.x)&&isfinite(r.origin.y)&&isfinite(r.size.width)&&isfinite(r.size.height);
}
static BOOL MangoUIOrientationOK(UIInterfaceOrientation o,CGSize s){
 return (UIInterfaceOrientationIsLandscape(o)&&s.width>s.height)||(UIInterfaceOrientationIsPortrait(o)&&s.height>=s.width);
}
static BOOL MangoUIFullDisplay(CGSize size,UIScreen *screen){
 CGSize fixed=screen.fixedCoordinateSpace.bounds.size;
 CGFloat a=MIN(size.width,size.height),b=MAX(size.width,size.height),x=MIN(fixed.width,fixed.height),y=MAX(fixed.width,fixed.height);
 return x>0&&y>0&&a>=x*.94&&a<=x*1.06&&b>=y*.94&&b<=y*1.06;
}
static NSDictionary *MangoUIAppGeometry(UIWindow *w){
 UIWindowScene *scene=w.windowScene;
 if(!w||!scene||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||scene.activationState!=UISceneActivationStateForegroundActive)return nil;
 CGSize size=scene.coordinateSpace.bounds.size;UIInterfaceOrientation orientation=scene.interfaceOrientation;
 if(!MangoUIOrientationOK(orientation,size)||!MangoUIFullDisplay(size,scene.screen)||!MangoUIFullDisplay(w.bounds.size,scene.screen)||(w.bounds.size.width>w.bounds.size.height)!=(size.width>size.height))return nil;
 UIEdgeInsets a=w.safeAreaInsets;
 NSMutableDictionary *record=[@{@"orientation":@(orientation),@"width":@(size.width),@"height":@(size.height),@"safe":@[@(a.top),@(a.left),@(a.bottom),@(a.right)]} mutableCopy];
 CGRect guide=CGRectIntersection(w.keyboardLayoutGuide.layoutFrame,w.bounds);
 CGRect keyboard=CGRectNull;
 if(MangoUIRectOK(guide)&&guide.size.height>MAX(12,a.bottom+8))keyboard=guide;
 if(MangoKeyboardVisibleIn(w)&&mangoKeyboardEndKnown){
  CGRect notified=CGRectIntersection([w convertRect:mangoKeyboardEndFrame fromCoordinateSpace:w.screen.coordinateSpace],w.bounds);
  if(MangoUIRectOK(notified)&&notified.size.height>MAX(12,a.bottom+8))keyboard=MangoUIRectOK(keyboard)?CGRectUnion(keyboard,notified):notified;
 }
 if(MangoUIRectOK(keyboard))record[@"keyboard"]=@[@(keyboard.origin.x),@(keyboard.origin.y),@(keyboard.size.width),@(keyboard.size.height)];
 return record;
}
static NSString *MangoUIFront(void){
 static NSString *cached;static CFTimeInterval readAt;CFTimeInterval now=CACurrentMediaTime();
 if(!cached||now-readAt>=.15){cached=[MangoCareFront() copy];readAt=now;}return cached;
}
static NSDictionary *MangoUIFrontGeometry(UIWindow *w){
 if(!MangoGlobalReminderProcess()||!w.windowScene||MangoSwitcherVisible()||MangoUIExternalSplitPresent())return nil;
 NSString *front=MangoUIFront();
 if(!front.length||[@[@"home",@"locked",@"unknown"] containsObject:front])return nil;
 static NSString *lastBid;static NSDictionary *record;static CFTimeInterval lastRead;
 CFTimeInterval now=CACurrentMediaTime();
 if(![lastBid isEqualToString:front]||now-lastRead>=.25){
  lastBid=[front copy];lastRead=now;record=MangoReturnRead([@"process." stringByAppendingString:front]);
 }
 double age=now-[record[@"at"] doubleValue];NSDictionary *g=record[@"uiGeometry"];
 if(age<0||age>4.5||[record[@"pid"] intValue]<=0||[record[@"state"] integerValue]!=UIApplicationStateActive||![g isKindOfClass:NSDictionary.class])return nil;
 CGSize size=CGSizeMake([g[@"width"] doubleValue],[g[@"height"] doubleValue]);UIInterfaceOrientation o=(UIInterfaceOrientation)[g[@"orientation"] integerValue];
 if(!MangoUIOrientationOK(o,size)||!MangoUIFullDisplay(size,w.windowScene.screen))return nil;
 return g;
}
static CGFloat MangoUIAngle(UIInterfaceOrientation o){
 switch(o){case UIInterfaceOrientationLandscapeLeft:return -M_PI_2;case UIInterfaceOrientationLandscapeRight:return M_PI_2;case UIInterfaceOrientationPortraitUpsideDown:return M_PI;default:return 0;}
}
static UIEdgeInsets MangoUISafeRecord(NSDictionary *g,CGSize size){
 NSArray *a=g[@"safe"];if(![a isKindOfClass:NSArray.class]||a.count!=4)return UIEdgeInsetsZero;
 CGFloat t=[a[0] doubleValue],l=[a[1] doubleValue],b=[a[2] doubleValue],r=[a[3] doubleValue];
 if(!isfinite(t)||!isfinite(l)||!isfinite(b)||!isfinite(r)||MIN(MIN(t,l),MIN(b,r))<0||t+b>size.height*.4||l+r>size.width*.4)return UIEdgeInsetsZero;
 return UIEdgeInsetsMake(t,l,b,r);
}
static UIInterfaceOrientation MangoUIWindowOrientation(UIWindow *w){
 NSDictionary *meta=w?objc_getAssociatedObject(w,&mangoUIOrientationKey):nil;
 NSNumber *o=meta[@"orientation"];return o?(UIInterfaceOrientation)o.integerValue:w.windowScene.interfaceOrientation;
}
static CGRect MangoUIViewport(UIView *v,BOOL avoidKeyboard){
 if(!v)return CGRectZero;
 UIWindow *w=[v isKindOfClass:UIWindow.class]?(UIWindow *)v:v.window;
 CGRect safe=UIEdgeInsetsInsetRect(v.bounds,v.safeAreaInsets);
 NSDictionary *meta=w?objc_getAssociatedObject(w,&mangoUIOrientationKey):nil;
 if(w&&[meta[@"manual"] boolValue]){
  CGRect physical=UIEdgeInsetsInsetRect(w.bounds,MangoUISafeRecord(meta,w.bounds.size));
  CGRect local=v==w?physical:[w convertRect:physical toView:v];
  CGRect overlap=CGRectIntersection(safe,local);if(MangoUIRectOK(overlap))safe=overlap;
 }
 if(!MangoUIRectOK(safe))safe=v.bounds;
 if(avoidKeyboard&&w){
  CGRect guide=CGRectIntersection(v.keyboardLayoutGuide.layoutFrame,safe),obstacle=CGRectNull;
  if(MangoUIRectOK(guide)&&guide.size.height>MAX(12,v.safeAreaInsets.bottom+8))obstacle=guide;
  if(mangoHUDKeyboard&&mangoKeyboardEndKnown){
   CGRect k=[w convertRect:mangoKeyboardEndFrame fromCoordinateSpace:w.screen.coordinateSpace];if(v!=w)k=[w convertRect:k toView:v];k=CGRectIntersection(k,safe);
   if(MangoUIRectOK(k)&&k.size.height>MAX(12,v.safeAreaInsets.bottom+8))obstacle=CGRectIsNull(obstacle)?k:CGRectUnion(obstacle,k);
  }
  NSDictionary *front=MangoUIFrontGeometry(w);
  NSArray *keyboard=front[@"keyboard"];
  if([keyboard isKindOfClass:NSArray.class]&&keyboard.count==4&&[front[@"orientation"] integerValue]==MangoUIWindowOrientation(w)&&fabs([front[@"width"] doubleValue]-w.bounds.size.width)<2&&fabs([front[@"height"] doubleValue]-w.bounds.size.height)<2){
   CGRect oriented=CGRectMake([keyboard[0] doubleValue],[keyboard[1] doubleValue],[keyboard[2] doubleValue],[keyboard[3] doubleValue]);
   if(MangoUIRectOK(oriented)){
    CGRect local=CGRectIntersection(v==w?oriented:[w convertRect:oriented toView:v],safe);
    if(MangoUIRectOK(local)&&local.size.height>MAX(12,v.safeAreaInsets.bottom+8))obstacle=MangoUIRectOK(obstacle)?CGRectUnion(obstacle,local):local;
   }
  }
  if(MangoUIRectOK(obstacle))safe.size.height=MAX(0,CGRectGetMinY(obstacle)-CGRectGetMinY(safe)-20);
 }
 return safe;
}
// Dedicated reminder placement state: a disappearing layout guide or a
// heartbeat without a keyboard sample is not proof of keyboard dismissal.
static NSDictionary *mangoReminderKeyboardLocal;
static BOOL mangoReminderKeyboardHidePending,mangoReminderKeyboardDirty;
static CFTimeInterval mangoReminderKeyboardReadAt;
static NSString *MangoReminderKeyboardKey(NSString *bid){return [@"reminderKeyboard." stringByAppendingString:bid?:@""];}
static CGRect MangoReminderReadRect(NSArray *a){
 if(![a isKindOfClass:NSArray.class]||a.count!=4)return CGRectNull;
 for(id n in a)if(![n isKindOfClass:NSNumber.class])return CGRectNull;
 CGRect r=CGRectMake([a[0] doubleValue],[a[1] doubleValue],[a[2] doubleValue],[a[3] doubleValue]);
 return MangoUIRectOK(r)?r:CGRectNull;
}
static void MangoReminderKeyboardFlush(void){
 if(!mangoReminderKeyboardDirty||!mangoReminderKeyboardLocal||MangoGlobalReminderProcess())return;
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;if(!bid.length)return;
 if(MangoReturnWrite(MangoReminderKeyboardKey(bid),mangoReminderKeyboardLocal)){
  mangoReminderKeyboardDirty=NO;notify_post("com.mango.scroll.global.keyboard.v1");
 }
}
static void MangoReminderKeyboardSet(NSString *state,CGRect fixed,NSString *reason){
 NSMutableDictionary *next=[@{@"pid":@(getpid()),@"state":state,@"at":@(CACurrentMediaTime()),@"reason":reason?:@"未知"} mutableCopy];
 if(MangoUIRectOK(fixed))next[@"fixed"]=@[@(fixed.origin.x),@(fixed.origin.y),@(fixed.size.width),@(fixed.size.height)];
 if(MangoGlobalReminderProcess())next[@"scope"]=MangoCareFront()?:@"";
 BOOL same=[mangoReminderKeyboardLocal[@"state"] isEqual:state]&&((!next[@"fixed"]&&!mangoReminderKeyboardLocal[@"fixed"])||[next[@"fixed"] isEqual:mangoReminderKeyboardLocal[@"fixed"]])&&(!MangoGlobalReminderProcess()||[next[@"scope"] isEqual:mangoReminderKeyboardLocal[@"scope"]]);
 if(!same){
  mangoReminderKeyboardLocal=[next copy];mangoReminderKeyboardDirty=!MangoGlobalReminderProcess();
  mangoReminderKeyboardReadAt=0;MangoDiagEvent(@"提醒键盘状态",[NSString stringWithFormat:@"%@ · %@ · fixed=%@",state,reason,NSStringFromCGRect(fixed)]);
 }
 MangoReminderKeyboardFlush();
}
static CGRect MangoReminderFixedFrame(UIWindow *w,CGRect screenFrame){
 if(!w||!MangoUIRectOK(screenFrame))return CGRectNull;
 UIScreen *screen=w.screen;
 CGRect fixed=[screen.fixedCoordinateSpace convertRect:screenFrame fromCoordinateSpace:screen.coordinateSpace];
 CGRect visible=CGRectIntersection(fixed,screen.fixedCoordinateSpace.bounds);
 if(!MangoUIRectOK(visible))return CGRectNull;
 CGRect local=[w convertRect:visible fromCoordinateSpace:screen.fixedCoordinateSpace];
 if(!MangoUIRectOK(local)||local.size.height<=MAX(12,w.safeAreaInsets.bottom+8))return CGRectNull;
 return visible;
}
static void MangoReminderKeyboardEvent(NSNotification *note,UIWindow *w){
 NSString *name=note.name;
 if([name isEqual:UIKeyboardWillHideNotification]){mangoReminderKeyboardHidePending=YES;return;}
 if([name isEqual:UIKeyboardDidHideNotification]){
  mangoReminderKeyboardHidePending=NO;MangoReminderKeyboardSet(@"hidden",CGRectNull,@"DidHide");return;
 }
 BOOL willShow=[name isEqual:UIKeyboardWillShowNotification],didShow=[name isEqual:UIKeyboardDidShowNotification],didFrame=[name isEqual:UIKeyboardDidChangeFrameNotification];
 if(willShow||didShow)mangoReminderKeyboardHidePending=NO;
 if(mangoReminderKeyboardHidePending)return;
 if(!MangoGlobalReminderProcess()&&UIApplication.sharedApplication.applicationState==UIApplicationStateBackground)return;
 NSValue *end=note.userInfo[UIKeyboardFrameEndUserInfoKey];if(!end||!w)return;
 CGRect fixed=MangoReminderFixedFrame(w,end.CGRectValue);
 if(MangoUIRectOK(fixed)){
  MangoReminderKeyboardSet(@"visible",fixed,didFrame?@"DidChangeFrame":didShow?@"DidShow":willShow?@"WillShow":@"WillChangeFrame");
 }else if(didFrame&&MangoUIRectOK(end.CGRectValue)){
  CGRect physical=[w.screen.fixedCoordinateSpace convertRect:end.CGRectValue fromCoordinateSpace:w.screen.coordinateSpace];
  CGRect overlap=CGRectIntersection(physical,w.screen.fixedCoordinateSpace.bounds);
  if(CGRectIsNull(overlap)||CGRectIsEmpty(overlap))MangoReminderKeyboardSet(@"hidden",CGRectNull,@"DidChangeFrame offscreen");
 }
}
static void MangoReminderKeyboardBootstrap(UIWindow *w){
 if(MangoGlobalReminderProcess())return;
 if(w&&UIApplication.sharedApplication.applicationState!=UIApplicationStateBackground&&!mangoReminderKeyboardHidePending){
  NSString *state=mangoReminderKeyboardLocal[@"state"];
  if(!state.length||[state isEqual:@"inactive"]){
   CGRect guide=CGRectIntersection(w.keyboardLayoutGuide.layoutFrame,w.bounds);
   if(MangoUIRectOK(guide)&&guide.size.height>MAX(12,w.safeAreaInsets.bottom+8)){
    CGRect fixed=CGRectIntersection([w convertRect:guide toCoordinateSpace:w.screen.fixedCoordinateSpace],w.screen.fixedCoordinateSpace.bounds);
    if(MangoUIRectOK(fixed))MangoReminderKeyboardSet(@"visible",fixed,@"首次实际键盘布局");
   }
  }
 }
 MangoReminderKeyboardFlush();
}
static NSDictionary *MangoReminderKeyboardState(void){
 if(!MangoGlobalReminderProcess())return mangoReminderKeyboardLocal;
 if(MangoReminderOwnKeyboard()&&mangoReminderKeyboardLocal)return mangoReminderKeyboardLocal;
 static NSString *scope;static NSDictionary *confirmed;static NSNumber *confirmedPID;
 CFTimeInterval now=CACurrentMediaTime();
 if(!mangoReminderKeyboardReadAt||now-mangoReminderKeyboardReadAt>=.12){
  mangoReminderKeyboardReadAt=now;NSString *next=MangoReminderKeyboardScope();
  if(![scope isEqual:next]){scope=[next copy];confirmed=nil;confirmedPID=nil;}
  if(scope.length){
   NSDictionary *presence=MangoReturnRead([@"process." stringByAppendingString:scope]),*record=MangoReturnRead(MangoReminderKeyboardKey(scope));
   NSNumber *pid=presence[@"pid"];double age=now-[presence[@"at"] doubleValue];
   BOOL fresh=pid.intValue>0&&presence[@"state"]&&age>=0&&age<5&&[presence[@"state"] integerValue]!=UIApplicationStateBackground;
   if(pid&&confirmedPID&&![pid isEqual:confirmedPID]){confirmed=nil;confirmedPID=nil;}
   if([presence[@"state"] integerValue]==UIApplicationStateBackground&&[pid isEqual:confirmedPID]){confirmed=nil;confirmedPID=nil;}
   if(fresh&&[record[@"pid"] isEqual:pid]&&record[@"at"]&&[record[@"at"] doubleValue]<=now){
    NSString *state=record[@"state"];
    if([state isEqual:@"inactive"]){confirmed=nil;confirmedPID=nil;}
    else if([state isEqual:@"hidden"]||([state isEqual:@"visible"]&&MangoUIRectOK(MangoReminderReadRect(record[@"fixed"])))){
     if(!confirmed||[record[@"at"] doubleValue]>=[confirmed[@"at"] doubleValue]){
      if(![confirmed isEqualToDictionary:record])MangoDiagEvent(@"提醒键盘定位",[NSString stringWithFormat:@"来源=%@ · pid=%@ · %@ · %@",scope,pid,state,record[@"reason"]?:@""]);
      confirmed=record;confirmedPID=pid;
     }
    }
   }
   // Read failures and heartbeat expiry alone never clear a confirmed state.
  }
 }
 if(confirmed)return confirmed;
 if([mangoReminderKeyboardLocal[@"scope"] isEqual:MangoUIFront()])return mangoReminderKeyboardLocal;
 return nil;
}
static CGRect MangoUIReminderViewport(UIView *v){
 CGRect safe=MangoUIViewport(v,NO);if(!v)return safe;
 UIWindow *w=[v isKindOfClass:UIWindow.class]?(UIWindow *)v:v.window;if(!w)return safe;
 NSDictionary *state=MangoReminderKeyboardState();NSString *kind=state[@"state"];
 if([kind isEqual:@"hidden"])return safe;
 if([kind isEqual:@"visible"]){
  CGRect fixed=MangoReminderReadRect(state[@"fixed"]);
  if(MangoUIRectOK(fixed)){
   CGRect local=[w convertRect:fixed fromCoordinateSpace:w.screen.fixedCoordinateSpace];if(v!=w)local=[w convertRect:local toView:v];
   CGRect obstacle=CGRectIntersection(safe,local);
   if(MangoUIRectOK(obstacle))safe.size.height=MAX(0,CGRectGetMinY(obstacle)-CGRectGetMinY(safe)-20);
   return safe;
  }
 }
 return MangoUIViewport(v,YES); // Unconfirmed producer: native geometry only.
}
static BOOL MangoReminderVerticalReflow(CGRect old,CGRect next){
 return MangoUIRectOK(old)&&MangoUIRectOK(next)&&fabs(old.size.width-next.size.width)<1&&fabs(old.origin.x-next.origin.x)<1&&fabs(old.origin.y-next.origin.y)<1&&fabs(old.size.height-next.size.height)>1;
}
// Panels use one authoritative rectangle in their own view coordinates.
// The rotated native safeAreaInsets can still describe SpringBoard portrait.
// Do not intersect that stale portrait rectangle with verified landscape insets.
static CGRect MangoUIPanelViewport(UIView *v,BOOL avoidKeyboard){
 if(!v)return CGRectZero;
 UIWindow *w=v.window;
 CGRect full=MangoUIViewport(v,NO);
 NSDictionary *meta=w?objc_getAssociatedObject(w,&mangoUIOrientationKey):nil;
 if(w&&[objc_getAssociatedObject(w,&mangoUIPanelWindowKey) boolValue]&&[meta[@"manual"] boolValue]){
  CGRect physical=UIEdgeInsetsInsetRect(w.bounds,MangoUISafeRecord(meta,w.bounds.size));
  CGRect local=CGRectIntersection(v.bounds,[w convertRect:physical toView:v]);
  if(MangoUIRectOK(local))full=local;
 }
 if(!avoidKeyboard||!w||!MangoUIRectOK(full))return full;
 CGRect original=MangoUIViewport(v,NO),avoid=MangoUIReminderViewport(v);
 // Reuse the existing keyboard decision, not a second visibility heuristic.
 if(avoid.size.height<original.size.height-1){
  CGFloat bottom=CGRectGetMaxY(avoid);
  full.size.height=MAX(0,MIN(CGRectGetMaxY(full),bottom)-CGRectGetMinY(full));
 }
 return full;
}
static void MangoUIPanelLayoutLog(UIViewController *vc,CGRect safe,UIView *card,UIScrollView *scroll){
 if(!vc.view.window||![objc_getAssociatedObject(vc.view.window,&mangoUIPanelWindowKey) boolValue]||!MangoUIRectOK(safe))return;
 NSString *state=[NSString stringWithFormat:@"orientation=%ld · root=%@ · safe=%@ · card=%@ · scroll=%@ · content=%@",(long)MangoUIWindowOrientation(vc.view.window),NSStringFromCGRect(vc.view.bounds),NSStringFromCGRect(safe),NSStringFromCGRect(card.frame),NSStringFromCGRect(scroll.bounds),NSStringFromCGSize(scroll.contentSize)];
 if(![objc_getAssociatedObject(vc,&mangoUIPanelDiagnosticKey) isEqual:state]){
  objc_setAssociatedObject(vc,&mangoUIPanelDiagnosticKey,state,OBJC_ASSOCIATION_COPY_NONATOMIC);
  MangoDiagEvent(@"面板实际布局",[NSString stringWithFormat:@"%@#%@ · %@",NSStringFromClass(vc.class),MangoDiagID(vc),state]);
 }
}
static CGFloat MangoUIPanelWidth(CGRect safe,CGFloat wideLimit){
 return MAX(1,MIN(safe.size.width>safe.size.height*1.2?wideLimit:350,safe.size.width-24));
}
@interface MangoUIHostController : UIViewController
@end
@implementation MangoUIHostController
- (UIInterfaceOrientationMask)supportedInterfaceOrientations{return UIInterfaceOrientationMaskAllButUpsideDown;}
@end
static void MangoUIRootInsets(UIViewController *root,UIWindow *w,BOOL manual,UIEdgeInsets required){
 for(UIViewController *vc=root;vc;vc=vc.presentedViewController){
  if(![vc isKindOfClass:MangoUIHostController.class]||!vc.isViewLoaded)continue;
  NSValue *previous=objc_getAssociatedObject(vc,&mangoUIExtraInsetsKey);
  UIEdgeInsets added=previous?previous.UIEdgeInsetsValue:UIEdgeInsetsZero;
  UIEdgeInsets current=vc.additionalSafeAreaInsets,base=UIEdgeInsetsMake(current.top-added.top,current.left-added.left,current.bottom-added.bottom,current.right-added.right);
  UIEdgeInsets next=UIEdgeInsetsZero;
  if(manual&&vc.view.window==w){
   UIEdgeInsets actual=vc.view.safeAreaInsets;
   next=UIEdgeInsetsMake(MIN(required.top,MAX(0,required.top-actual.top+added.top)),MIN(required.left,MAX(0,required.left-actual.left+added.left)),MIN(required.bottom,MAX(0,required.bottom-actual.bottom+added.bottom)),MIN(required.right,MAX(0,required.right-actual.right+added.right)));
  }
  if(!UIEdgeInsetsEqualToEdgeInsets(next,added)){
   vc.additionalSafeAreaInsets=UIEdgeInsetsMake(base.top+next.top,base.left+next.left,base.bottom+next.bottom,base.right+next.right);
   objc_setAssociatedObject(vc,&mangoUIExtraInsetsKey,[NSValue valueWithUIEdgeInsets:next],OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  }
 }
}
// Only reconcile already-owned full-screen panel views. UIKit owns the
// presentation container itself and all native picker/share controllers.
static void MangoUIPanelReconcile(UIWindow *w){
 if(!w||![objc_getAssociatedObject(w,&mangoUIPanelWindowKey) boolValue]||!MangoUIRectOK(w.bounds))return;
 for(UIViewController *vc=w.rootViewController;vc;vc=vc.presentedViewController){
  if(![vc isKindOfClass:MangoUIHostController.class]||vc.isBeingDismissed)break;
  UIView *v=vc.viewIfLoaded;if(!v||v.window!=w||!v.superview)continue;
  BOOL root=vc==w.rootViewController&&v.superview==w;
  BOOL sheet=vc!=w.rootViewController&&!vc.isBeingPresented&&vc.modalPresentationStyle==UIModalPresentationOverFullScreen&&v.superview==vc.presentationController.containerView;
  if(!root&&!sheet)continue;
  CGRect desired=root?w.bounds:[w convertRect:w.bounds toView:v.superview];
  if(MangoUIRectOK(desired)&&!CGRectEqualToRect(v.frame,desired)){
   [UIView performWithoutAnimation:^{v.frame=desired;[v setNeedsLayout];}];
  }
 }
}
static void MangoUIWindowSync(UIWindow *w){
 if(!w||!w.windowScene||!NSThread.isMainThread)return;
 UIWindowScene *scene=w.windowScene;CGRect frame=scene.coordinateSpace.bounds;
 if(!MangoUIRectOK(frame))return;
 UIInterfaceOrientation native=scene.interfaceOrientation;
 NSDictionary *prior=objc_getAssociatedObject(w,&mangoUIOrientationKey);
 if(!MangoUIOrientationOK(native,frame.size))return;
 NSDictionary *front=MangoUIFrontGeometry(w);
 UIInterfaceOrientation target=front?(UIInterfaceOrientation)[front[@"orientation"] integerValue]:native;
 BOOL manual=front&&target!=native;
 // Do not rotate a system picker, share sheet, or other unowned controller.
 for(UIViewController *vc=w.rootViewController;vc;vc=vc.presentedViewController)if(![vc isKindOfClass:MangoUIHostController.class]){manual=NO;target=native;break;}
 CGSize size=frame.size;
 if(manual&&UIInterfaceOrientationIsLandscape(native)!=UIInterfaceOrientationIsLandscape(target))size=CGSizeMake(size.height,size.width);
 CGAffineTransform rotation=manual?CGAffineTransformMakeRotation(MangoUIAngle(target)-MangoUIAngle(native)):CGAffineTransformIdentity;
 CGRect bounds=(CGRect){CGPointZero,size};CGPoint center=CGPointMake(CGRectGetMidX(frame),CGRectGetMidY(frame));
 UIEdgeInsets a=manual?MangoUISafeRecord(front,size):UIEdgeInsetsZero;
 NSDictionary *meta=@{@"orientation":@(target),@"native":@(native),@"manual":@(manual),@"width":@(size.width),@"height":@(size.height),@"safe":@[@(a.top),@(a.left),@(a.bottom),@(a.right)]};
 BOOL geometry=manual?(!CGRectEqualToRect(w.bounds,bounds)||!CGPointEqualToPoint(w.center,center)||!CGAffineTransformEqualToTransform(w.transform,rotation)):([prior[@"manual"] boolValue]||!CGRectEqualToRect(w.frame,frame));
 BOOL changed=geometry||![prior isEqualToDictionary:meta];
 if(changed)objc_setAssociatedObject(w,&mangoUIOrientationKey,meta,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
 if(geometry)[UIView performWithoutAnimation:^{
  if(manual){w.transform=rotation;w.bounds=bounds;w.center=center;}
  else{if([prior[@"manual"] boolValue])w.transform=CGAffineTransformIdentity;w.frame=frame;}
  UIView *view=w.rootViewController.viewIfLoaded;
  if(view&&view.superview==w&&!CGRectEqualToRect(view.frame,w.bounds))view.frame=w.bounds;
  [w setNeedsLayout];[view setNeedsLayout];[w layoutIfNeeded];
 }];
 MangoUIRootInsets(w.rootViewController,w,manual,a);
 MangoUIPanelReconcile(w);
 if(changed){
  for(UIViewController *vc=w.rootViewController;vc;vc=vc.presentedViewController)[vc.viewIfLoaded setNeedsLayout];
  UIView *badge=[w viewWithTag:924021];if(badge&&badge.superview==w){CGRect safe=MangoUIViewport(w,YES);if(MangoUIRectOK(safe)){CGFloat width=MIN(190,MAX(1,safe.size.width-20));badge.bounds=CGRectMake(0,0,width,34);badge.center=CGPointMake(CGRectGetMidX(safe),CGRectGetMidY(safe));}}
  MangoDiagEvent(@"横竖屏布局",[NSString stringWithFormat:@"%@#%@ · native=%ld · target=%ld · fallback=%d · scene=%@ · bounds=%@ · root=%@ · safe=%@",NSStringFromClass(w.class),MangoDiagID(w),(long)native,(long)target,manual,NSStringFromCGRect(frame),NSStringFromCGRect(w.bounds),NSStringFromCGRect(w.rootViewController.viewIfLoaded.bounds),NSStringFromCGRect(MangoUIViewport(w,NO))]);
 }
}

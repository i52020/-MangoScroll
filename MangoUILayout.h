#pragma once
// Geometry-only synchronization for Mango-owned windows. Never request
// orientation changes on the system or a foreground application's scene.
static NSString *MangoCareFront(void);
static BOOL MangoSwitcherVisible(void);
static BOOL MangoUIExternalSplitPresent(void);
static NSDictionary *MangoReturnRead(NSString *key);
static char mangoUIOrientationKey,mangoUIExtraInsetsKey;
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
 if(changed){
  for(UIViewController *vc=w.rootViewController;vc;vc=vc.presentedViewController)[vc.viewIfLoaded setNeedsLayout];
  UIView *badge=[w viewWithTag:924021];if(badge&&badge.superview==w){CGRect safe=MangoUIViewport(w,YES);if(MangoUIRectOK(safe)){CGFloat width=MIN(190,MAX(1,safe.size.width-20));badge.bounds=CGRectMake(0,0,width,34);badge.center=CGPointMake(CGRectGetMidX(safe),CGRectGetMidY(safe));}}
  MangoDiagEvent(@"横竖屏布局",[NSString stringWithFormat:@"%@#%@ · native=%ld · target=%ld · fallback=%d · scene=%@ · bounds=%@ · root=%@ · safe=%@",NSStringFromClass(w.class),MangoDiagID(w),(long)native,(long)target,manual,NSStringFromCGRect(frame),NSStringFromCGRect(w.bounds),NSStringFromCGRect(w.rootViewController.viewIfLoaded.bounds),NSStringFromCGRect(MangoUIViewport(w,NO))]);
 }
}

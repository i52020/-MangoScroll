#pragma once
// Passive registration capture shared with the disabled historical share adapter.
// Only an actual single-tap registration can be used. Unknown callbacks are
// eligible after a real, uniquely observed dismissal in the same page context.
// No synthetic events, recognizer state mutation, or coordinate-based actions.
@interface MangoBackTapRecord : NSObject
@property(nonatomic,weak) UIWindow *window;
@property(nonatomic,weak) UIView *overlay;
@property(nonatomic,weak) UIViewController *root;
@property(nonatomic,weak) UINavigationController *nav;
@property(nonatomic,weak) UIViewController *top;
@property(nonatomic,assign) BOOL hadNav;
@property(nonatomic,assign) BOOL hadTop;
@property(nonatomic,assign) NSUInteger depth;
@property(nonatomic,copy) NSString *context;
@property(nonatomic,copy) NSArray<UIGestureRecognizer *> *gestures;
@property(nonatomic,copy) NSArray<NSString *> *signatures;
@property(nonatomic,strong) NSMutableIndexSet *fired;
@property(nonatomic,assign) CGPoint start;
@property(nonatomic,assign) CFTimeInterval began;
@property(nonatomic,assign) BOOL ending;
@end
@implementation MangoBackTapRecord
@end
static MangoBackTapRecord *mangoBackTapSample,*mangoBackTapPending;
static __weak UITouch *mangoBackTapTouch;
static NSString *mangoBackTapUsed;
static NSString *mangoBackTapDiagnostic=@"尚未捕获遮罩关闭手势";
static NSString *const MangoBackTapMemoryKey=@"MangoBackTapMemoryV1";

static BOOL MangoBackTapSafeName(NSString *name){
 NSString *n=name.lowercaseString;if(!n.length)return NO;
 for(NSString *bad in @[@"share",@"send",@"purchase",@"pay",@"buy",@"order",@"delete",@"logout",@"login",@"like",@"follow",@"report",@"download",@"play",@"pause",@"track",@"analytics",@"commentbutton"])if([n containsString:bad])return NO;
 return YES;
}
static BOOL MangoBackTapExplicit(NSString *name){
 if(!MangoBackTapSafeName(name))return NO;
 NSString *n=[name.lowercaseString stringByReplacingOccurrencesOfString:@":" withString:@""];
 return [@[@"closecommentpanel",@"dismisscommentpanel",@"hidecommentpanel",@"closecomments",@"dismisscomments",@"closedrawer",@"dismissdrawer",@"hidedrawer",@"closesidebar",@"dismisssidebar",@"hidesidebar",@"closeoverlay",@"dismissoverlay",@"closepanel",@"dismisspanel",@"hidepanel",@"closepreview",@"dismisspreview",@"closepopup",@"dismisspopup",@"closemask",@"dismissmask",@"masktapped",@"didtapmask",@"onmasktap",@"dimmingviewtapped",@"didtapdimmingview",@"backgroundtapped",@"didtapbackground",@"didtapoutside"] containsObject:n];
}
static BOOL MangoBackTapMask(NSString *name){
 NSString *n=name.lowercaseString;
 for(NSString *part in @[@"mask",@"dimming",@"dimview",@"backdrop",@"background",@"blank",@"outside",@"scrim"])if([n containsString:part])return YES;
 return NO;
}
static NSString *MangoBackTapContext(UIWindow *w,UIViewController *leaf,UIView *overlay){
 if(!w||!leaf||!overlay)return nil;
 NSString *owner=nil;
 for(UIViewController *p=leaf;p;p=p.parentViewController){
  UIView *v=p.viewIfLoaded;if(!v||MangoBackStructuralShell(v,w,leaf,nil))continue;
  if(MangoBackOverlayName(NSStringFromClass(p.class))&&(v==overlay||[overlay isDescendantOfView:v]||[v isDescendantOfView:overlay])){owner=NSStringFromClass(p.class);break;}
 }
 if(!owner&&MangoBackOverlayName(NSStringFromClass(overlay.class)))owner=NSStringFromClass(overlay.class);
 if(!owner.length)return nil;
 return [NSString stringWithFormat:@"%@|%@|%@|%@|%@|%@",[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"",[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"]?:@"",NSStringFromClass(w.class),NSStringFromClass(w.rootViewController.class),owner,NSStringFromClass(overlay.class)];
}
static BOOL MangoBackTapSingle(UIGestureRecognizer *g){
 if(![g isKindOfClass:UITapGestureRecognizer.class]||!g.enabled||!g.view)return NO;
 UITapGestureRecognizer *tap=(UITapGestureRecognizer *)g;
 return tap.numberOfTapsRequired==1&&tap.numberOfTouchesRequired==1;
}
static MangoShareTapBinding *MangoBackTapBinding(UIGestureRecognizer *g){
 if(!MangoBackTapSingle(g))return nil;
 MangoShareTapBinding *only=nil;
 for(MangoShareTapBinding *b in [MangoShareTapBindings(g,NO) copy])if(b.target&&b.action){if(only)return nil;only=b;}
 if(!only||!MangoBackTapSafeName(NSStringFromSelector(only.action))||!MangoShareTapSignature(only.target,only.action))return nil;
 return only;
}
static NSString *MangoBackTapSignature(MangoShareTapBinding *b){
 UIGestureRecognizer *g=b.gesture;id target=b.target;UIView *v=g.view;
 if(!v||!target||!b.action||!MangoShareTapSignature(target,b.action))return nil;
 NSMutableArray<NSString *> *path=[NSMutableArray new];
 for(UIView *p=v;p&&path.count<6;p=p.superview)[path addObject:NSStringFromClass(p.class)];
 return [NSString stringWithFormat:@"%@|%@|%@|%@",NSStringFromClass(g.class),NSStringFromClass([target class]),NSStringFromSelector(b.action),[path componentsJoinedByString:@"/"]];
}
static BOOL MangoBackTapViewOK(UIView *v,UIWindow *w){
 if(!v||v.window!=w||!MangoBackVisibleView(v,w))return NO;
 for(UIView *p=v;p&&p!=w;p=p.superview)if(!p.userInteractionEnabled||p.hidden||p.alpha<.05||[p isKindOfClass:UIControl.class]||[p isKindOfClass:UITextField.class]||[p isKindOfClass:UITextView.class])return NO;
 return YES;
}
static BOOL MangoBackTapRelated(MangoShareTapBinding *b,UIView *overlay,UIViewController *leaf,UIWindow *w){
 id target=b.target;UIView *v=b.gesture.view;BOOL owner=NO,mask=NO;
 for(UIViewController *p=leaf;p;p=p.parentViewController)if(target==p&&!MangoBackStructuralShell(p.viewIfLoaded,w,leaf,nil)){owner=YES;break;}
 if([target isKindOfClass:UIView.class]){UIView *tv=(UIView *)target;owner=owner||(tv.window==w&&(tv==overlay||[tv isDescendantOfView:overlay]||MangoBackTapMask(NSStringFromClass(tv.class))));}
 for(UIView *p=v;p&&p!=w;p=p.superview)if(MangoBackTapMask(NSStringFromClass(p.class))){mask=YES;break;}
 NSString *name=NSStringFromSelector(b.action).lowercaseString;
 BOOL background=[name containsString:@"tap"]||[name containsString:@"background"]||[name containsString:@"mask"]||[name containsString:@"outside"];
 return owner&&(!background||mask);
}
// Some backdrop views are UIControls rather than gestures. Inspect only an
// actual, unique touch-up registration with explicit dismissal semantics.
static NSString *MangoBackTapMaskControl(UIControl *c,UIWindow *w,UIView *overlay,UIViewController *leaf){
 if(!c.enabled||!c.userInteractionEnabled||!MangoBackVisibleView(c,w)||!(c.allControlEvents&UIControlEventTouchUpInside))return nil;
 for(UIView *p=c.superview;p&&p!=w;p=p.superview)if(p.hidden||p.alpha<.05||!p.userInteractionEnabled||[p isKindOfClass:UIControl.class]||[p isKindOfClass:UITextField.class]||[p isKindOfClass:UITextView.class])return nil;
 BOOL mask=NO;
 for(UIView *p=c;p&&p!=w;p=p.superview)if(MangoBackTapMask(NSStringFromClass(p.class))){mask=YES;break;}
 if(!mask&&c!=overlay&&![c isDescendantOfView:overlay])return nil;
 NSSet *targets=c.allTargets;if(targets.count!=1)return nil;id target=targets.anyObject;
 if(!target||target==NSNull.null)return nil;
 NSArray<NSString *> *actions=[c actionsForTarget:target forControlEvent:UIControlEventTouchUpInside];if(actions.count!=1)return nil;
 NSString *action=actions.firstObject;if(!MangoBackTapExplicit(action)||!MangoShareTapSignature(target,NSSelectorFromString(action)))return nil;
 BOOL related=NO;
 for(UIViewController *p=leaf;p;p=p.parentViewController)if(target==p&&!MangoBackStructuralShell(p.viewIfLoaded,w,leaf,nil)){related=YES;break;}
 if([target isKindOfClass:UIView.class]){UIView *v=(UIView *)target;related=related||(v.window==w&&(v==overlay||[v isDescendantOfView:overlay]||MangoBackTapMask(NSStringFromClass(v.class))));}
 if(!related||!MangoBackHit(c,w,[c convertRect:c.bounds toView:w]))return nil;
 NSMutableArray<NSString *> *path=[NSMutableArray new];for(UIView *p=c;p&&path.count<6;p=p.superview)[path addObject:NSStringFromClass(p.class)];
 return [NSString stringWithFormat:@"UIControl|%@|%@|%@",NSStringFromClass([target class]),action,[path componentsJoinedByString:@"/"]];
}
static NSMutableDictionary *MangoBackTapMemory(void){
 id old=[NSUserDefaults.standardUserDefaults objectForKey:MangoBackTapMemoryKey];return [old isKindOfClass:NSDictionary.class]?[old mutableCopy]:[NSMutableDictionary new];
}
static void MangoBackTapSave(NSString *key,NSString *signature){
 if(!key.length||!signature.length)return;
 NSMutableDictionary *memory=MangoBackTapMemory();if(memory.count>=128&&!memory[key])[memory removeAllObjects];memory[key]=signature;
 [NSUserDefaults.standardUserDefaults setObject:memory forKey:MangoBackTapMemoryKey];
}
static void MangoBackTapInvalidate(NSString *key,NSString *signature){
 if(!key.length||!signature.length)return;
 NSMutableDictionary *memory=MangoBackTapMemory();if([memory[key] isEqual:signature]){[memory removeObjectForKey:key];[NSUserDefaults.standardUserDefaults setObject:memory forKey:MangoBackTapMemoryKey];}
}
static MangoBackTapRecord *MangoBackTapSnapshot(UIWindow *w,UIViewController *leaf,UIView *overlay,UINavigationController *nav){
 NSString *context=MangoBackTapContext(w,leaf,overlay);if(!context.length)return nil;
 MangoBackTapRecord *sample=[MangoBackTapRecord new];sample.window=w;sample.overlay=overlay;sample.root=w.rootViewController;sample.nav=nav;sample.top=nav.topViewController;sample.hadNav=nav!=nil;sample.hadTop=nav.topViewController!=nil;sample.depth=nav.viewControllers.count;sample.context=context;sample.began=CACurrentMediaTime();return sample;
}
static BOOL MangoBackTapDismissed(MangoBackTapRecord *sample){
 UIWindow *w=sample.window;
 if(!w||!MangoReturnWindow(w)||!sample.root||w.rootViewController!=sample.root||MangoBackKeyboardVisible(w))return NO;
 UIViewController *modal=nil;UINavigationController *nav=nil;UIViewController *leaf=MangoBackLeaf(w,&modal,&nav);
 if(!leaf||modal||nav.transitionCoordinator||MangoBackOverlay(w,leaf,modal))return NO;
 if(sample.hadNav&&(!sample.nav||sample.nav.viewControllers.count!=sample.depth||(sample.hadTop&&!sample.top)||sample.nav.topViewController!=sample.top))return NO;
 UIView *old=sample.overlay;return !old||!MangoBackVisibleView(old,w)||!MangoBackOverlayHit(old,w,[old convertRect:old.bounds toView:w]);
}
@interface MangoBackTapObserver : NSObject
- (void)observedTap:(UITapGestureRecognizer *)gesture;
@end
@implementation MangoBackTapObserver
- (void)observedTap:(UITapGestureRecognizer *)gesture{
 MangoBackTapRecord *sample=mangoBackTapSample;if(!sample||gesture.state!=UIGestureRecognizerStateRecognized)return;
 NSUInteger i=[sample.gestures indexOfObjectIdenticalTo:gesture];if(i!=NSNotFound)[sample.fired addIndex:i];
}
@end
static MangoBackTapObserver *MangoBackTapObserverInstance(void){
 static MangoBackTapObserver *observer;static dispatch_once_t once;dispatch_once(&once,^{observer=[MangoBackTapObserver new];});return observer;
}
static void MangoBackTapDetach(MangoBackTapRecord *sample){
 if(!sample)return;
 for(UIGestureRecognizer *g in sample.gestures)[g removeTarget:MangoBackTapObserverInstance() action:@selector(observedTap:)];
 if(mangoBackTapSample==sample)mangoBackTapSample=nil;
}
static void MangoBackTapFinish(MangoBackTapRecord *sample){
 if(!sample||sample.ending)return;sample.ending=YES;mangoBackTapTouch=nil;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.85*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
  if(mangoBackTapSample!=sample)return;
  BOOL closed=MangoBackTapDismissed(sample);MangoBackTapDetach(sample);
  if(!closed)return;
  NSUInteger i=sample.fired.firstIndex;
  if(sample.fired.count!=1||i>=sample.signatures.count||!sample.signatures[i].length){
   mangoBackTapDiagnostic=[NSString stringWithFormat:@"手动关闭已确认 · 实际回调=%lu · 注册候选=%lu · 无唯一验证接口",(unsigned long)sample.fired.count,(unsigned long)sample.gestures.count];MangoDiagEvent(@"遮罩返回",mangoBackTapDiagnostic);return;
  }
  NSString *signature=sample.signatures[i];MangoBackTapSave(sample.context,signature);
  mangoBackTapDiagnostic=[NSString stringWithFormat:@"手动关闭已验证 · %@",signature];MangoDiagEvent(@"遮罩返回",mangoBackTapDiagnostic);
 });
}
static void MangoBackTapObserve(UIEvent *event){
 if(!NSThread.isMainThread||event.type!=UIEventTypeTouches)return;
 if(event.allTouches.count!=1){MangoBackTapDetach(mangoBackTapSample);return;}
 UITouch *t=event.allTouches.anyObject;
 if(t.phase==UITouchPhaseBegan){
  if(t==mangoBackTapTouch)return;
  UIWindow *w=t.window;UIView *hit=t.view;if(!w||!hit)return;
  mangoBackTapTouch=t;MangoBackTapDetach(mangoBackTapSample);
  if(!MangoReturnWindow(w)||MangoBackKeyboardVisible(w)||MangoEditingSurface(hit)||!MangoBackTapViewOK(hit,w))return;
  UIViewController *modal=nil;UINavigationController *nav=nil;UIViewController *leaf=MangoBackLeaf(w,&modal,&nav);
  if(!leaf||modal||nav.transitionCoordinator)return;
  BOOL hint=NO;
  for(UIViewController *p=leaf;p;p=p.parentViewController)if(MangoBackOverlayName(NSStringFromClass(p.class))&&!MangoBackStructuralShell(p.viewIfLoaded,w,leaf,nil)){hint=YES;break;}
  if(!hint)for(UIView *p=hit;p&&p!=w;p=p.superview)if(MangoBackOverlayName(NSStringFromClass(p.class))||MangoBackTapMask(NSStringFromClass(p.class))){hint=YES;break;}
  if(!hint)return;
  UIView *overlay=MangoBackOverlay(w,leaf,nil);if(!overlay||MangoBackActualEditor(leaf,nil,overlay))return;
  MangoBackTapRecord *sample=MangoBackTapSnapshot(w,leaf,overlay,nav);if(!sample)return;
  NSMutableOrderedSet<UIGestureRecognizer *> *set=[NSMutableOrderedSet orderedSet];
  for(UIGestureRecognizer *g in t.gestureRecognizers)if(MangoBackTapSingle(g))[set addObject:g];
  for(UIView *p=hit;p;p=p.superview){for(UIGestureRecognizer *g in p.gestureRecognizers)if(MangoBackTapSingle(g))[set addObject:g];if(p==w)break;}
  if(!set.count||set.count>16)return;
  NSMutableArray<NSString *> *signatures=[NSMutableArray new];
  for(UIGestureRecognizer *g in set){MangoShareTapBinding *b=MangoBackTapBinding(g);NSString *sig=MangoBackTapViewOK(g.view,w)&&b?MangoBackTapSignature(b):nil;[signatures addObject:sig?:@""];}
  sample.gestures=set.array;sample.signatures=[signatures copy];sample.fired=[NSMutableIndexSet indexSet];sample.start=[t locationInView:w];mangoBackTapSample=sample;
  for(UIGestureRecognizer *g in sample.gestures)[g addTarget:MangoBackTapObserverInstance() action:@selector(observedTap:)];
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(2.0*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(mangoBackTapSample==sample&&!sample.ending)MangoBackTapDetach(sample);});
 }else if(t==mangoBackTapTouch&&mangoBackTapSample){
  MangoBackTapRecord *sample=mangoBackTapSample;
  if(t.phase==UITouchPhaseCancelled){mangoBackTapTouch=nil;MangoBackTapDetach(sample);return;}
  CGPoint point=[t locationInView:sample.window];
  if(hypot(point.x-sample.start.x,point.y-sample.start.y)>12||CACurrentMediaTime()-sample.began>1.0){MangoBackTapDetach(sample);return;}
  if(t.phase==UITouchPhaseEnded)MangoBackTapFinish(sample);
 }
}
static BOOL MangoBackTapInvoke(UIWindow *w,UIViewController *leaf,UIView *overlay,UINavigationController *nav){
 MangoBackTapRecord *snapshot=MangoBackTapSnapshot(w,leaf,overlay,nav);if(!snapshot)return NO;
 NSString *learned=MangoBackTapMemory()[snapshot.context];
 NSMutableArray<MangoShareTapBinding *> *verified=[NSMutableArray new],*named=[NSMutableArray new];
 NSMutableArray<UIControl *> *controls=[NSMutableArray new];
 NSMutableArray<NSString *> *details=[NSMutableArray new];
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:w];NSUInteger scanned=0;
 while(queue.count&&scanned++<1100){
  UIView *v=queue.lastObject;[queue removeLastObject];if(!MangoBackVisibleView(v,w))continue;
  [queue addObjectsFromArray:v.subviews];
  if([v isKindOfClass:UIControl.class]){
   NSString *controlSignature=MangoBackTapMaskControl((UIControl *)v,w,overlay,leaf);
   if(controlSignature.length){[controls addObject:(UIControl *)v];if(details.count<10)[details addObject:controlSignature];}
   else if(details.count<10&&MangoBackTapMask(NSStringFromClass(v.class))){
    UIControl *c=(UIControl *)v;
    for(id target in c.allTargets){NSArray *actions=[c actionsForTarget:target==NSNull.null?nil:target forControlEvent:UIControlEventTouchUpInside];if(actions.count){[details addObject:[NSString stringWithFormat:@"遮罩控件 %@ → %@.%@",NSStringFromClass(v.class),NSStringFromClass([target class]),[actions componentsJoinedByString:@","]]];break;}}
   }
  }
  if(!MangoBackTapViewOK(v,w)||!v.gestureRecognizers.count)continue;
  for(UIGestureRecognizer *g in v.gestureRecognizers){
   MangoShareTapBinding *b=MangoBackTapBinding(g);if(!b)continue;
   NSString *signature=MangoBackTapSignature(b);if(!signature.length)continue;
   BOOL match=[learned isEqual:signature],explicitName=MangoBackTapExplicit(NSStringFromSelector(b.action))&&MangoBackTapRelated(b,overlay,leaf,w);
   if(details.count<10&&(match||explicitName||MangoBackTapMask(NSStringFromClass(v.class))||v==overlay||[v isDescendantOfView:overlay]))[details addObject:signature];
   if((!match&&!explicitName)||!MangoBackOverlayHit(v,w,[v convertRect:v.bounds toView:w]))continue;
   if(match)[verified addObject:b];else [named addObject:b];
  }
 }
 mangoBackTapDiagnostic=[NSString stringWithFormat:@"遮罩扫描=%lu · 完整=%d · 已验证=%lu · 明确手势=%lu · 明确控件=%lu · %@",(unsigned long)scanned,!queue.count,(unsigned long)verified.count,(unsigned long)named.count,(unsigned long)controls.count,details.count?[details componentsJoinedByString:@"; "]:@"未捕获注册接口"];
 MangoDiagEvent(@"遮罩返回",mangoBackTapDiagnostic);
 if(queue.count||verified.count>1||(!verified.count&&named.count+controls.count!=1))return NO;
 if(!verified.count&&controls.count==1){
  UIControl *c=controls.firstObject;NSString *key=MangoBackTapMaskControl(c,w,overlay,leaf);if(!key.length)return NO;
  mangoBackTapPending=snapshot;mangoBackTapUsed=key;MangoSlideCancelPending();stop();
  MangoDiagEvent(@"小芒返回",[NSString stringWithFormat:@"遮罩原生控件请求 · %@",key]);
  @try{[c sendActionsForControlEvents:UIControlEventTouchUpInside];}@catch(NSException *e){MangoDiagEvent(@"遮罩返回",[NSString stringWithFormat:@"控件异常 %@ · 不再执行其他策略",e.name]);}
  return YES;
 }
 MangoShareTapBinding *binding=verified.firstObject?:named.firstObject;id target=binding.target;UIGestureRecognizer *g=binding.gesture;
 if(!target||MangoBackTapBinding(g)!=binding||!MangoShareTapSignature(target,binding.action))return NO;
 NSMethodSignature *signature=[target methodSignatureForSelector:binding.action];NSString *key=MangoBackTapSignature(binding);if(!key.length)return NO;
 mangoBackTapPending=snapshot;mangoBackTapUsed=key;MangoSlideCancelPending();stop();
 MangoDiagEvent(@"小芒返回",[NSString stringWithFormat:@"遮罩原生接口请求 · %@",key]);
 @try{
  if(signature.numberOfArguments==2)((void(*)(id,SEL))objc_msgSend)(target,binding.action);
  else ((void(*)(id,SEL,id))objc_msgSend)(target,binding.action,g);
 }@catch(NSException *e){MangoDiagEvent(@"遮罩返回",[NSString stringWithFormat:@"接口异常 %@ · 不再执行其他策略",e.name]);}
 return YES;
}
static void MangoBackTapReset(void){mangoBackTapTouch=nil;MangoBackTapDetach(mangoBackTapSample);mangoBackTapPending=nil;mangoBackTapUsed=nil;}
static BOOL MangoBackTapHasPending(void){return mangoBackTapPending!=nil;}
static BOOL MangoBackTapResult(void){return mangoBackTapPending&&MangoBackTapDismissed(mangoBackTapPending);}
static void MangoBackTapComplete(BOOL changed){
 if(!mangoBackTapPending)return;
 if(changed){MangoBackTapSave(mangoBackTapPending.context,mangoBackTapUsed);MangoDiagEvent(@"遮罩返回",@"原生遮罩关闭已验证");}
 else{MangoBackTapInvalidate(mangoBackTapPending.context,mangoBackTapUsed);MangoDiagEvent(@"遮罩返回",@"原生遮罩关闭未确认 · 不执行其他接口");}
 mangoBackTapPending=nil;mangoBackTapUsed=nil;
}

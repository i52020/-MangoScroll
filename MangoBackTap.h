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
@property(nonatomic,strong) NSMutableArray<NSString *> *bindingDetails;
@property(nonatomic,copy) NSArray<NSString *> *gesturePaths;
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
 return [@[@"closecommentpanel",@"dismisscommentpanel",@"hidecommentpanel",@"closecomments",@"dismisscomments",@"closedrawer",@"dismissdrawer",@"hidedrawer",@"closesidebar",@"dismisssidebar",@"hidesidebar",@"closeoverlay",@"dismissoverlay",@"closepanel",@"dismisspanel",@"hidepanel",@"closepreview",@"dismisspreview",@"closepopup",@"dismisspopup",@"closemask",@"dismissmask",@"masktapped",@"didtapmask",@"onmasktap",@"dimmingviewtapped",@"didtapdimmingview",@"backgroundtapped",@"didtapbackground",@"didtapoutside",@"dismissvcfromtap",@"dismissdrawerfromtap",@"dismisssidebarfromtap"] containsObject:n];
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
static BOOL MangoBackTapAuxiliary(id target,SEL action){
 NSString *cls=NSStringFromClass([target class]),*name=NSStringFromSelector(action);
 return ([cls isEqual:@"BSTUIGestureRecognizerObserver"]&&[name isEqual:@"BSTHandleGesture:"])||([target isKindOfClass:UIView.class]&&[name isEqual:@"awe_UITracker_gestureRecognizer:"]);
}
static MangoShareTapBinding *MangoBackTapBindingInfo(UIGestureRecognizer *g,NSString **reason){
 if(reason)*reason=@"非有效单击手势";
 if(!MangoBackTapSingle(g))return nil;
 NSArray *records=[MangoShareTapBindings(g,NO) copy];
 NSMutableArray<NSString *> *entries=reason?[NSMutableArray new]:nil;
 MangoShareTapBinding *only=nil;NSUInteger live=0,actionable=0;
 for(MangoShareTapBinding *binding in records){
  id target=binding.target;if(!target||!binding.action)continue;
  live++;if(!MangoBackTapAuxiliary(target,binding.action)){if(!only||only.target!=target||only.action!=binding.action){actionable++;only=binding;}}
  if(reason&&entries.count<6){NSMethodSignature *sig=[target methodSignatureForSelector:binding.action];[entries addObject:[NSString stringWithFormat:@"%@.%@(%lu,%s)",NSStringFromClass([target class]),NSStringFromSelector(binding.action),(unsigned long)sig.numberOfArguments,sig?sig.methodReturnType:"?"]];}
 }
 NSString *why=nil;
 if(!live||!actionable)why=@"未捕获有效关闭注册";
 else if(actionable!=1)why=@"存在多个非观察原生目标";
 else if(!MangoBackTapSafeName(NSStringFromSelector(only.action)))why=@"非安全关闭语义";
 else if(!MangoShareTapSignature(only.target,only.action))why=@"方法签名不支持";
 if(reason)*reason=[NSString stringWithFormat:@"%@ · %@ · view=%@ · 注册=%lu/%lu · %@",why?:@"绑定有效",NSStringFromClass(g.class),NSStringFromClass(g.view.class),(unsigned long)live,(unsigned long)records.count,[entries componentsJoinedByString:@"; "]];
 return why?nil:only;
}
static MangoShareTapBinding *MangoBackTapBinding(UIGestureRecognizer *g){return MangoBackTapBindingInfo(g,NULL);}
static NSString *MangoBackTapPath(UIView *v){
 if(!v)return nil;
 NSMutableArray<NSString *> *path=[NSMutableArray new];
 for(UIView *p=v;p&&path.count<6;p=p.superview)[path addObject:NSStringFromClass(p.class)];
 return [path componentsJoinedByString:@"/"];
}
static NSString *MangoBackTapSignature(MangoShareTapBinding *b){
 UIGestureRecognizer *g=b.gesture;id target=b.target;
 NSString *path=MangoBackTapPath(g.view);
 if(!path.length||!target||!b.action||!MangoShareTapSignature(target,b.action))return nil;
 return [NSString stringWithFormat:@"%@|%@|%@|%@",NSStringFromClass(g.class),NSStringFromClass([target class]),NSStringFromSelector(b.action),path];
}
static void MangoBackTapStoreSignature(MangoBackTapRecord *sample,NSUInteger i,NSString *signature){
 if(!sample||i>=sample.signatures.count||!signature)return;
 NSMutableArray<NSString *> *updated=[sample.signatures mutableCopy];updated[i]=signature;sample.signatures=[updated copy];
}
static BOOL MangoBackTapViewOK(UIView *v,UIWindow *w){
 if(!v||!w||(v!=w&&v.window!=w)||!MangoBackVisibleView(v,w))return NO;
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
 BOOL direct=MangoBackTapExplicit(NSStringFromSelector(b.action))&&[target isKindOfClass:UIViewController.class]&&[target respondsToSelector:b.action]&&((UIViewController *)target).viewIfLoaded.window==w;
 if(direct&&[@[@"dismissvcfromtap",@"dismissdrawerfromtap",@"dismisssidebarfromtap"] containsObject:name]&&[v isKindOfClass:UIView.class]&&![v isKindOfClass:UIScrollView.class])return owner;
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
 NSUInteger i=[sample.gestures indexOfObjectIdenticalTo:gesture];if(i==NSNotFound)return;
 [sample.fired addIndex:i];
 NSString *reason=nil;MangoShareTapBinding *binding=MangoBackTapBindingInfo(gesture,&reason);
 if(i<sample.bindingDetails.count&&reason.length&&![sample.bindingDetails[i] hasPrefix:@"真实分发"])sample.bindingDetails[i]=reason;
 if(binding&&i<sample.signatures.count&&!sample.signatures[i].length&&MangoBackTapViewOK(gesture.view,sample.window))MangoBackTapStoreSignature(sample,i,MangoBackTapSignature(binding));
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
  NSString *signature=i<sample.signatures.count?sample.signatures[i]:nil;
  if(sample.fired.count!=1||!signature.length){
   NSString *detail=i<sample.bindingDetails.count?sample.bindingDetails[i]:[sample.bindingDetails componentsJoinedByString:@"; "];
   mangoBackTapDiagnostic=[NSString stringWithFormat:@"手动关闭已确认 · 实际回调=%lu · 注册候选=%lu · %@",(unsigned long)sample.fired.count,(unsigned long)sample.gestures.count,detail?:@"无有效接口记录"];MangoDiagEvent(@"遮罩返回",mangoBackTapDiagnostic);return;
  }
  MangoBackTapSave(sample.context,signature);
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
  NSMutableArray<NSString *> *signatures=[NSMutableArray new],*paths=[NSMutableArray new];sample.bindingDetails=[NSMutableArray new];
  for(UIGestureRecognizer *g in set){
   NSString *reason=nil;MangoShareTapBinding *binding=MangoBackTapBindingInfo(g,&reason);BOOL viewOK=MangoBackTapViewOK(g.view,w);
   NSString *sig=viewOK&&binding?MangoBackTapSignature(binding):nil;
   [signatures addObject:sig?:@""];[paths addObject:viewOK?(MangoBackTapPath(g.view)?:@""):@""];
   [sample.bindingDetails addObject:[NSString stringWithFormat:@"%@ · 视图归属=%d",reason?:@"未知",viewOK]];
  }
  sample.gesturePaths=[paths copy];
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
// Observe a real UIApplication action only when its sender is the sampled
// native tap recognizer. Opaque Swift closures remain unsupported unless their
// actual target and Objective-C calling signature are verifiable.
static void MangoBackTapNoteDispatch(SEL action,id target,id sender,BOOL accepted){
 MangoBackTapRecord *sample=mangoBackTapSample;
 if(!sample||!accepted||!target||!action||![sender isKindOfClass:UITapGestureRecognizer.class]||[NSStringFromClass([target class]) isEqualToString:@"MangoBackTapObserver"])return;
 UIGestureRecognizer *g=(UIGestureRecognizer *)sender;
 NSUInteger i=[sample.gestures indexOfObjectIdenticalTo:g];if(i==NSNotFound||i>=sample.bindingDetails.count||i>=sample.gesturePaths.count)return;
 if(MangoBackTapAuxiliary(target,action))return;
 if(!MangoBackTapSafeName(NSStringFromSelector(action))||!MangoShareTapSignature(target,action)){
  sample.bindingDetails[i]=[NSString stringWithFormat:@"真实分发 %@.%@ · 不支持安全调用",NSStringFromClass([target class]),NSStringFromSelector(action)];return;
 }
 NSArray *existing=[MangoShareTapBindings(g,NO) copy];
 for(MangoShareTapBinding *record in existing)if(record.target&&!MangoBackTapAuxiliary(record.target,record.action)&&(record.target!=target||record.action!=action)){
  sample.bindingDetails[i]=@"真实分发与已有注册冲突 · 不学习";MangoBackTapStoreSignature(sample,i,@"");return;
 }
 NSString *path=sample.gesturePaths[i];if(!path.length)return;
 // Confirm the actual dispatch without fabricating a target or event.
 // Do not register it as an action; this association is only observed metadata.
 MangoShareRememberTap(g,target,action);
 NSString *reason=nil;MangoShareTapBinding *binding=MangoBackTapBindingInfo(g,&reason);
 sample.bindingDetails[i]=[NSString stringWithFormat:@"真实分发 · %@",reason?:@"未知"];
 if(binding){NSString *signature=[NSString stringWithFormat:@"%@|%@|%@|%@",NSStringFromClass(g.class),NSStringFromClass([target class]),NSStringFromSelector(action),path];MangoBackTapStoreSignature(sample,i,signature);}
}
static BOOL MangoBackTapInvoke(UIWindow *w,UIViewController *leaf,UIView *overlay,UINavigationController *nav){
 MangoBackTapRecord *snapshot=MangoBackTapSnapshot(w,leaf,overlay,nav);if(!snapshot)return NO;
 NSString *learned=MangoBackTapMemory()[snapshot.context];
 NSMutableArray<MangoShareTapBinding *> *verified=[NSMutableArray new],*named=[NSMutableArray new];
 NSMutableArray<UIControl *> *controls=[NSMutableArray new];
 NSMutableArray<NSString *> *details=[NSMutableArray new];
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithArray:w.subviews];NSUInteger scanned=0,visible=0,gestures=0;
 if(MangoBackVisibleView(w,w)&&w.gestureRecognizers.count)[queue addObject:w];
 NSUInteger roots=queue.count;
 while(queue.count&&scanned++<1600){
  UIView *v=queue.lastObject;[queue removeLastObject];if(!MangoBackVisibleView(v,w))continue;visible++;
  if(v!=w)[queue addObjectsFromArray:v.subviews];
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
   if(!MangoBackTapSingle(g))continue;gestures++;
   NSString *reason=nil;MangoShareTapBinding *b=MangoBackTapBindingInfo(g,&reason);
   if(!b){if(details.count<10&&(v==overlay||[v isDescendantOfView:overlay]||MangoBackTapMask(NSStringFromClass(v.class))))[details addObject:reason?:@"绑定失败"];continue;}
   NSString *signature=MangoBackTapSignature(b);if(!signature.length)continue;
   BOOL related=MangoBackTapRelated(b,overlay,leaf,w);
   // Observed on Douyin 41.7: this particular sidebar's actual native tap
   // dismissal uses dismissAnimation:. Do not whitelist the generic name.
   BOOL sidebar=[NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.ss.iphone.ugc.Aweme"]&&[NSStringFromClass(leaf.class) isEqualToString:@"AWELeftSideBarViewController"]&&b.target==leaf&&[NSStringFromSelector(b.action) isEqualToString:@"dismissAnimation:"]&&![v isKindOfClass:UIScrollView.class]&&leaf.viewIfLoaded.window==w;
   BOOL match=[learned isEqual:signature]&&related,explicitName=(MangoBackTapExplicit(NSStringFromSelector(b.action))||sidebar)&&related;
   if(details.count<10&&(match||explicitName||MangoBackTapMask(NSStringFromClass(v.class))||v==overlay||[v isDescendantOfView:overlay]))[details addObject:signature];
   if((!match&&!explicitName)||!MangoBackOverlayHit(v,w,[v convertRect:v.bounds toView:w]))continue;
   if(match)[verified addObject:b];else [named addObject:b];
  }
 }
 mangoBackTapDiagnostic=[NSString stringWithFormat:@"遮罩扫描=%lu · 根=%lu · 可见=%lu · 单击=%lu · 完整=%d · 已验证=%lu · 明确手势=%lu · 明确控件=%lu · %@",(unsigned long)scanned,(unsigned long)roots,(unsigned long)visible,(unsigned long)gestures,roots>0&&visible>0&&!queue.count,(unsigned long)verified.count,(unsigned long)named.count,(unsigned long)controls.count,details.count?[details componentsJoinedByString:@"; "]:@"未捕获注册接口"];
 MangoDiagEvent(@"遮罩返回",mangoBackTapDiagnostic);
 if(!roots||!visible||queue.count||verified.count>1||(!verified.count&&named.count+controls.count!=1))return NO;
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

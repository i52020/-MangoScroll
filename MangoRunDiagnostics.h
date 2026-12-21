#pragma once
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// Process-local, bounded event history. Call only with non-content metadata.
static NSMutableArray<NSString *> *mangoDiagEvents;
static NSUInteger mangoDiagSequence=0,mangoDiagObjectSequence=0;
static char mangoDiagObjectKey;
static NSString *mangoDiagEdgeState;
static NSString *MangoDiagID(id object){
 if(!object)return @"—";
 NSNumber *n=objc_getAssociatedObject(object,&mangoDiagObjectKey);
 if(!n){n=@(++mangoDiagObjectSequence);objc_setAssociatedObject(object,&mangoDiagObjectKey,n,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
 return n.stringValue;
}
static void MangoDiagEvent(NSString *module,NSString *event){
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{MangoDiagEvent(module,event);});return;}
 static NSMutableDictionary<NSString *,NSNumber *> *last; if(!last)last=[NSMutableDictionary new];
 BOOL noisy=[module isEqualToString:@"芒果悬浮"]||[module isEqualToString:@"状态栏观察"];
 CFTimeInterval now=CACurrentMediaTime();NSString *key=[NSString stringWithFormat:@"%@:%@",module,event];
 if(noisy&&last[key]&&now-last[key].doubleValue<1.5)return;
 if(noisy){if(last.count>160)[last removeAllObjects];last[key]=@(now);}
 static NSDateFormatter *fmt;
 if(!fmt){fmt=[NSDateFormatter new];fmt.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];fmt.dateFormat=@"HH:mm:ss.SSS";}
 if(!mangoDiagEvents)mangoDiagEvents=[NSMutableArray arrayWithCapacity:100];
 NSString *line=[NSString stringWithFormat:@"#%lu %@ [%@] %@",(unsigned long)++mangoDiagSequence,[fmt stringFromDate:NSDate.date],module?:@"运行",event?:@""];
 [mangoDiagEvents addObject:line];if(mangoDiagEvents.count>100){NSUInteger idx=[mangoDiagEvents indexOfObjectPassingTest:^BOOL(NSString *v,NSUInteger i,BOOL *stop){return [v containsString:@"[芒果悬浮]"]||[v containsString:@"[状态栏观察]"];}];[mangoDiagEvents removeObjectAtIndex:idx==NSNotFound?0:idx];}
}
static NSString *MangoDiagWindow(UIWindow *w){
 if(!w)return @"窗口未知";
 UIStatusBarManager *sb=w.windowScene.statusBarManager;
 return [NSString stringWithFormat:@"窗口#%@ %@ level=%.1f key=%d hidden=%d 状态栏=%@",MangoDiagID(w),NSStringFromClass(w.class),w.windowLevel,w.isKeyWindow,w.hidden,sb?(sb.statusBarHidden?@"隐藏":@"未隐藏"):@"不可读取"];
}
static NSString *MangoDiagWindowSnapshot(void){
 NSMutableArray *lines=[NSMutableArray array];
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(![scene isKindOfClass:UIWindowScene.class])continue;
  for(UIWindow *w in ((UIWindowScene *)scene).windows)if(w.isKeyWindow||!w.hidden){
   if(lines.count>=12)break;[lines addObject:MangoDiagWindow(w)];
  }
 }
 return lines.count?[lines componentsJoinedByString:@" | "]:@"无可读取窗口";
}
static NSString *MangoDiagHistory(void){
 return [NSString stringWithFormat:@"\n窗口与状态栏：%@\n悬浮详情：%@\n最近运行事件：%lu/100（当前进程内存，重启清空）\n%@",MangoDiagWindowSnapshot(),mangoDiagEdgeState?:@"尚未采样",(unsigned long)mangoDiagEvents.count,mangoDiagEvents.count?[mangoDiagEvents componentsJoinedByString:@"\n"]:@"暂无事件"];
}

#pragma once
#import "MangoVersion.generated.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>
#import <unistd.h>
#import <fcntl.h>
#import <sys/file.h>
#import <sys/stat.h>

// Bounded, content-free, jailbreak-local history. All writers use one lock.
static NSMutableArray<NSString *> *mangoDiagEvents;
static NSUInteger mangoDiagSequence=0,mangoDiagObjectSequence=0;
static char mangoDiagObjectKey;
static NSString *mangoDiagEdgeState;
static NSString *mangoDiagLoggedEdgeState;
static NSString *MangoDiagID(id object){
 if(!object)return @"—";
 NSNumber *n=objc_getAssociatedObject(object,&mangoDiagObjectKey);
 if(!n){n=@(++mangoDiagObjectSequence);objc_setAssociatedObject(object,&mangoDiagObjectKey,n,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
 return n.stringValue;
}
static NSString *MangoDiagPath(void){
 Dl_info info={0};
 if(dladdr((const void *)&MangoDiagPath,&info)&&info.dli_fname){
  NSString *image=[NSString stringWithUTF8String:info.dli_fname];
  for(NSString *mark in @[@"/Library/PreferenceBundles/",@"/Library/MobileSubstrate/DynamicLibraries/",@"/usr/lib/TweakInject/"]){
   NSRange r=[image rangeOfString:mark];
   if(r.location!=NSNotFound)return [[image substringToIndex:r.location] stringByAppendingString:@"/var/mobile/Library/Preferences/com.mango.scroll.carememo/runtime-v2.log"];
  }
 }
 return @"/var/jb/var/mobile/Library/Preferences/com.mango.scroll.carememo/runtime-v2.log";
}
static dispatch_queue_t MangoDiagQueue(void){
 static dispatch_queue_t q;static dispatch_once_t once;dispatch_once(&once,^{q=dispatch_queue_create("com.mango.scroll.diagnostics",DISPATCH_QUEUE_SERIAL);});return q;
}
static BOOL MangoDiagWrite(NSString *line,BOOL clear){
 NSString *path=MangoDiagPath();
 int lockfd=open([[path stringByAppendingString:@".lock"] fileSystemRepresentation],O_CREAT|O_RDWR|O_NOFOLLOW,0600);if(lockfd<0)return NO;
 if(flock(lockfd,LOCK_EX)!=0){close(lockfd);return NO;}
 BOOL ok=NO;
 @try{
  if(clear){ok=[@"" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];}
  else{
   NSString *old=[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil]?:@"";
   NSMutableArray *rows=[[old componentsSeparatedByString:@"\n"] mutableCopy];if(rows.lastObject&&![rows.lastObject length])[rows removeLastObject];
   [rows addObject:line];if(rows.count>240)[rows removeObjectsInRange:NSMakeRange(0,rows.count-240)];
   NSString *joined=[[rows componentsJoinedByString:@"\n"] stringByAppendingString:@"\n"];
   ok=[joined writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
  }
 }@finally{flock(lockfd,LOCK_UN);close(lockfd);}
 return ok;
}
static NSString *MangoDiagSharedHistory(BOOL detailed){
 NSString *s=[NSString stringWithContentsOfFile:MangoDiagPath() encoding:NSUTF8StringEncoding error:nil];
 if(!s)return @"共享日志尚不可读取（可能未创建或权限不足）";
 NSMutableArray *rows=[NSMutableArray new];for(NSString *r in [s componentsSeparatedByString:@"\n"])if(r.length)[rows addObject:r];
 [rows sortUsingSelector:@selector(compare:)];
 NSUInteger max=detailed?240:40;if(rows.count>max)[rows removeObjectsInRange:NSMakeRange(0,rows.count-max)];
 return rows.count?[rows componentsJoinedByString:@"\n"]:@"暂无关键事件";
}
static void MangoDiagClearWithCompletion(void (^completion)(BOOL)){[mangoDiagEvents removeAllObjects];dispatch_async(MangoDiagQueue(),^{BOOL ok=MangoDiagWrite(nil,YES);dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(ok);});});}
static __attribute__((unused)) void MangoDiagClear(void){MangoDiagClearWithCompletion(nil);}
static void MangoDiagEvent(NSString *module,NSString *event){
 if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{MangoDiagEvent(module,event);});return;}
 if(!event.length)return;
 BOOL edge=[module isEqualToString:@"芒果悬浮"];
 if([module isEqualToString:@"状态栏观察"]||[module isEqualToString:@"列表布局"]||[module isEqualToString:@"列表手势"])return;
 if([module isEqualToString:@"通用滚动"]&&([event hasPrefix:@"CoreList 有效位移"]||[event hasPrefix:@"Flutter moved=1"]||[event hasPrefix:@"FlutterView:"]||[event hasPrefix:@"Flutter owner="]))return;
 // Keep state transitions, not individual keyboard/animation coordinates.
 if(edge&&[event hasPrefix:@"按钮#"]){
  NSRange frame=[event rangeOfString:@" frame="],window=[event rangeOfString:@" · 窗口" options:NSBackwardsSearch];
  if(frame.location!=NSNotFound){NSString *shortState=[event substringToIndex:frame.location];if(window.location!=NSNotFound)shortState=[shortState stringByAppendingString:[event substringFromIndex:window.location]];event=shortState;}
  if([mangoDiagLoggedEdgeState isEqualToString:event])return;mangoDiagLoggedEdgeState=[event copy];
 }
 static NSMutableDictionary<NSString *,NSNumber *> *last; if(!last)last=[NSMutableDictionary new];
 CFTimeInterval now=CACurrentMediaTime();NSString *key=[NSString stringWithFormat:@"%@:%@",module,event];
 if(last[key]&&now-last[key].doubleValue<(edge?6.0:2.0))return;
 if(last.count>240)[last removeAllObjects];last[key]=@(now);
 static NSDateFormatter *fmt;if(!fmt){fmt=[NSDateFormatter new];fmt.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];fmt.dateFormat=@"yyyy-MM-dd HH:mm:ss.SSS";}
 NSString *safe=[[event componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet] componentsJoinedByString:@" "];if(safe.length>1000)safe=[safe substringToIndex:1000];
 NSString *line=[NSString stringWithFormat:@"%@ %@[%d] #%lu [%@] [%@] %@",[fmt stringFromDate:NSDate.date],NSBundle.mainBundle.bundleIdentifier?:@"未知",getpid(),(unsigned long)++mangoDiagSequence,MANGO_DIAGNOSTIC_VERSION,module?:@"运行",safe];
 if(!mangoDiagEvents)mangoDiagEvents=[NSMutableArray arrayWithCapacity:60];[mangoDiagEvents addObject:line];if(mangoDiagEvents.count>60)[mangoDiagEvents removeObjectAtIndex:0];
 dispatch_async(MangoDiagQueue(),^{MangoDiagWrite(line,NO);});
}

static NSObject *MangoDiagWatchLock(void){static NSObject *lock;static dispatch_once_t once;dispatch_once(&once,^{lock=[NSObject new];});return lock;}
static CFTimeInterval mangoDiagPulseTime=0;
static BOOL mangoDiagPanelVisible=NO,mangoDiagStalled=NO;
static NSString *mangoDiagPanelIdentity;
static void MangoDiagWatchPulse(BOOL visible,NSString *identity){
 BOOL recovered=NO;@synchronized(MangoDiagWatchLock()){recovered=mangoDiagStalled;mangoDiagStalled=NO;mangoDiagPulseTime=CACurrentMediaTime();mangoDiagPanelVisible=visible;mangoDiagPanelIdentity=[identity copy];}
 if(recovered)MangoDiagEvent(@"性能",@"主线程恢复响应");
}
static void MangoDiagWatchStart(void){
 static dispatch_source_t timer;static dispatch_once_t once;dispatch_once(&once,^{
  timer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,dispatch_get_global_queue(QOS_CLASS_UTILITY,0));dispatch_source_set_timer(timer,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),NSEC_PER_SEC,200*NSEC_PER_MSEC);
  dispatch_source_set_event_handler(timer,^{
   NSString *identity=nil;double elapsed=0;BOOL report=NO;
   @synchronized(MangoDiagWatchLock()){elapsed=CACurrentMediaTime()-mangoDiagPulseTime;if(mangoDiagPanelVisible&&mangoDiagPulseTime>0&&elapsed>2.5&&!mangoDiagStalled){mangoDiagStalled=YES;identity=mangoDiagPanelIdentity;report=YES;}}
   if(report){NSDateFormatter *fmt=[NSDateFormatter new];fmt.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];fmt.dateFormat=@"yyyy-MM-dd HH:mm:ss.SSS";NSString *line=[NSString stringWithFormat:@"%@ com.apple.springboard[%d] [%@] [性能] 主线程心跳超时 %.1fs · 面板#%@",[fmt stringFromDate:NSDate.date],getpid(),MANGO_DIAGNOSTIC_VERSION,elapsed,identity?:@"—"];dispatch_async(MangoDiagQueue(),^{MangoDiagWrite(line,NO);});}
  });dispatch_resume(timer);
 });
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
  for(UIWindow *w in ((UIWindowScene *)scene).windows)if(w.isKeyWindow||(!w.hidden&&[NSStringFromClass(w.class) hasPrefix:@"Mango"])){
   if(lines.count>=8)break;[lines addObject:MangoDiagWindow(w)];
  }
 }
 return lines.count?[lines componentsJoinedByString:@" | "]:@"无可读取窗口";
}
static NSString *MangoDiagHistory(void){
 NSString *shared=MangoDiagSharedHistory(NO);
 if([shared hasPrefix:@"共享日志尚不可读取"]&&mangoDiagEvents.count)shared=[shared stringByAppendingFormat:@"\n当前进程备用：\n%@",[mangoDiagEvents componentsJoinedByString:@"\n"]];
 return [NSString stringWithFormat:@"\n窗口与状态栏：%@\n最近运行事件：全局本机关键事件（最近40条）\n%@",MangoDiagWindowSnapshot(),shared];
}

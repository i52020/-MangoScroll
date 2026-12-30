// Copyright (c) 2023 Dega (UIScroller); modifications by Mango. MIT.
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>
#import "MangoReturnRail.h"
#import "MangoUIControls.h"
#import "MangoRunDiagnostics.h"
#import "SDK/MangoSplitBridge.h"

@interface MangoReturnScrollView : UIScrollView
@property(nonatomic,weak) UIButton *sideReturn;
@end
@implementation MangoReturnScrollView
- (void)layoutSubviews{[super layoutSubviews];MangoUpdateSideReturn(self.sideReturn,self);}
- (void)setContentOffset:(CGPoint)offset{[super setContentOffset:offset];MangoUpdateSideReturn(self.sideReturn,self);}
- (void)setContentOffset:(CGPoint)offset animated:(BOOL)animated{[super setContentOffset:offset animated:animated];MangoUpdateSideReturn(self.sideReturn,self);}
@end
#import <AVFoundation/AVFoundation.h>
#import <dlfcn.h>
#import <notify.h>
#import <unistd.h>
#import <fcntl.h>
#import <errno.h>
#import <sys/file.h>
#import <stdint.h>
#import <mach/mach_time.h>
#import <sys/sysctl.h>
#import <sys/time.h>
#define MANGO_INSTALL_TITLE @"芒果自动滑动"
static const BOOL MangoShareFeatureEnabled = NO;
#import "MangoVersion.generated.h"
#define MANGO_INSTALL_VERSION MANGO_VERSION
#define MANGO_INSTALL_ID @"com.mango.scroll"
#define MANGO_INSTALL_BUNDLE @"MangoScrollPrefs"
#define MANGO_INSTALL_ICON @"MangoScrollIcon.jpg"
#define MANGO_INSTALL_MESSAGE @"轻轻一滑，慢慢看。"
#import "MangoInstallNotice.h"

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
 static NSDictionary *cached=nil;static NSString *cachedDomain=nil;static CFTimeInterval lastRead=0;
 CFTimeInterval now=CACurrentMediaTime();if(lastRead>0&&now-lastRead<.5&&[cachedDomain isEqualToString:domain])return cached;
 cachedDomain=[domain copy];lastRead=now;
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
 if(best){cached=best;return best;}
 id apps=CFBridgingRelease(CFPreferencesCopyValue(CFSTR("Apps"),app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost));
 if(![apps isKindOfClass:NSDictionary.class])apps=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Apps"),app));
 if(![apps isKindOfClass:NSDictionary.class])apps=disk[@"Apps"];
 id enabled=CFBridgingRelease(CFPreferencesCopyValue(CFSTR("Enabled"),app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost));
 if(![enabled isKindOfClass:NSNumber.class])enabled=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Enabled"),app));
 if(![enabled isKindOfClass:NSNumber.class])enabled=disk[@"Enabled"];
 if(![apps isKindOfClass:NSDictionary.class]&&![enabled isKindOfClass:NSNumber.class]){cached=nil;return nil;}
 cached=@{@"Apps":[apps isKindOfClass:NSDictionary.class]?apps:@{},@"Enabled":[enabled isKindOfClass:NSNumber.class]?enabled:@YES,@"Revision":@0};return cached;
}



static NSString *const Domain=@"com.mango.scroll.settings";
static BOOL mangoSessionOptIn=NO;
static NSInteger mangoSessionMode=-1;
// Douyin-only session policy; keep the existing video paging engine and lifecycle.
static BOOL mangoVideoOnly=NO;
static BOOL mangoSlideAdOnly=NO;
static double mangoSessionInterval=0;
// The quick-panel interval is scoped to this application's own preferences.
static NSString *const MangoDouyinIntervalKey=@"com.mango.scroll.quick.douyin.interval.v1";
static NSString *const MangoShareEveryKey=@"com.mango.scroll.quick.douyin.share.assist.every.v1";
static NSString *const MangoShareBeforeKey=@"com.mango.scroll.quick.douyin.share.assist.before.v1";
// Explicit user confirmation is a prerequisite, not a verified delivery receipt.
static NSString *const MangoShareInitializedKey=@"com.mango.scroll.quick.douyin.share.assist.initialized.v1";
static BOOL MangoShareInitialized(void){
 if(!MangoShareFeatureEnabled)return NO;
 return [NSUserDefaults.standardUserDefaults boolForKey:MangoShareInitializedKey];
}
static BOOL MangoShareBefore(void){
 if(!MangoShareFeatureEnabled)return NO;
 return [NSUserDefaults.standardUserDefaults boolForKey:MangoShareBeforeKey];
}
static NSMutableSet<NSString *> *mangoShareSeen;
static NSUInteger mangoShareCount;
static NSString *mangoShareStatus=@"分享辅助尚未启动";
static NSString *mangoSharePanelInfo=@"尚未识别分享面板";
static NSUInteger mangoShareProbeGeneration,mangoSharePendingToken;
static NSUInteger mangoShareRecentAutoToken,mangoShareRecentAttemptToken;
static CFTimeInterval mangoShareRecentAttemptAt;
static __weak UIScrollView *mangoShareResumeScroll;
static __weak UIWindow *mangoShareResumeWindow;
static __weak UIView *mangoShareResumePage;
static NSString *mangoShareResumeID;
static NSUInteger mangoShareResumeToken;
static CGFloat mangoShareResumeOffset;
static BOOL mangoShareResumeArmed;
static NSString *mangoShareSendInfo=@"尚未识别分别发送按钮";
// Foreground-only sending, explicitly enrolled and time-limited. Enrollment and
// authorization are stored locally in the app container; never logged or uploaded.
static BOOL mangoShareAutoMode,mangoShareAutoRun;
static CFTimeInterval mangoShareAutoEnrollUntil,mangoShareAutoUntil,mangoShareAutoLastAt;
static NSUInteger mangoShareAutoRemaining;
static BOOL mangoShareAutoUnlimited;
static NSUInteger mangoShareAutoAuthGeneration;
static NSUInteger mangoShareAutoSessionInterval=1;
static NSString *const MangoShareAutoCountKey=@"com.mango.scroll.quick.douyin.share.auto.count.v2";
static NSString *const MangoShareAutoIntervalKey=@"com.mango.scroll.quick.douyin.share.auto.interval.v2";
static NSString *const MangoShareAutoMinutesKey=@"com.mango.scroll.quick.douyin.share.auto.minutes.v2";
// A count of zero denotes no count cap within the finite authorization time.
static NSUInteger MangoShareAutoReadSetting(NSString *key,NSUInteger fallback,NSUInteger minimum,NSUInteger maximum){
 NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
 if(![defaults objectForKey:key])return fallback;
 NSInteger n=[defaults integerForKey:key];
 return n>=(NSInteger)minimum&&n<=(NSInteger)maximum?(NSUInteger)n:fallback;
}
static NSUInteger MangoShareAutoCountSetting(void){
 return MangoShareAutoReadSetting(MangoShareAutoCountKey,0,0,INT32_MAX);
}
static NSUInteger MangoShareAutoIntervalSetting(void){
 return MangoShareAutoReadSetting(MangoShareAutoIntervalKey,1,1,60);
}
static NSUInteger MangoShareAutoMinutesSetting(void){
 return MangoShareAutoReadSetting(MangoShareAutoMinutesKey,1,1,120);
}
static NSString *MangoShareAutoCountText(NSUInteger count,BOOL unlimited){
 return unlimited?@"无限制":[NSString stringWithFormat:@"%lu次",(unsigned long)count];
}
static BOOL MangoShareAutoParseNumber(NSString *raw,NSUInteger minimum,NSUInteger maximum,NSUInteger *out){
 NSString *value=[raw stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 NSCharacterSet *invalid=[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
 if(!value.length||value.length>10||[value rangeOfCharacterFromSet:invalid].location!=NSNotFound)return NO;
 long long n=value.longLongValue;
 if(n<(long long)minimum||n>(long long)maximum)return NO;
 if(out)*out=(NSUInteger)n;
 return YES;
}
static NSDictionary<NSString *,NSString *> *mangoShareAutoRecipients;
static __weak UIWindow *mangoShareAutoWindow;
static NSString *mangoShareAutoInfo=@"未启用固定好友自动分享";
static NSString *mangoShareAutoEnrollTrace=@"尚未启动登记";
static NSString *mangoShareAutoDecision=@"尚未检查发送授权";
static NSString *mangoShareStorageStatus=@"尚未读取本地登记";
static NSString *mangoShareSelectionStructure=@"尚未采集联系人选择结构";
static BOOL MangoShareAutoPersist(void);
static void MangoShareAutoCancel(NSString *reason){
 mangoShareAutoAuthGeneration++;mangoShareRecentAutoToken=0;
 mangoShareAutoRun=NO;mangoShareAutoEnrollUntil=0;mangoShareAutoUntil=0;
 mangoShareAutoRemaining=0;mangoShareAutoUnlimited=NO;mangoShareAutoLastAt=0;mangoShareAutoSessionInterval=1;
 mangoShareAutoRecipients=nil;mangoShareAutoWindow=nil;
 mangoShareAutoInfo=reason;MangoShareAutoPersist();
}
// Monotonic elapsed time including sleep; pauses never renew the deadline.
static CFTimeInterval MangoShareAuthorizationClock(void){
 static mach_timebase_info_data_t info;static dispatch_once_t once;
 dispatch_once(&once,^{mach_timebase_info(&info);});
 return (CFTimeInterval)mach_continuous_time()*(double)info.numer/(double)info.denom/1e9;
}
static NSString *MangoShareBootIdentity(void){
 char uuid[128]={0};size_t n=sizeof(uuid);
 if(sysctlbyname("kern.bootsessionuuid",uuid,&n,NULL,0)==0&&n>1&&n<=sizeof(uuid)){
  uuid[sizeof(uuid)-1]=0;
  NSString *idValue=[NSString stringWithUTF8String:uuid];
  if(idValue.length)return idValue;
 }
 struct timeval boot={0};n=sizeof(boot);
 if(sysctlbyname("kern.boottime",&boot,&n,NULL,0)==0&&boot.tv_sec>0)
  return [NSString stringWithFormat:@"boot:%lld.%d",(long long)boot.tv_sec,(int)boot.tv_usec];
 return @"";
}
static NSURL *MangoShareStateURL(void){
 NSString *home=NSHomeDirectory();
 if(!home.length)return nil;
 return [NSURL fileURLWithPath:[home stringByAppendingPathComponent:@"Library/Application Support/MangoScroll/ShareState-v1.plist"]];
}
static BOOL MangoShareAutoPersist(void){
 if(![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.ss.iphone.ugc.Aweme"])return NO;
 NSURL *url=MangoShareStateURL();if(!url){mangoShareStorageStatus=@"本地路径不可用";return NO;}
 NSFileManager *fm=NSFileManager.defaultManager;NSError *error=nil;
 if(!mangoShareAutoRecipients.count){
  BOOL ok=![fm fileExistsAtPath:url.path]||[fm removeItemAtURL:url error:&error];
  mangoShareStorageStatus=ok?@"本地登记已清除":@"本地登记清除失败";
  return ok;
 }
 double mono=MangoShareAuthorizationClock(),wall=NSDate.date.timeIntervalSince1970;
 double remaining=MAX(0,MIN(7200,mangoShareAutoUntil-mono));
 if(!mangoShareAutoUnlimited&&!mangoShareAutoRemaining)remaining=0;
 NSDictionary *record=@{@"schema":@1,@"recipients":mangoShareAutoRecipients,
  @"boot":MangoShareBootIdentity(),@"savedWall":@(wall),@"wallDeadline":@(wall+remaining),
  @"continuousDeadline":@(remaining>0?mangoShareAutoUntil:0),@"savedRemaining":@(remaining),
  @"count":@(mangoShareAutoRemaining),@"unlimited":@(mangoShareAutoUnlimited),
  @"interval":@(mangoShareAutoSessionInterval)};
 NSURL *dir=[url URLByDeletingLastPathComponent];
 if(![fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:&error]){
  mangoShareStorageStatus=@"本地登记目录创建失败";return NO;
 }
 NSData *data=[NSPropertyListSerialization dataWithPropertyList:record format:NSPropertyListBinaryFormat_v1_0 options:0 error:&error];
 BOOL ok=data&&[data writeToURL:url options:(NSDataWritingOptions)(NSDataWritingAtomic|NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication) error:&error];
 mangoShareStorageStatus=ok?@"本地登记及授权已保存":@"本地登记或授权写入失败";
 return ok;
}
static void MangoShareAutoRestore(void){
 if(!MangoShareFeatureEnabled)return;
 if(![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.ss.iphone.ugc.Aweme"]||!MangoShareInitialized())return;
 NSURL *url=MangoShareStateURL();if(!url)return;
 NSData *data=[NSData dataWithContentsOfURL:url];
 if(!data.length){mangoShareStorageStatus=@"没有可恢复的本地登记";return;}
 id raw=[NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:NULL];
 if(![raw isKindOfClass:NSDictionary.class]||![raw[@"schema"] isEqual:@1]){mangoShareStorageStatus=@"本地登记格式无效";return;}
 NSDictionary *record=raw;id recipients=record[@"recipients"];
 if(![recipients isKindOfClass:NSDictionary.class]||[recipients count]<1||[recipients count]>15){mangoShareStorageStatus=@"本地登记人数无效";return;}
 for(id key in recipients){
  id label=recipients[key];
  if(![key isKindOfClass:NSString.class]||![label isKindOfClass:NSString.class]||[key length]<12||[key length]>256||![label length]||[label length]>256){mangoShareStorageStatus=@"本地登记标识无效";return;}
  NSString *lower=[key lowercaseString];
  if(!([lower hasPrefix:@"uid:"]||[lower hasPrefix:@"userid:"]||[lower hasPrefix:@"user_id:"]||[lower hasPrefix:@"recipientid:"]||[lower hasPrefix:@"recipient_id:"])){mangoShareStorageStatus=@"本地登记身份标识无效";return;}
 }
 mangoShareAutoMode=YES;mangoShareAutoRecipients=[recipients copy];
 mangoShareAutoRun=NO;mangoShareAutoWindow=nil;mangoShareAutoEnrollUntil=0;
 mangoShareAutoUntil=0;mangoShareAutoRemaining=0;mangoShareAutoUnlimited=NO;
 mangoShareAutoLastAt=CACurrentMediaTime();
 mangoShareAutoEnrollTrace=[NSString stringWithFormat:@"已恢复本地登记%lu名好友",(unsigned long)mangoShareAutoRecipients.count];
 mangoShareAutoInfo=@"好友登记已恢复，等待主动授权";
 BOOL fieldsValid=YES;
 for(NSString *key in @[@"savedWall",@"wallDeadline",@"continuousDeadline",@"savedRemaining",@"count",@"unlimited",@"interval"]){
  id value=record[key];if(![value isKindOfClass:NSNumber.class]||!isfinite([value doubleValue])){fieldsValid=NO;break;}
 }
 double wall=NSDate.date.timeIntervalSince1970,mono=MangoShareAuthorizationClock(),remaining=0;
 if(fieldsValid){
  double savedRemaining=[record[@"savedRemaining"] doubleValue],savedWall=[record[@"savedWall"] doubleValue];
  double count=[record[@"count"] doubleValue],interval=[record[@"interval"] doubleValue];
  NSString *currentBoot=MangoShareBootIdentity();
  NSString *savedBoot=[record[@"boot"] isKindOfClass:NSString.class]?record[@"boot"]:@"";
  if(savedRemaining>0&&savedRemaining<=7200&&count>=0&&count<=INT32_MAX&&floor(count)==count&&interval>=1&&interval<=60&&floor(interval)==interval){
   if(currentBoot.length&&[currentBoot isEqualToString:savedBoot]){
    remaining=MIN(savedRemaining,[record[@"continuousDeadline"] doubleValue]-mono);
   }else if(wall>=savedWall&&savedWall>0){
    remaining=MIN(savedRemaining,[record[@"wallDeadline"] doubleValue]-wall);
   }
   BOOL unlimited=[record[@"unlimited"] boolValue];
   if(remaining>0&&(unlimited||count>0)){
    mangoShareAutoUntil=mono+remaining;mangoShareAutoRemaining=(NSUInteger)count;
    mangoShareAutoUnlimited=unlimited;mangoShareAutoSessionInterval=(NSUInteger)interval;
    mangoShareAutoInfo=@"原授权已恢复，剩余时间与次数不重置；请主动恢复分享";
   }
  }
 }
 mangoShareStorageStatus=@"本地好友登记已恢复";
 if(!MangoShareAutoPersist()){
  mangoShareAutoUntil=0;mangoShareAutoRemaining=0;mangoShareAutoUnlimited=NO;
  mangoShareAutoInfo=@"本地授权无法安全保存，好友仍已恢复；发送保持暂停";
 }
}
static BOOL MangoShareAutoAuthorized(void){
 if(!MangoShareFeatureEnabled)return NO;
 return mangoShareAutoRecipients.count>0&&mangoShareAutoUntil>0&&
        (mangoShareAutoUnlimited||mangoShareAutoRemaining>0)&&MangoShareAuthorizationClock()<mangoShareAutoUntil;
}
static void MangoShareAutoPause(NSString *reason){
 mangoShareAutoRun=NO;mangoShareRecentAutoToken=0;
 mangoShareAutoInfo=reason;
}
static void MangoShareAutoRevokeAuthorization(void){
 mangoShareAutoAuthGeneration++;mangoShareAutoRun=NO;mangoShareRecentAutoToken=0;
 mangoShareAutoUntil=0;mangoShareAutoRemaining=0;mangoShareAutoUnlimited=NO;
 mangoShareAutoInfo=@"已主动撤销本次授权，保留好友登记";
 if(!MangoShareAutoPersist()){NSURL *url=MangoShareStateURL();if(url)[NSFileManager.defaultManager removeItemAtURL:url error:NULL];mangoShareStorageStatus=@"撤销写入失败，已尝试删除旧记录";}
}
static BOOL MangoShareAutoRegistered(void){
 if(!MangoShareFeatureEnabled)return NO;
 return mangoShareAutoMode&&mangoShareAutoRecipients.count>0;
}
static BOOL MangoShareAutoValid(void){
 return MangoShareAutoRegistered()&&mangoShareAutoRun&&MangoShareAutoAuthorized();
}
static NSString *MangoShareAutoStateText(void){
 if(MangoShareAutoAuthorized())return [NSString stringWithFormat:@"已授权 · %@ · 剩余%.0f秒 · %@",mangoShareAutoRun?@"运行中":@"已暂停",ceil(MAX(0,mangoShareAutoUntil-MangoShareAuthorizationClock())),MangoShareAutoCountText(mangoShareAutoRemaining,mangoShareAutoUnlimited)];
 if(MangoShareAutoRegistered())return @"已登记，待手动授权";
 if(mangoShareAutoEnrollUntil>CACurrentMediaTime())return @"登记中，待原生发送";
 if(mangoShareAutoMode)return @"未登记或登记失败";
 return @"未启用自动分享";
}
// Expiration is independent of the running state, including background/lock pauses.
// Enrollment persists locally; a fresh explicit action is required for renewal.
static BOOL MangoShareAutoExpireIfDue(void){
 if(mangoShareAutoUntil<=0)return NO;
 BOOL expired=MangoShareAuthorizationClock()>=mangoShareAutoUntil;
 BOOL used=!mangoShareAutoUnlimited&&mangoShareAutoRemaining==0;
 if(!expired&&!used)return NO;
 mangoShareAutoAuthGeneration++;mangoShareAutoRun=NO;mangoShareAutoUntil=0;
 mangoShareRecentAutoToken=0;
 mangoShareAutoInfo=expired?@"授权已到期，请手动重新授权":@"授权次数已用完，请手动重新授权";
 MangoShareAutoPersist();return YES;
}
static void MangoClearShareResume(void){
 mangoShareResumeScroll=nil;mangoShareResumeWindow=nil;mangoShareResumePage=nil;
 mangoShareResumeID=nil;mangoShareResumeToken=0;mangoShareResumeArmed=NO;
}
static NSString *mangoShareRecentInfo=@"尚未检查最近分享入口";
static CFTimeInterval mangoSharePendingUntil;
static NSString *mangoShareAvailability=@"尚未检测最近分享";
static NSString *mangoShareTriggerInfo=@"尚未启动分享辅助";
static NSString *mangoShareControlInfo=@"尚未扫描分享入口";
static NSUInteger mangoShareLastFlags,mangoShareStableSamples;
static BOOL mangoShareFallbackNotified,mangoShareSawSend;
static __weak UILabel *mangoShareFallbackHint;
static NSInteger MangoShareEvery(void){
 if(!MangoShareFeatureEnabled)return 0;
 NSInteger n=[NSUserDefaults.standardUserDefaults integerForKey:MangoShareEveryKey];
 return n>=1&&n<=1000000?n:0;
}
static BOOL MangoShareReady(void){
 return MangoShareInitialized()&&MangoShareEvery()>0;
}
static void MangoSetShareInitialized(BOOL ready){
 MangoShareAutoCancel(@"初始化已变化，自动分享授权已清除");mangoShareAutoMode=NO;
 [NSUserDefaults.standardUserDefaults setBool:ready forKey:MangoShareInitializedKey];
 mangoShareProbeGeneration++;
 mangoShareCount=0;
 [mangoShareSeen removeAllObjects];
 mangoSharePanelInfo=@"尚未识别分享面板";
 mangoShareAvailability=@"尚未检测最近分享";
 [mangoShareFallbackHint removeFromSuperview];mangoShareFallbackHint=nil;
 mangoShareStatus=ready?@"用户已确认首次手动分享，等待启用分享辅助":@"未初始化：请先手动完成一次分享";
 if(!ready)[NSUserDefaults.standardUserDefaults setInteger:0 forKey:MangoShareEveryKey];
}
static void MangoSetShareEvery(NSInteger n){
 if(mangoShareAutoMode)MangoShareAutoPause(@"分享间隔已修改，原授权及有效期保留");
 [NSUserDefaults.standardUserDefaults setInteger:n forKey:MangoShareEveryKey];
 mangoShareCount=0;
 mangoShareProbeGeneration++;
 mangoShareStatus=n?(!MangoShareInitialized()?@"未初始化：请先手动完成一次分享":@"已保存分享设置，请点击开始滑动"):@"分享辅助已关闭";
 mangoShareTriggerInfo=n?@"频率已保存，尚未启动滑动":@"分享辅助已关闭";
}
static NSString *const MangoNovelIntervalKey=@"com.mango.scroll.quick.novel.interval.v1";
static NSString *const MangoNovelModeKey=@"com.mango.scroll.quick.novel.enabled.v1";
static CFTimeInterval mangoNovelBottomSince,mangoNovelDeadline,mangoNovelNextScan,mangoNovelTransitionAt;
static double mangoNovelRemaining;
static __weak UIButton *mangoNovelNextButton;
static __weak UIWindow *mangoNovelWindow;
static __weak UIView *mangoNovelPage;
static __weak UIScrollView *mangoNovelOldScroll;
static NSString *mangoNovelScrollClass;
static CGFloat mangoNovelOldOffset;
static NSString *mangoNovelStatus=@"尚未启动小说阅读";
static BOOL MangoNovelApp(void){
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 return [@[@"com.dragon.read",@"com.yueyou.cyreader",@"m.qidian.QDReaderAppStore",@"com.tencent.qqreaderiphone"] containsObject:bid?:@""];
}
static __weak UIScrollView *active;
static CADisplayLink *mangoDisplayLink;
static UIView *mangoCustomHost;
static CFTimeInterval mangoCustomNext=0,mangoCustomLast=0;
static BOOL mangoCustomPaged=NO;
static CGFloat mangoCustomPageRemaining=0,mangoCustomUnverifiedTravel=0;
static CFTimeInterval mangoCustomUnverifiedSince=0;
static __weak id mangoCustomEngine;
static __weak id mangoCustomAX;
static NSUInteger mangoCustomSteps=0;
static CGFloat direction, speed, interval;
static NSInteger mode;
static CFTimeInterval last, nextPage, startedAt, stalledSince;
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
static BOOL mangoStopTouch;
static __weak UIScrollView *mangoDYIntentScroll;
static CGFloat mangoDYIntentOffset;
static BOOL mangoDYIntentPan;
static __weak UIView *mangoDYGestureFront;
static const CGFloat MangoDYIntentMinimum=24.0;
static __weak UITouch *mangoLastBeganTouch;
static NSTimeInterval mangoLastBeganTimestamp=-1;
static NSMapTable<UIPanGestureRecognizer *,UIScrollView *> *mangoPanOwners;
static NSMapTable<UIPanGestureRecognizer *,NSNumber *> *mangoNativeGenerations;
static NSUInteger mangoDispatchDepth;
static __weak UIEvent *mangoShareDispatchTouchEvent;
static __weak UIView *mangoActivePage;
static NSString *mangoGestureStatus=@"尚未检测滑动";
static char installed;
static __weak AVPlayer *observedPlayer;
static __weak AVPlayerItem *observedItem;
static BOOL videoEnded;
static double previousProgress;
static CFTimeInterval lastProgressCheck;
static __weak AVPlayerItem *mangoConsumedItem;
static NSHashTable<AVPlayer *> *mangoPlayers;
static NSMapTable<AVPlayerItem *,NSNumber *> *mangoEndTimes;
static __weak UIScrollView *mangoSettingsPan;
static NSUInteger mangoSettingsPanGeneration;
static void MangoRememberPlayer(AVPlayer *p){
 if(!p)return;
 __weak AVPlayer *weak=p;
 void (^record)(void)=^{AVPlayer *player=weak;if(!player)return;if(!mangoPlayers)mangoPlayers=[NSHashTable weakObjectsHashTable];[mangoPlayers addObject:player];};
 if(NSThread.isMainThread)record();else dispatch_async(dispatch_get_main_queue(),record);
}
static BOOL MangoHasVideo(AVPlayerItem *item){
 CGSize size=item.presentationSize;
 if(isfinite(size.width)&&isfinite(size.height)&&size.width>0&&size.height>0)return YES;
 for(AVPlayerItemTrack *track in item.tracks)if(track.enabled&&[track.assetTrack.mediaType isEqualToString:AVMediaTypeVideo])return YES;
 return NO;
}
static CFTimeInterval mangoVideoCooldown;
static NSString *mangoVideoStatus=@"尚未读取视频时长";
static UIView *MangoPageView(UIWindow *w);
static __weak UIWindow *mangoVideoControlWindow;
static __weak UIWindow *mangoVideoControlSource;
static BOOL MangoVideoControlOwns(UIWindow *w){return w&&w==mangoVideoControlWindow;}
static BOOL MangoVideoControlVisible(void){return mangoVideoControlWindow&&!mangoVideoControlWindow.hidden;}
static BOOL MangoControlEvent(UIEvent *event){
 if(event.type!=UIEventTypeTouches||!MangoVideoControlVisible()||!event.allTouches.count)return NO;
 for(UITouch *t in event.allTouches)if(!MangoVideoControlOwns(t.window)&&!MangoVideoControlOwns(t.view.window))return NO;
 return YES;
}
static BOOL MangoControlSettingsBlocks(void);
static BOOL MangoVisibleOnPage(UIView *v);
static BOOL MangoDouyin(void){return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.ss.iphone.ugc.Aweme"];}
static BOOL MangoKuaishou(void){return [@[@"com.smile.gifmaker",@"com.jiangjia.gif",@"com.kuaishou.nebula"] containsObject:NSBundle.mainBundle.bundleIdentifier?:@""];}
static BOOL MangoKSFeed(UIScrollView *v){return MangoKuaishou()&&[NSStringFromClass(v.class) containsString:@"KSGRBrowseTableView"];}
static id MangoAppOption(NSString *bid,NSString *key);
static void MangoSetAppOption(NSString *bid,NSString *key,NSNumber *value);
static BOOL MangoSlideFeatureEnabled(NSString *feature);
static BOOL MangoOrdinaryAllowed(void);
static BOOL MangoPluginEnabled(void);
static BOOL MangoAdInstant(void){id v=MangoAppOption(NSBundle.mainBundle.bundleIdentifier,@"ad");return !v||[v boolValue];}
static BOOL MangoPhotosProcess(void){return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.mobileslideshow"];}
static BOOL MangoPhotoOptionEnabled(NSString *bid){id v=MangoAppOption(bid,@"photoSmart");return !v||[v boolValue];}
static BOOL MangoPhotosEnabled(void){return MangoPhotosProcess()&&MangoPhotoOptionEnabled(NSBundle.mainBundle.bundleIdentifier);}
static BOOL MangoWatchEnabled(void){id v=MangoAppOption(NSBundle.mainBundle.bundleIdentifier,@"watch");return !v||[v boolValue];}
// Countdown uses the same verified sample as the automatic paging decision.
// It never invents a duration from elapsed wall-clock time for ordinary video.
@interface MangoCountdownHUD : UIView
@property(nonatomic,strong) UILabel *timeLabel;
@property(nonatomic,strong) UIButton *pauseButton;
@property(nonatomic,strong) UIButton *nextButton;
@end
static MangoCountdownHUD *mangoCountdownHUD;
static BOOL mangoHUDPaused,mangoHUDForceNext,mangoHUDTouchPending,mangoHUDReacquiring;
@interface MangoForegroundSession : NSObject
@property(nonatomic,weak) UIScrollView *scroll;
@property(nonatomic,weak) UIView *page;
@property(nonatomic,weak) UIWindow *window;
@property(nonatomic,weak) UIView *front;
@property(nonatomic,weak) UIWindowScene *scene;
@property(nonatomic,copy) NSString *scrollClass;
@property(nonatomic) CGFloat sign;
@property(nonatomic) BOOL wasPaused;
@property(nonatomic) CFTimeInterval restoreDeadline;
@property(nonatomic) CFTimeInterval interruptedAt;
@end
@implementation MangoForegroundSession
@end
static MangoForegroundSession *mangoForegroundSession,*mangoRunningSession,*mangoInterruptedSession;
static NSString *mangoForegroundStatus=@"尚未切换后台";
static void MangoSuspendForeground(void);
static void MangoRestoreForeground(UIWindow *window);
static void MangoDetachForeground(void);
static void MangoCaptureRunningSession(void);
static __weak UITouch *mangoHUDTouch;
static void MangoHUDRender(void);
static void MangoHUDCommand(BOOL next);
@interface MangoManualContinuation : NSObject
@property(nonatomic,weak) UIScrollView *scroll;
@property(nonatomic,weak) UIView *page;
@property(nonatomic,weak) UIWindow *window;
@property(nonatomic,weak) UITouch *touch;
@property(nonatomic) CGFloat offset;
@property(nonatomic) CGFloat sign;
@property(nonatomic,strong) NSIndexPath *ksIndex;
@property(nonatomic,weak) UIView *ksCell;
@property(nonatomic) CGPoint origin;
@property(nonatomic) CGFloat swipeY;
@property(nonatomic) BOOL ks;
@property(nonatomic) BOOL photos;
@property(nonatomic,copy) NSString *photoID;
@property(nonatomic,copy) NSString *dyID;
@property(nonatomic,strong) NSIndexPath *dyIndex;
@property(nonatomic,weak) UIScrollView *dyInitialScroll;
@property(nonatomic) BOOL dyOriginBound;
@property(nonatomic) CFTimeInterval dyNextStartAttempt;
@property(nonatomic) CGFloat swipeX;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL wasPaused;
@property(nonatomic) BOOL bottomEdge;
@property(nonatomic) CFTimeInterval deadline;
@property(nonatomic) BOOL scheduled;
@end
@implementation MangoManualContinuation
@end
static MangoManualContinuation *mangoManualContinuation;
static __weak UIScrollView *mangoInitialWorkScroll;
static CGFloat mangoInitialWorkOffset;
static __weak UIView *mangoInitialKSCell;
static NSIndexPath *mangoInitialKSIndex;
static NSString *mangoInitialPhotoID,*mangoInitialDYID;
static NSIndexPath *mangoInitialDYIndex;
static BOOL mangoInitialDYCaptured;
static NSUInteger mangoInitialWorkGeneration;
static void MangoManualSchedule(void);
static BOOL mangoHUDKeyboard;
static CGRect mangoKeyboardEndFrame;
static BOOL mangoKeyboardEndKnown;
static CFTimeInterval mangoKeyboardGraceUntil;
static BOOL MangoKeyboardVisibleIn(UIWindow *w){
 if(!w)return NO;
 CGFloat minimum=MAX(12,w.safeAreaInsets.bottom+8);
 CGRect g=CGRectIntersection(w.keyboardLayoutGuide.layoutFrame,w.bounds);
 BOOL guide=!CGRectIsNull(g)&&!CGRectIsEmpty(g)&&g.size.height>minimum;
 CGRect frame=mangoKeyboardEndKnown?CGRectIntersection([w convertRect:mangoKeyboardEndFrame fromCoordinateSpace:w.screen.coordinateSpace],w.bounds):CGRectNull;
 BOOL notified=mangoHUDKeyboard&&!CGRectIsNull(frame)&&!CGRectIsEmpty(frame)&&frame.size.height>minimum;
 if(guide)return YES;
 if(mangoHUDKeyboard&&CACurrentMediaTime()<mangoKeyboardGraceUntil&&(!mangoKeyboardEndKnown||notified))return YES;
 if(notified){
  for(UIWindow *kw in w.windowScene.windows){
   if(kw==w||kw.hidden||kw.alpha<.01)continue;
   NSString *name=NSStringFromClass(kw.class);
   if(![name containsString:@"RemoteKeyboard"]&&![name containsString:@"KeyboardWindow"])continue;
   CGRect r=CGRectIntersection([kw convertRect:kw.bounds toWindow:w],w.bounds);
   if(!CGRectIsNull(r)&&!CGRectIsEmpty(r)&&r.size.height>minimum)return YES;
  }
 }
 return NO;
}
static NSString *mangoHUDStatus=@"尚未启动";
static NSInteger mangoHUDKind; // 1 video, 2 photo/text, 3 live, 4 animated photo, 5 advertisement
static double mangoHUDRemaining;
static CFTimeInterval mangoHUDSampleAt;
static CGFloat mangoHUDSampleOffset;
static uint64_t MangoReadOwner(void);
static BOOL MangoQuickPanelView(UIView *v);
static void MangoHUDHide(void){
 [mangoCountdownHUD removeFromSuperview];mangoCountdownHUD=nil;
}
static void MangoHUDClearSample(void){
 mangoHUDKind=0;mangoHUDRemaining=0;mangoHUDSampleAt=0;
}
static void MangoHUDReport(NSInteger kind,double remaining){
 if(!active||!isfinite(remaining)||remaining<0)return;
 if(remaining>0)mangoHUDReacquiring=NO;
 mangoHUDKind=kind;mangoHUDRemaining=remaining;mangoHUDSampleAt=CACurrentMediaTime();
 mangoHUDSampleOffset=horizontal?active.contentOffset.x:active.contentOffset.y;
}
// Douyin's own progress callback, independent of the underlying video engine.
@interface MangoAWEProgress : NSObject
@property(nonatomic,weak) UIView *source;
@property(nonatomic,weak) id model;
@property(nonatomic) double progress;
@property(nonatomic) double duration;
@property(nonatomic) CFTimeInterval updated;
@property(nonatomic) CFTimeInterval completed;
@property(nonatomic) BOOL moving;
@property(nonatomic) BOOL consumed;
@end
@implementation MangoAWEProgress
@end
static NSMapTable<UIView *,MangoAWEProgress *> *mangoAWEProgress;
static BOOL mangoAWEHookInstalled;
static NSUInteger mangoAWECallbacks;
static NSUInteger mangoAWERawCallbacks;
static NSString *mangoAWELastStart=@"尚未尝试启动";
static NSString *mangoAWELastAdvance=@"尚未执行翻页";
static NSString *mangoAWEContent=@"未识别作品类型";
static __weak id mangoStaticModel;
static NSString *mangoStaticItemID;
static CFTimeInterval mangoStaticSince,mangoStaticLastScan;
static BOOL mangoStaticConfirmed,mangoStaticConsumed;
static BOOL mangoStaticReady;
static NSInteger mangoTimedKind;
static CGFloat mangoTimedOffset=NAN;
static __weak UIView *mangoTimedAnchor;
static NSString *mangoModelProbe=@"尚未扫描";
static __weak id mangoCurrentFeedModel;
static __weak id mangoCurrentFeedController;
static __weak UIView *mangoCurrentFeedCell;
static NSString *mangoCurrentFeedID;
static CGFloat mangoCurrentFeedOffset=NAN;
static __weak id mangoClockModel;
static NSString *mangoClockID;
static double mangoClockPrevious=-1;
static CFTimeInterval mangoClockMotionAt;
static NSString *mangoClockProbe=@"尚未读取";
static NSString *mangoAWESurface=@"未启动";
static __weak MangoAWEProgress *mangoAWEReadySample;
static id MangoAWEObject(id obj,NSString *name){
 SEL sel=NSSelectorFromString(name);
 NSMethodSignature *sig=[obj methodSignatureForSelector:sel];
 if(!sig||sig.numberOfArguments!=2||sig.methodReturnType[0]!='@')return nil;
 return ((id(*)(id,SEL))objc_msgSend)(obj,sel);
}
static void MangoAWERecord(UIView *view,double progress,double duration){
 if(!view)return;
 if(!NSThread.isMainThread){
  __weak UIView *weak=view;
  dispatch_async(dispatch_get_main_queue(),^{MangoAWERecord(weak,progress,duration);});
  return;
 }
 mangoAWERawCallbacks++;
 if(!isfinite(progress)||!isfinite(duration)||duration<=0||progress<0||progress>duration+1)return;
 __weak UIView *weak=view;
 void (^record)(void)=^{
  UIView *source=weak;if(!source)return;
  @try{
   if(!mangoAWEProgress)mangoAWEProgress=[NSMapTable weakToStrongObjectsMapTable];
   id model=MangoAWEObject(source,@"model");
   MangoAWEProgress *sample=[mangoAWEProgress objectForKey:source];
   if(!sample||sample.model!=model||fabs(sample.duration-duration)>.15){
    sample=[MangoAWEProgress new];sample.source=source;sample.model=model;sample.duration=duration;sample.progress=progress;
    [mangoAWEProgress setObject:sample forKey:source];
   }else{
    double prior=sample.progress;
    if(progress>prior+.001&&progress-prior<2)sample.moving=YES;
    double edge=MIN(.55,duration*.20);
    BOOL reached=progress>=duration&&prior<duration;
    BOOL looped=prior>=duration-edge&&progress<=edge&&prior-progress>duration*.45;
    if(sample.moving&&!sample.consumed&&(reached||looped)){
     sample.completed=CACurrentMediaTime();sample.moving=NO;
    }
    sample.progress=progress;
   }
   sample.updated=CACurrentMediaTime();mangoAWECallbacks++;
  }@catch(NSException *e){}
 };
 if(NSThread.isMainThread)record();else dispatch_async(dispatch_get_main_queue(),record);
}
static BOOL MangoAWECurrentSource(UIView *view,UIScrollView *scroll){
 if(!view||!scroll.window||view.window!=scroll.window||!MangoVisibleOnPage(view))return NO;
 // Prefer the current feed's descendant. Some versions put progress controls
 // alongside the feed, so accept a common visible page, but not another window.
 if([view isDescendantOfView:scroll])return YES;
 UIView *page=MangoPageView(scroll.window);
 if(!page||page==scroll.window)return NO;
 return [scroll isDescendantOfView:page]&&[view isDescendantOfView:page];
}
static BOOL MangoAWEReady(UIScrollView *scroll,CFTimeInterval now,BOOL *recognized){
 *recognized=NO;mangoAWEReadySample=nil;
 if(!MangoDouyin())return NO;
 MangoAWEProgress *chosen=nil;
 for(MangoAWEProgress *sample in mangoAWEProgress.objectEnumerator){
  if(!MangoAWECurrentSource(sample.source,scroll)||now-sample.updated>2.5)continue;
  if(chosen){*recognized=YES;mangoVideoStatus=@"抖音原生进度：多个前台候选，等待确认";return NO;}
  chosen=sample;
 }
 if(!chosen)return NO;
 *recognized=YES;
 mangoVideoStatus=[NSString stringWithFormat:@"原生进度 %.2f / %.2f 秒",chosen.progress,chosen.duration];
 if(chosen.consumed){mangoVideoStatus=@"原生进度：等待下一条作品";return NO;}
 if(chosen.completed>=startedAt&&chosen.completed>0&&now-chosen.completed<2.5){
  mangoAWEReadySample=chosen;mangoVideoStatus=@"原生进度：播放完成";return YES;
 }
 if(now-chosen.updated<.6)MangoHUDReport(1,MAX(0,chosen.duration-chosen.progress));
 return NO;
}
// Only positively identified static image albums use a reading interval.
 // Never infer a photo from an absent player, an unknown content type, or a timeout.
static BOOL MangoAWECheckedObject(id obj,NSString *name,id __strong *result){
 SEL sel=NSSelectorFromString(name);
 NSMethodSignature *sig=[obj methodSignatureForSelector:sel];
 if(!sig||sig.numberOfArguments!=2||sig.methodReturnType[0]!='@')return NO;
 *result=((id(*)(id,SEL))objc_msgSend)(obj,sel);return YES;
}
static BOOL MangoAWECheckedBool(id obj,NSString *name,BOOL *result){
 SEL sel=NSSelectorFromString(name);
 NSMethodSignature *sig=[obj methodSignatureForSelector:sel];
 if(!sig||sig.numberOfArguments!=2)return NO;
 const char *t=sig.methodReturnType;
 if((t[0]!='B'&&t[0]!='c')||t[1]!=0)return NO;
 *result=((BOOL(*)(id,SEL))objc_msgSend)(obj,sel);return YES;
}
// Read only known feed model interfaces, and only from the current visible item.
static BOOL MangoAWEIsModel(id model){
 Class cls=NSClassFromString(@"AWEAwemeModel");
 return model&&((cls&&[model isKindOfClass:cls])||[NSStringFromClass([model class]) hasSuffix:@"AWEAwemeModel"]);
}
static NSInteger MangoAWEInteger(id obj,NSString *name){
 SEL sel=NSSelectorFromString(name);NSMethodSignature *sig=[obj methodSignatureForSelector:sel];
 if(!sig||sig.numberOfArguments!=2)return -1;
 const char *t=sig.methodReturnType;if(t[1]!=0)return -1;
 switch(t[0]){
  case 'q':return (NSInteger)((long long(*)(id,SEL))objc_msgSend)(obj,sel);
  case 'Q':return (NSInteger)((unsigned long long(*)(id,SEL))objc_msgSend)(obj,sel);
  case 'i':return (NSInteger)((int(*)(id,SEL))objc_msgSend)(obj,sel);
  case 'I':return (NSInteger)((unsigned int(*)(id,SEL))objc_msgSend)(obj,sel);
  case 'l':return (NSInteger)((long(*)(id,SEL))objc_msgSend)(obj,sel);
  case 'L':return (NSInteger)((unsigned long(*)(id,SEL))objc_msgSend)(obj,sel);
  default:return -1;
 }
}
static NSString *MangoAWEItemID(id model){
 @try{id x=MangoAWEObject(model,@"itemID");return [x isKindOfClass:NSString.class]&&[x length]>0?x:nil;}@catch(NSException *e){return nil;}
}
static void MangoAWEInsertModel(NSMutableSet *models,id model){
 if(!MangoAWEIsModel(model))return;
 NSString *itemID=MangoAWEItemID(model);
 if(itemID)for(id previous in models)if([MangoAWEItemID(previous) isEqualToString:itemID])return;
 [models addObject:model];
}
static BOOL MangoAWECenterCell(UIView *cell,UIScrollView *scroll){
 if(!cell||cell.window!=scroll.window||![cell isDescendantOfView:scroll]||!MangoVisibleOnPage(cell))return NO;
 CGRect r=[cell convertRect:cell.bounds toView:scroll];
 return CGRectContainsPoint(r,CGPointMake(CGRectGetMidX(scroll.bounds),CGRectGetMidY(scroll.bounds)))&&r.size.height>=scroll.bounds.size.height*.45;
}
// Public older AWE feed protocol declarations expose currentCell/currentAweme
// on the feed controller and viewController.model on the cell. Resolve at runtime.
static id MangoAWEFeedController(UIScrollView *scroll){
 if(!scroll)return nil;
 NSMutableArray *candidates=[NSMutableArray array];
 if(scroll.delegate)[candidates addObject:scroll.delegate];
 for(UIResponder *r=scroll.nextResponder;r;r=r.nextResponder){
  if([r isKindOfClass:UIViewController.class])[candidates addObject:r];
  if([r isKindOfClass:UIWindow.class])break;
 }
 for(id obj in candidates){
  @try{
   NSString *name=NSStringFromClass([obj class]);
   if(![name hasPrefix:@"AWE"]||(![name containsString:@"Feed"]&&![name containsString:@"AwemeDetail"]))continue;
   if([obj isKindOfClass:UIViewController.class]){
    UIView *page=((UIViewController *)obj).viewIfLoaded;
    if(!page||page.window!=scroll.window||![scroll isDescendantOfView:page])continue;
   }
   id cell=MangoAWEObject(obj,@"currentCell");
   if([cell isKindOfClass:UIView.class]&&MangoAWECenterCell(cell,scroll))return obj;
   // A feed controller on the scroll's responder chain owns the current model.
   if([obj isKindOfClass:UIViewController.class]&&MangoAWEIsModel(MangoAWEObject(obj,@"currentAweme")))return obj;
  }@catch(NSException *e){}
 }
 return nil;
}
static id MangoAWECellModel(UIView *cell){
 if(!cell)return nil;
 @try{
  id vc=MangoAWEObject(cell,@"viewController");
  id model=MangoAWEObject(vc,@"model");
  if(MangoAWEIsModel(model))return model;
  for(NSString *key in @[@"model",@"awemeModel",@"currentAweme"]){
   model=MangoAWEObject(cell,key);if(MangoAWEIsModel(model))return model;
  }
 }@catch(NSException *e){}
 return nil;
}
static void MangoAWEAddModel(id obj,NSMutableSet *models){
 if(!obj)return;
 @try{
  NSString *name=NSStringFromClass([obj class]);
  if(![name hasPrefix:@"AWE"]&&![name hasPrefix:@"AWED"])return;
  for(NSString *key in @[@"model",@"awemeModel",@"currentAweme"]){
   id model=MangoAWEObject(obj,key);
   MangoAWEInsertModel(models,model);
  }
 }@catch(NSException *e){}
}
static UIView *MangoAWECurrentCell(UIScrollView *scroll){
 id controller=MangoAWEFeedController(scroll);
 @try{id x=MangoAWEObject(controller,@"currentCell");if([x isKindOfClass:UIView.class]&&MangoAWECenterCell(x,scroll))return x;}@catch(NSException *e){}
 if([scroll isKindOfClass:UITableView.class]){
  UITableView *table=(UITableView *)scroll;
  NSIndexPath *ip=[table indexPathForRowAtPoint:CGPointMake(CGRectGetMidX(table.bounds),CGRectGetMidY(table.bounds))];
  UIView *cell=ip?[table cellForRowAtIndexPath:ip]:nil;
  if(cell&&MangoVisibleOnPage(cell))return cell;
 }else if([scroll isKindOfClass:UICollectionView.class]){
  UICollectionView *cv=(UICollectionView *)scroll;
  NSIndexPath *ip=[cv indexPathForItemAtPoint:CGPointMake(CGRectGetMidX(cv.bounds),CGRectGetMidY(cv.bounds))];
  UIView *cell=ip?[cv cellForItemAtIndexPath:ip]:nil;
  if(cell&&MangoVisibleOnPage(cell))return cell;
 }
 // Douyin also uses custom feed cells instead of UIKit's table API.
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithArray:scroll.subviews];UIView *best=nil;CGFloat area=0;NSUInteger count=0;
 BOOL lynx=MangoDouyin()&&[NSStringFromClass(scroll.class).lowercaseString containsString:@"lynx"];
 UIView *modelCell=nil;NSString *modelID=nil;BOOL conflict=NO;CGFloat modelArea=0;
 CGPoint center=CGPointMake(CGRectGetMidX(scroll.bounds),CGRectGetMidY(scroll.bounds));
 while(queue.count&&count++<700){
  UIView *v=queue.lastObject;[queue removeLastObject];if(!MangoVisibleOnPage(v))continue;
  CGRect r=[v convertRect:v.bounds toView:scroll];
  if(v.clipsToBounds&&!CGRectIntersectsRect(r,scroll.bounds))continue;
  NSString *name=NSStringFromClass(v.class);
  if(CGRectContainsPoint(r,center)&&([name containsString:@"FeedTableViewCell"]||[name containsString:@"AwemeDetailTableViewCell"]||[name containsString:@"FeedCell"]||[name isEqualToString:@"AWEFeedViewCell"])){
   CGFloat size=r.size.width*r.size.height;
   if(size>area&&r.size.height>=scroll.bounds.size.height*.55){best=v;area=size;}
  }
  if(lynx&&CGRectContainsPoint(r,center)&&r.size.height>=scroll.bounds.size.height*.55&&r.size.width>=scroll.bounds.size.width*.65){
   id model=MangoAWECellModel(v);NSString *identity=MangoAWEItemID(model);
   if(MangoAWEIsModel(model)&&identity.length){
    if(modelID.length&&![modelID isEqual:identity])conflict=YES;
    CGFloat size=r.size.width*r.size.height;if(size>modelArea){modelCell=v;modelArea=size;modelID=identity;}
   }
  }
  [queue addObjectsFromArray:v.subviews];
 }
 return best?:(!queue.count&&!conflict?modelCell:nil);
}
static void MangoAWEFindModels(UIView *view,NSMutableSet *models,NSMutableSet<NSString *> *markers,NSUInteger depth,NSUInteger *count){
 if(!view||depth>30||(*count)++>=2200||!MangoVisibleOnPage(view))return;
 NSString *name=NSStringFromClass(view.class);
 // These are feed-specific UI classes, not arbitrary caption/user text.
 // A creator live badge is not a live work.
 if([name hasPrefix:@"AWE"]&&([name containsString:@"ImageAlbum"]||[name containsString:@"PhotoAlbum"]||[name containsString:@"PhotoText"])){
  CGRect r=CGRectIntersection([view convertRect:view.bounds toView:view.window],view.window.bounds);
  if(!CGRectIsEmpty(r)&&r.size.width*r.size.height>=view.window.bounds.size.width*view.window.bounds.size.height*.10)[markers addObject:@"albumView"];
 }
 MangoAWEAddModel(view,models);
 UIResponder *next=view.nextResponder;
 if([next isKindOfClass:UIViewController.class]){
  UIViewController *vc=(UIViewController *)next;
  if(vc.viewIfLoaded&&MangoVisibleOnPage(vc.viewIfLoaded))MangoAWEAddModel(vc,models);
 }
 for(UIView *child in view.subviews)MangoAWEFindModels(child,models,markers,depth+1,count);
}
static NSString *MangoAWECommercialText(id value){
 NSString *s=[value isKindOfClass:NSAttributedString.class]?[(NSAttributedString *)value string]:[value isKindOfClass:NSString.class]?value:nil;
 if(!s.length||s.length>512)return @"";
 return [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}
static NSUInteger MangoAWECommercialBits(NSString *raw){
 NSString *s=MangoAWECommercialText(raw);if(!s.length)return 0;
 NSString *trim=[s stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" \t\n\r›〉＞>·•：:【】[]"]];
 NSUInteger bits=0;
 if([@[@"广告",@"广告推广",@"商业广告",@"Sponsored",@"赞助"] containsObject:trim]||[s hasSuffix:@" 广告"]||[s hasSuffix:@"\n广告"]||[s hasSuffix:@" · 广告"]||[s hasSuffix:@"，广告"]||[s hasSuffix:@", 广告"]||[s hasSuffix:@"·广告"]||[s hasSuffix:@"　广告"]||[s hasSuffix:@"【广告】"])bits|=1;
 if([@[@"查看详情",@"了解详情",@"点击了解详情",@"点击查看详情",@"查看广告详情",@"查看商品详情",@"立即了解",@"立即购买",@"立即下载",@"立即领取",@"立即办理",@"去购买",@"去下单",@"立即抢购",@"领取优惠券",@"打开小程序",@"进入小游戏",@"立即试玩",@"打开游戏",@"查看商品",@"查看团购",@"立即预约"] containsObject:trim])bits|=2;
 return bits;
}
static NSUInteger MangoAWECommercialViewBits(UIView *v){
 NSUInteger bits=MangoAWECommercialBits(v.accessibilityLabel)|MangoAWECommercialBits(v.accessibilityValue);
 if([v isKindOfClass:UILabel.class]){UILabel *l=(UILabel *)v;bits|=MangoAWECommercialBits(l.text)|MangoAWECommercialBits(l.attributedText.string);}
 else if([v isKindOfClass:UIButton.class]){UIButton *b=(UIButton *)v;bits|=MangoAWECommercialBits(b.currentTitle)|MangoAWECommercialBits(b.currentAttributedTitle.string);}
 else if([v isKindOfClass:UITextView.class]){UITextView *l=(UITextView *)v;bits|=MangoAWECommercialBits(l.text)|MangoAWECommercialBits(l.attributedText.string);}
 else{NSString *n=NSStringFromClass(v.class).lowercaseString;if([n hasPrefix:@"awe"]||[n hasPrefix:@"tt"]||[n hasPrefix:@"bd"]||[n hasPrefix:@"lynx"]||[n containsString:@"label"]){@try{for(NSString *key in @[@"text",@"attributedText",@"title"]){id value=nil;if(MangoAWECheckedObject(v,key,&value))bits|=MangoAWECommercialBits(MangoAWECommercialText(value));}}@catch(NSException *e){}}}
 return bits;
}
static NSUInteger MangoAWECommercialOverlay(UIView *root,UIView *cell,UIScrollView *scroll){
 UIWindow *w=scroll.window;if(!root||!w||!cell)return 0;
 CGRect feed=CGRectIntersection([cell convertRect:cell.bounds toView:w],[scroll convertRect:scroll.bounds toView:w]);feed=CGRectIntersection(feed,w.bounds);
 if(CGRectIsNull(feed)||CGRectIsEmpty(feed))return 0;
 CGRect lower=CGRectMake(feed.origin.x,feed.origin.y+feed.size.height*.45,feed.size.width,feed.size.height*.55);
 NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:root];NSUInteger scanned=0,bits=0;
 while(q.count&&scanned++<1800){
  UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v)||MangoQuickPanelView(v)||v==mangoCountdownHUD)continue;
  if(v!=cell&&v!=root&&([v isKindOfClass:UITableViewCell.class]||[v isKindOfClass:UICollectionViewCell.class]||[NSStringFromClass(v.class) isEqualToString:@"AWEFeedViewCell"])&&![cell isDescendantOfView:v]&&![v isDescendantOfView:cell])continue;
  CGRect vr=CGRectIntersection([v convertRect:v.bounds toView:w],lower);
  if(!CGRectIsNull(vr)&&!CGRectIsEmpty(vr)){
   NSUInteger local=MangoAWECommercialViewBits(v);
   CGFloat area=vr.size.width*vr.size.height,screen=feed.size.width*feed.size.height;
   if(local&&area<screen*.23)bits|=local;
   // Custom rich-text/advertising views can expose leaf accessibility elements
   // without a UILabel. Only accept on-screen elements in the current lower feed.
   @try{NSArray *elements=v.accessibilityElements;
    if(!elements&&([NSStringFromClass(v.class).lowercaseString hasPrefix:@"awe"]||[NSStringFromClass(v.class).lowercaseString hasPrefix:@"lynx"])){
     NSInteger n=[v accessibilityElementCount];if(n>0&&n<=32){NSMutableArray *a=[NSMutableArray array];for(NSInteger i=0;i<n;i++){id e=[v accessibilityElementAtIndex:i];if(e)[a addObject:e];}elements=a;}
    }
    if([elements isKindOfClass:NSArray.class])for(id e in elements){if(![e isKindOfClass:UIAccessibilityElement.class])continue;UIAccessibilityElement *el=(UIAccessibilityElement *)e;CGRect er=[w convertRect:el.accessibilityFrame fromCoordinateSpace:w.screen.coordinateSpace];er=CGRectIntersection(er,lower);if(CGRectIsNull(er)||CGRectIsEmpty(er)||er.size.width*er.size.height>screen*.23)continue;bits|=MangoAWECommercialBits(el.accessibilityLabel)|MangoAWECommercialBits(el.accessibilityValue);}}@catch(NSException *e){}
  }
  if((bits&3)==3)break;[q addObjectsFromArray:v.subviews];
 }
 return bits;
}
static BOOL MangoAWEAdPayload(id model){
 @try{for(NSString *key in @[@"rawAdData",@"adData",@"adInfo",@"adModel",@"advertisementInfo"]){id value=nil;if(!MangoAWECheckedObject(model,key,&value)||!value||value==NSNull.null)continue;
  if([value isKindOfClass:NSDictionary.class]&&[value count]>0)return YES;
  if([value isKindOfClass:NSString.class]&&[value length]>2)return YES;
  NSString *n=NSStringFromClass([value class]).lowercaseString;if([n containsString:@"admodel"]||[n containsString:@"addata"]||[n containsString:@"adinfo"]||[n containsString:@"advertisement"])return YES;
 }}@catch(NSException *e){}return NO;
}
static void MangoAWEVisualMarkers(UIView *cell,NSMutableSet<NSString *> *markers){
 if(!cell||!cell.window)return;
 UIWindow *w=cell.window;NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:cell];NSUInteger scanned=0;
 while(q.count&&scanned++<700){UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v))continue;
 CGRect rect=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);if(CGRectIsNull(rect)||CGRectIsEmpty(rect))continue;
 NSString *n=NSStringFromClass(v.class).lowercaseString;
 CGFloat area=rect.size.width*rect.size.height,screen=w.bounds.size.width*w.bounds.size.height;
 if([n hasPrefix:@"awe"]&&area>=screen*.10&&([n containsString:@"imagealbum"]||[n containsString:@"photoalbum"]||[n containsString:@"phototext"]||[n containsString:@"albumimage"]||[n containsString:@"imagefeedview"]))[markers addObject:@"albumView"];
 if([n hasPrefix:@"awe"]&&area>=screen*.08&&([n containsString:@"videoplayerview"]||[n containsString:@"videorender"]||[n containsString:@"videoimageview"]||[n containsString:@"playercontainer"]||[n containsString:@"videocontainer"]))[markers addObject:@"videoSurface"];
 if([n hasPrefix:@"awe"]&&([n containsString:@"adfeedcell"]||[n containsString:@"feedadcell"]||[n containsString:@"advertisementcell"]||[n containsString:@"adfeedviewcell"]))[markers addObject:@"adCell"];
 NSString *label=[v isKindOfClass:UILabel.class]?((UILabel *)v).text:[v isKindOfClass:UIButton.class]?((UIButton *)v).currentTitle:nil;
 if(!label.length)label=v.accessibilityLabel;
 NSString *trim=[label stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@"";
 BOOL adText=[@[@"广告",@"广告·",@"广告推广",@"商业广告",@"Sponsored",@"赞助"] containsObject:trim]||[trim hasSuffix:@" 广告"]||[trim hasSuffix:@"\n广告"]||[trim hasSuffix:@" · 广告"];
 if(adText&&area<screen*.18)[markers addObject:@"adLabel"];
 NSUInteger commercial=MangoAWECommercialViewBits(v);if(area<screen*.23){if(commercial&1)[markers addObject:@"adLabel"];if(commercial&2)[markers addObject:@"promoAction"];}
 BOOL promoClass=NO;
 if([n hasPrefix:@"awe"]||[n hasPrefix:@"bd"]||[n hasPrefix:@"lynx"]){for(NSString *part in @[@"adlanding",@"adlink",@"adbutton",@"adcard",@"adlabel",@"adtag",@"adbanner",@"commerceanchor",@"commercecard",@"productanchor",@"productcard",@"shoppingcart",@"shopanchor",@"couponcard",@"grouponcard",@"miniprogramanchor",@"miniprogramcard",@"miniappanchor",@"miniappcard",@"minigamecard",@"gameanchor",@"gamedownload",@"downloadcard",@"promoteanchor",@"promotioncard",@"commercialanchor"]){if([n containsString:part]){promoClass=YES;break;}}}
 if(promoClass&&area>=screen*.0003)[markers addObject:@"promoComponent"];
 if([@[@"立即下载",@"立即购买",@"立即领取",@"立即办理",@"超快办理",@"点击购买",@"去购买",@"去下单",@"立即抢购",@"领取优惠券",@"打开小程序",@"进入小游戏",@"立即试玩",@"点击试玩",@"打开游戏",@"查看商品",@"查看团购",@"立即预约",@"点击了解详情"] containsObject:trim]&&area<screen*.22)[markers addObject:@"promoAction"];
 if([@[@"广告",@"广告·",@"广告推广",@"商业广告",@"Sponsored"] containsObject:[label stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@""]&&area<screen*.025)[markers addObject:@"adLabel"];
 [q addObjectsFromArray:v.subviews];}
}
static NSInteger MangoAWEMediaKind(id model){
 if(!MangoAWEIsModel(model))return 0;
 @try{
  BOOL live=NO,livePhoto=NO,text=NO;
  id room=nil,images=nil,animated=nil;
  MangoAWECheckedBool(model,@"isLive",&live);
  MangoAWECheckedObject(model,@"cellRoom",&room);
  if(live&&room&&room!=NSNull.null)return 2;
  MangoAWECheckedBool(model,@"isLivePhoto",&livePhoto);
  MangoAWECheckedBool(model,@"isNewTextMode",&text);
  MangoAWECheckedObject(model,@"albumImages",&images);
  MangoAWECheckedObject(model,@"animatedImageVideoInfo",&animated);
  NSInteger type=MangoAWEInteger(model,@"awemeType");
  BOOL album=[images isKindOfClass:NSArray.class]&&[images count]>0;
  // Douyin exposes explicit live-photo and animated-image model properties.
  // These looping image works use the reading interval, not a video end event.
  // A regular video with no positive photo/animated marker still waits for playback completion.
  if(livePhoto||animated)return 3;
  if(type==68||text||album){
   if(album)for(id image in images){id clip=nil;if(MangoAWECheckedObject(image,@"clipVideo",&clip)&&clip)return 3;}
   return 1;
  }
 }@catch(NSException *e){}
 return 0;
}
static BOOL MangoAWEModelAdFlag(id model){
 if(!MangoAWEIsModel(model))return NO;
 @try{BOOL ad=NO;return MangoAWECheckedBool(model,@"isAds",&ad)&&ad;}@catch(NSException *e){return NO;}
}
static NSInteger MangoAWEModelKind(id model){return MangoAWEModelAdFlag(model)?4:MangoAWEMediaKind(model);}
// Coupon shopping cards are distinct from ordinary product-linked videos.
static BOOL MangoDouyinFeedSurface(UIScrollView *v);
static BOOL MangoDouyinMessageSurface(UIScrollView *v);
static BOOL MangoDouyinPlayerOnSurface(UIScrollView *v);
static NSUInteger MangoCouponLabel(NSString *raw){
 if(![raw isKindOfClass:NSString.class])return 0;
 NSString *t=[[raw componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsJoinedByString:@""];
 if([@[@"领券下单",@"快来买它",@"立即购买",@"立即下单",@"去购买",@"去下单",@"马上购买",@"赶快入手",@"立即入手",@"马上入手",@"抢购",@"立即抢购"] containsObject:t])return 1;
 if([t isEqualToString:@"不感兴趣"])return 2;
 if([t isEqualToString:@"上滑继续看视频"]||[t isEqualToString:@"上滑继续观看视频"])return 4;
 if([t isEqualToString:@"查看视频"]||[t isEqualToString:@"查看视频>"]||[t isEqualToString:@"查看视频›"]||[t isEqualToString:@"查看视频＞"])return 8;
 if([t containsString:@"消费券"]&&[t containsString:@"送你"])return 16;
 if([t isEqualToString:@"运费险"]||[t hasPrefix:@"运费险"]||[t containsString:@"店铺销量"])return 32;
 if([t hasPrefix:@"¥"]||[t hasPrefix:@"￥"]||[t hasPrefix:@"券后价"])return 64;
 if([t isEqualToString:@"24小时精选热点"])return 128;
 if([t isEqualToString:@"订阅精选热点"])return 256;
 if([t containsString:@"抖音热点"]&&[t containsString:@"热点频道"])return 512;
 if([t hasPrefix:@"最高热度"])return 1024;
 return 0;
}
static BOOL MangoCouponStrong(NSUInteger flags){
 // The continuation hint can sit underneath Mango's own passive HUD.
 // Require the commerce CTA and dismiss control plus independent card evidence.
 return ((flags&3)==3&&((flags&28)||((flags&96)==96)))||
        ((flags&6)==6&&(flags&8)&&((flags&32)||(flags&64)));
}
static BOOL MangoHotCardStrong(NSUInteger flags){
 // A distinct feed card: headline plus subscription or two independent
 // supporting markers. Never infer this from a normal news video caption.
 return ((flags&128)&&(flags&256))||
        ((flags&128)&&(flags&512)&&(flags&1024)&&(flags&2))||
        ((flags&256)&&(flags&512)&&(flags&2));
}
static NSInteger MangoSpecialCardKind(NSUInteger flags){
 return MangoHotCardStrong(flags)?6:MangoCouponStrong(flags)?5:0;
}
static NSString *mangoCouponProbe=@"尚未扫描";
static NSUInteger MangoCouponMarkers(UIView *root,UIWindow *w,CGRect feedRect){
 if(!root||!w)return 0;
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:root];
 NSUInteger flags=0,visited=0;
 while(queue.count&&visited++<2200){
  UIView *v=queue.lastObject;[queue removeLastObject];
  if(v==mangoCountdownHUD||MangoQuickPanelView(v)||!MangoVisibleOnPage(v))continue;
  CGRect r=CGRectIntersection([v convertRect:v.bounds toView:w],feedRect);
  if(!CGRectIsNull(r)&&!CGRectIsEmpty(r)){
   NSUInteger bits=MangoCouponLabel(v.accessibilityLabel);
   if([v isKindOfClass:UILabel.class]){UILabel *l=(UILabel *)v;bits|=MangoCouponLabel(l.text);bits|=MangoCouponLabel(l.attributedText.string);}
   if([v isKindOfClass:UIButton.class]){UIButton *b=(UIButton *)v;bits|=MangoCouponLabel(b.currentTitle);bits|=MangoCouponLabel(b.currentAttributedTitle.string);}
   if(CGRectGetMidY(r)<CGRectGetMinY(feedRect)+feedRect.size.height*.45)bits&=(8|128|512|1024);
   if(bits){
    CGPoint p=CGPointMake(CGRectGetMidX(r),CGRectGetMidY(r));
    UIView *hit=[w hitTest:p withEvent:nil];
    BOOL onTop=hit&&(hit==v||[hit isDescendantOfView:v]);
    // Passive labels can delegate hit testing to their containing control.
    UIView *parent=v.superview;
    for(NSUInteger i=0;!onTop&&parent&&parent!=root&&parent!=w&&i<4;i++,parent=parent.superview){
     if(hit==parent){
      CGRect pr=[parent convertRect:parent.bounds toView:w];
      onTop=pr.size.height<feedRect.size.height*.55;
     }
    }
    if(mangoCountdownHUD&&hit&&(hit==mangoCountdownHUD||[hit isDescendantOfView:mangoCountdownHUD]))onTop=YES;
    // Non-interactive labels in the positively visible card need not own the hit.
    if(!onTop&&!v.userInteractionEnabled&&hit&&[hit isDescendantOfView:root]&&root!=w)onTop=YES;
    if(onTop)flags|=bits;
   }
  }
  [queue addObjectsFromArray:v.subviews];
  if(MangoSpecialCardKind(flags))break;
 }
 return flags;
}
static NSInteger MangoSpecialCard(UIScrollView *scroll,UIView *cell){
 if(!scroll.window||!MangoDouyinFeedSurface(scroll)||MangoDouyinMessageSurface(scroll)){mangoCouponProbe=@"不在推荐信息流";return 0;}
 UIWindow *w=scroll.window;
 CGRect r=CGRectIntersection([scroll convertRect:scroll.bounds toView:w],w.bounds);
 if(CGRectIsNull(r)||CGRectIsEmpty(r)||r.size.height<w.bounds.size.height*.45){mangoCouponProbe=@"信息流可见区域不足";return 0;}
 NSUInteger flags=MangoCouponMarkers(cell,w,r);
 NSInteger kind=MangoSpecialCardKind(flags);
 UIView *root=MangoPageView(w);
 if(!kind&&root&&root!=w&&root!=cell){
  flags|=MangoCouponMarkers(root,w,r);kind=MangoSpecialCardKind(flags);
 }
 if(!kind){flags|=MangoCouponMarkers(w,w,r);kind=MangoSpecialCardKind(flags);}
 BOOL special145=MangoAWECenterCell(cell,scroll)&&[NSStringFromClass(cell.class) isEqualToString:@"AWESpecialCardTemplatePureCell"]&&MangoAWEInteger(MangoAWECellModel(cell),@"awemeType")==145;
 // Observed 41.5.0 hotspot card: flags 1668 = headline + channel + heat + swipe hint.
 // These three topic-specific markers suffice even if the subscribe button
 // is drawn by a custom view and missing from accessibility/hit testing.
 if(special145&&(flags&(128|512|1024))==(128|512|1024)&&!MangoDouyinPlayerOnSurface(scroll))kind=6;
 if(!kind&&special145&&(flags&6)==6&&!MangoDouyinPlayerOnSurface(scroll))kind=7;
 mangoCouponProbe=[NSString stringWithFormat:@"%@ · 标记 %lu",kind==7?@"命中特殊推荐卡145（无可见播放器）":kind==6?@"命中24小时精选热点":kind==5?@"命中商品卡":@"未确认商品卡或热点卡",(unsigned long)flags];
 return kind;
}
static BOOL MangoAWELiveSurface(UIView *root){
 if(!root||!root.window)return NO;
 UIWindow *w=root.window;NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:root];NSUInteger count=0;
 while(q.count&&count++<350){UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v))continue;
 NSString *n=NSStringFromClass(v.class).lowercaseString;CGRect a=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);
 if(!CGRectIsNull(a)&&a.size.width>=w.bounds.size.width*.65&&a.size.height>=w.bounds.size.height*.40&&([n containsString:@"livefeedcell"]||[n containsString:@"livestreamcell"]||[n containsString:@"liverecommendcell"]||[n containsString:@"liveroomview"]||[n containsString:@"livepreviewview"]||[n containsString:@"livepreviewcell"]||[n containsString:@"livepreviewcontainer"]||[n containsString:@"livestreamview"]||[n containsString:@"livestreamcontainer"]||[n containsString:@"livefeedview"]||[n containsString:@"livefeedcontainer"]))return YES;
 [q addObjectsFromArray:v.subviews];}return NO;
}
static BOOL MangoInteractiveCard(UIView *root){
 if(!root)return NO;
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:root];NSUInteger scanned=0;
 while(queue.count&&scanned++<240){UIView *v=queue.lastObject;[queue removeLastObject];if(v.hidden||v.alpha<.01||!v.window)continue;
 NSString *n=NSStringFromClass(v.class).lowercaseString;
 if([n containsString:@"minigame"]||[n containsString:@"gamecard"]||([n containsString:@"interactive"]&&[n containsString:@"game"]))return YES;
 NSString *t=[v isKindOfClass:UILabel.class]?((UILabel *)v).text:[v isKindOfClass:UIButton.class]?((UIButton *)v).currentTitle:nil;
 if([t isEqualToString:@"结束并结算"]||[t isEqualToString:@"挑战数字华容道"])return YES;
 [queue addObjectsFromArray:v.subviews];
 }
 return NO;
}
static BOOL MangoAWEStaticPhoto(UIScrollView *scroll,CFTimeInterval now,BOOL *recognized){
 *recognized=NO;mangoStaticReady=NO;
 if(!MangoDouyin()||!scroll.window||horizontal)return NO;
 CGFloat offset=scroll.contentOffset.y,pageHeight=scroll.bounds.size.height;
 // Immediately invalidate the old timed decision when the feed moves.
 if(isfinite(mangoTimedOffset)&&fabs(offset-mangoTimedOffset)>=MAX(40,pageHeight*.45)){
  mangoStaticConfirmed=NO;mangoStaticSince=0;mangoStaticConsumed=NO;mangoStaticModel=nil;mangoStaticItemID=nil;mangoTimedAnchor=nil;mangoTimedKind=0;mangoStaticLastScan=0;mangoTimedOffset=NAN;
 }
 if(now-mangoStaticLastScan>=.40||mangoStaticLastScan==0){
  mangoStaticLastScan=now;
  UIView *cell=MangoAWECurrentCell(scroll);
  id controller=MangoAWEFeedController(scroll);
  id directModel=MangoAWECellModel(cell),controllerModel=nil;BOOL directCellModel=directModel!=nil;
  @try{controllerModel=MangoAWEObject(controller,@"currentAweme");} @catch(NSException *e){}
  if(!MangoAWEIsModel(controllerModel))controllerModel=nil;
  // Prefer the center cell's controller model. A currentAweme model is a
  // fallback, not another competing preload candidate.
  NSString *source=directModel?@"cell.viewController.model":controllerModel?@"feed.currentAweme":@"可见结构";
  if(!directModel)directModel=controllerModel;
  NSMutableSet *models=[NSMutableSet set];NSMutableSet<NSString *> *markers=[NSMutableSet set];NSUInteger count=0;
  if(directModel)MangoAWEInsertModel(models,directModel);
  else if(cell)MangoAWEFindModels(cell,models,markers,0,&count);
  if(!cell&&models.count==0){
   CGPoint center=CGPointMake(CGRectGetMidX(scroll.bounds),CGRectGetMidY(scroll.bounds));
   UIView *hit=[scroll hitTest:center withEvent:nil];
   for(UIResponder *r=hit;r;r=r.nextResponder){
    MangoAWEAddModel(r,models);if(r==scroll||[r isKindOfClass:UIWindow.class])break;
   }
  }
  if(models.count==0&&!cell){
   // Known foreground controller interfaces, without inspecting background cells.
   for(UIResponder *r=scroll;r;r=r.nextResponder){
    if([r isKindOfClass:UIViewController.class])MangoAWEAddModel(r,models);
    if([r isKindOfClass:UIWindow.class])break;
   }
  }
  id model=models.count==1?models.anyObject:nil;NSInteger kind=MangoAWEMediaKind(model);
  NSInteger cardKind=MangoSpecialCard(scroll,cell);
  NSInteger type=MangoAWEInteger(model,@"awemeType");
  MangoAWEVisualMarkers(cell,markers);
  BOOL center=MangoAWECenterCell(cell,scroll);
  BOOL adFlag=MangoAWEModelAdFlag(model);if(adFlag)[markers addObject:@"modelAdFlag"];
  BOOL currentModel=directModel&&model&&(directModel==model||([MangoAWEItemID(model) length]&&[MangoAWEItemID(model) isEqualToString:MangoAWEItemID(directModel)]));
  if(center&&currentModel&&(adFlag||MangoAWEAdPayload(model))){
   // Feed overlays (CTA and advertisement badge) can be siblings of the center cell.
   NSUInteger extra=MangoAWECommercialOverlay(cell,cell,scroll);
   UIView *scope=[controller isKindOfClass:UIViewController.class]?((UIViewController *)controller).viewIfLoaded:nil;
   if(!scope||scope.window!=scroll.window||![scroll isDescendantOfView:scope])scope=MangoPageView(scroll.window);
   if(scope&&scope!=cell&&(extra&3)!=3)extra|=MangoAWECommercialOverlay(scope,cell,scroll);
   // The commercial badge may live in a sibling window-level host. The scan
   // excludes unrelated cells and is constrained to this item's lower region.
   if((extra&3)!=3&&scope!=scroll.window)extra|=MangoAWECommercialOverlay(scroll.window,cell,scroll);
   if(extra&1)[markers addObject:@"adOverlayLabel"];
   if(extra&2)[markers addObject:@"adOverlayCTA"];
   if(MangoAWEAdPayload(model))[markers addObject:@"modelAdPayload"];
  }
  BOOL adSurface=[markers containsObject:@"adCell"]||[markers containsObject:@"adLabel"];
  BOOL promo=[markers containsObject:@"promoComponent"]||([markers containsObject:@"promoAction"]&&adFlag);
  BOOL payload=[markers containsObject:@"modelAdPayload"],overlayLabel=[markers containsObject:@"adOverlayLabel"],overlayCTA=[markers containsObject:@"adOverlayCTA"];
  BOOL corroborated=currentModel&&((adFlag&&(overlayLabel||overlayCTA||payload))||(payload&&(overlayLabel||overlayCTA))||(overlayLabel&&overlayCTA));
  // Explicit advertisement flag is valid for every current-cell media type.
   NSString *directID=MangoAWEItemID(model);
   BOOL directIdentity=directID.length>0||(controllerModel&&controllerModel==model);
   BOOL feed=center&&MangoDouyinFeedSurface(scroll)&&!MangoDouyinMessageSurface(scroll);
   BOOL directAd=feed&&currentModel&&directCellModel&&adFlag&&directIdentity;
   if(directAd)[markers addObject:@"adConfirmedCurrentModel"];
   BOOL paid=feed&&(adSurface||promo||corroborated||directAd||cardKind==5||MangoInteractiveCard(cell));
  if(paid){kind=4;[markers addObject:@"commercialConfirmed"];[markers addObject:MangoAdInstant()?@"instantSkip":@"adDelay3s"];}
  else if(adFlag){[markers addObject:center?@"adRejectedNoSurface":@"adRejectedNotCenter"];if(kind)[markers addObject:@"mediaFallbackAfterAd"];}
  if(kind==1){id images=nil;BOOL text=NO;MangoAWECheckedObject(model,@"albumImages",&images);MangoAWECheckedBool(model,@"isNewTextMode",&text);
   BOOL album=[images isKindOfClass:NSArray.class]&&[images count]>0;
   if(album)[markers addObject:@"modelAlbum"];if(text)[markers addObject:@"modelText"];
   BOOL modelPhoto=(type==68&&album)||text;
   BOOL explicitPhoto=center&&currentModel&&type==68&&![markers containsObject:@"videoSurface"]&&!MangoDouyinPlayerOnSurface(scroll);
   if(![markers containsObject:@"albumView"]&&!explicitPhoto&&(!modelPhoto||[markers containsObject:@"videoSurface"])){kind=0;[markers addObject:@"photoRejectedNoAlbumSurface"];}
   else if(explicitPhoto)[markers addObject:@"photoType68NoVisiblePlayer"];else if(modelPhoto)[markers addObject:@"photoConfirmedByModel"];
  }
 NSString *cellName=NSStringFromClass(cell.class).lowercaseString;
 if(!kind&&!cardKind&&type==163&&[cellName containsString:@"generalarticle"])cardKind=7;
 if(!kind&&!cardKind&&MangoInteractiveCard(cell))cardKind=7;
 if(cardKind&&kind!=4){mangoShareRecentAutoToken=0; mangoShareStatus=@"当前为特殊推荐卡，跳过分享辅助";kind=cardKind;[markers addObject:cardKind==7?@"specialCard145":cardKind==6?@"hotCard":@"couponCard"];if(!cell)cell=scroll;}
  // The exact feed live badges are usable even without the model.
  // A large album-specific rendering view inside the center cell also
  // provides positive photo evidence; never infer a photo merely from no player.
  BOOL exactLive=[NSStringFromClass(cell.class) isEqualToString:@"AWEFeedLiveStreamTableViewCell"];
  BOOL liveSurface=feed&&MangoAWELiveSurface(cell);
   BOOL liveFlag=NO,liveFlagRead=NO;id liveRoom=nil;
   if(currentModel){@try{liveFlagRead=MangoAWECheckedBool(model,@"isLive",&liveFlag);MangoAWECheckedObject(model,@"cellRoom",&liveRoom);}@catch(NSException *e){}}
   BOOL controllerOwnsCell=NO;@try{controllerOwnsCell=controller&&MangoAWEObject(controller,@"currentCell")==cell&&controllerModel==model;}@catch(NSException *e){}
   BOOL liveModel=feed&&currentModel&&(directCellModel||controllerOwnsCell)&&directIdentity&&liveFlag&&liveRoom&&liveRoom!=NSNull.null;
   if(liveFlagRead)[markers addObject:liveFlag?@"modelLiveFlag":@"modelLiveFalse"];
   if(liveRoom&&liveRoom!=NSNull.null)[markers addObject:@"modelLiveRoom"];
   if(feed&&exactLive)[markers addObject:@"exactLiveCell"];
   if(liveSurface)[markers addObject:@"liveSurface"];
   if(liveModel)[markers addObject:@"liveConfirmedCurrentModel"];
   if(kind!=4){
    if(feed&&(exactLive||liveSurface||liveModel))kind=2;
    else if(kind==2)kind=0;
   }
  if(!kind&&center&&[markers containsObject:@"albumView"]){kind=1;[markers addObject:@"foregroundAlbum"];}
  NSString *itemID=MangoAWEItemID(model);
  mangoCurrentFeedModel=model;mangoCurrentFeedCell=cell;mangoCurrentFeedController=controller;
  mangoCurrentFeedID=[itemID copy];mangoCurrentFeedOffset=offset;
  NSInteger rawType=-1;@try{rawType=MangoAWEInteger(model,@"awemeType");}@catch(NSException *e){}
  mangoModelProbe=[NSString stringWithFormat:@"中心项 %@ · 控制器 %@\n来源 %@ · 模型 %lu · 类型 %ld · 标记 %@ · 广告秒滑 %@",cell?NSStringFromClass(cell.class):@"未识别",controller?NSStringFromClass([controller class]):@"未识别",source,(unsigned long)models.count,(long)rawType,markers.count?[[markers allObjects] componentsJoinedByString:@","]:@"无",MangoAdInstant()?@"开":@"关"];
  static NSString *lastWorkDiagnostic=nil;
   NSString *workDiagnostic=[NSString stringWithFormat:@"%@/%@/%ld/%d/%d/%@",itemID?:@"",source,(long)kind,paid,adFlag,[[markers allObjects] sortedArrayUsingSelector:@selector(compare:)]];
   if(![lastWorkDiagnostic isEqual:workDiagnostic]){
    lastWorkDiagnostic=[workDiagnostic copy];
    if(paid||adFlag||kind==2||liveFlag||liveSurface)MangoDiagEvent(paid||adFlag?@"广告识别":@"直播识别",[NSString stringWithFormat:@"分类=%ld · 中心=%d · 当前模型=%d · 直接模型=%d · 身份=%d · %@",(long)kind,center,currentModel,directCellModel,directIdentity,mangoModelProbe]);
   }
  if(!kind){
   mangoStaticConfirmed=NO;mangoStaticSince=0;mangoTimedKind=0;
   mangoAWEContent=models.count>1?@"多个作品模型，等待":model?@"非已确认图文、动图、直播或广告":@"未匹配当前作品模型";
   return NO;
  }
  BOOL sameIdentity=itemID.length?[itemID isEqualToString:mangoStaticItemID]:(mangoStaticModel==model&&mangoTimedAnchor==cell);
  BOOL same=mangoTimedKind==kind&&sameIdentity;
  if(!same){mangoStaticConsumed=NO;mangoStaticSince=0;mangoTimedOffset=offset;}
  if(!mangoStaticConfirmed||!mangoStaticSince){mangoStaticSince=now;mangoTimedOffset=offset;}
  mangoStaticModel=model;mangoStaticItemID=[itemID copy];mangoTimedAnchor=cell;mangoStaticConfirmed=YES;mangoTimedKind=kind;
 }
 if(!mangoStaticConfirmed||(!mangoStaticModel&&!mangoTimedAnchor))return NO;
 *recognized=YES;
 if(mangoTimedKind!=4&&(!MangoOrdinaryAllowed()||!MangoSlideFeatureEnabled(mangoTimedKind==1?@"photo":mangoTimedKind==3?@"gif":@"timed"))){mangoStaticReady=NO;mangoStaticSince=now;MangoHUDHide();return NO;}
 NSString *kind=mangoTimedKind==7?@"特殊推荐卡":mangoTimedKind==6?@"精选热点卡":mangoTimedKind==5?@"商品卡":mangoTimedKind==4?@"广告":mangoTimedKind==2?@"直播":mangoTimedKind==3?@"动图":@"图文";
 mangoAWEContent=[NSString stringWithFormat:@"已确认%@",kind];
 if(mangoStaticConsumed){mangoVideoStatus=[NSString stringWithFormat:@"%@：等待下一条作品",kind];return NO;}
 double dwell=(mangoTimedKind==5||mangoTimedKind==6)?5.0:mangoTimedKind==4?(MangoAdInstant()?0.0:3.0):(double)interval;
 double remaining=MAX(0,dwell-(now-mangoStaticSince));
 mangoVideoStatus=mangoTimedKind==4&&MangoAdInstant()?@"广告：跳过":[NSString stringWithFormat:@"%@：剩余 %.1f 秒",kind,remaining];
 mangoStaticReady=remaining<=0;
 if(mangoTimedKind==4&&mangoStaticReady){if(MangoAdInstant())MangoHUDReport(5,1);else MangoHUDHide();}
 if(!mangoStaticReady)MangoHUDReport(mangoTimedKind==7?9:mangoTimedKind==6?8:mangoTimedKind==5?7:mangoTimedKind==4?5:mangoTimedKind==2?3:mangoTimedKind==3?4:2,remaining);
 return mangoStaticReady;
}
static NSHashTable *mangoTTEngines;
static __weak id mangoTTObserved;
static __weak id mangoTTConsumed;
static double mangoTTPrevious=-1,mangoTTDuration=0,mangoTTConsumedDuration=0;
static BOOL mangoTTArmed;
static BOOL mangoTTHookInstalled;
static NSString *mangoTTDetails=@"尚未采样";
static CGFloat mangoTTConsumedOffset=NAN;
@interface MangoTTSample : NSObject
@property(nonatomic) double progress;
@property(nonatomic) double duration;
@property(nonatomic) CFTimeInterval timestamp;
@property(nonatomic) CFTimeInterval lastMotion;
@end
@implementation MangoTTSample
@end
static NSMapTable *mangoTTSamples;
static NSInteger MangoTTState(id engine){
 SEL sel=NSSelectorFromString(@"playbackState");
 NSMethodSignature *sig=[engine methodSignatureForSelector:sel];
 if(!sig||sig.numberOfArguments!=2)return -1;
 const char *t=sig.methodReturnType;
 if(t[1]!=0)return -1;
 switch(t[0]){
  case 'q':return (NSInteger)((long long(*)(id,SEL))objc_msgSend)(engine,sel);
  case 'Q':return (NSInteger)((unsigned long long(*)(id,SEL))objc_msgSend)(engine,sel);
  case 'l':return (NSInteger)((long(*)(id,SEL))objc_msgSend)(engine,sel);
  case 'L':return (NSInteger)((unsigned long(*)(id,SEL))objc_msgSend)(engine,sel);
  case 'i':return (NSInteger)((int(*)(id,SEL))objc_msgSend)(engine,sel);
  case 'I':return (NSInteger)((unsigned int(*)(id,SEL))objc_msgSend)(engine,sel);
  default:return -1;
 }
}
static void MangoRememberTT(id engine){
 if(!engine)return;
 __weak id weak=engine;
 void (^record)(void)=^{id e=weak;if(!e)return;if(!mangoTTEngines)mangoTTEngines=[NSHashTable weakObjectsHashTable];[mangoTTEngines addObject:e];};
 if(NSThread.isMainThread)record();else dispatch_async(dispatch_get_main_queue(),record);
}
// Check runtime signatures before invoking SDK properties; no guessed ivar offsets.
static BOOL MangoTTReadDouble(id obj,NSString *name,double *out){
 SEL sel=NSSelectorFromString(name);
 NSMethodSignature *sig=[obj methodSignatureForSelector:sel];
 if(!sig||sig.numberOfArguments!=2)return NO;
 const char *type=sig.methodReturnType;
 if(type[0]=='d'&&type[1]==0)*out=((double(*)(id,SEL))objc_msgSend)(obj,sel);
 else if(type[0]=='f'&&type[1]==0)*out=((float(*)(id,SEL))objc_msgSend)(obj,sel);
 else return NO;
 return isfinite(*out);
}
// An additional read-only clock for the HUD. No direct playback commands,
// and no video paging decision is made using this supplemental clock.
static void MangoAWEClockHUD(UIScrollView *scroll,CFTimeInterval now){
 if(!MangoDouyin()||!scroll||horizontal||mangoHUDKind||!mangoCurrentFeedModel||
    !isfinite(mangoCurrentFeedOffset)||fabs(scroll.contentOffset.y-mangoCurrentFeedOffset)>MAX(8,scroll.bounds.size.height*.15))return;
 id model=mangoCurrentFeedModel;
 @try{
  if(MangoAWEModelKind(model)!=0||!MangoAWEObject(model,@"video"))return;
  double rawDuration=0,p=0;
  if(!MangoTTReadDouble(model,@"videoDuration",&rawDuration)||rawDuration<250)return;
  double d=rawDuration/1000.0;
  UIView *cell=mangoCurrentFeedCell;
  id vc=MangoAWEObject(cell,@"viewController");
  BOOL fromCell=MangoAWECenterCell(cell,scroll);
  BOOL read=fromCell&&(MangoTTReadDouble(cell,@"currentPlaybackTime",&p)||MangoTTReadDouble(vc,@"currentPlaybackTime",&p));
  if(!read)read=MangoTTReadDouble(mangoCurrentFeedController,@"currentPlayingTime",&p);
  if(!read||p<0||p>d+.25){mangoClockProbe=@"当前作品时钟不可读";return;}
  NSString *itemID=mangoCurrentFeedID;
  BOOL same=itemID.length?[itemID isEqualToString:mangoClockID]:mangoClockModel==model;
  if(!same){mangoClockPrevious=-1;mangoClockMotionAt=0;}
  if(mangoClockPrevious>=0&&p>mangoClockPrevious+.002&&p-mangoClockPrevious<2.5)mangoClockMotionAt=now;
  mangoClockModel=model;mangoClockID=[itemID copy];mangoClockPrevious=p;
  mangoClockProbe=[NSString stringWithFormat:@"当前作品时钟 %.2f / %.2f 秒",p,d];
  if(mangoClockMotionAt>0&&now-mangoClockMotionAt<.8&&p<d)MangoHUDReport(1,MAX(0,d-p));
 }@catch(NSException *e){mangoClockProbe=@"当前作品时钟接口异常";}
}
static UIView *MangoTTView(id obj){
 SEL sel=NSSelectorFromString(@"playerView");
 NSMethodSignature *sig=[obj methodSignatureForSelector:sel];
 if(!sig||sig.numberOfArguments!=2||sig.methodReturnType[0]!='@')return nil;
 id v=((id(*)(id,SEL))objc_msgSend)(obj,sel);
 return [v isKindOfClass:UIView.class]?v:nil;
}
// Comment media has its own center cell and never borrows the feed player's clock.
static BOOL MangoDYMediaSurface(UIScrollView *scroll){
 if(!MangoDouyin()||!scroll.window)return NO;
 UIView *cell=MangoAWECurrentCell(scroll);
 if([NSStringFromClass(cell.class).lowercaseString containsString:@"commentmediafeed"])return YES;
 for(UIResponder *p=scroll;p;p=p.nextResponder){if([NSStringFromClass(p.class).lowercaseString containsString:@"commentmediafeed"])return YES;if([p isKindOfClass:UIWindow.class])break;}return NO;
}
static BOOL MangoMediaPositiveImage(UIView *cell,BOOL *animated){
 if(!cell||!cell.window)return NO;BOOL photo=NO,video=NO;*animated=NO;
 NSMutableArray *q=[NSMutableArray arrayWithObject:cell];NSUInteger count=0;
 while(q.count&&count++<350){UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v))continue;
 NSString *n=NSStringFromClass(v.class).lowercaseString;
 CGRect a=CGRectIntersection([v convertRect:v.bounds toView:cell],cell.bounds);
 BOOL large=!CGRectIsNull(a)&&!CGRectIsEmpty(a)&&a.size.width>=cell.bounds.size.width*.60&&a.size.height>=cell.bounds.size.height*.35;
 if(large&&([n containsString:@"videoplayer"]||[n containsString:@"playerview"]||[n containsString:@"videorender"])){for(CALayer *l in v.layer.sublayers)if([l isKindOfClass:AVPlayerLayer.class]&&((AVPlayerLayer *)l).player.rate>0)video=YES;}
 if(large&&[v isKindOfClass:UIImageView.class]){UIImageView *im=(UIImageView *)v;BOOL cover=[n containsString:@"cover"]||[n containsString:@"poster"]||[n containsString:@"thumbnail"]||[n containsString:@"placeholder"];
 for(UIView *p=v.superview;p&&p!=cell;p=p.superview){NSString *pn=NSStringFromClass(p.class).lowercaseString;if([pn containsString:@"player"]||[pn containsString:@"videocover"]||[pn containsString:@"poster"])cover=YES;}
 if(!cover&&im.image&&im.image.size.width>=120&&im.image.size.height>=120){photo=YES;if(im.animationImages.count>1||im.image.images.count>1)*animated=YES;}}
 if(large&&([n containsString:@"imagealbum"]||[n containsString:@"phototext"]||[n containsString:@"photopager"]||[n containsString:@"picturebrowse"]||[n containsString:@"imagecarousel"]||[n containsString:@"photoslide"]))photo=YES;
 [q addObjectsFromArray:v.subviews];}
 return photo&&!video;
}
static BOOL MangoDYMediaReady(UIScrollView *v,CFTimeInterval now,BOOL *recognized){
 *recognized=NO;if(!MangoDYMediaSurface(v))return NO;
 UIView *cell=MangoAWECurrentCell(v);if(!cell)return NO;
 for(id e in mangoTTEngines.allObjects){@try{UIView *pv=MangoTTView(e);if(pv&&pv.window==v.window&&[pv isDescendantOfView:cell]&&MangoVisibleOnPage(pv)&&MangoTTState(e)==1)return NO;}@catch(NSException *e){}}
 id model=MangoAWECellModel(cell)?:MangoAWEObject(cell,@"model");BOOL gif=NO,photo=NO,flag=NO,explicitVideo=NO;
 @try{for(NSString *key in @[@"isGif",@"isAnimatedImage",@"isAnimatedPhoto"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){gif=YES;break;}}
 for(NSString *key in @[@"isImage",@"isPhoto",@"isImageOnly",@"isPicture"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){photo=YES;break;}}
 for(NSString *key in @[@"isVideo",@"isVideoMedia"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){explicitVideo=YES;break;}}
 }@catch(NSException *e){}
 BOOL visualGif=NO;BOOL visual=MangoMediaPositiveImage(cell,&visualGif);
 if(explicitVideo||(!photo&&!gif&&!visual))return NO;
 gif=gif||visualGif;*recognized=YES;
 static __weak UIView *prior;static CGFloat offset=NAN;static CFTimeInterval since=0;static BOOL lastGif=NO;
 CGFloat pos=horizontal?v.contentOffset.x:v.contentOffset.y;
 if(prior!=cell||!isfinite(offset)||fabs(pos-offset)>MAX(16,(horizontal?v.bounds.size.width:v.bounds.size.height)*.4)||gif!=lastGif||since<startedAt){prior=cell;offset=pos;since=now;lastGif=gif;}
 if(!MangoOrdinaryAllowed()||!MangoSlideFeatureEnabled(gif?@"gif":@"photo")){since=now;MangoHUDHide();return NO;}
 double remain=MAX(0,interval-(now-since));mangoVideoStatus=[NSString stringWithFormat:@"评论媒体 · %@ · %.1fs",gif?@"动图":@"图片",remain];mangoAWEContent=gif?@"评论区动图":@"评论区图片";if(remain>0)MangoHUDReport(gif?4:2,remain);return remain<=0;
}
static BOOL MangoTTReady(UIScrollView *scroll,BOOL *recognized){
 *recognized=NO;
 if(!MangoDouyin())return NO;
 UIWindow *w=scroll.window;
 if(!w)return NO;
 CFTimeInterval now=CACurrentMediaTime();
 if(!mangoTTSamples)mangoTTSamples=[NSMapTable weakToStrongObjectsMapTable];
 NSMutableArray<NSString *> *details=[NSMutableArray array];
 NSMutableArray *visibleActive=[NSMutableArray array],*detachedActive=[NSMutableArray array];
 NSUInteger playingCount=0,validCount=0,visibleCount=0,unknownMovingCount=0;
 id finishedCandidate=nil;
 for(id engine in mangoTTEngines.allObjects){
  @try{
   // Read times first even when playerView is nil/detached. The previous
   // implementation discarded such engines before querying their clock.
   double d=0,p=0;
   BOOL hasD=MangoTTReadDouble(engine,@"duration",&d),hasP=MangoTTReadDouble(engine,@"currentPlaybackTime",&p);
   NSInteger state=MangoTTState(engine);
   if(state==1)playingCount++;
   UIView *view=MangoTTView(engine);
   BOOL sameWindow=view&&view.window==w;
   UIView *center=MangoAWECurrentCell(scroll);BOOL media=MangoDYMediaSurface(scroll);BOOL linked=view&&((center&&[view isDescendantOfView:center])||(!media&&[view isDescendantOfView:scroll]));
   BOOL visible=sameWindow&&linked&&MangoVisibleOnPage(view);
   CGRect r=visible?CGRectIntersection([view convertRect:view.bounds toView:w],w.bounds):CGRectNull;
   BOOL large=visible&&!CGRectIsNull(r)&&!CGRectIsEmpty(r)&&r.size.width*r.size.height>=w.bounds.size.width*w.bounds.size.height*.08;
   BOOL detached=!view||!view.window;
   NSString *location=!view?@"无view":!view.window?@"未挂载":!sameWindow?@"其他窗口":large?@"可见":visible?@"小视图":@"不可见";
   BOOL valid=hasD&&hasP&&d>0.25&&p>=0&&p<=d+1;
   if(details.count<8)[details addObject:[NSString stringWithFormat:@"TT%lu %@ state=%ld t=%@/%@",(unsigned long)(details.count+1),location,(long)state,hasP?[NSString stringWithFormat:@"%.2f",p]:@"不可读",hasD?[NSString stringWithFormat:@"%.2f",d]:@"不可读"]];
   if(!valid)continue;
   validCount++;
   if(large)visibleCount++;
   MangoTTSample *sample=[mangoTTSamples objectForKey:engine];
   if(!sample){sample=[MangoTTSample new];sample.progress=p;sample.duration=d;[mangoTTSamples setObject:sample forKey:engine];}
   BOOL sameDuration=fabs(sample.duration-d)<.20;
   BOOL forward=sample.timestamp>0&&sameDuration&&now-sample.timestamp<1.0&&p>sample.progress+.002&&p-sample.progress<2.5;
   if(!sameDuration)sample.lastMotion=0;
   if(forward)sample.lastMotion=now;
   BOOL moving=sample.lastMotion>0&&now-sample.lastMotion<.7;
   if(state<0&&moving)unknownMovingCount++;
   if(engine==mangoTTObserved&&mangoTTArmed&&sameDuration){
    double edge=MIN(.50,d*.20);
    BOOL reached=p>=d&&sample.progress<d;
    BOOL looped=sample.progress>=d-edge&&p<=edge&&sample.progress-p>d*.45&&state==1;
    if((reached||looped)&&(large||(sameWindow&&visible)||(!media&&detached&&MangoAWECenterCell(center,scroll)&&MangoAWEObject(MangoAWECellModel(center),@"video"))))finishedCandidate=engine;
   }
   sample.progress=p;sample.duration=d;sample.timestamp=now;
   if(state==1&&moving){
    if(large)[visibleActive addObject:engine];
    else if(detached||(sameWindow&&visible))[detachedActive addObject:engine];
   }
  }@catch(NSException *e){if(details.count<8)[details addObject:@"TT：读取接口异常"];}
 }
 mangoTTDetails=[NSString stringWithFormat:@"有效时长 %lu · 可见 %lu · 播放中 %lu\n%@",(unsigned long)validCount,(unsigned long)visibleCount,(unsigned long)playingCount,[details componentsJoinedByString:@"\n"]];
 id chosen=nil;BOOL fallback=NO;
 // A confirmed visible player may be selected among preloaded players.
 if(visibleActive.count==1)chosen=visibleActive.firstObject;
 else if(visibleActive.count>1){*recognized=YES;mangoVideoStatus=@"TT：多个可见播放实例，等待";return NO;}
 // Detached/small internal rendering view: require exactly one playing engine,
 // actual forward time motion, and no competing unknown-state moving engine.
 else if(!MangoDYMediaSurface(scroll)&&MangoAWECenterCell(MangoAWECurrentCell(scroll),scroll)&&MangoAWEObject(MangoAWECellModel(MangoAWECurrentCell(scroll)),@"video")&&playingCount==1&&unknownMovingCount==0&&detachedActive.count==1){
  chosen=detachedActive.firstObject;fallback=YES;
 }
 if(finishedCandidate&&(!chosen||chosen==finishedCandidate)&&
    (playingCount==0||(playingCount==1&&unknownMovingCount==0))){
  chosen=finishedCandidate;
 }
 if(!chosen){
  if(validCount||playingCount){*recognized=YES;mangoVideoStatus=@"TT：等待唯一正在播放的实例";}
  return NO;
 }
 *recognized=YES;
 MangoTTSample *sample=[mangoTTSamples objectForKey:chosen];
 double d=sample.duration,p=sample.progress;
 if(chosen==mangoTTConsumed){
  CGFloat offset=horizontal?scroll.contentOffset.x:scroll.contentOffset.y;
  CGFloat page=horizontal?scroll.bounds.size.width:scroll.bounds.size.height;
  BOOL advanced=isfinite(mangoTTConsumedOffset)&&fabs(offset-mangoTTConsumedOffset)>=MAX(40,page*.55);
  BOOL fresh=p<=MIN(1.0,d*.25)||fabs(d-mangoTTConsumedDuration)>.2;
  if(advanced&&fresh&&chosen!=finishedCandidate){
   mangoTTConsumed=nil;mangoTTObserved=nil;mangoTTArmed=NO;
  }else{mangoVideoStatus=advanced?@"TT：等待新作品时间轴":@"TT：等待翻页位置变化";return NO;}
 }
 if(chosen!=mangoTTObserved){
  mangoTTObserved=chosen;mangoTTArmed=NO;
 }
 if(sample.lastMotion>0&&now-sample.lastMotion<.7)mangoTTArmed=YES;
 mangoTTDuration=d;mangoTTPrevious=p;
 mangoVideoStatus=[NSString stringWithFormat:@"TT%@ %.2f / %.2f 秒",fallback?@"唯一播放实例":@"播放进度",p,d];
 BOOL complete=mangoTTArmed&&chosen==finishedCandidate;
 if(!complete){
  MangoHUDReport(1,MAX(0,d-p));
 }
 if(complete){
  mangoTTConsumed=chosen;mangoTTConsumedDuration=d;
  mangoTTConsumedOffset=horizontal?scroll.contentOffset.x:scroll.contentOffset.y;
  mangoTTArmed=NO;mangoVideoStatus=@"TT：检测到播放完成";
 }
 return complete;
}
static CFTimeInterval mangoNoClockSince=0,mangoRecoveryScanAt=0;
static CGFloat mangoNoClockOffset=NAN;
static void resetVideo(void){
 mangoNoClockSince=0;mangoRecoveryScanAt=0;mangoNoClockOffset=NAN;
 observedPlayer=nil;observedItem=nil;videoEnded=NO;previousProgress=-1;lastProgressCheck=0;
}
static void MangoFindVideoLayers(CALayer *layer,CALayer *root,CGRect viewport,NSMutableSet<AVPlayer *> *players,NSUInteger depth,NSUInteger *count){
 if(!layer||depth>30||(*count)++>=2200||layer.hidden||layer.opacity<.01)return;
 CGRect rect=[layer convertRect:layer.bounds toLayer:root];
 CGRect visible=CGRectIntersection(rect,viewport);
 if(layer.masksToBounds&&(CGRectIsNull(visible)||CGRectIsEmpty(visible)))return;
 if([layer isKindOfClass:AVPlayerLayer.class]){
  CGFloat area=rect.size.width*rect.size.height,visibleArea=visible.size.width*visible.size.height;
  AVPlayer *p=((AVPlayerLayer *)layer).player;
  if(p.currentItem&&isfinite(area)&&isfinite(visibleArea)&&area>0&&visibleArea>=area*.55&&visibleArea>=viewport.size.width*viewport.size.height*.12)[players addObject:p];
 }
 for(CALayer *child in layer.sublayers)MangoFindVideoLayers(child,root,viewport,players,depth+1,count);
}
static NSString *mangoKSProbe=@"尚未识别快手当前作品";
static NSString *mangoKSLastContainer=@"未启动";
static __weak id mangoKSClockObject;
static __weak UIView *mangoKSCell;
static double mangoKSPrevious=-1,mangoKSDuration=0;
static CFTimeInterval mangoKSClockMotion=0,mangoKSTimedStart=0;
static CGFloat mangoKSOffset=NAN;
static NSInteger mangoKSKind=0;
static CFTimeInterval mangoKSFirstSeen=0;
static BOOL mangoKSInstant=NO;
static NSString *mangoKSClockPath=@"未匹配";
static BOOL MangoKSReadNumeric(id obj,NSString *key,double *out,BOOL *integer){
 SEL sel=NSSelectorFromString(key);NSMethodSignature *sig=[obj methodSignatureForSelector:sel];if(!sig||sig.numberOfArguments!=2)return NO;
 const char *t=sig.methodReturnType;*integer=NO;
 if(!strcmp(t,@encode(CMTime))){CMTime time=((CMTime(*)(id,SEL))objc_msgSend)(obj,sel);*out=CMTimeGetSeconds(time);return isfinite(*out);}
 if(MangoTTReadDouble(obj,key,out))return YES;
 if(t[1]==0&&strchr("qQiIlL",t[0])){NSInteger n=MangoAWEInteger(obj,key);*out=(double)n;*integer=YES;return n>=0;}
 if(t[0]=='@'){id value=MangoAWEObject(obj,key);if([value isKindOfClass:NSNumber.class]){*out=[value doubleValue];*integer=YES;return isfinite(*out);}}
 return NO;
}
static BOOL MangoKSReadClock(id obj,double *p,double *d){
 NSArray *pairs=@[@[@"duration",@"currentPlaybackTime"],@[@"duration",@"currentTime"],@[@"duration",@"currentPosition"],@[@"duration",@"playbackTime"],@[@"videoDuration",@"currentPlayTime"],@[@"videoDuration",@"currentPlaybackTime"],@[@"totalDuration",@"currentPosition"],@[@"totalTime",@"playTime"],@[@"durationMs",@"positionMs"],@[@"durationMS",@"currentPositionMS"],@[@"durationInMilliseconds",@"currentTimeInMilliseconds"],@[@"videoDurationMs",@"currentPlayTimeMs"],@[@"playableDuration",@"currentPlaybackTime"],@[@"mediaDuration",@"currentTime"],@[@"totalDuration",@"currentTime"],@[@"duration",@"position"],@[@"duration",@"currentPlayTime"],@[@"duration",@"playTime"]];
 for(NSArray *pair in pairs){NSString *dk=pair[0],*pk=pair[1];double a=0,b=0;BOOL ai=NO,bi=NO;if(!MangoKSReadNumeric(obj,dk,&a,&ai)||!MangoKSReadNumeric(obj,pk,&b,&bi))continue;
 NSString *lower=dk.lowercaseString;BOOL explicitMs=[lower hasSuffix:@"ms"]||[lower containsString:@"millisecond"];
 if(explicitMs||(ai&&bi&&a>=1000)){a/=1000;b/=1000;}
 if(a>=.25&&a<=86400&&b>=0&&b<=a+.5){*p=b;*d=a;mangoKSClockPath=[NSString stringWithFormat:@"%@/%@%@",dk,pk,explicitMs?@" (ms)":@""];return YES;}}
 return NO;
}
static UIView *MangoKSCurrentCell(UIScrollView *v){
 UIView *cell=MangoAWECurrentCell(v);if(cell)return cell;
 if([v isKindOfClass:UITableView.class]){CGFloat best=CGFLOAT_MAX;for(UITableViewCell *c in ((UITableView *)v).visibleCells){if(!MangoVisibleOnPage(c))continue;CGRect rect=[c convertRect:c.bounds toView:v];CGFloat distance=fabs(CGRectGetMidY(rect)-CGRectGetMidY(v.bounds));if(distance<best){best=distance;cell=c;}}}
 if(cell)return cell;
 CGPoint point=CGPointMake(CGRectGetMidX(v.bounds),CGRectGetMidY(v.bounds));for(UIView *p=[v hitTest:point withEvent:nil];p&&p!=v;p=p.superview){NSString *n=NSStringFromClass(p.class).lowercaseString;if(([n containsString:@"cell"]||[n containsString:@"browseitem"])&&p.bounds.size.height>=v.bounds.size.height*.55)cell=p;}return cell;
}
static BOOL MangoKSReady(UIScrollView *v,CFTimeInterval now,BOOL *recognized,BOOL adOnly){
 *recognized=NO;if(!MangoKSFeed(v)||!v.window)return NO;
 UIView *cell=MangoKSCurrentCell(v);if(!cell){mangoKSProbe=@"KSGRBrowseTableView · 未找到中心单元";return NO;}
 CGFloat offset=v.contentOffset.y;if(cell!=mangoKSCell||!isfinite(mangoKSOffset)||fabs(offset-mangoKSOffset)>MAX(25,v.bounds.size.height*.4)){
 mangoKSCell=cell;mangoKSOffset=offset;mangoKSClockObject=nil;mangoKSPrevious=-1;mangoKSDuration=0;mangoKSClockMotion=0;mangoKSTimedStart=0;mangoKSKind=0;mangoKSFirstSeen=now;mangoKSInstant=NO;}
 NSMutableArray *objects=[NSMutableArray arrayWithObject:cell];NSMutableSet<NSString *> *classes=[NSMutableSet set];NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:cell];NSUInteger scanned=0;NSInteger kind=mangoKSKind==4?4:0;BOOL instant=mangoKSInstant,explicitVideo=NO,explicitImage=NO,videoView=NO;
 while(views.count&&scanned++<350){
 UIView *view=views.lastObject;[views removeLastObject];if(!MangoVisibleOnPage(view))continue;
 NSString *name=NSStringFromClass(view.class),*n=name.lowercaseString;CGRect area=CGRectIntersection([view convertRect:view.bounds toView:v.window],v.window.bounds);
 BOOL large=!CGRectIsNull(area)&&area.size.width>=v.window.bounds.size.width*.55&&area.size.height>=v.window.bounds.size.height*.35;
 if([n containsString:@"moment"]||[n containsString:@"instantphoto"]||[n containsString:@"storyphoto"])instant=YES;
 if(!kind&&large&&([n containsString:@"livepreview"]||[n containsString:@"liverecommend"]||[n containsString:@"livefeedcell"]||[n containsString:@"liveplayer"]||[n containsString:@"livecard"]||[n containsString:@"liveroom"]))kind=3;
 if(!kind&&large&&([n containsString:@"photoatlas"]||[n containsString:@"imagepager"]||[n containsString:@"pictureviewer"]||[n containsString:@"photogallery"]||[n containsString:@"photobrowse"]||[n containsString:@"longimage"]||[n containsString:@"photolist"]||[n containsString:@"photoalbum"]||[n containsString:@"imagealbum"]||[n containsString:@"phototext"]||[n containsString:@"atlas"]||[n containsString:@"photoslide"]||[n containsString:@"imagecarousel"]||[n containsString:@"photofeed"]||[n containsString:@"picturealbum"]))kind=2;
 if([n containsString:@"player"]||[n containsString:@"playback"]||[n containsString:@"videoview"]||[n containsString:@"movie"]){[objects addObject:view];[classes addObject:name];if(large&&([n containsString:@"videoplayer"]||[n containsString:@"detailplayer"]||[n containsString:@"videorender"]||[n containsString:@"videoview"]))videoView=YES;}
 if([view isKindOfClass:UILabel.class]){NSString *t=[((UILabel *)view).text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if([@[@"广告",@"广告推广",@"商业广告",@"赞助广告"] containsObject:t?:@""])kind=4;else if(!kind&&[@[@"点击进入直播间",@"点击观看直播",@"进入直播间",@"上滑进入直播间"] containsObject:t?:@""])kind=3;else if([t isEqualToString:@"瞬间"])instant=YES;}
 [views addObjectsFromArray:view.subviews];}
 @try{id vc=MangoAWEObject(cell,@"viewController");if(vc)[objects addObject:vc];
 for(UIResponder *p=cell.nextResponder;p&&p!=v;p=p.nextResponder){if([p isKindOfClass:UIViewController.class]&&![objects containsObject:p])[objects addObject:p];}
 if(v.delegate){id c=MangoAWEObject(v.delegate,@"currentCell");if(c==cell)[objects addObject:v.delegate];}
 for(id obj in objects.copy){for(NSString *key in @[@"player",@"videoPlayer",@"mediaPlayer",@"ksPlayer",@"playerController",@"playerView",@"playbackController",@"currentPlayer",@"playerManager",@"playerCore",@"playerWrapper",@"videoPlayerController",@"playController",@"playback",@"playerAdapter",@"moviePlayer",@"renderView",@"videoView",@"photoPlayer",@"playerContainer",@"currentVideoPlayer"]){id p=MangoAWEObject(obj,key);if(p&&p!=obj&&![objects containsObject:p]&&objects.count<90){[objects addObject:p];[classes addObject:NSStringFromClass([p class])];}}}
 for(id obj in objects.copy){if(objects.count>=100)break;NSString *n=NSStringFromClass([obj class]).lowercaseString;if(![n containsString:@"player"]&&![n containsString:@"playback"])continue;
 for(NSString *key in @[@"player",@"mediaPlayer",@"videoPlayer",@"playerCore",@"playerWrapper",@"playerAdapter",@"playbackController",@"currentPlayer",@"playerController"]){id p=MangoAWEObject(obj,key);if(p&&p!=obj&&![objects containsObject:p]){[objects addObject:p];[classes addObject:NSStringFromClass([p class])];}}}}@catch(NSException *e){}
 @try{
 NSMutableArray *models=[NSMutableArray array];for(id host in @[cell,MangoAWEObject(cell,@"viewController")?:cell]){
 for(NSString *key in @[@"model",@"photo",@"feedModel",@"photoModel",@"currentPhoto",@"itemModel",@"photoInfo",@"feed",@"mediaModel",@"contentModel",@"currentItem"]){id model=MangoAWEObject(host,key);if(model&&![models containsObject:model])[models addObject:model];}}
 for(id model in models){BOOL flag=NO;
 for(NSString *key in @[@"isAd",@"isAds",@"isAdvertisement",@"isCommercialAd",@"isAdvertising",@"isPaidAd"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){kind=4;break;}}
 for(NSString *key in @[@"isMoment",@"isInstant",@"isStory"]){if(MangoAWECheckedBool(model,key,&flag)&&flag)instant=YES;}
 if(kind==4)break;
 for(NSString *key in @[@"isVideo",@"isVideoFeed",@"isVideoWork",@"isVideoPhoto",@"hasVideo"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){explicitVideo=YES;break;}}
 for(NSString *key in @[@"isImageText",@"isPhotoAtlas",@"isImageAlbum",@"isPhotoAlbum",@"isImageOnly",@"isMultiImage",@"isGif",@"isAnimatedImage",@"isTextOnly",@"isTextWork"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){explicitImage=YES;break;}}
 if(!kind)for(NSString *key in @[@"isTextOnly",@"isTextWork"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){kind=2;break;}}
 if(!kind)for(NSString *key in @[@"isGif",@"isAnimatedImage"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){kind=5;break;}}
 if(!kind)for(NSString *key in @[@"isImageText",@"isPhotoAtlas",@"isImageAlbum",@"isPhotoAlbum",@"isPhotoText",@"isImageOnly",@"isPicture",@"isImage",@"isImageFeed",@"isMultiImage",@"isPhotoWork"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){kind=2;break;}}
 if(!kind){for(NSString *key in @[@"imageList",@"photoList",@"imageItems",@"albumImages",@"atlasList",@"pictureList"]){id value=MangoAWEObject(model,key);if([value isKindOfClass:NSArray.class]&&[value count]>0){kind=2;explicitImage=YES;break;}}}
 if(!kind)for(NSString *key in @[@"isLiveStream",@"isLiveRoom",@"isLiveFeed"]){if(MangoAWECheckedBool(model,key,&flag)&&flag){kind=3;break;}}
 }}@catch(NSException *e){}
 mangoKSInstant=instant;
 if(kind==4){if(mangoKSKind!=4||!mangoKSTimedStart){mangoKSTimedStart=now;mangoKSKind=4;}*recognized=YES;double remain=MAX(0,(MangoAdInstant()?0:3)-(now-mangoKSTimedStart));mangoKSProbe=[NSString stringWithFormat:@"快手广告已确认 · %@",MangoAdInstant()?@"秒滑":@"3秒倒计时"];mangoVideoStatus=mangoKSProbe;if(remain>0)MangoHUDReport(5,remain);return remain<=0;}
 if(adOnly){*recognized=NO;return NO;}
 id chosen=nil;double progress=0,duration=0;if(kind!=3){for(id obj in objects){@try{double p=0,d=0;if(!MangoKSReadClock(obj,&p,&d))continue;if(!chosen||obj==mangoKSClockObject){chosen=obj;progress=p;duration=d;if(obj==mangoKSClockObject)break;}}@catch(NSException *e){}}}
 // Do not infer an image from a poster or an unready video clock.
 if(kind!=3&&!explicitImage&&(explicitVideo||chosen||videoView)){BOOL animated=NO;BOOL imageEvidence=MangoMediaPositiveImage(cell,&animated);if(!(kind==2||kind==5)||!imageEvidence)kind=0;else if(animated)kind=5;}
 if(kind==2||kind==5){BOOL gif=NO;BOOL visual=MangoMediaPositiveImage(cell,&gif);if(!explicitImage&&(!visual||now-mangoKSFirstSeen<1.0))kind=0;}
 if(!kind&&!chosen&&!explicitVideo&&!videoView&&explicitImage&&now-mangoKSFirstSeen>=.5){BOOL gif=NO;if(MangoMediaPositiveImage(cell,&gif))kind=gif?5:2;}
 if(!kind&&!chosen){mangoKSTimedStart=0;mangoKSKind=0;}
 if(kind){if(!MangoOrdinaryAllowed()||!MangoSlideFeatureEnabled(kind==3?@"timed":kind==5?@"gif":@"photo")){*recognized=YES;mangoKSTimedStart=now;MangoHUDHide();return NO;}if(mangoKSKind!=kind||!mangoKSTimedStart){mangoKSKind=kind;mangoKSTimedStart=now;}*recognized=YES;double remain=MAX(0,interval-(now-mangoKSTimedStart));mangoKSProbe=[NSString stringWithFormat:@"%@ · %@",NSStringFromClass(cell.class),kind==3?@"确认直播推荐":kind==5?@"确认动图":@"确认图文"];mangoVideoStatus=[NSString stringWithFormat:@"快手%@ · %.1fs",kind==3?@"直播推荐":kind==5?@"动图":@"图文",remain];if(remain>0)MangoHUDReport(kind==5?4:kind,remain);return remain<=0;}
 mangoKSKind=0;mangoKSTimedStart=0;if(chosen){BOOL same=chosen==mangoKSClockObject&&fabs(duration-mangoKSDuration)<.25;double prev=same?mangoKSPrevious:-1;if(!same)mangoKSClockMotion=0;
 if(prev>=0&&progress>prev+.002&&progress-prev<3)mangoKSClockMotion=now;
 BOOL moving=mangoKSClockMotion>0&&now-mangoKSClockMotion<1.5;
 BOOL complete=same&&moving&&((prev<duration&&progress>=duration)||(prev>=MAX(0,duration-.5)&&progress<.5&&prev-progress>duration*.5));
 mangoKSClockObject=chosen;mangoKSPrevious=progress;mangoKSDuration=duration;
 mangoKSProbe=[NSString stringWithFormat:@"%@ · %@ %.2f/%.2f · %@",NSStringFromClass(cell.class),NSStringFromClass([chosen class]),progress,duration,moving?@"实际时钟推进":@"等待时钟推进"];mangoKSProbe=[mangoKSProbe stringByAppendingFormat:@" · %@",mangoKSClockPath];
 if(moving||complete){*recognized=YES;if(!MangoSlideFeatureEnabled(@"watch")){MangoHUDHide();return NO;}mangoVideoStatus=mangoKSProbe;if(!complete)MangoHUDReport(1,MAX(0,duration-progress));return complete;}}
 mangoKSProbe=[NSString stringWithFormat:@"%@中心 %@ · 扫描 %lu · 播放候选 %@",instant?@"瞬间 · ":@"",NSStringFromClass(cell.class),(unsigned long)scanned,classes.count?[[classes allObjects] componentsJoinedByString:@","]:@"无"];if(instant){*recognized=YES;mangoVideoStatus=now-mangoKSFirstSeen>8?@"快手瞬间 · 未取得有效媒体时钟，等待手动切换":mangoKSProbe;}return NO;
}
static BOOL readyForVideoPage(UIScrollView *v,CFTimeInterval now){
 if(now<mangoVideoCooldown||now-lastProgressCheck<.16)return NO;
 lastProgressCheck=now;
 MangoHUDClearSample();
 BOOL ksRecognized=NO;BOOL ksReady=MangoKSReady(v,now,&ksRecognized,NO);if(ksRecognized)return ksReady;
 if(MangoKSFeed(v)){mangoVideoStatus=mangoKSProbe?:@"快手：等待真实作品识别";return NO;}
 BOOL media=MangoDYMediaSurface(v);
 if(!media){BOOL recognized=NO;BOOL ready=MangoAWEStaticPhoto(v,now,&recognized);if(recognized)return ready;}
 else{BOOL recognized=NO;BOOL ready=MangoDYMediaReady(v,now,&recognized);if(recognized)return ready;}
 if(!MangoSlideFeatureEnabled(@"watch")){MangoHUDHide();return NO;}
 BOOL aweRecognized=NO;BOOL aweReady=!media&&MangoAWEReady(v,now,&aweRecognized);
 if(aweRecognized)return aweReady;
 BOOL ttRecognized=NO;BOOL ttReady=MangoTTReady(v,&ttRecognized);
 if(ttReady)return YES;
 if(ttRecognized&&mangoHUDKind)return NO;
 UIWindow *w=v.window;UIView *page=MangoPageView(w);
 if(!w||!page)return NO;
 NSMutableSet<AVPlayer *> *players=[NSMutableSet set];
 NSUInteger count=0;
 // Search the actual window: many feed apps render video outside the navigation leaf.
 UIView *owner=media?MangoAWECurrentCell(v):v;if(owner)MangoFindVideoLayers(owner.layer,w.layer,w.bounds,players,0,&count);
 for(AVPlayer *candidate in players)MangoRememberPlayer(candidate);
 AVPlayer *p=nil;
 if(players.count==1)p=players.anyObject;
 else if(players.count>1){
  // Never guess between several playing/preloaded videos.
  NSMutableArray<AVPlayer *> *playing=[NSMutableArray array];
  for(AVPlayer *candidate in players)if(candidate.rate>0)[playing addObject:candidate];
  if(playing.count==1)p=playing.firstObject;
  else if(playing.count==0&&observedPlayer&&[players containsObject:observedPlayer]&&videoEnded)p=observedPlayer;
 }
 if(!media&&!MangoDouyin()&&!MangoKuaishou()&&!p&&players.count==0){
  // Some applications render an AVPlayer through a custom view instead of AVPlayerLayer.
  // Only accept an unambiguous active video player; never use an audio-only or preloading item.
  NSMutableArray<AVPlayer *> *running=[NSMutableArray array];
  for(AVPlayer *candidate in mangoPlayers.allObjects){
   if(candidate.currentItem&&candidate.rate>0&&candidate.timeControlStatus==AVPlayerTimeControlStatusPlaying&&MangoHasVideo(candidate.currentItem))[running addObject:candidate];
  }
  if(running.count==1)p=running.firstObject;
  else if(running.count==0&&observedPlayer.currentItem==observedItem&&observedItem&&MangoHasVideo(observedItem))p=observedPlayer;
 }
 if(!p){
 CGFloat offset=v.contentOffset.y;if(!isfinite(mangoNoClockOffset)||fabs(offset-mangoNoClockOffset)>MAX(24,v.bounds.size.height*.30)){mangoNoClockOffset=offset;mangoNoClockSince=now;mangoRecoveryScanAt=0;}
 if(!mangoNoClockSince)mangoNoClockSince=now;
 if(now-mangoNoClockSince>=2&&now-mangoRecoveryScanAt>=1){mangoRecoveryScanAt=now;mangoStaticLastScan=0;mangoTTObserved=nil;mangoTTArmed=NO;BOOL recognized=NO;BOOL ready=!media&&MangoAWEStaticPhoto(v,now,&recognized);if(recognized)return ready;}
 mangoVideoStatus=[NSString stringWithFormat:@"重新识别当前作品 %.1fs · 原生 %lu · AV %lu · TT %lu",now-mangoNoClockSince,(unsigned long)mangoAWECallbacks,(unsigned long)players.count,(unsigned long)mangoTTEngines.count];
 return NO;}
 mangoNoClockSince=0;mangoRecoveryScanAt=0;mangoNoClockOffset=NAN;
 AVPlayerItem *item=p.currentItem;
 if(!item||item==mangoConsumedItem){mangoVideoStatus=@"等待下一条视频";return NO;}
 if(p!=observedPlayer||item!=observedItem){observedPlayer=p;observedItem=item;videoEnded=NO;previousProgress=-1;}
 double duration=CMTimeGetSeconds(item.duration),progress=CMTimeGetSeconds(p.currentTime);
 // Completion notification is authoritative even if duration is indefinite.
 NSNumber *endedAt=[mangoEndTimes objectForKey:item];
 if(videoEnded||(endedAt&&endedAt.doubleValue>=startedAt&&now-endedAt.doubleValue<=2.0)){mangoVideoStatus=@"已收到播放完成信号";return YES;}
 if(!isfinite(duration)||duration<=0||!isfinite(progress)||progress<0){
  mangoVideoStatus=@"时长暂不可读，等待播放结束";return NO;
 }
 mangoVideoStatus=[NSString stringWithFormat:@"已播放 %.1f / %.1f 秒",progress,duration];
 BOOL reached=progress>=duration;
 BOOL looped=previousProgress>=MAX(0.0,duration-.30)&&previousProgress>progress&&progress<=.30&&duration>=1&&p.rate>0;
 previousProgress=progress;
 if(!reached&&!looped)MangoHUDReport(1,MAX(0,duration-progress));
 return reached||looped;
}
static void MangoCustomEnd(void);
// Separate native comment-list authorization from video-feed autoplay.
static __weak UIScrollView *mangoDYReadingComment;
static void stop(void){
 mangoDYReadingComment=nil;
 MangoCustomEnd();
 mangoCustomHost=nil;mangoCustomEngine=nil;mangoCustomAX=nil;mangoCustomSteps=0;mangoCustomNext=0;mangoCustomLast=0;mangoCustomPaged=NO;mangoCustomPageRemaining=0;mangoCustomUnverifiedTravel=0;mangoCustomUnverifiedSince=0;
 MangoClearShareResume();
 if(mangoSharePendingToken){mangoSharePendingToken=0;mangoSharePendingUntil=0;mangoShareProbeGeneration++;}
 MangoHUDHide();MangoHUDClearSample();
 mangoNovelBottomSince=0;mangoNovelDeadline=0;mangoNovelNextScan=0;mangoNovelTransitionAt=0;mangoNovelRemaining=0;
 mangoNovelNextButton=nil;mangoNovelWindow=nil;mangoNovelPage=nil;mangoNovelOldScroll=nil;mangoNovelScrollClass=nil;mangoForegroundSession=nil;mangoRunningSession=nil;mangoInterruptedSession=nil;mangoHUDReacquiring=NO;mangoHUDPaused=NO;mangoHUDForceNext=NO;mangoHUDTouchPending=NO;mangoHUDTouch=nil;mangoManualContinuation=nil;[mangoDisplayLink invalidate]; mangoDisplayLink=nil; active=nil; last=0; nextPage=0; startedAt=0; stalledSince=0; pageFailures=0; lastPageTarget=NAN; mangoConsumedItem=nil;mangoVideoCooldown=0;mangoTTObserved=nil;mangoTTConsumed=nil;mangoTTPrevious=-1;mangoTTDuration=0;mangoTTArmed=NO;mangoTTConsumedOffset=NAN;[mangoTTSamples removeAllObjects];
 mangoStaticModel=nil;mangoStaticItemID=nil;mangoStaticSince=0;mangoStaticLastScan=0;mangoStaticConfirmed=NO;mangoStaticConsumed=NO;mangoStaticReady=NO;mangoTimedKind=0;mangoTimedOffset=NAN;mangoTimedAnchor=nil;
 mangoCurrentFeedModel=nil;mangoCurrentFeedCell=nil;mangoCurrentFeedController=nil;mangoCurrentFeedID=nil;mangoCurrentFeedOffset=NAN;
 mangoClockModel=nil;mangoClockID=nil;mangoClockPrevious=-1;mangoClockMotionAt=0;
 resetVideo(); }
static NSDictionary *config(void){
 CFPreferencesAppSynchronize((__bridge CFStringRef)Domain);
 id legacyApps=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Apps"),(__bridge CFStringRef)Domain));
 id legacyEnabled=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("Enabled"),(__bridge CFStringRef)Domain));
 NSDictionary *snapshot=MangoSharedSnapshot(Domain);
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 NSDictionary *apps=[snapshot[@"Apps"] isKindOfClass:NSDictionary.class]?snapshot[@"Apps"]:nil;
 id stored=bid.length?apps[bid]:nil;
 if(!snapshot&&![stored isKindOfClass:NSDictionary.class]&&[legacyApps isKindOfClass:NSDictionary.class]&&bid.length)stored=legacyApps[bid];
 BOOL allApps=[snapshot[@"AllApps"] boolValue];
 id enabled=snapshot[@"Enabled"]?:legacyEnabled;
 BOOL video=[@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif",@"com.kuaishou.nebula",@"com.smile.gifmaker",@"com.tencent.weishi"] containsObject:bid?:@""];
 BOOL hasSelection=[stored isKindOfClass:NSDictionary.class];
 BOOL knownConfig=snapshot!=nil||[legacyApps isKindOfClass:NSDictionary.class]||[legacyEnabled isKindOfClass:NSNumber.class];
 NSMutableDictionary *d=[@{@"enabled":@(allApps),@"mode":@(video?4:0),@"speed":@65,@"interval":@10,@"sensitivity":@3.0} mutableCopy];
 if(hasSelection){
  if(!stored[@"enabled"])d[@"enabled"]=@YES;
  for(NSString *key in d.allKeys){id value=stored[key];if([value isKindOfClass:NSNumber.class]&&isfinite([value doubleValue]))d[key]=value;}
 }
 id localSpeed=MangoAppOption(bid,@"speed");if([localSpeed isKindOfClass:NSNumber.class])d[@"speed"]=localSpeed;
 // Migrate the old default timed video mode. Explicit selections made in the new settings are retained.
 if(video&&[d[@"mode"] integerValue]==1&&![stored[@"modeExplicit"] boolValue])d[@"mode"]=@4;
 BOOL globalOff=[enabled isKindOfClass:NSNumber.class]&&![enabled boolValue];
 if(!hasSelection&&mangoSessionOptIn&&!globalOff)d[@"enabled"]=@YES;
 if(globalOff)d[@"enabled"]=@NO;
 if([d[@"sensitivity"] doubleValue]==1.0||[d[@"sensitivity"] doubleValue]==1.8)d[@"sensitivity"]=@3.0;
 d[@"floatSelected"]=@(hasSelection?(!stored[@"enabled"]||[stored[@"enabled"] boolValue]):allApps);
 d[@"selectionMissing"]=@(!allApps&&!hasSelection&&!globalOff);
 d[@"configStatus"]=globalOff?@"总开关关闭":hasSelection?([d[@"enabled"] boolValue]?@"已读取应用启用配置":@"已读取应用关闭配置"):allApps?@"全局全选 · 未列出应用默认启用":knownConfig?@"未读到当前应用的勾选记录":@"未读到共享配置";
 // Discard persisted local overrides left by experimental versions. Use only current-session adjustments.
 if(mangoSessionMode>=0)d[@"mode"]=@(mangoSessionMode);
 if(MangoKuaishou()){id selected=[NSUserDefaults.standardUserDefaults objectForKey:@"MangoKSMode"];if([selected isKindOfClass:NSNumber.class]&&[@[@0,@1,@4] containsObject:selected])d[@"mode"]=selected;}
 if(mangoSessionInterval>=2)d[@"interval"]=@(mangoSessionInterval);
 {
  id local=MangoAppOption(bid,@"interval");
  if([local isKindOfClass:NSNumber.class]&&isfinite([local doubleValue])&&[local doubleValue]>=2&&[local doubleValue]<=4000)d[@"interval"]=local;
 }
 if(MangoPhotosProcess()){d[@"mode"]=@4;id p=MangoAppOption(bid,@"photoInterval");d[@"interval"]=p?:@5;}
 if(MangoNovelApp()&&mangoSessionMode<0){id novel=MangoAppOption(bid,@"novelMode");if(novel?[novel boolValue]:[NSUserDefaults.standardUserDefaults boolForKey:MangoNovelModeKey])d[@"mode"]=@5;}
 if(MangoKuaishou()&&[d[@"mode"] integerValue]==1&&MangoWatchEnabled())d[@"mode"]=@4;
 if(!MangoDouyin()&&!MangoNovelApp()&&!MangoKuaishou()){id timed=MangoAppOption(bid,@"timed");if(timed&&[d[@"mode"] integerValue]!=3){if([timed boolValue])d[@"mode"]=@1;else if([d[@"mode"] integerValue]==1){id base=MangoAppOption(bid,@"baseMode");d[@"mode"]=[base integerValue]==4?@4:@0;}}}
 if(!MangoPhotosProcess()&&!MangoNovelApp()){id selected=MangoAppOption(bid,@"executionMode");if([@[@0,@1,@4] containsObject:selected?:@(-1)])d[@"mode"]=selected;}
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
 // Do not classify a background Preferences controller retained in the navigation stack
 // as the visible panel. For a container, check the foreground hit view instead.
 if(depth==0){
  UIWindow *w=view.window;CGRect r=CGRectIntersection([view convertRect:view.bounds toView:w],w.bounds);
  if(!CGRectIsNull(r)&&!CGRectIsEmpty(r)){
   for(NSNumber *fraction in @[@.28,@.5,@.72]){
    CGPoint point=CGPointMake(CGRectGetMidX(r),CGRectGetMinY(r)+r.size.height*fraction.doubleValue);
    UIView *hit=[w hitTest:point withEvent:nil];if(MangoOwnPanel(hit))return YES;
   }
  }
 }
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
// A nested/custom navigation controller may not be UIKit's reported visible leaf.
static UIView *MangoTouchedPage(UIView *v,UIWindow *w){
 if(v.window==w){
  for(UIResponder *r=v;r;r=r.nextResponder){
   if([r isKindOfClass:UIViewController.class]){
    UIView *page=((UIViewController *)r).viewIfLoaded;
    if(page.window==w&&(v==page||[v isDescendantOfView:page]))return page;
   }
  }
 }
 return MangoPageView(w);
}
static BOOL MangoVisibleOnPage(UIView *v){
 if(!v.window)return NO;
 CGRect visible=[v convertRect:v.bounds toView:v.window];
 for(UIView *p=v;p;p=p.superview){
  if(p.hidden||p.alpha<.01)return NO;
  if(p.clipsToBounds)visible=CGRectIntersection(visible,[p convertRect:p.bounds toView:v.window]);
  if(CGRectIsEmpty(visible)||CGRectIsNull(visible))return NO;
 }
 return CGRectIntersectsRect(visible,v.window.bounds);
}
// Telegram and its forks borrow a hidden ListViewScroller's pan recognizer
// onto the visible ListView host. Validate the actual host rather than its hidden engine.
static BOOL MangoTelegramProcess(void){
 NSString *bid=NSBundle.mainBundle.bundleIdentifier.lowercaseString;
 return [bid containsString:@"telegram"]||[bid containsString:@"telegraph"]||[bid containsString:@"swiftgram"];
}
static BOOL MangoWechatProcess(void){return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.tencent.xin"];}
static NSString *mangoTGProbe=@"尚未扫描";
static BOOL MangoTelegramScroller(UIScrollView *v){
 if(!v||!MangoTelegramProcess())return NO;NSString *n=NSStringFromClass(v.class).lowercaseString;
 if([n containsString:@"scrolltotop"]||[v isKindOfClass:UITextView.class]||[n containsString:@"inputtext"])return NO;
 if([n containsString:@"listviewscroller"]||[n containsString:@"listviewscrollview"]||[n containsString:@"chatlistscroll"]||[n containsString:@"chathistoryscroll"])return YES;
 UIView *host=v.panGestureRecognizer.view;if(!host||host==v||host.window!=v.window)return NO;
 NSString *h=NSStringFromClass(host.class).lowercaseString,*delegate=NSStringFromClass([(id)v.delegate class]).lowercaseString;
 return [h containsString:@"listview"]||[h containsString:@"chathistory"]||[delegate containsString:@"listview"]||[delegate containsString:@"chathistory"];
}
static UIView *MangoScrollHost(UIScrollView *v){
 if(MangoTelegramScroller(v)){
  UIView *host=v.panGestureRecognizer.view;
  if(host&&host!=v&&host.window==v.window)return host;
  for(UIView *p=v.superview;p;p=p.superview)if(p.window==v.window&&!p.hidden&&p.alpha>=.01&&p.bounds.size.width>=60&&p.bounds.size.height>=60)return p;
  return v.superview;
 }
 return v;
}
static UIScrollView *MangoPanOwner(UIPanGestureRecognizer *g){
 UIScrollView *v=[mangoPanOwners objectForKey:g];
 if(v&&v.panGestureRecognizer==g)return v;
 if([g.view isKindOfClass:UIScrollView.class]&&((UIScrollView *)g.view).panGestureRecognizer==g)return (UIScrollView *)g.view;
 // A Telegram scroller is a direct child of its visible gesture host.
 if(MangoTelegramProcess()&&g.view){NSMutableArray<UIView *> *q=[NSMutableArray arrayWithArray:g.view.subviews];NSUInteger scanned=0;while(q.count&&scanned++<1800){UIView *child=q.lastObject;[q removeLastObject];if([child isKindOfClass:UIScrollView.class]&&MangoTelegramScroller((UIScrollView *)child)&&((UIScrollView *)child).panGestureRecognizer==g)return (UIScrollView *)child;[q addObjectsFromArray:child.subviews];}}
 return nil;
}
static BOOL MangoQuickPanelView(UIView *v){
 Class cls=NSClassFromString(@"MangoQuickPanel"),sheet=NSClassFromString(@"MangoGlassSheet"),preview=NSClassFromString(@"MangoMemoImagePreview");
 for(UIResponder *r=v;r;r=r.nextResponder)if((cls&&[r isKindOfClass:cls])||(sheet&&[r isKindOfClass:sheet])||(preview&&[r isKindOfClass:preview]))return YES;
 return NO;
}
static BOOL MangoImageEditClass(id obj){
 if(!obj)return NO;NSString *n=NSStringFromClass([obj class]).lowercaseString;
 if([obj isKindOfClass:UIImagePickerController.class]||[obj isKindOfClass:UIDocumentPickerViewController.class]||[obj isKindOfClass:UIActivityViewController.class])return YES;
 for(NSString *s in @[@"phpickerviewcontroller",@"photopicker",@"photoedit",@"imageedit",@"photoeditor",@"imageeditor",@"photocrop",@"imagecrop",@"cropview",@"cropcontroller",@"pucrop",@"puadjustment",@"pueediting",@"puediting",@"piedit",@"peediting",@"markupview",@"markupcontroller",@"pumarkup",@"pxphotoedit"])if([n containsString:s])return YES;
 return NO;
}
// Native transient menus own their interaction and key-window lifecycle.
// Do not traverse, reparent or relayout app content while one is presented.
static CFTimeInterval mangoNativeMenuUntil=0;
static BOOL mangoNativeMenuWasActive=NO;
static BOOL MangoNativeMenuClass(id obj){
 if(!obj)return NO;NSString *n=NSStringFromClass([obj class]).lowercaseString;
 for(NSString *k in @[@"aiopopmenu",@"popmenuwindow",@"popupmenu",@"messagecontextmenu",@"contextmenu",@"textselection",@"selectionmenu",@"mmmenuwindow",@"mmmenupopup",@"mmmessagecontextmenu",@"uicalloutbar",@"uieditmenu",@"uicontextmenu",@"contextmenupresentation",@"contextmenuwindow",@"_uimenuwindow",@"uitextselection",@"textselectionview",@"textselectionhandle",@"textloupe",@"selectiongrabber",@"textmagnifier",@"mmtextselect",@"mmselecttext"])if([n containsString:k])return YES;
 return NO;
}
static BOOL MangoNativeMenuActive(void){
 BOOL visible=NO;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(![scene isKindOfClass:UIWindowScene.class]||scene.activationState==UISceneActivationStateBackground||scene.activationState==UISceneActivationStateUnattached)continue;
  for(UIWindow *w in ((UIWindowScene *)scene).windows){
   if(w.hidden||w.alpha<.01)continue;
   if(MangoNativeMenuClass(w)||MangoNativeMenuClass(w.rootViewController)||(!MangoVideoControlOwns(w)&&w.isKeyWindow&&w.windowLevel>UIWindowLevelNormal+1&&![NSStringFromClass(w.class) hasPrefix:@"Mango"]&&![NSStringFromClass(w.class).lowercaseString containsString:@"keyboard"]&&![NSStringFromClass(w.class).lowercaseString containsString:@"texteffects"])){visible=YES;break;}
  }if(visible)break;
 }
 CFTimeInterval now=CACurrentMediaTime();if(visible)mangoNativeMenuUntil=now+.30;
 BOOL menuProtected=visible||now<mangoNativeMenuUntil;
 if(menuProtected!=mangoNativeMenuWasActive){mangoNativeMenuWasActive=menuProtected;MangoDiagEvent(@"原生交互保护",menuProtected?@"原生菜单活动 · 暂停芒果刷新":@"原生菜单退出 · 恢复悬浮，不自动启动滑动");}
 return menuProtected;
}
static BOOL MangoNativeMenuTouch(UIEvent *event){
 if(MangoNativeMenuActive())return YES;
 if(event.type!=UIEventTypeTouches)return NO;
 for(UITouch *t in event.allTouches){
  if(MangoNativeMenuClass(t.window))return YES;
  for(UIView *v=t.view;v;v=v.superview)if(MangoNativeMenuClass(v))return YES;
 }
 return NO;
}
static BOOL MangoWechatSelectionClass(id obj){
 if(!MangoWechatProcess()||!obj)return NO;if(MangoNativeMenuClass(obj))return YES;NSString *n=NSStringFromClass([obj class]).lowercaseString;
 for(NSString *k in @[@"textselection",@"textloupe",@"selectionhandle",@"selectiongrabber",@"textmagnifier",@"editmenu",@"uicalloutbar",@"uicontextmenu",@"contextmenupresentation",@"mmmenupopup",@"mmtextselect",@"mmselecttext",@"mmmessagecontextmenu"])if([n containsString:k])return YES;return NO;
}
static BOOL MangoWechatSelectionWindow(UIWindow *w){
 if(!MangoWechatProcess()||!w)return NO;if(MangoNativeMenuActive())return YES;for(UIWindow *win in w.windowScene.windows){if(win.hidden||win.alpha<.01)continue;NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:win];NSUInteger count=0;while(q.count&&count++<900){UIView *v=q.lastObject;[q removeLastObject];if(v.hidden||v.alpha<.01)continue;if(MangoWechatSelectionClass(v)&&v.window&&MangoVisibleOnPage(v))return YES;[q addObjectsFromArray:v.subviews];}}return NO;
}
static BOOL MangoTextInputSurface(UIView *v){
 for(UIView *p=v;p;p=p.superview){
  if([p isKindOfClass:UITextField.class]||([p isKindOfClass:UITextView.class]&&((UITextView *)p).editable))return YES;
  NSString *n=NSStringFromClass(p.class).lowercaseString;
  if([n containsString:@"textselection"]||[n containsString:@"textloupe"]||[n containsString:@"textinput"]||[n containsString:@"texteditor"]||[n containsString:@"textfield"]||[n containsString:@"contenteditable"]||[n containsString:@"attachmentpicker"]||[n containsString:@"filepicker"])return YES;
  if(p.isFirstResponder&&[p conformsToProtocol:@protocol(UITextInput)])return YES;
 }return NO;
}
static BOOL MangoEditingSurface(UIView *v){
 if(MangoQuickPanelView(v)||MangoTextInputSurface(v))return YES;
 for(UIResponder *r=v;r;r=r.nextResponder)if(MangoNativeMenuClass(r)||MangoWechatSelectionClass(r))return YES;for(UIView *p=v;p;p=p.superview)if(MangoNativeMenuClass(p)||MangoWechatSelectionClass(p))return YES;
 for(UIResponder *r=v;r;r=r.nextResponder)if(MangoImageEditClass(r))return YES;
 for(UIView *p=v;p;p=p.superview)if(MangoImageEditClass(p))return YES;
 return NO;
}
// Scoped media viewer protection, never treat a normal Douyin feed image as an editor.
static BOOL MangoPhotosOneUp(id obj){NSString *n=NSStringFromClass([obj class]).lowercaseString;return [n containsString:@"puoneup"]||[n containsString:@"pxoneup"];}
static id MangoPhotosResolveAsset(id obj){
 if(!obj)return nil;Class cls=NSClassFromString(@"PHAsset");
 @try{if(cls&&[obj isKindOfClass:cls])return obj;for(NSString *key in @[@"currentAsset",@"displayedAsset",@"asset",@"currentAssetReference",@"assetReference"]){id a=MangoAWEObject(obj,key);if(cls&&[a isKindOfClass:cls])return a;id p=MangoAWEObject(a,@"asset");if(cls&&[p isKindOfClass:cls])return p;}}@catch(NSException *e){}return nil;
}
static BOOL MangoPreviewSurfaceName(NSString *name){
 NSString *n=name.lowercaseString;
 if(!n.length||[n containsString:@"cell"]||[n containsString:@"thumbnail"]||[n containsString:@"avatar"]||[n containsString:@"button"]||[n containsString:@"picker"]||[n containsString:@"edit"])return NO;
 for(NSString *part in @[@"imagebrowser",@"imagepreview",@"imageviewer",@"photobrowser",@"photopreview",@"photoviewer",@"picturebrowser",@"picturepreview",@"pictureviewer",@"mediabrowser",@"mediapreview",@"videopreview",@"imagegallery",@"photogallery",@"largeimage",@"bigimage",@"imagebrowsing",@"photozoom",@"imagezoom",@"commentimageviewer",@"commentimagebrowser",@"commentimagepreview"])if([n containsString:part])return YES;
 return NO;
}
static BOOL MangoProtectedMediaClass(id obj,NSString *bid){
 if(!obj)return NO;NSString *n=NSStringFromClass([obj class]).lowercaseString;
 if([obj isKindOfClass:UIImagePickerController.class]||[n containsString:@"phpickerviewcontroller"]||[n containsString:@"photopicker"]||[n containsString:@"mangolocalvideopreview"]||[n containsString:@"mangomemoimagepreview"])return YES;
 if(MangoImageEditClass(obj))return YES;
 if([bid isEqualToString:@"com.ss.iphone.ugc.Aweme"]&&MangoPreviewSurfaceName(n))return YES;
 if([bid isEqualToString:@"com.tencent.xin"])for(NSString *key in @[@"imagecrop",@"photocrop",@"imageadjust",@"photoadjust",@"imagepaint",@"photopaint",@"imagegraffiti",@"photograffiti",@"imagemosaic",@"photomosaic",@"imageclipping",@"photoediting",@"imageediting",@"imagedoodle",@"photodoodle",@"imageedit",@"photoedit",@"imageeditor",@"photoeditor",@"mmediting",@"mmcrop",@"mmgraffiti",@"mmdoodle",@"mmmosaic",@"wccrop",@"wcimageedit",@"wcphotoedit",@"wcpictureedit",@"imageedittool",@"imageeditcanvas"])if([n containsString:key])return YES;
 if([bid isEqualToString:@"com.openai.chat"]){for(NSString *key in @[@"attachmentcarousel",@"attachmentpreview",@"imagecarousel",@"imagegallery",@"imageviewer",@"imagepreview",@"photopreview",@"mediaattachment",@"mediagallery",@"uploadpreview",@"imagezoom",@"quicklook"])if([n containsString:key])return YES;}
 for(NSString *key in @[@"imagepreviewcontroller",@"imagepreviewviewcontroller",@"imagebrowsercontroller",@"imageviewercontroller",@"photopreviewcontroller",@"photopreviewviewcontroller",@"photoviewercontroller",@"photobrowsercontroller",@"picturepreviewcontroller",@"picturebrowsercontroller",@"mediapreviewcontroller",@"mediaeditorcontroller",@"qlpreviewcontroller",@"attachmentpreviewcontroller",@"qqimagepreview",@"qqphotobrowser",@"photoeditingcontroller",@"imagecropcontroller"])if([n containsString:key])return YES;
 if([bid isEqualToString:@"com.apple.mobileslideshow"]){
  for(NSString *key in @[@"puphotossharing",@"puphotosgrid",@"pxphotosview"])if([n containsString:key])return YES;
   if(!MangoPhotosEnabled())for(NSString *key in @[@"puoneupphotos",@"puoneup",@"pxoneup",@"puassetview"])if([n containsString:key])return YES;
 }
 if([bid isEqualToString:@"com.tencent.xin"]){
  for(NSString *key in @[@"mmimagepreview",@"mmimagebrowser",@"mmphotobrowser",@"mmphotoedit",@"mmimageedit",@"mmassetpreview",@"mmmediabrowser",@"mmmediaedit",@"mmfullimage",@"mmimageviewcontroller",@"wcpictureview",@"chatimagepreview",@"imagebrowsercontroller",@"imagepreviewcontroller",@"photobrowsercontroller",@"imageeditcontroller"])if([n containsString:key])return YES;
 }
 if([bid isEqualToString:@"com.ss.iphone.ugc.Aweme"]){
  for(NSString *key in @[@"aweimimagepreview",@"aweimphotopreview",@"aweimimagebrowser",@"aweimphotobrowser",@"aweimimageedit",@"aweimphotoedit",@"aweimmediaedit",@"aweimmediapreview",@"awemessageimagepreview",@"awemessageimageedit",@"awimimagepreview",@"awimimageedit",@"aweimassetpreview"])if([n containsString:key])return YES;
 }
 return NO;
}
static BOOL MangoProtectedMediaView(UIView *v){
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 if(MangoPhotosEnabled()){
  BOOL oneUp=NO,blocked=NO;
  for(UIResponder *r=v;r;r=r.nextResponder){if(MangoImageEditClass(r)){blocked=YES;break;}if(MangoPhotosOneUp(r))oneUp=YES;if([r isKindOfClass:UIWindow.class])break;}
  for(UIView *a=v;a;a=a.superview){if(MangoImageEditClass(a)){blocked=YES;break;}if(MangoPhotosOneUp(a))oneUp=YES;if([a isKindOfClass:UIScrollView.class]&&((UIScrollView *)a).zoomScale>1.02)blocked=YES;}
  if(blocked)return YES;if(oneUp)return NO;
 }
 for(UIResponder *r=v;r;r=r.nextResponder)if(MangoProtectedMediaClass(r,bid))return YES;
 for(UIView *p=v;p;p=p.superview)if(MangoProtectedMediaClass(p,bid))return YES;
 return NO;
}
static BOOL MangoProtectedMediaWindow(UIWindow *w){
 if(!w)return NO;
 UIView *page=MangoPageView(w);
 if(MangoPhotosEnabled()){
  BOOL oneUp=NO;for(UIViewController *vc=w.rootViewController;vc;){if(MangoImageEditClass(vc))return YES;if(MangoPhotosOneUp(vc))oneUp=YES;UIViewController *next=vc.presentedViewController?:([vc isKindOfClass:UINavigationController.class]?((UINavigationController *)vc).visibleViewController:([vc isKindOfClass:UITabBarController.class]?((UITabBarController *)vc).selectedViewController:nil));if(next==vc)break;vc=next;}
  UIView *center=[w hitTest:CGPointMake(CGRectGetMidX(w.bounds),CGRectGetMidY(w.bounds)) withEvent:nil];for(UIResponder *r=center;r;r=r.nextResponder){if(MangoImageEditClass(r))return YES;if(MangoPhotosOneUp(r))oneUp=YES;if([r isKindOfClass:UIWindow.class])break;}
  if(oneUp&&center&&!MangoProtectedMediaView(center))return NO;
 }
 if(MangoProtectedMediaView(page))return YES;
 
 if(MangoWechatProcess()&&page){NSMutableArray *q=[NSMutableArray arrayWithObject:page];NSUInteger count=0;while(q.count&&count++<420){UIView *v=q.firstObject;[q removeObjectAtIndex:0];if(v.hidden||v.alpha<.05||v.window!=w||!CGRectIntersectsRect([v convertRect:v.bounds toView:w],w.bounds))continue;if(MangoProtectedMediaClass(v,NSBundle.mainBundle.bundleIdentifier))return YES;[q addObjectsFromArray:v.subviews];}}
 // Only visible foreground hit paths; no scanning of offscreen feed cells.
 for(NSNumber *x in @[@.2,@.5,@.8])for(NSNumber *y in @[@.25,@.5,@.75]){
 UIView *hit=[w hitTest:CGPointMake(CGRectGetMinX(w.bounds)+w.bounds.size.width*x.doubleValue,CGRectGetMinY(w.bounds)+w.bounds.size.height*y.doubleValue) withEvent:nil];if(MangoProtectedMediaView(hit))return YES;
 }return NO;
}
static BOOL MangoEditingWindow(UIWindow *w){
 if(!w)return NO;UIView *page=MangoPageView(w);if(MangoKeyboardVisibleIn(w)||MangoNativeMenuActive()||MangoEditingSurface(page)||MangoProtectedMediaWindow(w)||MangoWechatSelectionWindow(w))return YES;
 if(![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.mobileslideshow"])return NO;
 for(NSNumber *x in @[@.2,@.5,@.8])for(NSNumber *y in @[@.2,@.5,@.8]){
 UIView *hit=[w hitTest:CGPointMake(w.bounds.size.width*x.doubleValue,w.bounds.size.height*y.doubleValue) withEvent:nil];if(MangoEditingSurface(hit))return YES;
 }return NO;
}
static BOOL MangoBlockedTouch(UIView *v){
 if([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.openai.chat"]){for(UIView *a=v;a;a=a.superview){if([a isKindOfClass:UIScrollView.class]){UIScrollView *s=(UIScrollView *)a;if(s.contentSize.width>s.bounds.size.width+8&&s.contentSize.height<=s.bounds.size.height+12)return YES;}if([a isKindOfClass:UIWindow.class])break;}}
 if(MangoEditingSurface(v)||MangoProtectedMediaView(v))return YES;
 for(UIView *p=v;p;p=p.superview){
  if([p isKindOfClass:UITextField.class]||
   ([p isKindOfClass:UITextView.class]&&((UITextView *)p).editable)||
   [p isKindOfClass:UIButton.class]||[p isKindOfClass:UISlider.class]||
   [p isKindOfClass:UISwitch.class]||[p isKindOfClass:UISegmentedControl.class])return YES;
  if([p isKindOfClass:UIScrollView.class])break;
 }
 return NO;
}
// Restrict selection to visible native scrolling surfaces, including read-only UITextView and WKWebView scroll views.
static BOOL MangoHostFrontPoint(UIView *host,CGPoint *point);
static BOOL usable(UIScrollView *v, BOOL axisX){
 if(!v||!v.window||MangoQuickPanelView(v))return NO;
 BOOL tg=MangoTelegramScroller(v);
 if(!tg&&!v.scrollEnabled)return NO;
 UIView *host=MangoScrollHost(v);
 if(!host||host.window!=v.window||!MangoVisibleOnPage(host)||host.bounds.size.width<60||host.bounds.size.height<60)return NO;
 if(tg){
  if(axisX)return NO;
 }else if(v.hidden||v.alpha<.01||v.bounds.size.width<60||v.bounds.size.height<60)return NO;
 // In Mango's own configuration pages allow only the actual list, never editors.
 if(MangoOwnPanel(v)&&![v isKindOfClass:UITableView.class])return NO;
 if([v isKindOfClass:UITextView.class]&&(((UITextView *)v).editable||v.isFirstResponder))return NO;
 UIEdgeInsets i=v.adjustedContentInset;
 CGFloat range=axisX?v.contentSize.width+i.left+i.right-v.bounds.size.width:v.contentSize.height+i.top+i.bottom-v.bounds.size.height;
 return isfinite(range)&&range>2&&(!MangoWechatProcess()||MangoHostFrontPoint(host,NULL));
}
static UIScrollView *scrollAncestor(UIView *view, BOOL axisX, BOOL allowPaging){
 for(UIView *v=view;v;v=v.superview){
  if(!axisX&&!MangoDouyin())for(UIGestureRecognizer *g in v.gestureRecognizers){
   if(![g isKindOfClass:UIPanGestureRecognizer.class])continue;
   UIScrollView *owner=MangoPanOwner((UIPanGestureRecognizer *)g);
   if(MangoTelegramScroller(owner)&&usable(owner,NO))return owner;
  }
  if([v isKindOfClass:UIScrollView.class]){
  UIScrollView *candidate=(UIScrollView *)v;
  if(usable(candidate,axisX)&&(allowPaging||!candidate.pagingEnabled))return candidate;
  }
 }
 return nil;
}
static void findSurface(UIView *view, BOOL axisX, BOOL allowPaging, NSUInteger depth, UIScrollView *__strong *best, CGFloat *score){
 if(!view||depth>30||!view.window)return;
 BOOL tg=[view isKindOfClass:UIScrollView.class]&&MangoTelegramScroller((UIScrollView *)view);
 if(!tg&&(view.hidden||view.alpha<.01)&&!MangoTelegramProcess())return;
 UIView *host=tg?MangoScrollHost((UIScrollView *)view):view;
 CGRect visible=CGRectIntersection([host convertRect:host.bounds toView:view.window],view.window.bounds);
 if((CGRectIsNull(visible)||CGRectIsEmpty(visible))&&!MangoTelegramProcess())return;
 if([view isKindOfClass:UIScrollView.class]){
  UIScrollView *v=(UIScrollView *)view;
  if(usable(v,axisX)&&(allowPaging||!v.pagingEnabled)){
   CGFloat area=visible.size.width*visible.size.height;
   if(tg)area*=4;
   if(isfinite(area)&&area>*score){*best=v;*score=area;}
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
static void MangoTGScan(UIView *root, NSUInteger depth, NSUInteger *count, NSMutableArray<NSString *> *rows, UIScrollView *__strong *best, CGFloat *score){
 if(!root||depth>45||(*count)++>4500||(![root isKindOfClass:UIWindow.class]&&!root.window))return;
 if([root isKindOfClass:UIScrollView.class]){
  UIScrollView *v=(UIScrollView *)root;UIView *host=MangoScrollHost(v);BOOL ok=usable(v,NO);
  if(rows.count<50)[rows addObject:[NSString stringWithFormat:@"%@ host=%@ delegate=%@ pan=%@ depth=%lu hidden=%d enabled=%d range=%.1f offset=%.1f valid=%d",NSStringFromClass(v.class),NSStringFromClass(host.class),NSStringFromClass([(id)v.delegate class]),NSStringFromClass(v.panGestureRecognizer.view.class),(unsigned long)depth,v.hidden,v.scrollEnabled,v.contentSize.height-v.bounds.size.height,v.contentOffset.y,ok]];
  if(ok){CGRect r=CGRectIntersection([host convertRect:host.bounds toView:v.window],v.window.bounds);CGFloat area=r.size.width*r.size.height*(MangoTelegramScroller(v)?8:1);if(isfinite(area)&&area>*score){*score=area;*best=v;}}
 }
 if(MangoTelegramProcess()&&rows.count<50){NSString *n=NSStringFromClass(root.class).lowercaseString;BOOL named=[n containsString:@"listview"]||[n containsString:@"chathistory"]||[n containsString:@"corelist"]||[n containsString:@"physicsscroll"]||[n containsString:@"scrollgesture"];if(named&&!root.hidden)[rows addObject:[NSString stringWithFormat:@"TG宿主 %@ frame=%@ recognizers=%lu",NSStringFromClass(root.class),NSStringFromCGRect(root.frame),(unsigned long)root.gestureRecognizers.count]];if(named)for(UIGestureRecognizer *g in root.gestureRecognizers){if(rows.count>=50)break;if([g isKindOfClass:UIPanGestureRecognizer.class]){UIScrollView *owner=MangoPanOwner((UIPanGestureRecognizer *)g);if(owner&&usable(owner,NO)){UIView *h=MangoScrollHost(owner);CGRect r=CGRectIntersection([h convertRect:h.bounds toView:owner.window],owner.window.bounds);CGFloat area=r.size.width*r.size.height*8;if(isfinite(area)&&area>*score){*score=area;*best=owner;}}else [rows addObject:[NSString stringWithFormat:@"TG手势 %@ delegate=%@ owner=%@",NSStringFromClass(g.class),NSStringFromClass([(id)g.delegate class]),owner?NSStringFromClass(owner.class):@"无"]];}}}
 for(UIView *child in root.subviews)MangoTGScan(child,depth+1,count,rows,best,score);
}
static BOOL MangoCustomHostClass(UIView *v){
 if(!v)return NO;NSString *n=NSStringFromClass(v.class).lowercaseString;
 if(MangoTelegramProcess())return [n isEqualToString:@"corelist.corevirtuallistview"];
 if(MangoWechatProcess())return [n isEqualToString:@"flutterview"]||[n hasSuffix:@".flutterview"];
 return NO;
}
// A geometrically visible view may still be underneath WeChat's retained navigation pages.
static BOOL MangoHostFrontPoint(UIView *host,CGPoint *point){
 UIWindow *w=host.window;if(!w||!MangoVisibleOnPage(host))return NO;
 CGRect r=CGRectIntersection([host convertRect:host.bounds toView:w],w.bounds);if(CGRectIsEmpty(r)||CGRectIsNull(r))return NO;
 const CGFloat ys[]={.50,.65,.35},xs[]={.50,.35,.65};
 for(NSUInteger y=0;y<3;y++)for(NSUInteger x=0;x<3;x++){
  CGPoint p=CGPointMake(CGRectGetMinX(r)+r.size.width*xs[x],CGRectGetMinY(r)+r.size.height*ys[y]);
  UIView *hit=[w hitTest:p withEvent:nil];if(hit&&(hit==host||[hit isDescendantOfView:host])&&!MangoBlockedTouch(hit)){
   if(point)*point=[host convertPoint:p fromView:w];return YES;
  }
 }return NO;
}
static UIView *MangoCustomFind(UIWindow *w,UIView *hit){
 if(!w||(!MangoWechatProcess()&&!MangoTelegramProcess())||MangoEditingWindow(w))return nil;
 CGPoint point=hit&&hit.window==w?[hit convertPoint:CGPointMake(CGRectGetMidX(hit.bounds),CGRectGetMidY(hit.bounds)) toView:w]:CGPointMake(CGRectGetMidX(w.bounds),CGRectGetMidY(w.bounds));
 UIView *front=[w hitTest:point withEvent:nil];
 for(UIView *p=front;p;p=p.superview)if(MangoCustomHostClass(p)&&p.bounds.size.height>=100&&MangoHostFrontPoint(p,NULL))return p;
 // Some Flutter views have sibling native overlays. Only accept hosts with their own live hit-test evidence.
 UIView *page=MangoPageView(w);NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:page?:w];NSUInteger count=0;
 while(q.count&&count++<1600){UIView *p=q.lastObject;[q removeLastObject];if(p.hidden||p.alpha<.01)continue;if(MangoCustomHostClass(p)&&MangoHostFrontPoint(p,NULL))return p;[q addObjectsFromArray:p.subviews];}
 return nil;
}
static id MangoCoreEngine(UIView *host){
 if(!MangoTelegramProcess()||!host)return nil;NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:host];NSUInteger n=0;
 while(q.count&&n++<650){UIView *v=q.lastObject;[q removeLastObject];for(UIGestureRecognizer *g in v.gestureRecognizers){id engine=g.delegate;if([NSStringFromClass(g.class) isEqualToString:@"CoreList.PhysicsPanGestureRecognizer"]&&[NSStringFromClass([engine class]) isEqualToString:@"CoreList.PhysicsScrollEngine"])return engine;}[q addObjectsFromArray:v.subviews];}return nil;
}
static BOOL MangoCGFloatMethod(id obj,SEL sel,const char *ret){
 NSMethodSignature *sig=[obj methodSignatureForSelector:sel];return sig&&[obj respondsToSelector:sel]&&sig.numberOfArguments==3&&strcmp([sig getArgumentTypeAtIndex:2],@encode(CGFloat))==0&&strcmp(sig.methodReturnType,ret)==0;
}
static BOOL MangoEngineOffset(id engine,CGFloat *out){
 SEL sel=NSSelectorFromString(@"offset");NSMethodSignature *sig=[engine methodSignatureForSelector:sel];if(!sig||![engine respondsToSelector:sel]||sig.numberOfArguments!=2||strcmp(sig.methodReturnType,@encode(CGFloat)))return NO;NSInvocation *c=[NSInvocation invocationWithMethodSignature:sig];c.target=engine;c.selector=sel;[c invoke];[c getReturnValue:out];return isfinite(*out);
}
// The upstream CoreList handlePan: receives a UIPanGestureRecognizer and reads its
// state, translation and velocity. Supply a private, unattached proxy rather than
// mutating the live recognizer or interfering with native message selection.
@interface MangoCorePanProxy : UIPanGestureRecognizer
@property(nonatomic) UIGestureRecognizerState mangoState;
@property(nonatomic,weak) UIView *mangoHost;
@property(nonatomic) CGPoint mangoAnchor;
@property(nonatomic) CGFloat mangoTranslation;
@end
@implementation MangoCorePanProxy
- (UIGestureRecognizerState)state{return self.mangoState;}
- (UIView *)view{return self.mangoHost;}
- (NSUInteger)numberOfTouches{return self.mangoState==UIGestureRecognizerStateEnded||self.mangoState==UIGestureRecognizerStateCancelled?0:1;}
- (CGPoint)translationInView:(UIView *)view{
 UIView *host=self.mangoHost;UIWindow *w=host.window;if(!w)return CGPointZero;
 CGPoint a=[host convertPoint:self.mangoAnchor toView:w],b=CGPointMake(a.x,a.y+self.mangoTranslation);
 if(view){a=[view convertPoint:a fromView:w];b=[view convertPoint:b fromView:w];}
 return CGPointMake(b.x-a.x,b.y-a.y);
}
- (CGPoint)velocityInView:(UIView *)view{return CGPointZero;}
- (CGPoint)locationInView:(UIView *)view{return [self.mangoHost convertPoint:self.mangoAnchor toView:view];}
- (CGPoint)locationOfTouch:(NSUInteger)index inView:(UIView *)view{return [self locationInView:view];}
@end
// Flutter's iOS embedder converts touch properties to pointer data. A process-local
// input sample is delivered only to a verified foreground Flutter controller,
// never UIApplication/sendEvent or system HID. No hidden buttons are clicked.
@interface MangoFlutterTouchSample : NSObject
@property(nonatomic,weak) UIView *host;
@property(nonatomic) CGPoint point,previous;
@property(nonatomic) UITouchPhase phase;
@property(nonatomic) NSTimeInterval timestamp;
@end
@implementation MangoFlutterTouchSample
- (UIView *)view{return self.host;}
- (UIWindow *)window{return self.host.window;}
- (CGPoint)locationInView:(UIView *)v{return [self.host convertPoint:self.point toView:v];}
- (CGPoint)previousLocationInView:(UIView *)v{return [self.host convertPoint:self.previous toView:v];}
- (CGPoint)preciseLocationInView:(UIView *)v{return [self locationInView:v];}
- (CGPoint)precisePreviousLocationInView:(UIView *)v{return [self previousLocationInView:v];}
- (UITouchType)type{return UITouchTypeDirect;}
- (NSUInteger)tapCount{return 1;}
- (CGFloat)force{return 1;}
- (CGFloat)maximumPossibleForce{return 1;}
- (CGFloat)majorRadius{return 4;}
- (CGFloat)majorRadiusTolerance{return 1;}
- (CGFloat)altitudeAngle{return M_PI_2;}
- (CGFloat)azimuthAngleInView:(UIView *)v{return 0;}
- (CGVector)azimuthUnitVectorInView:(UIView *)v{return CGVectorMake(1,0);}
- (NSArray *)gestureRecognizers{return @[];}
@end
static MangoCorePanProxy *mangoCoreProxy;
static MangoFlutterTouchSample *mangoFlutterSample;
static BOOL mangoFlutterDispatching=NO;
static __weak UIViewController *mangoFlutterController;
static __weak id mangoPanEngine;
static __weak UIView *mangoMotionAnchor;
static CGFloat mangoMotionY,mangoMotionCommand,mangoMotionPrevious;
static NSUInteger mangoMotionDamping,mangoMotionStill,mangoMotionSameRows;
static NSString *mangoMotionRows;
static CFTimeInterval mangoMotionCheck,mangoFrontCheck;
static BOOL MangoVoidObjectMethod(id obj,SEL sel){
 NSMethodSignature *sig=[obj methodSignatureForSelector:sel];return sig&&[obj respondsToSelector:sel]&&sig.numberOfArguments==3&&sig.methodReturnType[0]=='v'&&[sig getArgumentTypeAtIndex:2][0]=='@';
}
static UIViewController *MangoFlutterOwner(UIView *host){
 for(UIResponder *r=host;r;r=r.nextResponder)if([r isKindOfClass:UIViewController.class]){
  UIViewController *c=(UIViewController *)r;Class base=NSClassFromString(@"FlutterViewController");
  BOOL named=(base&&[c isKindOfClass:base])||[NSStringFromClass(c.class) containsString:@"FlutterViewController"];
  UIView *root=c.viewIfLoaded;if(named&&root.window==host.window&&(root==host||[host isDescendantOfView:root]))return c;
 }return nil;
}
static SEL MangoFlutterDispatchSelector(UIViewController *c){
 // WeChat 8.0.81 reports the older pointerDataChangeOverride selector.
 // Both Flutter variants take an optional pointer override; NULL lets the
 // embedder derive phase from the touch, never guess enum values or layout.
 for(NSString *name in @[@"dispatchTouches:pointerDataChangeOverride:event:",@"dispatchTouches:pointerPhaseOverride:event:"]){
  SEL sel=NSSelectorFromString(name);NSMethodSignature *sig=[c methodSignatureForSelector:sel];
  if(sig&&[c respondsToSelector:sel]&&sig.numberOfArguments==5&&sig.methodReturnType[0]=='v'&&[sig getArgumentTypeAtIndex:2][0]=='@'&&[sig getArgumentTypeAtIndex:3][0]=='^'&&[sig getArgumentTypeAtIndex:4][0]=='@')return sel;
 }return NULL;
}
static BOOL MangoFlutterDeliver(UIViewController *c,MangoFlutterTouchSample *sample,UITouchPhase phase){
 SEL sel=MangoFlutterDispatchSelector(c);if(!sel||!sample)return NO;sample.phase=phase;sample.timestamp=CACurrentMediaTime();
 @try{mangoFlutterDispatching=YES;SEL native=phase==UITouchPhaseBegan?@selector(touchesBegan:withEvent:):phase==UITouchPhaseMoved?@selector(touchesMoved:withEvent:):phase==UITouchPhaseEnded?@selector(touchesEnded:withEvent:):@selector(touchesCancelled:withEvent:);NSMethodSignature *sig=[c methodSignatureForSelector:native];NSSet *touches=[NSSet setWithObject:sample];if(sig&&[c respondsToSelector:native]&&sig.numberOfArguments==4&&sig.methodReturnType[0]=='v'&&[sig getArgumentTypeAtIndex:2][0]=='@'&&[sig getArgumentTypeAtIndex:3][0]=='@'){((void(*)(id,SEL,NSSet *,UIEvent *))objc_msgSend)(c,native,touches,nil);if(phase==UITouchPhaseBegan)MangoDiagEvent(@"通用滚动",@"Flutter 原生触摸生命周期开始 · 位移待验证");}else ((void(*)(id,SEL,NSSet *,void *,UIEvent *))objc_msgSend)(c,sel,touches,NULL,nil);return YES;}
 @catch(NSException *e){MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"Flutter 指针接口异常 %@",e.name]);return NO;}@finally{mangoFlutterDispatching=NO;}
}
static BOOL MangoCoreSend(id engine,MangoCorePanProxy *p,UIGestureRecognizerState state){
 SEL sel=NSSelectorFromString(@"handlePan:");if(!MangoVoidObjectMethod(engine,sel)||!p)return NO;p.mangoState=state;
 @try{((void(*)(id,SEL,id))objc_msgSend)(engine,sel,p);return YES;}
 @catch(NSException *e){MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"CoreList 手势接口异常 %@",e.name]);return NO;}
}
static void MangoCustomEnd(void){
 MangoCorePanProxy *pan=mangoCoreProxy;id engine=mangoPanEngine;mangoCoreProxy=nil;mangoPanEngine=nil;
 MangoFlutterTouchSample *sample=mangoFlutterSample;UIViewController *c=mangoFlutterController;mangoFlutterSample=nil;mangoFlutterController=nil;
 if(pan&&engine)MangoCoreSend(engine,pan,UIGestureRecognizerStateCancelled);
 if(sample&&c)MangoFlutterDeliver(c,sample,UITouchPhaseCancelled);
 mangoMotionAnchor=nil;mangoMotionCheck=0;mangoFrontCheck=0;mangoMotionCommand=0;mangoMotionPrevious=0;mangoMotionDamping=0;mangoMotionStill=0;mangoMotionSameRows=0;mangoMotionRows=nil;
}
static UIView *MangoCoreMotionAnchor(UIView *host){
 NSMutableArray *q=[NSMutableArray arrayWithObject:host];NSUInteger count=0;
 while(q.count&&count++<650){UIView *v=q.lastObject;[q removeLastObject];if([NSStringFromClass(v.class) isEqualToString:@"CoreList.AttachmentContainerView"])return v;[q addObjectsFromArray:v.subviews];}return nil;
}
static NSString *MangoCoreRows(UIView *host){
 if(!host.window)return nil;NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:host];NSMutableArray<NSString *> *rows=[NSMutableArray array];NSUInteger n=0;
 while(q.count&&n++<650){UIView *v=q.lastObject;[q removeLastObject];if(v.hidden||v.alpha<.01)continue;
 NSString *name=NSStringFromClass(v.class);if([name isEqualToString:@"ListViewItemCoreListHost.ListViewItemCoreListView"]||[name containsString:@"CoreListNodeHostView"]){CGRect f=[v convertRect:v.bounds toView:host];if(f.size.height>4&&CGRectIntersectsRect(f,host.bounds))[rows addObject:[NSString stringWithFormat:@"%p:%.0f:%.0f",(__bridge void *)v,round(f.origin.y/2),round(f.size.height/2)]];}
 [q addObjectsFromArray:v.subviews];}
 if(rows.count<2)return nil;return [[rows sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@"|"];
}
static NSDictionary<NSString *,NSNumber *> *MangoCoreRowPositions(UIView *host){
 NSMutableDictionary *rows=[NSMutableDictionary new];NSMutableArray *q=[NSMutableArray arrayWithObject:host];NSUInteger count=0;while(q.count&&count++<650){UIView *v=q.lastObject;[q removeLastObject];if(v.hidden||v.alpha<.01)continue;NSString *name=NSStringFromClass(v.class);if([name isEqual:@"ListViewItemCoreListHost.ListViewItemCoreListView"]||[name containsString:@"CoreListNodeHostView"]){CGRect rect=[v convertRect:v.bounds toView:host];if(rect.size.height>4&&CGRectIntersectsRect(rect,host.bounds))rows[[NSString stringWithFormat:@"%p:%.0f",(__bridge void *)v,rect.size.height]]=@(CGRectGetMidY(rect));}[q addObjectsFromArray:v.subviews];}return rows;
}
static BOOL MangoCorePanStep(UIView *host,id engine,CGFloat delta){
 static NSDictionary<NSString *,NSNumber *> *priorRows;static CGFloat priorOffset;static BOOL hasOffset;static NSUInteger ambiguous=0;
 if(!MangoVoidObjectMethod(engine,NSSelectorFromString(@"handlePan:")))return NO;
 if(!mangoCoreProxy){
  CGPoint p;if(!MangoHostFrontPoint(host,&p))return NO;
  MangoCorePanProxy *proxy=[[MangoCorePanProxy alloc]initWithTarget:nil action:NULL];proxy.mangoHost=host;proxy.mangoAnchor=p;
  mangoCoreProxy=proxy;mangoPanEngine=engine;mangoMotionAnchor=MangoCoreMotionAnchor(host);mangoMotionY=mangoMotionAnchor?[mangoMotionAnchor convertPoint:CGPointZero toView:host.window].y:0;mangoMotionCheck=CACurrentMediaTime()+.24;mangoMotionCommand=0;mangoMotionPrevious=0;mangoMotionDamping=0;mangoMotionStill=0;
  priorRows=MangoCoreRowPositions(host);hasOffset=MangoEngineOffset(engine,&priorOffset);ambiguous=0;mangoMotionSameRows=0;mangoMotionRows=nil;
 if(!MangoCoreSend(engine,proxy,UIGestureRecognizerStateBegan))return NO;
  MangoDiagEvent(@"通用滚动",@"CoreList handlePan: 已发送 began（独立手势代理）");
 }
 mangoCoreProxy.mangoTranslation-=delta;
 if(!MangoCoreSend(engine,mangoCoreProxy,UIGestureRecognizerStateChanged))return NO;
 CFTimeInterval now=CACurrentMediaTime();if(now>=mangoMotionCheck){
  NSString *rows=MangoCoreRows(host);if(rows.length&&[rows isEqualToString:mangoMotionRows])mangoMotionSameRows++;else mangoMotionSameRows=0;mangoMotionRows=rows;
   CGFloat command=mangoCoreProxy.mangoTranslation-mangoMotionCommand;if(fabs(command)<4){mangoMotionCheck=now+.12;return YES;}
 NSDictionary *rowsNow=MangoCoreRowPositions(host);NSMutableArray<NSNumber *> *samples=[NSMutableArray new];for(NSString *key in rowsNow){NSNumber *old=priorRows[key];if(old)[samples addObject:@([rowsNow[key] doubleValue]-old.doubleValue)];}priorRows=rowsNow;
 CGFloat dy=0,offset=0;BOOL offsetOK=MangoEngineOffset(engine,&offset),trusted=NO;if(offsetOK&&hasOffset){dy=-(offset-priorOffset);trusted=YES;}
 if(samples.count>=2){[samples sortUsingSelector:@selector(compare:)];CGFloat median=[samples[samples.count/2] doubleValue];NSUInteger agreeing=0;for(NSNumber *sample in samples)if(fabs(sample.doubleValue-median)<=MAX(5,fabs(command)*.55))agreeing++;if(agreeing>=2&&agreeing*2>=samples.count){dy=median;trusted=YES;}}
 hasOffset=offsetOK;priorOffset=offset;mangoMotionCommand=mangoCoreProxy.mangoTranslation;
 CGFloat ratio=trusted?dy/command:NAN;BOOL plausible=trusted&&isfinite(ratio)&&fabs(dy)<=MAX(40,fabs(command)*3.5);
 if(!plausible){ambiguous++;mangoMotionDamping=0;mangoMotionStill=0;if(ambiguous>=3||mangoMotionSameRows>=3){MangoDiagEvent(@"滚动边界",@"CoreList 连续缺少可信同向位移 · 安全停止");MangoCustomEnd();return NO;}}
 else{ambiguous=0;if(ratio<.15)mangoMotionStill++;else mangoMotionStill=0;if(ratio<.65)mangoMotionDamping++;else mangoMotionDamping=0;if(mangoMotionStill>=2||mangoMotionDamping>=3||mangoMotionSameRows>=3){MangoDiagEvent(@"滚动边界",[NSString stringWithFormat:@"CoreList 连续边界证据 · 指令 %.2f 实际 %.2f 比率 %.2f",command,dy,ratio]);MangoCustomEnd();return NO;}mangoMotionPrevious=ratio;}
 MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"CoreList 行锚点=%lu 可信=%d 位移 %.2f / %.2f",(unsigned long)samples.count,plausible,dy,command]);
 mangoMotionCheck=now+.24;
 }return YES;
}
static BOOL MangoFlutterStep(UIView *host,CGFloat delta){
 UIViewController *c=mangoFlutterController?:MangoFlutterOwner(host);if(!MangoFlutterDispatchSelector(c))return NO;
 if(mangoFlutterSample&&mangoFlutterController!=c){MangoCustomEnd();return NO;}
 CGFloat dy=-delta;
 if(!mangoFlutterSample){
  CGPoint p;if(!MangoHostFrontPoint(host,&p))return NO;
  p.y=MAX(CGRectGetMinY(host.bounds)+40,MIN(CGRectGetMaxY(host.bounds)-40,CGRectGetMinY(host.bounds)+host.bounds.size.height*(dy<0?.76:.24)));
  MangoFlutterTouchSample *sample=[MangoFlutterTouchSample new];sample.host=host;sample.point=p;sample.previous=p;mangoFlutterSample=sample;mangoFlutterController=c;
  if(!MangoFlutterDeliver(c,sample,UITouchPhaseBegan)){mangoFlutterSample=nil;mangoFlutterController=nil;return NO;}
  // Cross the framework's drag threshold promptly; subsequent motion uses the configured speed.
  dy=dy<0?MIN(dy,-24):MAX(dy,24);
  MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"Flutter %@ 指针起始（实际页面位移待验证）",NSStringFromClass(c.class)]);
 }
 MangoFlutterTouchSample *sample=mangoFlutterSample;sample.previous=sample.point;sample.point=CGPointMake(sample.point.x,sample.point.y+dy);
 if(sample.point.y<CGRectGetMinY(host.bounds)+25||sample.point.y>CGRectGetMaxY(host.bounds)-25){
  sample.point=CGPointMake(sample.point.x,MAX(CGRectGetMinY(host.bounds)+25,MIN(CGRectGetMaxY(host.bounds)-25,sample.point.y)));
  BOOL moved=MangoFlutterDeliver(c,sample,UITouchPhaseMoved);sample.previous=sample.point;BOOL ok=MangoFlutterDeliver(c,sample,UITouchPhaseEnded);mangoFlutterSample=nil;mangoFlutterController=nil;MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"Flutter 完整指针拖动 · moved=%d ended=%d · 真实位移待验证",moved,ok]);return moved&&ok;
 }
 BOOL ok=MangoFlutterDeliver(c,sample,UITouchPhaseMoved);if(mangoCustomSteps++==0||!ok)MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"Flutter moved=%d · delta %.2f · 真实位移待验证",ok,dy]);return ok;
}
static UIScrollView *MangoFlutterNativeScroll(UIView *host){
 UIViewController *owner=MangoFlutterOwner(host);for(id obj in @[host,owner?:host])for(NSString *name in @[@"firstScrollViewDescendant",@"hostScrollerView"]){@try{SEL sel=NSSelectorFromString(name);NSMethodSignature *sig=[obj methodSignatureForSelector:sel];if(![obj respondsToSelector:sel]||!sig||sig.numberOfArguments!=2||sig.methodReturnType[0]!='@')continue;id candidate=((id(*)(id,SEL))objc_msgSend)(obj,sel);if(![candidate isKindOfClass:UIScrollView.class])continue;UIScrollView *sv=candidate;if(sv.window==host.window&&[sv isDescendantOfView:host]&&!sv.hidden&&sv.alpha>.05&&sv.scrollEnabled&&sv.contentSize.height+sv.adjustedContentInset.top+sv.adjustedContentInset.bottom>sv.bounds.size.height+3&&MangoHostFrontPoint(sv,NULL))return sv;}@catch(NSException *e){}}return nil;
}
static NSDictionary<NSString *,NSNumber *> *MangoFlutterMotionSnapshot(UIView *host){
 NSMutableDictionary *points=[NSMutableDictionary new];NSMutableSet *duplicates=[NSMutableSet new];NSMutableArray *q=[NSMutableArray arrayWithObject:host];NSHashTable *seen=[NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];NSUInteger n=0;UIView *root=MangoFlutterOwner(host).viewIfLoaded;if(root&&root!=host&&root.window==host.window)[q addObject:root];UIScrollView *native=MangoFlutterNativeScroll(host);if(native)points[@"__nativeOffset"]=@(-native.contentOffset.y);
 @try{UIViewController *owner=MangoFlutterOwner(host);SEL sel=NSSelectorFromString(@"hostScrollerView");NSMethodSignature *signature=[owner methodSignatureForSelector:sel];id scroll=signature&&signature.numberOfArguments==2&&signature.methodReturnType[0]=='@'?((id(*)(id,SEL))objc_msgSend)(owner,sel):nil;if([scroll isKindOfClass:UIScrollView.class]){UIScrollView *sv=scroll;if(sv.window==host.window&&sv.contentSize.height>sv.bounds.size.height+2)points[@"__nativeOffset"]=@(-sv.contentOffset.y);}
 CGRect visible=UIAccessibilityConvertFrameToScreenCoordinates(host.bounds,host);while(q.count&&n++<320){id obj=q.firstObject;[q removeObjectAtIndex:0];if(!obj||[seen containsObject:obj])continue;[seen addObject:obj];if([obj isKindOfClass:UIView.class]&&(((UIView *)obj).hidden||((UIView *)obj).alpha<.05))continue;
  if([obj isKindOfClass:UIScrollView.class]){UIScrollView *sv=obj;if(sv.window==host.window&&sv.contentSize.height>sv.bounds.size.height+2&&sv.bounds.size.height>=host.bounds.size.height*.35)points[[NSString stringWithFormat:@"native:%p",(__bridge void *)sv]]=@(-sv.contentOffset.y);}
 if([obj respondsToSelector:@selector(accessibilityFrame)]&&[obj respondsToSelector:@selector(accessibilityLabel)]){NSString *label=([obj respondsToSelector:@selector(accessibilityIdentifier)]?[obj accessibilityIdentifier]:nil)?:[obj accessibilityLabel];CGRect f=[obj accessibilityFrame];if([label isKindOfClass:NSString.class]&&label.length&&CGRectIntersectsRect(f,visible)&&f.size.height>2&&f.size.height<visible.size.height*.8){NSString *key=[NSString stringWithFormat:@"%lu",(unsigned long)label.hash];if(points[key]){[points removeObjectForKey:key];[duplicates addObject:key];}else if(![duplicates containsObject:key])points[key]=@(CGRectGetMidY(f));}}
 if([obj respondsToSelector:@selector(accessibilityElements)]){id children=[obj accessibilityElements];if([children isKindOfClass:NSArray.class])for(id child in children)if(child!=obj&&q.count<320&&![seen containsObject:child])[q addObject:child];}
 if([obj isKindOfClass:UIView.class])for(UIView *child in ((UIView *)obj).subviews)if(q.count<320&&![seen containsObject:child])[q addObject:child];
 if([obj respondsToSelector:@selector(accessibilityElementCount)]&&[obj respondsToSelector:@selector(accessibilityElementAtIndex:)]){NSInteger count=[obj accessibilityElementCount];for(NSInteger i=0;count!=NSNotFound&&i<MIN(count,80)&&q.count<320;i++){id child=[obj accessibilityElementAtIndex:i];if(child&&child!=obj)[q addObject:child];}}
 }}@catch(NSException *e){}return points;
}
static BOOL MangoFlutterMotionVerified(UIView *host,CGFloat sign,CFTimeInterval now){
 static __weak UIView *priorHost;static CFTimeInterval priorTime=0;static NSDictionary<NSString *,NSNumber *> *prior;static CGFloat priorSign=0;
 if(priorHost!=host||priorSign!=sign||!mangoCustomUnverifiedSince){priorHost=host;priorSign=sign;priorTime=0;prior=nil;}
 if(now-priorTime<.20)return NO;priorTime=now;NSDictionary<NSString *,NSNumber *> *current=MangoFlutterMotionSnapshot(host);NSUInteger moved=0;BOOL native=NO;
 for(NSString *key in current){NSNumber *before=prior[key];if(!before)continue;double dy=(before.doubleValue-current[key].doubleValue)*sign;if(dy>=2&&dy<host.bounds.size.height*.8){if([key isEqual:@"__nativeOffset"]||[key hasPrefix:@"native:"])native=YES;else moved++;}}
 if((native||moved>=2)||!prior.count)prior=current;static CFTimeInterval report=0;if(now-report>1){report=now;MangoDiagEvent(@"Flutter 位移",[NSString stringWithFormat:@"可见锚点=%lu 同向=%lu 原生=%d",(unsigned long)current.count,(unsigned long)moved,native]);}return native||moved>=2;
}
static BOOL MangoCustomCanStep(UIView *v){
 if(MangoCGFloatMethod(v,NSSelectorFromString(@"scrollBy:"),@encode(BOOL)))return YES;
 id e=MangoCoreEngine(v);CGFloat offset=0;return (MangoEngineOffset(e,&offset)&&MangoCGFloatMethod(e,NSSelectorFromString(@"setOffset:"),@encode(void)))||MangoVoidObjectMethod(e,NSSelectorFromString(@"handlePan:"))||MangoFlutterDispatchSelector(MangoFlutterOwner(v))!=NULL;
}
static NSString *MangoCustomMethodReport(id obj){
 if(!obj)return @"无";NSMutableArray *a=[NSMutableArray array];for(Class c=[obj class];c&&c!=NSObject.class;c=class_getSuperclass(c)){unsigned int n=0;Method *methods=class_copyMethodList(c,&n);for(unsigned int j=0;j<n&&a.count<20;j++){NSString *name=NSStringFromSelector(method_getName(methods[j]));NSString *low=name.lowercaseString;if([low containsString:@"scroll"]||[low containsString:@"offset"]||[low containsString:@"accessibility"]||[low containsString:@"pan"]||[low containsString:@"touch"])[a addObject:name];}free(methods);if(c==UIView.class)break;}return [NSString stringWithFormat:@"%@: %@",NSStringFromClass([obj class]),[a componentsJoinedByString:@","]];
}
static NSArray *MangoCustomAXNodes(UIView *host){
 NSMutableArray *q=[NSMutableArray arrayWithObject:host],*nodes=[NSMutableArray array];NSHashTable *seen=[NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];NSUInteger n=0;
 while(q.count&&n++<420){id a=q.lastObject;[q removeLastObject];if(!a||[seen containsObject:a])continue;[seen addObject:a];if([a isKindOfClass:UIView.class]&&((UIView *)a).hidden)continue;
 if([a respondsToSelector:@selector(accessibilityScroll:)]){Method m=class_getInstanceMethod([a class],@selector(accessibilityScroll:));Method base=class_getInstanceMethod([a isKindOfClass:UIView.class]?UIView.class:UIAccessibilityElement.class,@selector(accessibilityScroll:));if(m&&(!base||method_getImplementation(m)!=method_getImplementation(base)))[nodes addObject:a];}
 if([a respondsToSelector:@selector(accessibilityElements)]){NSArray *els=[a accessibilityElements];if([els isKindOfClass:NSArray.class])for(id e in els)if(e&&q.count<420)[q addObject:e];}
 if([a isKindOfClass:UIView.class]){for(UIView *v in ((UIView *)a).subviews)if(q.count<420)[q addObject:v];}
 if([a respondsToSelector:@selector(accessibilityElementCount)]&&[a respondsToSelector:@selector(accessibilityElementAtIndex:)]){NSInteger count=[a accessibilityElementCount];if(count>0&&count!=NSNotFound)for(NSInteger i=0;i<MIN(count,60)&&q.count<420;i++){id e=[a accessibilityElementAtIndex:i];if(e)[q addObject:e];}}
 }return nodes;
}
static BOOL MangoCustomStep(UIView *v,CGFloat delta,BOOL paged){
 if(!v||!MangoVisibleOnPage(v)||MangoEditingSurface(v))return NO;
 @try{
 if(!paged&&MangoCGFloatMethod(v,NSSelectorFromString(@"scrollBy:"),@encode(BOOL))){SEL sel=NSSelectorFromString(@"scrollBy:");NSInvocation *call=[NSInvocation invocationWithMethodSignature:[v methodSignatureForSelector:sel]];call.target=v;call.selector=sel;[call setArgument:&delta atIndex:2];[call invoke];BOOL ok=NO;[call getReturnValue:&ok];if(mangoCustomSteps++==0||!ok)MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"CoreList scrollBy delta=%.2f accepted=%d",delta,ok]);return ok;}
 if(!paged){id e=mangoCustomEngine?:MangoCoreEngine(v);CGFloat before=0,after=0;SEL sel=NSSelectorFromString(@"setOffset:");if(!MangoEngineOffset(e,&before)||!MangoCGFloatMethod(e,sel,@encode(void))){if(MangoVoidObjectMethod(e,NSSelectorFromString(@"handlePan:")))return MangoCorePanStep(v,e,delta);return MangoFlutterStep(v,delta);}CGFloat target=before+delta;NSInvocation *call=[NSInvocation invocationWithMethodSignature:[e methodSignatureForSelector:sel]];call.target=e;call.selector=sel;[call setArgument:&target atIndex:2];[call invoke];BOOL read=MangoEngineOffset(e,&after);BOOL moved=read&&isfinite(after)&&(after-before)*delta>0&&fabs(after-before)>=fabs(delta)*.65&&fabs(after-before)<=MAX(4,fabs(delta)*2.0);if(mangoCustomSteps++==0||!moved)MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"CoreList offset %.2f → %.2f target %.2f moved=%d",before,after,target,moved]);return moved;}
 UIAccessibilityScrollDirection dir=delta>0?UIAccessibilityScrollDirectionDown:UIAccessibilityScrollDirectionUp;
 id lastAX=mangoCustomAX;BOOL ok=NO;NSString *which=nil;
 if(lastAX){ok=[lastAX accessibilityScroll:dir];if(ok)which=NSStringFromClass([lastAX class]);}
 if(!ok){NSArray *nodes=MangoCustomAXNodes(v);for(id a in nodes){if(a==lastAX)continue;CGRect frame=[a respondsToSelector:@selector(accessibilityFrame)]?[a accessibilityFrame]:CGRectZero;CGRect hostFrame=[v convertRect:v.bounds toView:nil];if(!CGRectIsEmpty(frame)&&!CGRectIntersectsRect(frame,hostFrame))continue;if([a accessibilityScroll:dir]){mangoCustomAX=a;which=NSStringFromClass([a class]);ok=YES;break;}}if(!ok&&![nodes containsObject:v]){ok=[v accessibilityScroll:dir];if(ok){mangoCustomAX=v;which=NSStringFromClass(v.class);}}MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"辅助滚动扫描 %lu 个候选 · direction=%@ · accepted=%d · %@",(unsigned long)nodes.count,delta>0?@"下":@"上",ok,which?:@"无"]);}else MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"辅助滚动 %@ accepted=1",which]);
 return ok;
 }@catch(NSException *ex){MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"自定义接口异常 %@",ex.name]);return NO;}
}
static UIScrollView *MangoTGFind(UIWindow *w){
 if(!w)return nil;NSUInteger count=0;CGFloat score=0;UIScrollView *best=nil;NSMutableArray *rows=[NSMutableArray array];
 BOOL wx=[NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.tencent.xin"];
 UIView *page=MangoPageView(w);
 if(wx&&page&&!MangoQuickPanelView(page))MangoTGScan(page,0,&count,rows,&best,&score);
 if(!best&&!wx)MangoTGScan(w,0,&count,rows,&best,&score);
 if(MangoTelegramProcess()&&!best){for(UIWindow *other in w.windowScene.windows){if(other==w||other.hidden||other.alpha<.01||other.windowLevel!=UIWindowLevelNormal)continue;UIView *front=MangoPageView(other);if(!front||MangoQuickPanelView(front))continue;MangoTGScan(front,0,&count,rows,&best,&score);}}
 mangoTGProbe=[NSString stringWithFormat:@"页面 %@ · 扫描 %lu 个视图 · 选中 %@\n%@",NSStringFromClass(page.class),(unsigned long)count,best?NSStringFromClass(best.class):@"无",[rows componentsJoinedByString:@"\n"]];
 return best;
}
static UIScrollView *MangoResolveTouch(UIView *touched,UIWindow *w,UIView *page,CGPoint p,BOOL axisX){
 if(!w||!page||page.window!=w||!MangoVisibleOnPage(page)||MangoQuickPanelView(page))return nil;
 UIScrollView *candidate=scrollAncestor(touched,axisX,YES);
 if(candidate&&candidate.window==w)return candidate;
 UIView *hit=[w hitTest:p withEvent:nil];
 if(MangoBlockedTouch(hit))return nil;
 candidate=scrollAncestor(hit,axisX,YES);
 if(candidate&&candidate.window==w)return candidate;
 CGFloat score=0;NSUInteger count=0;candidate=nil;
 MangoFindAtPoint(page,w,p,axisX,0,&count,&candidate,&score);
 if(!candidate){
  UIView *scope=MangoPageView(w);
  if(scope!=page&&!MangoQuickPanelView(scope)){
   count=0;MangoFindAtPoint(scope,w,p,axisX,0,&count,&candidate,&score);
  }
 }
 return candidate;
}
// A video app also contains ordinary lists and conversations. Don't wait for a player in a clearly textual conversation.
static BOOL MangoChatSurface(UIScrollView *v){
 for(UIResponder *r=v;r;r=r.nextResponder){
  NSString *name=[NSStringFromClass(r.class) lowercaseString];
  if([name containsString:@"conversation"]||[name containsString:@"chatmessage"]||[name containsString:@"chatview"]||[name containsString:@"chatcontroller"]||[name containsString:@"messageview"]||[name containsString:@"messagecontroller"]||[name containsString:@"dialogue"])return YES;
  if([r isKindOfClass:UIWindow.class])break;
 }
 return NO;
}
// Douyin selects the mode from the active surface, not the last setting for the app.
// Positive messaging signals take precedence over video players retained behind a pushed page.
static BOOL MangoDouyinMessageName(NSString *name){
 name=name.lowercaseString;
 for(NSString *key in @[@"aweim",@"awemessage",@"awesocialmessage",@"awenotification",@"awechat",@"awemeim",@"conversation",@"chatmessage",@"chatview",@"chatcontroller",@"chatlist",@"messagelist",@"messagecenter",@"messageview",@"messagecontroller",@"inbox",@"privatemessage",@"notificationlist",@"notificationcenter",@"socialnotification",@"commentlist",@"commentpanel",@"commentview",@"commentcontroller"]){
  if([name containsString:key])return YES;
 }
 return NO;
}
static BOOL MangoDYWorkFeed(UIScrollView *v){
 if(!MangoDouyin()||!v||!v.window)return NO;
 NSString *n=NSStringFromClass(v.class);
 if([@[@"AWEFeedTableView",@"AWEFeedSlidingScrollView",@"AWEFeedCollectionView",@"AWEAwemeDetailTableView"] containsObject:n])return YES;
 UIView *cell=MangoAWECurrentCell(v);if(!MangoAWECenterCell(cell,v))return NO;
 NSString *cn=NSStringFromClass(cell.class);
 return ([cn hasPrefix:@"AWEFeed"]||[cn hasPrefix:@"AWEAwemeDetail"]||([n.lowercaseString containsString:@"lynx"]&&MangoAWEIsModel(MangoAWECellModel(cell))&&MangoAWEItemID(MangoAWECellModel(cell)).length))&&v.bounds.size.width>=v.window.bounds.size.width*.65&&v.bounds.size.height>=v.window.bounds.size.height*.45;
}
static BOOL MangoDouyinMessageSurface(UIScrollView *v){
 if(MangoDYWorkFeed(v))return NO;
 if(MangoChatSurface(v))return YES;
 UIView *host=MangoScrollHost(v);
 for(UIResponder *r=host;r;r=r.nextResponder){
  if(MangoDouyinMessageName(NSStringFromClass(r.class)))return YES;
  if([r isKindOfClass:UIViewController.class]){
   UIViewController *vc=(UIViewController *)r;
   NSString *title=vc.navigationItem.title?:vc.title;
   if([@[@"消息",@"私信",@"聊天",@"聊天记录",@"通知",@"互动消息",@"系统通知",@"评论",@"消息通知"] containsObject:title?:@""])return YES;
   UITabBarController *tab=vc.tabBarController;
   NSString *selected=tab.selectedViewController.tabBarItem.title;
   if([@[@"消息",@"私信",@"通知"] containsObject:selected?:@""])return YES;
  }
  if([r isKindOfClass:UIWindow.class])break;
 }
 return NO;
}
static BOOL MangoDouyinFeedSurface(UIScrollView *v){
 for(UIResponder *r=MangoScrollHost(v);r;r=r.nextResponder){
  NSString *name=NSStringFromClass(r.class).lowercaseString;
  for(NSString *key in @[@"awemedetail",@"awerecommend",@"awefeed",@"awemefeed",@"awefeeds",@"awelongvideo",@"aweshortvideo",@"awevideoplayer",@"videofeed",@"feedvideo",@"feedplayer",@"feedcollection",@"videopage"]){
   if([name containsString:key])return YES;
  }
  if([r isKindOfClass:UIWindow.class])break;
 }
 if(v.pagingEnabled)return YES;
 if(MangoDouyin()&&[NSStringFromClass(v.class).lowercaseString containsString:@"lynx"]){UIView *cell=MangoAWECurrentCell(v);if(MangoAWECenterCell(cell,v)&&MangoAWEItemID(MangoAWECellModel(cell)).length)return YES;}
 if([v isKindOfClass:UICollectionView.class]){
  UICollectionView *cv=(UICollectionView *)v;
  CGFloat height=cv.bounds.size.height;
  @try{
   for(NSIndexPath *ip in cv.indexPathsForVisibleItems){
    UICollectionViewLayoutAttributes *a=[cv layoutAttributesForItemAtIndexPath:ip];
    if(a&&height>=120&&a.size.height>=height*.70&&a.size.width>=cv.bounds.size.width*.65)return YES;
   }
  }@catch(NSException *e){}
 }
 return NO;
}
static BOOL MangoDouyinPlayerOnSurface(UIScrollView *v){
 UIWindow *w=v.window;
 if(!w)return NO;
 UIView *host=MangoScrollHost(v);
 if(!host)return NO;
 // Only use players attached to this visible scrolling surface, not background feeds.
 for(id engine in mangoTTEngines.allObjects){
  @try{
   UIView *pv=MangoTTView(engine);
   if(pv&&pv.window==w&&[pv isDescendantOfView:host]&&MangoVisibleOnPage(pv)){
    CGRect r=CGRectIntersection([pv convertRect:pv.bounds toView:w],w.bounds);
    if(!CGRectIsNull(r)&&r.size.width*r.size.height>=w.bounds.size.width*w.bounds.size.height*.12)return YES;
   }
  }@catch(NSException *e){}
 }
 NSMutableSet<AVPlayer *> *players=[NSMutableSet set];NSUInteger count=0;
 MangoFindVideoLayers(host.layer,w.layer,w.bounds,players,0,&count);
 for(AVPlayer *p in players)if(MangoHasVideo(p.currentItem))return YES;
 return NO;
}
static UIView *MangoPhotosCenterCell(UIScrollView *v){if(![v isKindOfClass:UICollectionView.class])return nil;UICollectionView *cv=(UICollectionView *)v;NSIndexPath *ip=[cv indexPathForItemAtPoint:CGPointMake(CGRectGetMidX(cv.bounds),CGRectGetMidY(cv.bounds))];return ip?[cv cellForItemAtIndexPath:ip]:nil;}
static id MangoPhotosAsset(UIScrollView *v){
 if(!MangoPhotosEnabled()||!v||!v.window)return nil;BOOL oneUp=NO;id asset=MangoPhotosResolveAsset(MangoPhotosCenterCell(v));
 for(UIResponder *r=v;r;r=r.nextResponder){if(MangoPhotosOneUp(r)){oneUp=YES;if(!asset)asset=MangoPhotosResolveAsset(r);}if([r isKindOfClass:UIWindow.class])break;}return oneUp?asset:nil;
}
static BOOL MangoPhotosPager(UIScrollView *v){
 if(!MangoPhotosEnabled()||!usable(v,YES)||v.bounds.size.width<v.window.bounds.size.width*.65||v.bounds.size.height<v.window.bounds.size.height*.45)return NO;
 NSString *n=NSStringFromClass(v.class).lowercaseString;if(v.zoomScale>1.01||[n containsString:@"zoom"]||[n containsString:@"thumbnail"]||[n containsString:@"filmstrip"])return NO;
 if(!v.pagingEnabled&&![n containsString:@"paging"]&&![n containsString:@"oneup"]&&![v isKindOfClass:UICollectionView.class])return NO;
 if([v isKindOfClass:UICollectionView.class]){UIView *cell=MangoPhotosCenterCell(v);if(!cell||cell.bounds.size.width<v.bounds.size.width*.7)return NO;}return MangoPhotosAsset(v)!=nil;
}
static UIScrollView *MangoPhotosFindPager(UIWindow *w,UIView *hit){
 if(!MangoPhotosEnabled()||!w)return nil;
 for(UIView *v=hit;v&&v!=w;v=v.superview)if([v isKindOfClass:UIScrollView.class]&&MangoPhotosPager((UIScrollView *)v))return (UIScrollView *)v;
 UIView *page=MangoPageView(w);NSMutableArray *q=[NSMutableArray arrayWithObject:page?:w];NSUInteger count=0;UIScrollView *best=nil;CGFloat area=0;while(q.count&&count++<550){UIView *v=q.firstObject;[q removeObjectAtIndex:0];if(v.hidden||v.alpha<.05||v.window!=w)continue;if([v isKindOfClass:UIScrollView.class]&&MangoPhotosPager((UIScrollView *)v)){CGFloat size=v.bounds.size.width*v.bounds.size.height;if(size>area){best=(UIScrollView *)v;area=size;}}[q addObjectsFromArray:v.subviews];}return best;
}
static BOOL MangoCommentSurface(UIScrollView *v){
 if(!v||!v.window)return NO;
 for(UIResponder *r=v;r;r=r.nextResponder){NSString *n=NSStringFromClass(r.class).lowercaseString;
 if([n containsString:@"commentlist"]||[n containsString:@"commentpanel"]||[n containsString:@"commentview"]||[n containsString:@"commentcontroller"]||[n containsString:@"commenttable"]||[n containsString:@"commentcollection"]||(MangoDouyin()&&[n containsString:@"commentcontainer"]))return YES;
 if([r isKindOfClass:UIViewController.class]){UIViewController *vc=(UIViewController *)r;if([@[@"评论",@"全部评论",@"作品评论"] containsObject:vc.navigationItem.title?:vc.title?:@""])return YES;}if([r isKindOfClass:UIWindow.class])break;}return NO;
}
static BOOL MangoNavigationCarousel(UIScrollView *v){
 if(!v)return NO;NSString *n=NSStringFromClass(v.class).lowercaseString;
 if([n containsString:@"kscubescrollview"]||[n containsString:@"tabpagescrollview"]||[n containsString:@"tabcontainerscrollview"]||[n containsString:@"tablistcontainerscrollview"]||[n containsString:@"segmentedpagescrollview"]||[n containsString:@"navigationpagescrollview"]||[n containsString:@"categorypagescrollview"])return YES;
 return NO;
}
static BOOL MangoKSListSurface(UIScrollView *v){
 if(!MangoKuaishou()||!v||MangoKSFeed(v)||MangoNavigationCarousel(v))return NO;
 NSString *name=NSStringFromClass(v.class);if([name containsString:@"KSCardCollectionView"]||[name containsString:@"KSRefreshableTableView"]||[name containsString:@"KSStatefulTableView"]||MangoCommentSurface(v)||MangoChatSurface(v))return YES;
 for(UIResponder *p=v;p;p=p.nextResponder){NSString *n=NSStringFromClass(p.class).lowercaseString;
 if(MangoKSFeed([p isKindOfClass:UIScrollView.class]?(UIScrollView *)p:nil))return NO;
 if([n containsString:@"profile"]||[n containsString:@"messagelist"]||[n containsString:@"conversation"]||[n containsString:@"privatemessage"]||[n containsString:@"chatlist"]||[n containsString:@"favoriteslist"])return YES;
 if([p isKindOfClass:UIViewController.class]){UIViewController *c=(UIViewController *)p;if([@[@"私信",@"消息",@"聊天",@"个人主页",@"收藏",@"动态",@"作品"] containsObject:c.navigationItem.title?:c.title?:@""])return YES;}
 if([p isKindOfClass:UIWindow.class])break;}return NO;
}
// Choose the nearest real surface along each visible hit path. A parent
// profile/list shell must never outvote its visible full-screen video child.
static UIScrollView *MangoVisibleVideoOrList(UIWindow *w,BOOL feed){
 if(!w||!MangoKuaishou())return nil;
 UIScrollView *firstFeed=nil,*firstList=nil;NSUInteger feeds=0,lists=0;
 for(NSNumber *y in @[@.50,@.35,@.65,@.80,@.25])for(NSNumber *x in @[@.50,@.30,@.70]){
 CGPoint point=CGPointMake(CGRectGetMinX(w.bounds)+w.bounds.size.width*x.doubleValue,CGRectGetMinY(w.bounds)+w.bounds.size.height*y.doubleValue);
 UIScrollView *nearList=nil,*nearFeed=nil;
 for(UIView *p=[w hitTest:point withEvent:nil];p&&p!=w;p=p.superview){if(![p isKindOfClass:UIScrollView.class])continue;UIScrollView *v=(UIScrollView *)p;
 if(MangoKSFeed(v)&&MangoVisibleOnPage(v)){nearFeed=v;break;}
 if(!nearList&&MangoKSListSurface(v)&&MangoVisibleOnPage(v))nearList=v;}
 // A genuine comment overlay is independent of the underlying feed. For
 // all other paths a confirmed feed wins over outer navigation shells.
 if(nearList&&MangoCommentSurface(nearList)){if(!firstList)firstList=nearList;lists+=3;continue;}
 if(nearFeed){if(!firstFeed)firstFeed=nearFeed;feeds++;}else if(nearList){if(!firstList)firstList=nearList;lists++;}
 }
 if(firstFeed&&feeds>=lists)return feed?firstFeed:nil;
 return feed?nil:firstList;
}
// Only native, visible vertical reading lists; never a video feed, media
// carousel, or text editor that happens to have a comment ancestor.
static BOOL MangoDYCommentList(UIScrollView *v){
 if(!MangoDouyin()||!v.window||[v isKindOfClass:UITextView.class]||!MangoCommentSurface(v)||!usable(v,NO))return NO;
 if(MangoDYMediaSurface(v)||MangoDYWorkFeed(v)||MangoNavigationCarousel(v))return NO;
 return !v.pagingEnabled&&MangoVisibleOnPage(v);
}
static UIScrollView *MangoDYCommentAtHit(UIView *hit,UIWindow *w){
 if(!w||hit.window!=w||MangoBlockedTouch(hit))return nil;
 for(UIView *p=hit;p&&p!=w;p=p.superview)
  if([p isKindOfClass:UIScrollView.class]&&MangoDYCommentList((UIScrollView *)p))return (UIScrollView *)p;
 return nil;
}
static UIScrollView *MangoFrontComment(UIWindow *w){
 if(!w||(!MangoDouyin()&&!MangoKuaishou()))return nil;
 for(NSNumber *y in @[@.8,@.65,@.5,@.35])for(NSNumber *x in @[@.5,@.25,@.75]){
 CGPoint point=CGPointMake(CGRectGetMinX(w.bounds)+w.bounds.size.width*x.doubleValue,CGRectGetMinY(w.bounds)+w.bounds.size.height*y.doubleValue);
 UIView *hit=[w hitTest:point withEvent:nil];
 for(UIView *p=hit;p&&p!=w;p=p.superview)if([p isKindOfClass:UIScrollView.class]){
  UIScrollView *v=(UIScrollView *)p;
  if(MangoDouyin()?MangoDYCommentList(v):(usable(v,NO)&&MangoCommentSurface(v)))return v;
 }
 }return nil;
}
// A short/non-scrollable comment overlay must still block background video.
static BOOL MangoDYCommentOverlay(UIWindow *w){
 if(!MangoDouyin()||!w)return NO;
 if(MangoFrontComment(w))return YES;
 const CGFloat ys[]={.8,.65,.5,.35};
 for(NSUInteger i=0;i<4;i++){
  UIView *hit=[w hitTest:CGPointMake(CGRectGetMidX(w.bounds),CGRectGetMinY(w.bounds)+w.bounds.size.height*ys[i]) withEvent:nil];
  BOOL media=NO;
  for(UIResponder *r=hit;r;r=r.nextResponder){NSString *name=NSStringFromClass(r.class).lowercaseString;if([name containsString:@"commentmediafeed"]){media=YES;break;}if([r isKindOfClass:UIWindow.class])break;}
  if(media)continue;
  for(UIResponder *r=hit;r;r=r.nextResponder){
   NSString *name=NSStringFromClass(r.class).lowercaseString;
   if([name containsString:@"awecommentcontainer"]||[name containsString:@"awecommentpanel"])return YES;
   if([r isKindOfClass:UIWindow.class])break;
  }
 }
 return NO;
}
static UIScrollView *MangoKSForegroundFeed(UIWindow *w){
 if(!MangoKuaishou()||!w||MangoQuickPanelView(MangoPageView(w))||MangoFrontComment(w))return nil;
 UIScrollView *v=MangoVisibleVideoOrList(w,YES);return usable(v,NO)?v:nil;
}
static BOOL MangoGridSurface(UIScrollView *v){
 if(!v.window||MangoDYWorkFeed(v))return NO;
 if(MangoDouyin()&&[NSStringFromClass(v.class) isEqualToString:@"LynxListContainerView"]&&v.bounds.size.width>=v.window.bounds.size.width*.55&&v.bounds.size.height>=v.window.bounds.size.height*.40){
 for(UIView *p=v.superview;p;p=p.superview){NSString *n=NSStringFromClass(p.class);if([n containsString:@"AWEFeedViewCell"]||[n containsString:@"AWEAwemeDetailTableViewCell"])return NO;}return YES;}
 if(![v isKindOfClass:UICollectionView.class])return NO;
 UICollectionView *cv=(UICollectionView *)v;CGFloat width=cv.bounds.size.width;
 if(width<100)return NO;
 @try{NSArray *ips=cv.indexPathsForVisibleItems;for(NSIndexPath *a in ips){UICollectionViewLayoutAttributes *x=[cv layoutAttributesForItemAtIndexPath:a];if(!x||x.size.width>width*.62)continue;
 for(NSIndexPath *b in ips){if([a isEqual:b])continue;UICollectionViewLayoutAttributes *y=[cv layoutAttributesForItemAtIndexPath:b];if(y&&y.size.width<=width*.62&&fabs(CGRectGetMidX(x.frame)-CGRectGetMidX(y.frame))>width*.28&&CGRectGetMinY(x.frame)<CGRectGetMaxY(y.frame)&&CGRectGetMinY(y.frame)<CGRectGetMaxY(x.frame))return YES;}}
 }@catch(NSException *e){}
 return NO;
}
static BOOL MangoWechatMoments(UIScrollView *v){
 if(![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.tencent.xin"]||!v)return NO;
 for(UIResponder *r=v;r;r=r.nextResponder){NSString *n=NSStringFromClass(r.class).lowercaseString;
 if([n containsString:@"timeline"]||[n containsString:@"sns"]||[n containsString:@"moments"])return YES;
 if([r isKindOfClass:UIViewController.class]){UIViewController *vc=(UIViewController *)r;if([(vc.navigationItem.title?:vc.title) isEqualToString:@"朋友圈"])return YES;}
 if([r isKindOfClass:UIWindow.class])break;}
 return NO;
}
static UIScrollView *MangoForegroundList(UIWindow *w){
 if(!w||MangoQuickPanelView(MangoPageView(w)))return nil;
 BOOL dy=MangoDouyin(),ks=MangoKuaishou(),wx=[NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.tencent.xin"];if(!dy&&!wx&&!ks)return nil;UIScrollView *comment=MangoFrontComment(w);if(comment)return comment;if(ks){UIScrollView *front=MangoVisibleVideoOrList(w,NO);if(front)return front;}
 for(NSNumber *x in @[@.25,@.75,@.50])for(NSNumber *y in @[@.40,@.60]){
 CGPoint point=CGPointMake(CGRectGetMinX(w.bounds)+w.bounds.size.width*x.doubleValue,CGRectGetMinY(w.bounds)+w.bounds.size.height*y.doubleValue);
 for(UIView *p=[w hitTest:point withEvent:nil];p&&p!=w;p=p.superview)if([p isKindOfClass:UIScrollView.class]){
 UIScrollView *v=(UIScrollView *)p;if(!usable(v,NO)||v.bounds.size.width<w.bounds.size.width*.65||v.bounds.size.height<w.bounds.size.height*.40)continue;
 if((dy&&MangoGridSurface(v))||(ks&&!MangoNavigationCarousel(v)&&!MangoKSFeed(v)&&MangoKSListSurface(v)&&!MangoVisibleVideoOrList(w,YES))||(wx&&MangoWechatMoments(v)))return v;
 }}
 return nil;
}
static char mangoDMOriginKey;
static __weak UIScrollView *mangoDMReturnScroll;
static __weak UIView *mangoDMReturnPage;
static BOOL mangoDMVisitedDetail=NO;
static CFTimeInterval mangoDMEntryAt=0;
static CGFloat mangoDMReturnDirection=1;
static BOOL MangoDetailSurface(UIScrollView *v){
 for(UIResponder *r=v;r;r=r.nextResponder){if([NSStringFromClass(r.class) containsString:@"AWEAwemeDetailTableView"])return YES;if([r isKindOfClass:UIWindow.class])break;}return NO;
}
static BOOL MangoMessageController(UIViewController *vc){
 if(!vc)return NO;NSString *n=NSStringFromClass(vc.class).lowercaseString;
 if([n containsString:@"awemedetail"]||[n containsString:@"comment"])return NO;
 NSString *t=vc.navigationItem.title?:vc.title;return MangoDouyinMessageName(n)||[@[@"消息",@"私信",@"聊天",@"聊天记录"] containsObject:t?:@""];
}
static BOOL MangoPrivatePlayback(UIScrollView *v){
 if(!MangoDouyin()||MangoDYMediaSurface(v)||!MangoDetailSurface(v))return NO;
 for(UIResponder *r=v;r;r=r.nextResponder){
 if([r isKindOfClass:UIViewController.class]){UIViewController *vc=(UIViewController *)r;
 if([objc_getAssociatedObject(vc,&mangoDMOriginKey) boolValue])return YES;
 NSArray<UIViewController *> *stack=vc.navigationController.viewControllers;NSUInteger i=[stack indexOfObjectIdenticalTo:vc];
 if(stack&&i!=NSNotFound&&i>0&&MangoMessageController(stack[i-1]))return YES;
 if(MangoMessageController(vc.presentingViewController))return YES;
 if([@[@"消息",@"私信"] containsObject:vc.tabBarController.selectedViewController.tabBarItem.title?:@""])return YES;
 }if([r isKindOfClass:UIWindow.class])break;}
 if(mangoDMReturnPage&&mangoDMReturnScroll&&CACurrentMediaTime()-mangoDMEntryAt<5&&!MangoVisibleOnPage(mangoDMReturnPage))return YES;
 return NO;
}
static NSInteger MangoDYCommentContext(UIScrollView *v){
 if(!MangoDouyin()||!MangoCommentSurface(v))return 0;
 for(UIResponder *r=v;r;r=r.nextResponder){if([r isKindOfClass:UIViewController.class]){UIViewController *vc=(UIViewController *)r;
 if([objc_getAssociatedObject(vc,&mangoDMOriginKey) boolValue])return 1;
 NSArray *stack=vc.navigationController.viewControllers;NSUInteger idx=[stack indexOfObjectIdenticalTo:vc];
 if(stack&&idx!=NSNotFound&&idx>0&&MangoMessageController(stack[idx-1]))return 1;
 if(MangoMessageController(vc.presentingViewController))return 1;
 for(UIViewController *c in stack)if([objc_getAssociatedObject(c,&mangoDMOriginKey) boolValue])return 1;
 NSString *tab=vc.tabBarController.selectedViewController.tabBarItem.title;
 if([@[@"我",@"个人主页"] containsObject:tab?:@""])return 2;
 if([@[@"首页",@"推荐"] containsObject:tab?:@""])return 3;
 }if([r isKindOfClass:UIWindow.class])break;}return 0;
}
static BOOL MangoDYPlainList(UIScrollView *v){
 if(!MangoDouyin()||MangoDetailSurface(v))return NO;
 for(UIResponder *r=v;r;r=r.nextResponder){NSString *n=NSStringFromClass(r.class).lowercaseString;
 if([n containsString:@"likelist"]||[n containsString:@"favoritelist"]||[n containsString:@"collectlist"]||[n containsString:@"digglist"])return YES;
 if([r isKindOfClass:UIViewController.class]){UIViewController *vc=(UIViewController *)r;if([@[@"获赞",@"点赞",@"收藏",@"我的收藏"] containsObject:vc.navigationItem.title?:vc.title?:@""])return YES;}if([r isKindOfClass:UIWindow.class])break;}return NO;
}
static BOOL MangoBlockedComment(UIScrollView *v){if(MangoDYMediaSurface(v)||MangoDYCommentList(v))return NO;NSInteger c=MangoDYCommentContext(v);return c==1||c==3;}
static NSInteger MangoDouyinMode(UIScrollView *v){
 if(MangoDYCommentList(v))return 0;
 if(MangoDYMediaSurface(v)||MangoDYWorkFeed(v)||MangoDetailSurface(v))return 4;
 if(MangoCommentSurface(v))return MangoDYCommentContext(v)==2&&MangoSlideFeatureEnabled(@"timed")?1:0;
 if(MangoGridSurface(v)||MangoDYPlainList(v))return 0;
 if(MangoDouyinMessageSurface(v))return 0;
 for(MangoAWEProgress *sample in mangoAWEProgress.objectEnumerator)
  if(MangoAWECurrentSource(sample.source,v)&&CACurrentMediaTime()-sample.updated<2.5)return 4;
 if(MangoDouyinFeedSurface(v)||MangoDouyinPlayerOnSurface(v))return 4;
 // A standard list with no identified video feed is a reading surface. Ambiguous
 // custom scrolling surfaces stay in video-wait mode, never skip an unfinished video.
 if([v isKindOfClass:UITableView.class])return 0;
 if([v isKindOfClass:UICollectionView.class]){
  UICollectionView *cv=(UICollectionView *)v;
  @try{
   NSArray<NSIndexPath *> *items=cv.indexPathsForVisibleItems;
   if(items.count>=2){
    BOOL allSmall=YES;
    for(NSIndexPath *ip in items){
     UICollectionViewLayoutAttributes *a=[cv layoutAttributesForItemAtIndexPath:ip];
     if(!a||a.size.height>=cv.bounds.size.height*.55){allSmall=NO;break;}
    }
    if(allSmall)return 0;
   }
  }@catch(NSException *e){}
 }
 return 4;
}
static BOOL MangoFrontMediaOwns(UIScrollView *v){
 if(!v||!v.window||!MangoVisibleOnPage(v))return NO;UIWindow *w=v.window;
 if(MangoDYMediaSurface(v))return YES;
 if(MangoKuaishou())return MangoKSFeed(v)&&MangoVisibleVideoOrList(w,YES)==v;
 if(!MangoDouyin())return MangoHostFrontPoint(MangoScrollHost(v),NULL);
 if(MangoPrivatePlayback(v)||MangoDouyinMessageSurface(v)||MangoDYCommentOverlay(w))return NO;
 if(!MangoDouyinFeedSurface(v)||!MangoAWECenterCell(MangoAWECurrentCell(v),v))return NO;
 UIView *page=MangoPageView(w);if(!page||MangoQuickPanelView(page)||MangoEditingSurface(page)||MangoProtectedMediaWindow(w))return NO;
 CGRect visible=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);
 if(CGRectIsNull(visible)||visible.size.width<w.bounds.size.width*.65||visible.size.height<w.bounds.size.height*.45)return NO;
 if(MangoHostFrontPoint(MangoScrollHost(v),NULL))return YES;
 NSUInteger own=0,covered=0;
 for(NSNumber *y in @[@.30,@.45,@.60,@.72])for(NSNumber *x in @[@.20,@.40,@.60,@.80]){
 CGPoint p=CGPointMake(CGRectGetMinX(visible)+visible.size.width*x.doubleValue,CGRectGetMinY(visible)+visible.size.height*y.doubleValue);
 UIView *hit=[w hitTest:p withEvent:nil];if(!hit)continue;
 if(hit==v||[hit isDescendantOfView:v]){own++;continue;}
 // Native mask/overlay may be a sibling of the feed. Only accept it in
 // the same visible controller page, never a separate browsing surface.
 BOOL mask=NO,other=NO;for(UIView *a=hit;a&&a!=w;a=a.superview){NSString *n=NSStringFromClass(a.class).lowercaseString;
 if([n containsString:@"maskview"]||[n containsString:@"overlayview"]||[n containsString:@"interactionview"])mask=YES;
 if([a isKindOfClass:UIScrollView.class]&&a!=v){other=YES;break;}
 }
 if(mask&&!other&&(v==page||[v isDescendantOfView:page])&&(hit==page||[hit isDescendantOfView:page]))own++;else covered++;
 }
 return own>=2&&(own>=covered||([NSStringFromClass(w.class) containsString:@"AWEMaskWindow"]&&own>=4));
}
static BOOL MangoHUDContextOK(void){
 UIScrollView *v=active;UIWindow *w=v.window;
 if(!MangoFrontMediaOwns(v)){mangoHUDStatus=@"非前台媒体容器 · 等待归属确认";return NO;}
 if(!mangoDisplayLink||(mode!=4&&mode!=5&&mode!=1)||(horizontal&&!MangoDYMediaSurface(v)&&!MangoPhotosPager(v))){mangoHUDStatus=@"非倒计时翻页状态";return NO;}
 if(!w||w.hidden||w.alpha<.01||!mangoActivePage||!MangoVisibleOnPage(mangoActivePage)||!MangoVisibleOnPage(v)){mangoHUDStatus=@"当前页面不可见";return NO;}
 if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||(w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)){mangoHUDStatus=@"应用或场景不在前台";return NO;}
 // The countdown is a child of the active app's content window, unlike
 // the cross-process edge launcher. A split-screen neighbor may own that
 // launcher; it must not erase this feed's own countdown.
 // Countdown belongs to the active app, not to the SpringBoard edge owner.
 if(MangoQuickPanelView(MangoPageView(w))){mangoHUDStatus=@"快捷面板打开";return NO;}
 // Keyboard handled by positioning in MangoHUDRender.
 if(MangoDouyin()&&!MangoDYMediaSurface(v)&&(MangoPrivatePlayback(v)||(!MangoCommentSurface(v)&&!MangoDetailSurface(v)&&MangoDouyinMessageSurface(v)))){mangoHUDStatus=@"消息页面";return NO;}
 return YES;
}
static BOOL MangoHUDFresh(void){
 UIScrollView *v=active;
 return mangoHUDKind!=0&&mangoHUDSampleAt>0&&CACurrentMediaTime()-mangoHUDSampleAt<.45&&
 fabs((horizontal?v.contentOffset.x:v.contentOffset.y)-mangoHUDSampleOffset)<MAX(8,v.bounds.size.height*.15);
}
@implementation MangoCountdownHUD
- (instancetype)initWithFrame:(CGRect)frame{
 if((self=[super initWithFrame:frame])){
  // Keep the glass styling extremely light so underlying captions remain legible.
  // Only the background is translucent; the countdown text stays crisp.
  self.backgroundColor=[UIColor colorWithWhite:0 alpha:.06];
  self.clipsToBounds=YES;
  self.layer.cornerRadius=9;self.layer.cornerCurve=kCACornerCurveContinuous;
  self.layer.borderWidth=.5;self.layer.borderColor=[UIColor colorWithWhite:1 alpha:.22].CGColor;
  self.layer.zPosition=1000;
  UIVisualEffectView *blur=[[UIVisualEffectView alloc]initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
  blur.frame=self.bounds;blur.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
  blur.userInteractionEnabled=NO;blur.alpha=.18;
  [self insertSubview:blur atIndex:0];
  UIView *tint=[[UIView alloc]initWithFrame:self.bounds];
  tint.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
  tint.backgroundColor=[UIColor colorWithRed:.80 green:.58 blue:.85 alpha:.035];
  tint.userInteractionEnabled=NO;[self addSubview:tint];
  // Only the two compact controls receive touches; all decoration is passive.
  self.userInteractionEnabled=YES;
  self.timeLabel=[[UILabel alloc]initWithFrame:self.bounds];
  self.timeLabel.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
  self.timeLabel.textColor=UIColor.whiteColor;
  self.timeLabel.layer.shadowColor=UIColor.blackColor.CGColor;self.timeLabel.layer.shadowOpacity=.65;
  self.timeLabel.layer.shadowRadius=1;self.timeLabel.layer.shadowOffset=CGSizeMake(0,.5);
  self.timeLabel.font=[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold];
  self.timeLabel.adjustsFontSizeToFitWidth=YES;self.timeLabel.minimumScaleFactor=.72;
  self.timeLabel.textAlignment=NSTextAlignmentCenter;
  self.timeLabel.userInteractionEnabled=NO;
  [self addSubview:self.timeLabel];
  self.isAccessibilityElement=NO;
  self.pauseButton=[UIButton buttonWithType:UIButtonTypeSystem];
  self.nextButton=[UIButton buttonWithType:UIButtonTypeSystem];
  for(UIButton *button in @[self.pauseButton,self.nextButton]){
   button.tintColor=UIColor.whiteColor;
   button.backgroundColor=UIColor.clearColor;
   [self addSubview:button];
  }
  UIImageSymbolConfiguration *symbols=[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold];
  [self.pauseButton setImage:[UIImage systemImageNamed:@"pause.fill" withConfiguration:symbols] forState:UIControlStateNormal];
  [self.nextButton setImage:[UIImage systemImageNamed:@"forward.end.fill" withConfiguration:symbols] forState:UIControlStateNormal];
  self.pauseButton.accessibilityLabel=@"暂停自动切换";
  self.nextButton.accessibilityLabel=@"下一条作品";
  [self.pauseButton addTarget:self action:@selector(mangoToggle:) forControlEvents:UIControlEventTouchUpInside];
  [self.nextButton addTarget:self action:@selector(mangoNext:) forControlEvents:UIControlEventTouchUpInside];
 }
 return self;
}
- (void)layoutSubviews{
 [super layoutSubviews];
 CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
 self.pauseButton.frame=CGRectMake(0,0,28,h);
 self.nextButton.frame=CGRectMake(w-28,0,28,h);
 self.timeLabel.frame=CGRectMake(28,0,MAX(0,w-56),h);
}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)event{
 if(self.hidden||self.alpha<.05||!self.userInteractionEnabled||!mangoDisplayLink)return nil;
 UIView *hit=[super hitTest:p withEvent:event];
 return hit&&(hit==self.pauseButton||hit==self.nextButton||[hit isDescendantOfView:self.pauseButton]||[hit isDescendantOfView:self.nextButton])?hit:nil;
}
- (void)mangoToggle:(UIButton *)sender{if(self==mangoCountdownHUD)MangoHUDCommand(NO);}
- (void)mangoNext:(UIButton *)sender{if(self==mangoCountdownHUD)MangoHUDCommand(YES);}
@end
static void MangoHUDRender(void){
 BOOL instantAd=MangoAdInstant()&&((MangoDouyin()&&mangoStaticConfirmed&&mangoTimedKind==4)||(MangoKuaishou()&&mangoKSKind==4));
 static CFTimeInterval rendered=0;static __weak UIScrollView *renderedScroll;static BOOL renderedPause,renderedAd;static NSInteger renderedKind;CFTimeInterval now=CACurrentMediaTime();if(mangoCountdownHUD&&!mangoCountdownHUD.hidden&&renderedScroll==active&&renderedPause==mangoHUDPaused&&renderedAd==instantAd&&renderedKind==mangoHUDKind&&now-rendered<.10)return;rendered=now;renderedScroll=active;renderedPause=mangoHUDPaused;renderedAd=instantAd;renderedKind=mangoHUDKind;
 if(!MangoHUDContextOK()){UIWindow *current=active.window;if(mangoCountdownHUD&&mangoDisplayLink&&(mode==1||mode==4||mode==5)&&!mangoSlideAdOnly&&current&&mangoCountdownHUD.superview==current&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&mangoActivePage&&MangoVisibleOnPage(mangoActivePage)&&MangoVisibleOnPage(active)&&!MangoNativeMenuActive()&&!MangoQuickPanelView(MangoPageView(current))){mangoCountdownHUD.hidden=NO;mangoCountdownHUD.timeLabel.text=instantAd?@"跳过":@"读取中";mangoCountdownHUD.userInteractionEnabled=NO;return;}MangoHUDHide();return;}
 UIScrollView *v=active;UIWindow *w=v.window;mangoCountdownHUD.userInteractionEnabled=YES;
 if(mangoHUDTouchPending){mangoHUDStatus=@"等待悬浮控件触摸结束";return;}
 if(MangoTelegramScroller(v)&&v.decelerating&&!v.tracking&&!v.dragging){[v setContentOffset:v.contentOffset animated:NO];}
 BOOL settling=v.tracking||v.dragging||v.decelerating;
 BOOL validTime=MangoHUDFresh()&&mangoHUDRemaining>0;
 BOOL waiting=settling||!validTime;
 CGRect safe=CGRectIntersection(w.bounds,UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets));
 // Recompute in the current content window's coordinates on every refresh.
 // Compact scenes may have unusually large safe-area insets during resize.
 if(MangoDouyin()&&(CGRectIsEmpty(safe)||CGRectIsNull(safe)||safe.size.width<80||safe.size.height<72)){
  safe=CGRectInset(w.bounds,8,8);
 }
 // The current work may be drawn in a short photo/live container. Anchor the
 // passive time label to the visible content window, not the media subview.
 if(CGRectIsEmpty(safe)||CGRectIsNull(safe)||safe.size.height<54||safe.size.width<80){mangoHUDStatus=@"可用区域过小";MangoHUDHide();return;}
 NSInteger seconds=validTime?(NSInteger)ceil(mangoHUDRemaining):0;
 NSString *title=instantAd?@"跳过":mangoHUDPaused?(MangoPhotosProcess()?@"已暂停":@"暂停"):waiting?@"读取中":seconds>=60?[NSString stringWithFormat:@"%ld:%02ld",(long)(seconds/60),(long)(seconds%60)]:[NSString stringWithFormat:@"%lds",(long)seconds];
 CGFloat width=MAX(88,MIN(120,64+[title sizeWithAttributes:@{NSFontAttributeName:[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold]}].width));
 width=MIN(width,safe.size.width);
 CGFloat bottom=MIN(48,MAX(8,safe.size.height*.18));if(MangoKeyboardVisibleIn(w)){CGRect k=CGRectIntersection(w.keyboardLayoutGuide.layoutFrame,w.bounds);if(mangoKeyboardEndKnown){CGRect reported=CGRectIntersection([w convertRect:mangoKeyboardEndFrame fromCoordinateSpace:w.screen.coordinateSpace],w.bounds);if(!CGRectIsNull(reported)&&!CGRectIsEmpty(reported))k=CGRectIsNull(k)?reported:CGRectUnion(k,reported);}if(!CGRectIsNull(k)&&!CGRectIsEmpty(k)&&k.size.height>20)bottom=MAX(bottom,CGRectGetMaxY(safe)-CGRectGetMinY(k)+20);}
 CGRect frame=CGRectMake(CGRectGetMidX(safe)-width/2,MAX(CGRectGetMinY(safe),CGRectGetMaxY(safe)-bottom-28),width,28);
 if(!CGRectContainsRect(safe,frame)){mangoHUDStatus=@"显示区域超出安全范围";MangoHUDHide();return;}
 if(!mangoCountdownHUD)mangoCountdownHUD=[[MangoCountdownHUD alloc]initWithFrame:frame];
 if(mangoCountdownHUD.superview!=w){[mangoCountdownHUD removeFromSuperview];[w addSubview:mangoCountdownHUD];}
 if(!CGRectEqualToRect(mangoCountdownHUD.frame,frame)){mangoCountdownHUD.frame=frame;[mangoCountdownHUD setNeedsLayout];}
 mangoCountdownHUD.hidden=NO;mangoCountdownHUD.alpha=1;
 mangoCountdownHUD.nextButton.accessibilityLabel=mode==5?@"下一章":@"下一条作品";
 if(![mangoCountdownHUD.timeLabel.text isEqualToString:title])mangoCountdownHUD.timeLabel.text=title;
 NSString *pauseLabel=mangoHUDPaused?@"继续自动切换":@"暂停自动切换";
 if(![mangoCountdownHUD.pauseButton.accessibilityLabel isEqualToString:pauseLabel]){
  mangoCountdownHUD.pauseButton.accessibilityLabel=pauseLabel;
  UIImageSymbolConfiguration *symbols=[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold];
  [mangoCountdownHUD.pauseButton setImage:[UIImage systemImageNamed:mangoHUDPaused?@"play.fill":@"pause.fill" withConfiguration:symbols] forState:UIControlStateNormal];
 }
 [w bringSubviewToFront:mangoCountdownHUD];mangoHUDStatus=[NSString stringWithFormat:@"已显示 %@ · %@",title,instantAd?@"广告":mangoHUDKind==9?@"特殊推荐卡":mangoHUDKind==8?@"精选热点卡":mangoHUDKind==7?@"商品卡":mangoHUDKind==6?@"小说":mangoHUDKind==5?@"广告":mangoHUDKind==4?@"动图":mangoHUDKind==3?@"直播":mangoHUDKind==2?@"图文":@"视频"];
}
static BOOL MangoKSAdvance(UIScrollView *v,CGFloat sign){
 if(!MangoKSFeed(v)||![v isKindOfClass:UITableView.class])return NO;
 UITableView *table=(UITableView *)v;@try{
 NSIndexPath *ip=[table indexPathForRowAtPoint:CGPointMake(CGRectGetMidX(table.bounds),CGRectGetMidY(table.bounds))];if(!ip)return NO;
 NSInteger section=ip.section,row=ip.row+(sign>0?1:-1),sections=table.numberOfSections;
 if(sign>0){while(section<sections&&row>=[table numberOfRowsInSection:section]){section++;row=0;}}
 else{while(section>=0&&row<0){section--;if(section>=0)row=[table numberOfRowsInSection:section]-1;}}
 if(section<0||section>=sections||row<0||row>=[table numberOfRowsInSection:section])return NO;
 [table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:section] atScrollPosition:UITableViewScrollPositionMiddle animated:YES];return YES;
 }@catch(NSException *e){return NO;}
}
static __weak UITableView *mangoDetailPendingTable;
static NSIndexPath *mangoDetailPendingIndex;
static CFTimeInterval mangoDetailVerifyAt;
static NSUInteger mangoDetailVerifyGeneration;
static BOOL MangoDetailAdvance(UIScrollView *v,CGFloat sign,CFTimeInterval now){
 if(!MangoDouyin()||!MangoDetailSurface(v)||![v isKindOfClass:UITableView.class])return NO;
 UITableView *t=(UITableView *)v;@try{
 UIView *cell=MangoAWECurrentCell(v);NSIndexPath *ip=[cell isKindOfClass:UITableViewCell.class]?[t indexPathForCell:(UITableViewCell *)cell]:nil;
 if(!ip)ip=[t indexPathForRowAtPoint:CGPointMake(CGRectGetMidX(t.bounds),CGRectGetMidY(t.bounds))];if(!ip)return NO;
 NSInteger section=ip.section,row=ip.row+(sign>0?1:-1),sections=t.numberOfSections;
 if(sign>0){while(section<sections&&row>=[t numberOfRowsInSection:section]){section++;row=0;}}else{while(section>=0&&row<0){section--;if(section>=0)row=[t numberOfRowsInSection:section]-1;}}
 if(section<0||section>=sections||row<0||row>=[t numberOfRowsInSection:section])return NO;
 NSIndexPath *next=[NSIndexPath indexPathForRow:row inSection:section];[t layoutIfNeeded];
 CGRect rect=[t rectForRowAtIndexPath:next];UIEdgeInsets insets=t.adjustedContentInset;
 CGFloat target=MAX(-insets.top,MIN(MAX(-insets.top,t.contentSize.height-t.bounds.size.height+insets.bottom),CGRectGetMinY(rect)-insets.top));
 if(!isfinite(target)||CGRectIsEmpty(rect))return NO;
 mangoAWELastAdvance=[NSString stringWithFormat:@"详情 Cell %ld/%ld → %ld/%ld · %.1f → %.1f",(long)ip.section,(long)ip.row,(long)section,(long)row,t.contentOffset.y,target];
 mangoDetailPendingTable=t;mangoDetailPendingIndex=next;mangoDetailVerifyAt=now+.65;mangoDetailVerifyGeneration=gestureGeneration;
 [t setContentOffset:CGPointMake(t.contentOffset.x,target) animated:YES];return YES;
 }@catch(NSException *e){return NO;}
}
static BOOL MangoDetailVerify(UIScrollView *v,CFTimeInterval now){
 if(!mangoDetailPendingIndex)return NO;
 if(v!=mangoDetailPendingTable||gestureGeneration!=mangoDetailVerifyGeneration){mangoDetailPendingIndex=nil;return NO;}
 if(now<mangoDetailVerifyAt)return YES;
 UITableView *t=mangoDetailPendingTable;NSIndexPath *ip=mangoDetailPendingIndex;mangoDetailPendingIndex=nil;
 @try{if(ip.section>=t.numberOfSections||ip.row>=[t numberOfRowsInSection:ip.section])return NO;
 [t layoutIfNeeded];UIEdgeInsets insets=t.adjustedContentInset;CGRect rect=[t rectForRowAtIndexPath:ip];
 CGFloat target=MAX(-insets.top,MIN(MAX(-insets.top,t.contentSize.height-t.bounds.size.height+insets.bottom),CGRectGetMinY(rect)-insets.top));
 CGFloat before=t.contentOffset.y;if(isfinite(target)&&fabs(before-target)>1.5)[t setContentOffset:CGPointMake(t.contentOffset.x,target) animated:NO];
 mangoAWELastAdvance=[mangoAWELastAdvance stringByAppendingFormat:@" · 最终 %.1f · 校正 %.1f · 误差 %.1f",t.contentOffset.y,target-before,t.contentOffset.y-target];
 }@catch(NSException *e){}
 return NO;
}
static NSIndexPath *MangoDYNextTableRow(UIScrollView *v){
 if(!MangoDouyin()||![v isKindOfClass:UITableView.class]||!MangoDYWorkFeed(v))return nil;UITableView *table=(UITableView *)v;@try{NSIndexPath *ip=[table indexPathForRowAtPoint:CGPointMake(CGRectGetMidX(table.bounds),CGRectGetMidY(table.bounds))];if(!ip)return nil;NSInteger section=ip.section,row=ip.row+1;while(section<table.numberOfSections&&row>=[table numberOfRowsInSection:section]){section++;row=0;}if(section<table.numberOfSections&&row<[table numberOfRowsInSection:section])return [NSIndexPath indexPathForRow:row inSection:section];}@catch(NSException *e){}return nil;
}
static BOOL MangoAdvanceCollection(UIScrollView *v, BOOL axisX, CGFloat sign){
 if(!axisX&&sign>0&&MangoDouyin()&&[v isKindOfClass:UITableView.class]){NSIndexPath *next=MangoDYNextTableRow(v);if(next){@try{[(UITableView *)v scrollToRowAtIndexPath:next atScrollPosition:UITableViewScrollPositionMiddle animated:YES];return YES;}@catch(NSException *e){}}return NO;}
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

// Experimental native continuous-reader adapter. Only use an explicitly
// identified reader and one visible, enabled, exact next-chapter button.
// Never synthesize coordinates, dismiss purchase prompts or retry an action.
static BOOL MangoNovelReaderSurface(UIScrollView *v){
 if(!MangoNovelApp()||!v||MangoQuickPanelView(v))return NO;
 for(UIResponder *r=v;r;r=r.nextResponder){
  NSString *name=NSStringFromClass(r.class).lowercaseString;
  for(NSString *key in @[@"reader",@"reading",@"readview",@"readcontroller",@"chapter",@"bookread",@"novelread"]){
   if([name containsString:key])return YES;
  }
  if([r isKindOfClass:UIWindow.class])break;
 }
 if([v isKindOfClass:UITextView.class]){
  UITextView *t=(UITextView *)v;
  return !t.editable&&t.text.length>=300;
 }
 return NO;
}
static NSString *MangoNovelControlTitle(UIButton *button){
 return [(button.currentTitle.length?button.currentTitle:button.accessibilityLabel?:@"") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}
static BOOL MangoNovelNextControl(UIButton *button,UIWindow *w){
 if(!button||button.window!=w||!button.enabled||!button.userInteractionEnabled||!MangoVisibleOnPage(button))return NO;
 if(![@[@"下一章",@"下⼀章",@"下一章节",@"下章",@"阅读下一章",@"Next Chapter"] containsObject:MangoNovelControlTitle(button)])return NO;
 if(!(button.allControlEvents&(UIControlEventTouchUpInside|UIControlEventPrimaryActionTriggered)))return NO;
 CGRect r=CGRectIntersection([button convertRect:button.bounds toView:w],w.bounds);
 if(CGRectIsNull(r)||CGRectIsEmpty(r))return NO;
 UIView *hit=[w hitTest:CGPointMake(CGRectGetMidX(r),CGRectGetMidY(r)) withEvent:nil];
 return hit==button||[hit isDescendantOfView:button];
}
static void MangoNovelScan(UIView *view,UIWindow *w,NSUInteger depth,NSUInteger *count,NSMutableArray<UIButton *> *buttons,BOOL *blocked){
 if(!view||view.window!=w||view.hidden||view.alpha<.01||depth>30||(*count)++>=1800)return;
 if([view isKindOfClass:UIButton.class]||[view isKindOfClass:UILabel.class]){
  NSString *label=[view isKindOfClass:UIButton.class]?MangoNovelControlTitle((UIButton *)view):((UILabel *)view).text;
  if(label.length>0&&label.length<=36&&MangoVisibleOnPage(view)){
   for(NSString *key in @[@"购买本章",@"购买章节",@"订阅本章",@"付费阅读",@"解锁本章",@"确认支付",@"自动订阅",@"开通会员",@"充值"]){
    if([label containsString:key])*blocked=YES;
   }
  }
 }
 if([view isKindOfClass:UIButton.class]&&MangoNovelNextControl((UIButton *)view,w))[buttons addObject:(UIButton *)view];
 for(UIView *child in view.subviews)MangoNovelScan(child,w,depth+1,count,buttons,blocked);
}
static UIButton *MangoNovelFindNext(UIScrollView *v){
 UIWindow *w=v.window;UIView *page=MangoTouchedPage(v,w);
 if(!w||!page||MangoQuickPanelView(MangoPageView(w)))return nil;
 UIView *front=MangoPageView(w);
 if(front!=w&&front!=page&&![page isDescendantOfView:front]&&![front isDescendantOfView:page])return nil;
 NSMutableArray<UIButton *> *buttons=[NSMutableArray array];NSUInteger count=0;BOOL blocked=NO;
 MangoNovelScan(page,w,0,&count,buttons,&blocked);
 if(blocked){mangoNovelStatus=@"检测到付费或订阅入口，停止";return nil;}
 return buttons.count==1?buttons.firstObject:nil;
}
static void MangoNovelFindReader(UIView *view,UIWindow *w,NSUInteger depth,NSUInteger *count,NSMutableArray<UIScrollView *> *matches){
 if(!view||view.window!=w||view.hidden||view.alpha<.01||depth>30||(*count)++>=1800||matches.count>1)return;
 if([view isKindOfClass:UIScrollView.class]){
  UIScrollView *v=(UIScrollView *)view;
  if([NSStringFromClass(v.class) isEqualToString:mangoNovelScrollClass]&&MangoNovelReaderSurface(v)&&usable(v,NO)){
   CGRect r=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);
   if(!CGRectIsNull(r)&&r.size.height>=w.bounds.size.height*.45)[matches addObject:v];
  }
 }
 for(UIView *child in view.subviews)MangoNovelFindReader(child,w,depth+1,count,matches);
}
static BOOL MangoNovelTransitionTick(CFTimeInterval now){
 if(!mangoNovelTransitionAt)return NO;
 UIWindow *w=mangoNovelWindow;UIView *page=mangoNovelPage;
 if(!w||!page||page.window!=w||now-mangoNovelTransitionAt>4||MangoKeyboardVisibleIn(w)||
    UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
    (w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)){
  stop();mangoNovelStatus=@"无法确认下一章已打开，停止";return YES;
 }
 if(now-mangoNovelTransitionAt<.45)return YES;
 UIView *front=MangoPageView(w);
 if(front!=w&&front!=page&&![page isDescendantOfView:front]&&![front isDescendantOfView:page]){
  stop();mangoNovelStatus=@"阅读页面已离开，停止";return YES;
 }
 NSMutableArray<UIScrollView *> *matches=[NSMutableArray array];NSUInteger count=0;
 MangoNovelFindReader(page,w,0,&count,matches);
 UIScrollView *v=matches.count==1?matches.firstObject:nil;
 if(!v||v.tracking||v.dragging||v.decelerating)return YES;
 CGFloat top=-v.adjustedContentInset.top;
 BOOL reset=v.contentOffset.y<=top+MAX(12,v.bounds.size.height*.12);
 if(!reset||(v==mangoNovelOldScroll&&mangoNovelOldOffset-v.contentOffset.y<MAX(24,v.bounds.size.height*.3)))return YES;
 active=v;mangoActivePage=MangoTouchedPage(v,w);last=0;startedAt=now;stalledSince=0;
 mangoNovelTransitionAt=0;mangoNovelBottomSince=0;mangoNovelDeadline=0;mangoNovelNextScan=0;mangoNovelRemaining=0;mangoNovelNextButton=nil;
 mangoHUDForceNext=NO;MangoHUDClearSample();mangoNovelStatus=@"已检测阅读区回到章首，继续阅读";
 return YES;
}
static BOOL MangoNovelAtBottom(UIScrollView *v,CFTimeInterval now,CGFloat current,CGFloat high){
 if(mode!=5)return NO;
 UIWindow *w=v.window;
 if(!MangoNovelReaderSurface(v)||MangoKeyboardVisibleIn(w)||MangoQuickPanelView(MangoPageView(w))||
    (w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)){
  stop();mangoNovelStatus=@"阅读区不可用，停止";return YES;
 }
 CGRect kb=CGRectIntersection(w.keyboardLayoutGuide.layoutFrame,w.bounds);
 if(!CGRectIsNull(kb)&&!CGRectIsEmpty(kb)&&kb.size.height>MAX(12,w.safeAreaInsets.bottom+8)){
  stop();mangoNovelStatus=@"键盘打开，停止";return YES;
 }
 if(high-current>2){
  mangoNovelBottomSince=0;mangoNovelDeadline=0;mangoNovelNextScan=0;mangoNovelNextButton=nil;mangoNovelRemaining=0;
  MangoHUDHide();MangoHUDClearSample();return NO;
 }
 if(!mangoNovelBottomSince)mangoNovelBottomSince=now;
 if(now-mangoNovelBottomSince<.35)return YES;
 if(now>=mangoNovelNextScan){
  mangoNovelNextScan=now+.25;
  UIButton *button=MangoNovelFindNext(v);
  if(!button){
   mangoNovelNextButton=nil;mangoNovelDeadline=0;MangoHUDHide();MangoHUDClearSample();
   if(now-mangoNovelBottomSince>=2.0){stop();mangoNovelStatus=@"章末未确认唯一下一章按钮，已停止";}
   return YES;
  }
  if(button!=mangoNovelNextButton||!mangoNovelDeadline){
   mangoNovelNextButton=button;mangoNovelRemaining=interval;mangoNovelDeadline=now+interval;
  }
 }
 if(!mangoNovelNextButton||!mangoNovelDeadline)return YES;
 if(!mangoHUDPaused)mangoNovelRemaining=MAX(0,mangoNovelDeadline-now);
 if((mangoNovelRemaining<=0&&!mangoHUDPaused)||mangoHUDForceNext){
  UIButton *button=MangoNovelFindNext(v);
  if(!button||button!=mangoNovelNextButton){stop();mangoNovelStatus=@"下一章按钮已变化，停止";return YES;}
  mangoNovelWindow=w;mangoNovelPage=MangoTouchedPage(v,w);mangoNovelOldScroll=v;
  mangoNovelOldOffset=current;mangoNovelScrollClass=NSStringFromClass(v.class);
  mangoNovelTransitionAt=now;mangoHUDForceNext=NO;
  MangoHUDHide();MangoHUDClearSample();
  mangoNovelStatus=@"已请求下一章，等待阅读区更新";
  UIControlEvents event=(button.allControlEvents&UIControlEventTouchUpInside)?UIControlEventTouchUpInside:UIControlEventPrimaryActionTriggered;
  [button sendActionsForControlEvents:event];return YES;
 }
 MangoHUDReport(6,MAX(.01,mangoNovelRemaining));MangoHUDRender();
 mangoNovelStatus=mangoHUDPaused?@"章末倒计时已暂停":@"章末倒计时中";
 return YES;
}
@interface MangoScrollDriver:NSObject
- (BOOL)startIn:(UIScrollView *)v axisX:(BOOL)axisX direction:(CGFloat)sign velocity:(CGFloat)velocity;
- (BOOL)startFromWindow:(UIWindow *)window direction:(CGFloat)sign;
- (void)requestStart:(UIScrollView *)v translation:(CGPoint)d velocity:(CGPoint)vel generation:(NSUInteger)generation;
@end
// Share assistance is deliberately confined to the currently visible video.
// No IM/private send API, recipient scraping, simulated send taps or server requests.
static UIViewController *MangoSharePresenter(UIWindow *w){
 if(!w||w.hidden||w.alpha<.01||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
    (w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive))return nil;
 UIViewController *vc=w.rootViewController;
 for(NSUInteger i=0;vc&&i<24;i++){
  UIViewController *next=nil;
  if(vc.presentedViewController&&!vc.presentedViewController.isBeingDismissed)next=vc.presentedViewController;
  else if([vc isKindOfClass:UINavigationController.class])next=((UINavigationController *)vc).visibleViewController;
  else if([vc isKindOfClass:UITabBarController.class])next=((UITabBarController *)vc).selectedViewController;
  if(!next||next==vc)break;vc=next;
 }
 return vc.viewIfLoaded.window==w&&![vc isKindOfClass:UIAlertController.class]&&!vc.isBeingDismissed&&!vc.isBeingPresented?vc:nil;
}
static id MangoShareVisibleModel(UIScrollView *v){
 if(!v.window||!MangoVisibleOnPage(v)||!MangoDouyinFeedSurface(v)||MangoDouyinMessageSurface(v))return nil;
 UIView *cell=MangoAWECurrentCell(v);
 if(!MangoAWECenterCell(cell,v))return nil;
 id model=MangoAWECellModel(cell);
 if(!model){@try{model=MangoAWEObject(MangoAWEFeedController(v),@"currentAweme");}@catch(NSException *e){return nil;}}
 if(!MangoAWEIsModel(model)){
  NSMutableSet *models=[NSMutableSet set];NSMutableSet<NSString *> *markers=[NSMutableSet set];NSUInteger count=0;
  MangoAWEFindModels(cell,models,markers,0,&count);
  if(models.count==1)model=models.anyObject;
 }
 return MangoAWEIsModel(model)?model:nil;
}
static NSString *MangoShareCurrentVideo(UIScrollView *v){
 id model=MangoShareVisibleModel(v);
 if(!model)return nil;
 NSInteger kind=MangoAWEModelKind(model);
 if(kind==2||kind==4)return nil;
 if(kind==0&&!MangoAWEObject(model,@"video"))return nil;
 return MangoAWEItemID(model);
}
// Prefer the currently touched, visible feed, not a stale IM skeleton.
static UIScrollView *MangoShareFeedAtHitImpl(UIWindow *w,UIView *hit,BOOL respectBlockedTouch){
 if(!w||!hit||hit.window!=w||MangoQuickPanelView(hit)||(respectBlockedTouch&&MangoBlockedTouch(hit)))return nil;
 for(UIView *view=hit;view&&view!=w;view=view.superview){
  if(![view isKindOfClass:UIScrollView.class])continue;
  UIScrollView *candidate=(UIScrollView *)view;
  if(!usable(candidate,NO)||MangoDouyinMessageSurface(candidate)||!MangoDouyinFeedSurface(candidate))continue;
  UIView *cell=MangoAWECurrentCell(candidate);
  if(!MangoAWECenterCell(cell,candidate)||!(hit==cell||[hit isDescendantOfView:cell]))continue;
  if(MangoAWEItemID(MangoShareVisibleModel(candidate)).length)return candidate;
 }
 return nil;
}
static UIScrollView *MangoShareFeedAtHit(UIWindow *w,UIView *hit){return MangoShareFeedAtHitImpl(w,hit,YES);}
static UIScrollView *MangoShareFeedAtCenter(UIWindow *w){
 if(!w)return nil;
 CGRect b=w.bounds;
 for(NSNumber *y in @[@.50,@.40,@.60]){
  CGPoint p=CGPointMake(CGRectGetMinX(b)+b.size.width*.48,CGRectGetMinY(b)+b.size.height*y.doubleValue);
  UIScrollView *v=MangoShareFeedAtHitImpl(w,[w hitTest:p withEvent:nil],NO);
  if(v)return v;
 }
 return nil;
}
// Only use a unique, visible control explicitly named Share on the
// current feed. Never infer a recipient or a Send control from its position.
static UIControlEvents MangoShareControlEvent(UIView *v){
 if(![v isKindOfClass:UIControl.class])return 0;
 UIControl *c=(UIControl *)v;
 UIControlEvents events=c.allControlEvents;
 if(!c.enabled)return 0;
 if(events&UIControlEventTouchUpInside)return UIControlEventTouchUpInside;
 if(events&UIControlEventPrimaryActionTriggered)return UIControlEventPrimaryActionTriggered;
 return 0;
}
static BOOL MangoShareAccessibilityAction(UIView *v){
 if(!v||![v.accessibilityLabel isEqualToString:@"分享"]||
    !(v.accessibilityTraits&UIAccessibilityTraitButton)||!v.isAccessibilityElement)return NO;
 if([v isKindOfClass:UIControl.class]&&!((UIControl *)v).enabled)return NO;
 SEL selector=@selector(accessibilityActivate);
 Method own=class_getInstanceMethod(v.class,selector),base=class_getInstanceMethod(UIView.class,selector);
 return own&&base&&method_getImplementation(own)!=method_getImplementation(base);
}
// Track real native single-tap target/action registrations. No guessed
// selectors, private UIKit target ivars, synthetic touch or send actions.
@interface MangoShareTapBinding : NSObject
@property(nonatomic,weak) UIGestureRecognizer *gesture;
@property(nonatomic,weak) id target;
@property(nonatomic,assign) SEL action;
@end
@implementation MangoShareTapBinding
@end
static char mangoShareTapBindingKey;
static NSMutableArray<MangoShareTapBinding *> *MangoShareTapBindings(UIGestureRecognizer *g,BOOL create){
 if(!g)return nil;
 NSMutableArray *a=objc_getAssociatedObject(g,&mangoShareTapBindingKey);
 if(!a&&create){a=[NSMutableArray array];objc_setAssociatedObject(g,&mangoShareTapBindingKey,a,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
 return a;
}
static void MangoShareRememberTap(UIGestureRecognizer *g,id target,SEL action){
 if(![g isKindOfClass:UITapGestureRecognizer.class]||!target||!action||!NSThread.isMainThread)return;
 if([NSStringFromClass([target class]) isEqualToString:@"MangoBackTapObserver"])return;
 if(![target isKindOfClass:UIViewController.class]&&![target isKindOfClass:UIView.class]&&![NSStringFromClass([target class]) isEqualToString:@"BSTUIGestureRecognizerObserver"])return;
 NSMutableArray *a=MangoShareTapBindings(g,YES);
 for(MangoShareTapBinding *b in a)if(b.target==target&&b.action==action)return;
 MangoShareTapBinding *b=[MangoShareTapBinding new];b.gesture=g;b.target=target;b.action=action;[a addObject:b];
}
static void MangoShareForgetTap(UIGestureRecognizer *g,id target,SEL action){
 if(!NSThread.isMainThread)return;
 NSMutableArray *a=MangoShareTapBindings(g,NO);
 for(MangoShareTapBinding *b in [a copy])if(!b.target||((!target||b.target==target)&&(!action||b.action==action)))[a removeObjectIdenticalTo:b];
}
static BOOL MangoShareTapSignature(id target,SEL action){
 if(!target||!action||![target respondsToSelector:action])return NO;
 NSMethodSignature *sig=[target methodSignatureForSelector:action];
 if(!sig||strcmp(sig.methodReturnType,@encode(void))!=0)return NO;
 return sig.numberOfArguments==2||(sig.numberOfArguments==3&&[sig getArgumentTypeAtIndex:2][0]=='@');
}
static MangoShareTapBinding *MangoShareTapForButton(UIView *v,NSString **diagnostic){
 if(diagnostic)*diagnostic=@"无";
 if(!v||![NSStringFromClass(v.class) isEqualToString:@"AWEFeedVideoButton"]||![v.accessibilityLabel isEqualToString:@"分享"])return nil;
 NSMutableArray<MangoShareTapBinding *> *matches=[NSMutableArray array];
 NSMutableArray<NSString *> *details=[NSMutableArray array];
 for(UIGestureRecognizer *g in v.gestureRecognizers){
  NSArray<MangoShareTapBinding *> *bindings=[MangoShareTapBindings(g,NO) copy];
  NSMutableArray *live=[NSMutableArray array];
  for(MangoShareTapBinding *b in bindings){
   id target=b.target;if(!target)continue;[live addObject:b];
   if(details.count<8)[details addObject:[NSString stringWithFormat:@"%@ → %@.%@",NSStringFromClass(g.class),NSStringFromClass([target class]),NSStringFromSelector(b.action)]];
  }
  if(![g isKindOfClass:UITapGestureRecognizer.class]||!g.enabled||g.view!=v)continue;
  UITapGestureRecognizer *tap=(UITapGestureRecognizer *)g;
  if(tap.numberOfTapsRequired!=1||tap.numberOfTouchesRequired!=1||live.count!=1)continue;
  MangoShareTapBinding *b=live.firstObject;id target=b.target;
  NSString *targetClass=NSStringFromClass([target class]);
  NSString *action=NSStringFromSelector(b.action).lowercaseString;
  // A single observed AWE action on the exact labeled feed button only.
  // Exclude anything that looks like dispatching a message or transaction.
  if(![targetClass hasPrefix:@"AWE"]||[action containsString:@"tracker"]||[action containsString:@"track"]||[action containsString:@"send"]||[action containsString:@"forward"]||[action containsString:@"pay"]||[action containsString:@"purchase"]||!MangoShareTapSignature(target,b.action))continue;
  [matches addObject:b];
 }
 if(diagnostic)*diagnostic=[NSString stringWithFormat:@"单击候选 %lu · %@",(unsigned long)matches.count,details.count?[details componentsJoinedByString:@"; "]:@"尚未捕获注册"];
 return matches.count==1?matches.firstObject:nil;
}
// The reported tracker selector is telemetry, not proof of a share action.
static NSString *mangoShareManualTrace=@"请手动点击一次原生分享按钮";
static CFTimeInterval mangoShareManualTraceUntil;
static UIAccessibilityCustomAction *MangoShareCustomAction(UIView *v){
 if(!v||![v.accessibilityLabel isEqualToString:@"分享"])return nil;
 NSMutableArray<UIAccessibilityCustomAction *> *matches=[NSMutableArray array];
 for(UIAccessibilityCustomAction *a in v.accessibilityCustomActions){
  if([a.name isEqualToString:@"分享"]&&a.actionHandler)[matches addObject:a];
 }
 return matches.count==1?matches.firstObject:nil;
}
static NSString *MangoShareButtonMethodInfo(UIView *v){
 NSMutableOrderedSet<NSString *> *names=[NSMutableOrderedSet orderedSet];
 for(Class c=v.class;c&&c!=UIView.class&&c!=UIControl.class&&names.count<30;c=class_getSuperclass(c)){
  unsigned int n=0;Method *list=class_copyMethodList(c,&n);
  for(unsigned int i=0;i<n&&names.count<30;i++){
   NSString *name=NSStringFromSelector(method_getName(list[i])),*lower=name.lowercaseString;
   if([lower containsString:@"share"]||[lower containsString:@"tap"]||[lower containsString:@"click"]||[lower containsString:@"action"]||[lower containsString:@"touch"]||[lower containsString:@"block"]||[lower containsString:@"handler"]) [names addObject:[NSString stringWithFormat:@"%@.%@",NSStringFromClass(c),name]];
  }
  free(list);
 }
 return names.count?[names.array componentsJoinedByString:@"; "]:@"无相关方法";
}
// The 41.5.0 diagnostic identifies an actual touch-up handler on the
// exact feed button. Validate its ABI; never call the SafeTouch variants
// with fabricated UITouch/UIEvent objects or invoke sending controls.
static BOOL MangoShareDirectTouchAction(UIView *v){
 if(!v||![NSStringFromClass(v.class) isEqualToString:@"AWEFeedVideoButton"]||
    ![v.accessibilityLabel isEqualToString:@"分享"]||!v.userInteractionEnabled||!MangoVisibleOnPage(v))return NO;
 if([v isKindOfClass:UIControl.class]&&!((UIControl *)v).enabled)return NO;
 SEL sel=NSSelectorFromString(@"_onTouchUpInside");
 Method m=class_getInstanceMethod(v.class,sel);
 if(!m||method_getNumberOfArguments(m)!=2||![v respondsToSelector:sel])return NO;
 NSMethodSignature *sig=[v methodSignatureForSelector:sel];
 return sig&&sig.numberOfArguments==2&&strcmp(sig.methodReturnType,@encode(void))==0;
}
static BOOL MangoShareInvokeDirectTouch(UIView *v){
 if(!MangoShareDirectTouchAction(v))return NO;
 UIWindow *w=v.window;
 CGPoint p=[v convertPoint:CGPointMake(CGRectGetMidX(v.bounds),CGRectGetMidY(v.bounds)) toView:w];
 UIView *hit=[w hitTest:p withEvent:nil];
 if(!hit||!(hit==v||[hit isDescendantOfView:v]))return NO;
 ((void(*)(id,SEL))objc_msgSend)(v,NSSelectorFromString(@"_onTouchUpInside"));
 return YES;
}
static BOOL MangoShareInvokeTap(UIView *v){
 MangoShareTapBinding *b=MangoShareTapForButton(v,NULL);
 id target=b.target;UIGestureRecognizer *g=b.gesture;SEL action=b.action;
 if(!target||!g||!MangoShareTapSignature(target,action))return NO;
 NSMethodSignature *sig=[target methodSignatureForSelector:action];
 if(sig.numberOfArguments==2)((void(*)(id,SEL))objc_msgSend)(target,action);
 else ((void(*)(id,SEL,id))objc_msgSend)(target,action,g);
 return YES;
}
// Select only a uniquely labeled and hit-testable native Share entry.
// A gesture-backed accessibility button may have zero UIControl events;
// use its own public accessibility action if explicitly implemented.
static UIView *MangoShareNativeButton(UIWindow *w,UIView *page){
 if(!w||!page||page.window!=w){mangoShareControlInfo=@"当前页面不可用";return nil;}
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:page];
 NSMutableArray<UIView *> *matches=[NSMutableArray array];
 NSMutableOrderedSet<NSString *> *classes=[NSMutableOrderedSet orderedSet];
 NSMutableOrderedSet<NSString *> *details=[NSMutableOrderedSet orderedSet];
 NSUInteger count=0;
 while(queue.count&&count++<2400){
  UIView *v=queue.lastObject;[queue removeLastObject];
  if(!MangoVisibleOnPage(v)||MangoQuickPanelView(v))continue;
  NSString *name=NSStringFromClass(v.class);
  if(classes.count<10&&[name.lowercaseString containsString:@"share"])[classes addObject:name];
  BOOL label=[v.accessibilityLabel isEqualToString:@"分享"];
  if([v isKindOfClass:UIButton.class])label=label||[((UIButton *)v).currentTitle isEqualToString:@"分享"];
  if(label&&v.userInteractionEnabled){
   BOOL enabled=![v isKindOfClass:UIControl.class]||((UIControl *)v).enabled;
   UIControlEvents event=MangoShareControlEvent(v);
   BOOL access=MangoShareAccessibilityAction(v);
   CGPoint p=[v convertPoint:CGPointMake(CGRectGetMidX(v.bounds),CGRectGetMidY(v.bounds)) toView:w];
   UIView *hit=[w hitTest:p withEvent:nil];
   BOOL visible=hit&&(hit==v||[hit isDescendantOfView:v]);
   NSString *tapInfo=nil;BOOL tap=MangoShareTapForButton(v,&tapInfo)!=nil;
   BOOL custom=MangoShareCustomAction(v)!=nil;
   BOOL direct=MangoShareDirectTouchAction(v);
   if(details.count<8)[details addObject:[NSString stringWithFormat:@"%@ · 事件 %llu · 无障碍动作 %@ · 手势 %lu · 命中 %@ · %@",name,(unsigned long long)event,access?@"有":@"无",(unsigned long)v.gestureRecognizers.count,visible?@"是":@"否",tapInfo?:@"无"]];
   if(details.count<8&&[name isEqualToString:@"AWEFeedVideoButton"])[details addObject:[NSString stringWithFormat:@"明确自定义分享动作 %@ · 原生TouchUp %@ · 方法 %@",custom?@"有":@"无",direct?@"签名通过":@"未匹配",MangoShareButtonMethodInfo(v)]];
   if(enabled&&visible&&(event||access||tap||custom||direct))[matches addObject:v];
  }
  [queue addObjectsFromArray:v.subviews];
 }
 mangoShareControlInfo=[NSString stringWithFormat:@"可操作分享入口 %lu · 扫描 %@\n分享相关类：%@\n明确分享标签：%@",(unsigned long)matches.count,queue.count?@"未完成":@"完成",classes.count?[classes.array componentsJoinedByString:@", "]:@"未识别",details.count?[details.array componentsJoinedByString:@"\n"]:@"未识别"];
 return queue.count==0&&matches.count==1?matches.firstObject:nil;
}
// Read-only compatibility diagnostic. Record only class/selector names
// of visible share-related views; never copy friend names, messages,
// recipient IDs, account credentials, model fields, or network data.
static BOOL MangoShareClass(NSString *name){
 NSString *lower=name.lowercaseString;
 return [lower containsString:@"share"]||[lower containsString:@"forward"];
}
enum : NSUInteger {
 MangoShareHeadingFlag=1, MangoShareRecentFlag=2, MangoShareSeparateFlag=4, MangoShareGroupFlag=8
};
static NSUInteger MangoShareLabelFlag(NSString *text){
 if(![text isKindOfClass:NSString.class])return 0;
 NSString *label=[text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 if([label isEqualToString:@"分享给"])return MangoShareHeadingFlag;
 if([@[@"最近分享",@"最近会话"] containsObject:label])return MangoShareRecentFlag;
 if([label isEqualToString:@"分别发送"])return MangoShareSeparateFlag;
 if([label isEqualToString:@"建群并发送"])return MangoShareGroupFlag;
 return 0;
}
static void MangoShareManualHint(UIWindow *w,NSUInteger token,NSString *message){
 if(!MangoShareFeatureEnabled)return;
 if(mangoShareFallbackNotified||!w||token!=mangoShareProbeGeneration)return;
 mangoShareFallbackNotified=YES;
 [mangoShareFallbackHint removeFromSuperview];
 CGRect safe=UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets);
 CGFloat width=MIN(340,safe.size.width-24);
 if(width<120||safe.size.height<90)return;
 UILabel *hint=[[UILabel alloc]initWithFrame:CGRectMake(CGRectGetMidX(safe)-width/2,CGRectGetMinY(safe)+8,width,64)];
 hint.text=message;hint.numberOfLines=3;hint.textAlignment=NSTextAlignmentCenter;
 hint.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
 hint.textColor=UIColor.labelColor;hint.backgroundColor=[UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits){
  return traits.userInterfaceStyle==UIUserInterfaceStyleDark?[UIColor colorWithRed:.25 green:.16 blue:.24 alpha:.97]:[UIColor colorWithRed:1 green:.89 blue:.94 alpha:.97];
 }];
 hint.layer.cornerRadius=16;hint.clipsToBounds=YES;hint.layer.zPosition=1100;
 hint.userInteractionEnabled=NO;hint.accessibilityElementsHidden=YES;
 [w addSubview:hint];mangoShareFallbackHint=hint;
 __weak UILabel *weakHint=hint;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,4*NSEC_PER_SEC),dispatch_get_main_queue(),^{[weakHint removeFromSuperview];});
}
static BOOL MangoShareAutoCheckExpiry(void){
 if(!MangoShareAutoExpireIfDue())return NO;
 UIWindow *w=mangoShareAutoWindow;
 if(w&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
    (!w.windowScene||w.windowScene.activationState==UISceneActivationStateForegroundActive)){
  mangoShareFallbackNotified=NO;
  MangoShareManualHint(w,mangoShareProbeGeneration,@"自动分享授权已结束。请打开芒果 → 分享辅助，手动重新授权。");
 }
 return YES;
}
// Called only from the explicit authorization action in the quick panel.
static BOOL MangoShareAutoGrant(UIWindow *w,BOOL resumeOnly){
 if(!MangoShareFeatureEnabled)return NO;
 if(!NSThread.isMainThread||!MangoShareAutoRegistered()||!MangoShareReady()){
  mangoShareAutoDecision=@"授权失败：尚未完成登记或分享未启用";return NO;
 }
 if(!w||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
    (w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)){
  mangoShareAutoDecision=@"授权失败：登记窗口或前台状态变化";return NO;
 }
 MangoShareAutoCheckExpiry();
 if(MangoShareAutoAuthorized()){
  if(!MangoShareAutoPersist()){mangoShareAutoDecision=@"授权保存失败，未恢复分享";return NO;}
  mangoShareAutoWindow=w;mangoShareAutoRun=YES;mangoShareAutoDecision=@"用户主动恢复分享，沿用原授权";
  mangoShareAutoInfo=@"已恢复原授权，未重置有效期、次数或发送间隔";return YES;
 }
 if(resumeOnly){mangoShareAutoDecision=@"原授权已到期，请重新主动授权";return NO;}
 NSUInteger minutes=MangoShareAutoMinutesSetting();
 mangoShareAutoRemaining=MangoShareAutoCountSetting();
 mangoShareAutoUnlimited=mangoShareAutoRemaining==0;
 mangoShareAutoSessionInterval=MangoShareAutoIntervalSetting();
 mangoShareAutoUntil=MangoShareAuthorizationClock()+(CFTimeInterval)minutes*60.0;
 if(!MangoShareAutoPersist()){mangoShareAutoUntil=0;mangoShareAutoRemaining=0;mangoShareAutoUnlimited=NO;mangoShareAutoDecision=@"授权保存失败，未启动分享";return NO;}
 mangoShareAutoWindow=w;mangoShareAutoRun=YES;
 mangoShareAutoDecision=@"用户已主动授权，等待分享面板";
 NSUInteger generation=++mangoShareAutoAuthGeneration;
 mangoShareAutoInfo=[NSString stringWithFormat:@"已手动授权 · %lu分钟 · 次数%@ · 最短%lu秒",(unsigned long)minutes,MangoShareAutoCountText(mangoShareAutoRemaining,mangoShareAutoUnlimited),(unsigned long)mangoShareAutoSessionInterval];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(minutes*60.0*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
  if(generation==mangoShareAutoAuthGeneration)MangoShareAutoCheckExpiry();
 });
 return YES;
}
// Read-only detection of the share sheet. The absence of a control is
// never inferred from an unfinished view-tree traversal.
static void MangoShareRecordAvailability(UIWindow *w,NSUInteger token,NSUInteger flags,BOOL complete){
 if(token!=mangoShareProbeGeneration)return;
 BOOL heading=(flags&MangoShareHeadingFlag)!=0;
 BOOL recent=(flags&MangoShareRecentFlag)!=0;
 BOOL separate=(flags&MangoShareSeparateFlag)!=0;
 BOOL group=(flags&MangoShareGroupFlag)!=0;
 if(!heading){
  mangoShareStableSamples=0;mangoShareLastFlags=0;
  if(!mangoShareFallbackNotified)mangoShareAvailability=@"尚未确认原生分享面板，无法判断入口是否存在";
  return;
 }
 if(!complete){
  mangoShareStableSamples=0;mangoShareLastFlags=0;
  mangoShareAvailability=@"分享面板扫描未完成，无法确认缺失项";
  return;
 }
 if(flags==mangoShareLastFlags)mangoShareStableSamples++;
 else{mangoShareLastFlags=flags;mangoShareStableSamples=1;}
 if(separate){
  mangoShareSawSend=YES;
  mangoShareAvailability=mangoShareAutoMode?@"已识别分别发送，检查固定好友授权":@"已识别分别发送；请核对好友后手动发送";
  return;
 }
 if(mangoShareStableSamples<2){
  mangoShareAvailability=@"分享面板正在加载或切换，等待稳定";
  return;
 }
 // Separately Send normally appears only AFTER the user selects friends.
 if(recent&&!mangoShareSawSend&&!group){
  mangoShareAvailability=@"已识别最近分享，尚未选择好友；分别发送暂未出现";
  return;
 }
 mangoShareAvailability=recent?@"分别发送未识别，请手动核对并发送":@"最近分享未识别，请手动选择好友并发送";
 MangoShareManualHint(w,token,recent?@"未识别分别发送，请手动确认好友并发送。":@"未找到最近分享，请手动选择好友并发送一次。");
}
// Navigate only the verified Recent Share entry. Never activate a
// recipient cell or a sending control during recent-entry navigation.
static BOOL MangoShareOpenRecent(UIView *cell,UIView *list,UIWindow *w){
 if(!cell||!list||cell.window!=w||list.window!=w||
    ![NSStringFromClass(cell.class) isEqualToString:@"AWEIMShareImpl.ShareContactListRecentShareCell"]||
    ![cell isDescendantOfView:list]||!MangoVisibleOnPage(cell)||!cell.userInteractionEnabled)return NO;
 CGPoint p=[cell convertPoint:CGPointMake(CGRectGetMidX(cell.bounds),CGRectGetMidY(cell.bounds)) toView:w];
 UIView *hit=[w hitTest:p withEvent:nil];
 if(!hit||!(hit==cell||[hit isDescendantOfView:cell]))return NO;
 @try{
  // Prefer the cell's own explicitly implemented accessibility action.
  Method own=class_getInstanceMethod(cell.class,@selector(accessibilityActivate));
  Method base=class_getInstanceMethod(UIView.class,@selector(accessibilityActivate));
  if(own&&base&&method_getImplementation(own)!=method_getImplementation(base)&&
     [cell.accessibilityLabel containsString:@"最近分享"]){
   mangoShareRecentInfo=@"最近分享：原生无障碍动作";
   return [cell accessibilityActivate];
  }
  // Only the known RecentShare cell, never another contact, and only
  // the public delegate of its actual collection view.
  if([cell isKindOfClass:UICollectionViewCell.class]){
   UICollectionView *cv=nil;
   for(UIView *v=cell.superview;v&&v!=w;v=v.superview){
    if([v isKindOfClass:UICollectionView.class]){cv=(UICollectionView *)v;break;}
   }
   if(cv&&(cv==list||[cv isDescendantOfView:list])){
    NSIndexPath *ip=[cv indexPathForCell:(UICollectionViewCell *)cell];
    id<UICollectionViewDelegate> delegate=cv.delegate;
    if(ip&&[cv cellForItemAtIndexPath:ip]==cell&&[cv.indexPathsForVisibleItems containsObject:ip]&&
       [delegate respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]){
     if([delegate respondsToSelector:@selector(collectionView:shouldSelectItemAtIndexPath:)]&&
        ![delegate collectionView:cv shouldSelectItemAtIndexPath:ip]){
      mangoShareRecentInfo=@"最近分享：原生选择条件未通过";return NO;
     }
     mangoShareRecentInfo=[NSString stringWithFormat:@"最近分享：调用原生选择回调 %@",NSStringFromClass([delegate class])];
     [delegate collectionView:cv didSelectItemAtIndexPath:ip];
     return YES;
    }
   }
  }
 }@catch(NSException *e){mangoShareRecentInfo=@"最近分享：原生入口调用异常";return NO;}
 mangoShareRecentInfo=@"最近分享：未找到已验证的原生选择入口";
 return NO;
}
// Identify the exact native send button for explicit per-share confirmation.
static BOOL MangoSeparateButton(UIControl *c){
 if(!c||!c.enabled||!c.userInteractionEnabled||!MangoVisibleOnPage(c))return NO;
 if(MangoShareLabelFlag(c.accessibilityLabel)==MangoShareSeparateFlag)return YES;
 if([c isKindOfClass:UIButton.class]&&MangoShareLabelFlag(((UIButton *)c).currentTitle)==MangoShareSeparateFlag)return YES;
 NSMutableArray<UIView *> *q=[NSMutableArray arrayWithArray:c.subviews];NSUInteger n=0;
 while(q.count&&n++<50){
  UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v))continue;
  if([v isKindOfClass:UILabel.class]&&MangoShareLabelFlag(((UILabel *)v).text)==MangoShareSeparateFlag)return YES;
  if(![v isKindOfClass:UIControl.class])[q addObjectsFromArray:v.subviews];
 }
 return NO;
}
// Read-only structural diagnostics: class/member names and UI state counts only.
static NSString *MangoSelectionMembers(id object){
 if(!object)return @"无";
 NSMutableOrderedSet<NSString *> *names=[NSMutableOrderedSet orderedSet];
 NSArray<NSString *> *words=@[@"select",@"check",@"chosen",@"target",@"contact",@"recipient",@"model",@"user"];
 Class cls=[object class];
 for(NSUInteger level=0;cls&&level<2&&cls!=NSObject.class;level++,cls=class_getSuperclass(cls)){
  unsigned int n=0;objc_property_t *props=class_copyPropertyList(cls,&n);
  for(unsigned int i=0;i<n&&names.count<18;i++){
   NSString *name=[NSString stringWithUTF8String:property_getName(props[i])];
   for(NSString *word in words)if([name.lowercaseString containsString:word]){[names addObject:name];break;}
  }
  free(props);
  Ivar *ivars=class_copyIvarList(cls,&n);
  for(unsigned int i=0;i<n&&names.count<18;i++){
   NSString *name=[NSString stringWithUTF8String:ivar_getName(ivars[i])];
   for(NSString *word in words)if([name.lowercaseString containsString:word]){[names addObject:name];break;}
  }
  free(ivars);
  Method *methods=class_copyMethodList(cls,&n);
  for(unsigned int i=0;i<n&&names.count<24;i++){
   if(method_getNumberOfArguments(methods[i])!=2)continue;
   NSString *name=NSStringFromSelector(method_getName(methods[i]));
   for(NSString *word in words)if([name.lowercaseString containsString:word]){[names addObject:name];break;}
  }
  free(methods);
 }
 return [NSString stringWithFormat:@"%@: %@",NSStringFromClass([object class]),names.count?[names.array componentsJoinedByString:@", "]:@"未暴露相关成员"];
}
static void MangoDescribeSelectionStructure(UICollectionView *cv,UIView *list){
 NSMutableOrderedSet<NSString *> *subclasses=[NSMutableOrderedSet orderedSet];
 NSUInteger cells=0,selectedControls=0,selectedAccessibility=0,identifiedCells=0;
 UICollectionViewCell *sample=nil;
 for(UICollectionViewCell *cell in cv.visibleCells){
  if(![NSStringFromClass(cell.class) isEqualToString:@"AWEIMShareImpl.ShareContactListTargetCell"])continue;
  cells++;if(!sample)sample=cell;
  if(cell.accessibilityIdentifier.length)identifiedCells++;
  NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithArray:cell.subviews];NSUInteger visited=0;
  while(queue.count&&visited++<100){
   UIView *v=queue.lastObject;[queue removeLastObject];
   if([v isKindOfClass:UIControl.class]&&((UIControl *)v).selected)selectedControls++;
   if(v.accessibilityTraits&UIAccessibilityTraitSelected)selectedAccessibility++;
   if(subclasses.count<20)[subclasses addObject:NSStringFromClass(v.class)];
   [queue addObjectsFromArray:v.subviews];
  }
 }
 mangoShareSelectionStructure=[NSString stringWithFormat:@"集合选中%lu · 可见目标%lu · 内部选中控件%lu · 内部无障碍选中%lu · 有标识单元%lu\n单元：%@\n列表：%@\n代理：%@\n数据源：%@\n内部控件类：%@",
 (unsigned long)cv.indexPathsForSelectedItems.count,(unsigned long)cells,(unsigned long)selectedControls,(unsigned long)selectedAccessibility,(unsigned long)identifiedCells,MangoSelectionMembers(sample),MangoSelectionMembers(list),MangoSelectionMembers(cv.delegate),MangoSelectionMembers(cv.dataSource),[subclasses.array componentsJoinedByString:@", "]];
}
// Require actual native selected index paths and explicit stable per-user
// identifiers, never infer identities from list order, nickname or avatar.
static NSDictionary<NSString *,NSString *> *MangoShareSelectedRecipients(UIWindow *w,NSString **why){
 if(why)*why=@"联系人列表未唯一确认";
 if(!w||w.hidden)return nil;
 NSMutableArray<UIView *> *q=[NSMutableArray arrayWithArray:w.subviews];
 NSMutableArray<UIView *> *lists=[NSMutableArray array];NSUInteger visited=0;
 while(q.count&&visited++<3000){
  UIView *v=q.lastObject;[q removeLastObject];
  if(!MangoVisibleOnPage(v)||MangoQuickPanelView(v))continue;
  if([NSStringFromClass(v.class) isEqualToString:@"AWEIMShareImpl.ShareContactListView"])[lists addObject:v];
  [q addObjectsFromArray:v.subviews];
 }
 if(q.count||lists.count!=1)return nil;
 [q addObject:lists.firstObject];visited=0;
 NSMutableArray<UICollectionView *> *collections=[NSMutableArray array];
 while(q.count&&visited++<1200){
  UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v))continue;
  if([v isKindOfClass:UICollectionView.class]){
   UICollectionView *cv=(UICollectionView *)v;
   for(UICollectionViewCell *cell in cv.visibleCells){
    if([NSStringFromClass(cell.class) isEqualToString:@"AWEIMShareImpl.ShareContactListTargetCell"]){[collections addObject:cv];break;}
   }
  }
  [q addObjectsFromArray:v.subviews];
 }
 if(q.count||collections.count!=1){if(why)*why=@"原生联系人集合未唯一确认";return nil;}
 UICollectionView *cv=collections.firstObject;
 NSArray<NSIndexPath *> *paths=cv.indexPathsForSelectedItems;
 if(paths.count>15){if(why)*why=[NSString stringWithFormat:@"原生已选 %lu 人，超过15人上限",(unsigned long)paths.count];return nil;}
 if(paths.count<1){
  MangoDescribeSelectionStructure(cv,lists.firstObject);
  NSUInteger selectedCells=0,selectedTraits=0,targetCells=0;
  for(UICollectionViewCell *cell in cv.visibleCells){
   if(![NSStringFromClass(cell.class) isEqualToString:@"AWEIMShareImpl.ShareContactListTargetCell"])continue;
   targetCells++;if(cell.isSelected)selectedCells++;if(cell.accessibilityTraits&UIAccessibilityTraitSelected)selectedTraits++;
  }
  if(why)*why=[NSString stringWithFormat:@"原生选中索引为0（可见联系人%lu，选中单元%lu，无障碍选中%lu）",(unsigned long)targetCells,(unsigned long)selectedCells,(unsigned long)selectedTraits];return nil;
 }
 NSMutableDictionary<NSString *,NSString *> *chosen=[NSMutableDictionary dictionary];
 NSMutableSet<NSString *> *visibleIDs=[NSMutableSet set];
 NSSet<NSIndexPath *> *selected=[NSSet setWithArray:paths];
 NSUInteger verified=0;
 for(UICollectionViewCell *cell in cv.visibleCells){
  if(![NSStringFromClass(cell.class) isEqualToString:@"AWEIMShareImpl.ShareContactListTargetCell"])continue;
  NSIndexPath *ip=[cv indexPathForCell:cell];
  if(!ip||[cv cellForItemAtIndexPath:ip]!=cell){if(why)*why=@"联系人单元索引不稳定";return nil;}
  BOOL selectedPath=[selected containsObject:ip];
  BOOL marked=(cell.accessibilityTraits&UIAccessibilityTraitSelected)!=0;
  if(cell.isSelected!=selectedPath||marked!=selectedPath){if(why)*why=@"原生选择状态与无障碍选中状态不一致";return nil;}
  if(!selectedPath)continue;
  NSString *identifier=cell.accessibilityIdentifier;
  NSString *label=cell.accessibilityLabel;
  // Only accept identifiers explicitly marked as a user/recipient identifier.
  // Generic reuse identifiers and position-based identifiers are not proof.
  NSString *lower=identifier.lowercaseString;
  BOOL identity=[lower hasPrefix:@"uid:"]||[lower hasPrefix:@"userid:"]||[lower hasPrefix:@"user_id:"]||[lower hasPrefix:@"recipientid:"]||[lower hasPrefix:@"recipient_id:"];
  if(!identity||identifier.length<12||identifier.length>256||[visibleIDs containsObject:identifier]){
   if(why)*why=@"可见联系人未提供唯一明确用户标识";return nil;
  }
  [visibleIDs addObject:identifier];
  if(!MangoVisibleOnPage(cell)||!label.length||label.length>256){if(why)*why=@"已选联系人未完整显示";return nil;}
  CGPoint p=[cell convertPoint:CGPointMake(CGRectGetMidX(cell.bounds),CGRectGetMidY(cell.bounds)) toView:w];
  UIView *hit=[w hitTest:p withEvent:nil];
  if(!hit||!(hit==cell||[hit isDescendantOfView:cell])){if(why)*why=@"已选联系人不可见或被遮挡";return nil;}
  chosen[identifier]=label;verified++;
 }
 if(verified!=paths.count||chosen.count!=paths.count){if(why)*why=@"存在未验证的已选联系人";return nil;}
 if(why)*why=[NSString stringWithFormat:@"已验证 %lu 个原生选中联系人",(unsigned long)verified];
 return [chosen copy];
}
static void MangoResumeAfterManualSend(NSUInteger token,NSUInteger generation,CFTimeInterval deadline);
static BOOL MangoShareAutoDispatch(UIWindow *w,UIControl *c,NSUInteger token){
 if(!MangoShareFeatureEnabled)return NO;
 if(!NSThread.isMainThread||!MangoShareAutoValid()||!mangoShareAutoRun||w!=mangoShareAutoWindow||!MangoShareReady()||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||(w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)){
  mangoShareAutoDecision=@"未发送：授权无效或前台窗口变化";return NO;
 }
 if(token!=mangoShareProbeGeneration||token!=mangoShareRecentAutoToken||token!=mangoShareResumeToken||
    token!=mangoShareRecentAttemptToken||mangoShareResumeArmed||mangoDisplayLink){
  mangoShareAutoDecision=@"未发送：分享会话标记不一致或已处理";return NO;
 }
 if(!MangoSharePresenter(w)||!c||c.window!=w||!MangoSeparateButton(c)){
  mangoShareAutoDecision=@"未发送：原生分别发送控件或前台页面未确认";return NO;
 }
 if(CACurrentMediaTime()-mangoShareAutoLastAt<mangoShareAutoSessionInterval){
  mangoShareAutoDecision=@"未发送：尚未达到配置的最短间隔";return NO;
 }
 UIControlEvents event=MangoShareControlEvent(c);
 if(!event){mangoShareAutoDecision=@"未发送：原生事件不可用";return NO;}
 NSString *why=nil;
 NSDictionary *actual=MangoShareSelectedRecipients(w,&why);
 if(!actual||![actual isEqualToDictionary:mangoShareAutoRecipients]){
  mangoShareAutoInfo=actual?@"已选好友与登记名单不同":why;
  mangoShareAutoDecision=mangoShareAutoInfo;return NO;
 }
 UIScrollView *v=mangoShareResumeScroll;
 if(!v||v.window!=w||!mangoShareResumeID.length||
    fabs(v.contentOffset.y-mangoShareResumeOffset)>MAX(8,v.bounds.size.height*.15)){
  mangoShareAutoDecision=@"未发送：原作品恢复上下文未确认";return NO;
 }
 // Recheck immediately before dispatch; never extend the deadline automatically.
 if(MangoShareAutoCheckExpiry()||!MangoShareAutoValid())return NO;
 // Consume a finite authorization before invoking the native control.
 // No retries and never activate any group-send control.
 NSUInteger previousRemaining=mangoShareAutoRemaining;
 if(!mangoShareAutoUnlimited&&mangoShareAutoRemaining>0)mangoShareAutoRemaining--;
 if(!MangoShareAutoPersist()){
  mangoShareAutoRemaining=previousRemaining;mangoShareAutoDecision=@"剩余次数保存失败，未执行发送";return NO;
 }
 mangoShareRecentAutoToken=0;
 mangoShareResumeArmed=YES;mangoShareAutoLastAt=CACurrentMediaTime();
 mangoShareAutoInfo=[NSString stringWithFormat:@"固定好友已匹配；本次会话剩余 %@",MangoShareAutoCountText(mangoShareAutoRemaining,mangoShareAutoUnlimited)];
 mangoShareAutoDecision=@"已通过授权、接收对象和原生控件校验";
 mangoShareStatus=@"已调用本次原生分别发送";
 mangoShareSendInfo=@"已请求发送，等待面板关闭；非服务器回执";
 NSUInteger generation=gestureGeneration;
 @try{[c sendActionsForControlEvents:event];}
 @catch(NSException *e){MangoClearShareResume();MangoShareAutoPause(@"原生发送异常，已暂停，不自动重试");return YES;}
 MangoShareAutoCheckExpiry();
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
  MangoResumeAfterManualSend(token,generation,CACurrentMediaTime()+8);
 });
 return YES;
}
static void MangoShareProbe(UIWindow *w,NSUInteger token){
 if(!MangoShareFeatureEnabled)return;
 MangoShareAutoCheckExpiry();
 if(token!=mangoShareProbeGeneration||!MangoDouyin()||!MangoShareReady()||(mangoDisplayLink&&mangoSharePendingToken!=token)||
    !w||w.hidden||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
    (w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive))return;
 NSMutableOrderedSet<NSString *> *lines=[NSMutableOrderedSet orderedSet];
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithArray:w.subviews];
 NSUInteger visited=0,flags=0;
 BOOL contactListVisible=NO,contactCellVisible=NO;
 NSMutableArray<UIView *> *recentCells=[NSMutableArray array],*contactLists=[NSMutableArray array];
 NSMutableArray<UIControl *> *sendButtons=[NSMutableArray array];
 while(queue.count&&visited++<2600){
  UIView *v=queue.lastObject;[queue removeLastObject];
  if(!MangoVisibleOnPage(v)||MangoQuickPanelView(v)||v==mangoShareFallbackHint)continue;
  NSString *name=NSStringFromClass(v.class);
  // Compare exact UI labels only; do not retain unrelated text or names.
  flags|=MangoShareLabelFlag(v.accessibilityLabel);
  if([v isKindOfClass:UILabel.class])flags|=MangoShareLabelFlag(((UILabel *)v).text);
  if([v isKindOfClass:UIButton.class])flags|=MangoShareLabelFlag(((UIButton *)v).currentTitle);
  if(lines.count<18&&MangoShareClass(name))[lines addObject:name];
  // Confirm the panel using the exact classes reported by the manual
  // share diagnostic even when its heading text is not exposed to UIKit.
  BOOL listClass=[name isEqualToString:@"AWEIMShareImpl.ShareContactListView"];
  BOOL recentClass=[name isEqualToString:@"AWEIMShareImpl.ShareContactListRecentShareCell"];
  BOOL targetClass=[name isEqualToString:@"AWEIMShareImpl.ShareContactListTargetCell"];
  if(listClass||recentClass||targetClass){
   CGRect r=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);
   if(!CGRectIsNull(r)&&!CGRectIsEmpty(r)){
    CGPoint p=CGPointMake(CGRectGetMidX(r),CGRectGetMidY(r));
    UIView *hit=[w hitTest:p withEvent:nil];
    if(hit&&(hit==v||[hit isDescendantOfView:v])){
     if(listClass){contactListVisible=YES;[contactLists addObject:v];}
     else contactCellVisible=YES;
     if(recentClass){flags|=MangoShareRecentFlag;[recentCells addObject:v];}
    }
   }
  }
  if([v isKindOfClass:UIControl.class]&&MangoSeparateButton((UIControl *)v)){
   CGPoint p=[v convertPoint:CGPointMake(CGRectGetMidX(v.bounds),CGRectGetMidY(v.bounds)) toView:w];UIView *hit=[w hitTest:p withEvent:nil];
   if(hit&&(hit==v||[hit isDescendantOfView:v]))[sendButtons addObject:(UIControl *)v];
  }
  if(lines.count<18&&[v isKindOfClass:UIControl.class]){
   BOOL inShare=NO;
   for(UIResponder *r=v;r&&r!=w;r=r.nextResponder){
    if(MangoShareClass(NSStringFromClass(r.class))){inShare=YES;break;}
   }
   if(inShare)@try{
    UIControl *c=(UIControl *)v;
    for(id target in c.allTargets){
     for(NSNumber *event in @[@(UIControlEventTouchUpInside),@(UIControlEventPrimaryActionTriggered)]){
      for(NSString *action in [c actionsForTarget:target forControlEvent:event.unsignedIntegerValue]){
       if(lines.count>=18)break;
       [lines addObject:[NSString stringWithFormat:@"%@ → %@.%@",name,NSStringFromClass([target class]),action]];
      }
     }
    }
   }@catch(NSException *e){}
  }
  [queue addObjectsFromArray:v.subviews];
 }
 if(contactListVisible&&contactCellVisible)flags|=MangoShareHeadingFlag;
 if(lines.count)mangoSharePanelInfo=[NSString stringWithFormat:@"结构确认：联系人列表 %@ · 单元 %@\n%@",contactListVisible?@"可见":@"未确认",contactCellVisible?@"可见":@"未确认",[lines.array componentsJoinedByString:@"\n"]];
 if(mangoDisplayLink&&mangoSharePendingToken==token&&(flags&MangoShareHeadingFlag)&&queue.count==0){
  UIScrollView *saved=active;UIView *page=mangoActivePage;NSString *item=[mangoCurrentFeedID copy];CGFloat offset=saved.contentOffset.y;
  mangoSharePendingToken=0;mangoSharePendingUntil=0;stop();
  if(saved&&page&&item.length){mangoShareResumeScroll=saved;mangoShareResumePage=page;mangoShareResumeWindow=w;mangoShareResumeID=item;mangoShareResumeOffset=offset;mangoShareResumeToken=token;}

  mangoHUDStatus=@"已确认分享面板，暂停自动切换";
  mangoShareStatus=@"已确认原生分享面板，发送需手动确认";
 }
 if((flags&MangoShareSeparateFlag)&&queue.count==0){
  if(!mangoShareResumeArmed){
   UIControl *c=sendButtons.count==1?sendButtons.firstObject:nil;
   mangoShareSendInfo=[NSString stringWithFormat:@"分别发送候选 %lu · %@ · 事件 %llu",(unsigned long)sendButtons.count,c?NSStringFromClass(c.class):@"未唯一确认",(unsigned long long)(c?c.allControlEvents:0)];
  }
 }
 MangoShareRecordAvailability(w,token,flags,queue.count==0);
 if(token!=mangoShareRecentAutoToken||mangoDisplayLink||queue.count||!(flags&MangoShareHeadingFlag))return;
 if(flags&MangoShareSeparateFlag){
  if(mangoShareAutoMode&&mangoShareAutoRun){
   if(mangoShareStableSamples<2)return;
   UIControl *candidate=sendButtons.count==1?sendButtons.firstObject:nil;
   if(MangoShareAutoDispatch(w,candidate,token))return;
   if(MangoShareAutoCheckExpiry()||!mangoShareAutoRun)return;
   NSString *reason=mangoShareAutoDecision;
   mangoShareRecentAutoToken=0;
   MangoShareAutoPause([NSString stringWithFormat:@"未通过自动发送校验，已暂停：%@",reason?:@"控件或会话状态不符"]);
   mangoShareStatus=@"固定好友未通过验证，未发送，已暂停";
   MangoShareManualHint(w,token,[NSString stringWithFormat:@"%@。自动分享已暂停。",reason?:@"发送状态无法验证"]);
   return;
  }
  mangoShareRecentAutoToken=0;
  mangoShareStatus=@"已到分别发送阶段，当前没有自动发送授权";
  mangoShareAutoDecision=[NSString stringWithFormat:@"已识别原生发送按钮，但%@",MangoShareAutoStateText()];
  mangoShareRecentInfo=@"已识别分别发送，未授予自动发送权限";
  UIControl *send=sendButtons.count==1?sendButtons.firstObject:nil;
  if(send&&MangoShareControlEvent(send)){
   mangoShareStatus=@"原生分别发送可用，未启用自动发送授权";
   MangoShareManualHint(w,token,@"自动发送未授权。请进入芒果分享辅助，完成登记并手动授权；也可直接手动发送本次。");
  }else{
   mangoShareSendInfo=[NSString stringWithFormat:@"原生发送候选 %lu，等待用户操作",(unsigned long)sendButtons.count];
   MangoShareManualHint(w,token,@"请核对好友并使用抖音原生分别发送。");
  }
  return;
 }
 if(flags&MangoShareGroupFlag){
  mangoShareRecentAutoToken=0;
  mangoShareRecentInfo=@"检测到建群并发送，禁止自动操作";
  MangoShareManualHint(w,token,@"请手动核对好友并选择分别发送，不自动建群。");
  return;
 }
 if(mangoShareRecentAttemptToken==token){
  if(CACurrentMediaTime()-mangoShareRecentAttemptAt>2.5){
   mangoShareRecentAutoToken=0;
   mangoShareStatus=@"最近分享入口未确认下一阶段，保持暂停";
   MangoShareManualHint(w,token,@"请手动打开最近分享并核对好友。");
  }
  return;
 }
 if(mangoShareStableSamples<2)return;
 if(recentCells.count!=1||contactLists.count!=1){
  mangoShareRecentAutoToken=0;
  mangoShareRecentInfo=[NSString stringWithFormat:@"最近分享候选 %lu · 联系人列表 %lu，未唯一确认",(unsigned long)recentCells.count,(unsigned long)contactLists.count];
  MangoShareManualHint(w,token,@"未找到唯一最近分享入口，请手动选择好友。");
  return;
 }
 mangoShareRecentAttemptToken=token;mangoShareRecentAttemptAt=CACurrentMediaTime();
 if(MangoShareOpenRecent(recentCells.firstObject,contactLists.firstObject,w)){
  mangoShareStatus=@"已请求打开最近分享，等待分别发送界面";
 }else{
  mangoShareRecentAutoToken=0;
  mangoShareStatus=@"最近分享入口未响应，保持暂停";
  MangoShareManualHint(w,token,@"请手动打开最近分享并核对好友。");
 }
}
static void MangoObserveManualShare(UITouch *touch){
 if(!MangoShareFeatureEnabled)return;
 if(!MangoDouyin()||!MangoShareReady()||!touch.window)return;
 UIWindow *w=touch.window;
 UIView *v=touch.view?:[w hitTest:[touch locationInView:w] withEvent:nil];
 for(UIView *p=v;p&&p!=w;p=p.superview){
  if(![NSStringFromClass(p.class) isEqualToString:@"AWEFeedVideoButton"]||![p.accessibilityLabel isEqualToString:@"分享"])continue;
  mangoShareManualTrace=[NSString stringWithFormat:@"手动分享按钮：%@",MangoShareButtonMethodInfo(p)];
  mangoShareManualTraceUntil=CACurrentMediaTime()+1.5;
  NSUInteger token=++mangoShareProbeGeneration;
  mangoSharePendingToken=0;mangoSharePendingUntil=0;
  mangoShareStatus=@"已记录手动打开分享入口";
  mangoShareAvailability=@"等待手动分享面板";
  mangoShareFallbackNotified=NO;mangoShareLastFlags=0;mangoShareStableSamples=0;mangoShareSawSend=NO;
  __weak UIWindow *weakWindow=w;
  for(NSNumber *delay in @[@0.5,@1.5,@3,@6,@12]){
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{MangoShareProbe(weakWindow,token);});
  }
  break;
 }
}
static BOOL MangoOpenSharePanel(UIScrollView *v,NSString *itemID){
 if(!MangoShareFeatureEnabled)return NO;
 if(!MangoDouyin()||!MangoShareReady()||!itemID.length||![MangoShareCurrentVideo(v) isEqualToString:itemID])return NO;
 UIWindow *w=v.window;UIViewController *presenter=MangoSharePresenter(w);
 if(!presenter||presenter.presentedViewController||MangoQuickPanelView(MangoPageView(w))||
    !(v==presenter.viewIfLoaded||[v isDescendantOfView:presenter.viewIfLoaded])){
  mangoShareStatus=@"没有可用的原生分享页面，未触发";mangoShareTriggerInfo=@"当前可见作品与前台控制器不一致";return NO;
 }
 UIView *button=MangoShareNativeButton(w,presenter.viewIfLoaded);
 if(!button){
  // A missing share entry must never terminate the active scroll session.
  mangoShareStatus=@"未匹配唯一分享入口，跳过本次分享，继续自动切换";
  mangoShareAvailability=@"未打开分享面板";
  return NO;
 }
 UIControlEvents event=MangoShareControlEvent(button);
 BOOL access=MangoShareAccessibilityAction(button);
 BOOL tap=MangoShareTapForButton(button,NULL)!=nil;
 UIAccessibilityCustomAction *custom=MangoShareCustomAction(button);
 BOOL direct=MangoShareDirectTouchAction(button);
 if(!event&&!access&&!tap&&!custom&&!direct){mangoShareStatus=@"无可用分享动作，继续自动切换";return NO;}
 NSUInteger token=++mangoShareProbeGeneration;
 mangoShareRecentAutoToken=mangoDisplayLink?token:0;
 mangoShareRecentAttemptToken=0;mangoShareRecentAttemptAt=0;mangoShareRecentInfo=@"等待最近分享入口";
 __weak UIWindow *weakWindow=w;
 mangoSharePanelInfo=@"等待原生分享控件诊断";
 mangoShareTriggerInfo=@"已确认当前作品，已进入原生分享入口检查";
 mangoShareAvailability=@"等待分享面板稳定";
 mangoShareLastFlags=0;mangoShareStableSamples=0;mangoShareFallbackNotified=NO;mangoShareSawSend=NO;
 [mangoShareFallbackHint removeFromSuperview];mangoShareFallbackHint=nil;
 // Keep the scroll session alive until a real share sheet is confirmed.
 // All callers execute on the main thread. A finite enrolled session may proceed.
 if(mangoDisplayLink){mangoSharePendingToken=token;mangoSharePendingUntil=CACurrentMediaTime()+3.2;}
 BOOL requested=NO;
 @try{
  if(event){[(UIControl *)button sendActionsForControlEvents:event];requested=YES;}
  else if(access)requested=[button accessibilityActivate];
  else if(custom)requested=custom.actionHandler(custom);
  else if(direct)requested=MangoShareInvokeDirectTouch(button);
  else if(tap)requested=MangoShareInvokeTap(button);
 }@catch(NSException *e){requested=NO;}
 if(!requested){
  mangoSharePendingToken=0;mangoSharePendingUntil=0;mangoShareRecentAutoToken=0;
  mangoShareStatus=@"分享动作未响应，继续自动切换";
  mangoShareAvailability=@"未打开分享面板";
  return NO;
 }
 mangoShareStatus=direct&&!event&&!access&&!custom?@"已调用原生TouchUp回调，等待分享面板确认":tap&&!event&&!access&&!custom?@"已调用原生单击手势回调，等待分享面板确认":@"已请求打开原生分享面板，等待确认";
 // Sample only the visible, foreground share interface during this brief
 // compatibility test. Testing does not send and native sends are never retried.
 for(NSNumber *delay in @[@0.5,@1.5,@2.5,@4,@6,@9,@12,@20]){
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
   MangoShareProbe(weakWindow,token);
  });
 }
 return YES;
}
static BOOL MangoOfferShare(UIScrollView *v,BOOL before){
 if(!MangoShareFeatureEnabled)return NO;
 NSInteger every=MangoShareEvery();
 if(!MangoDouyin()||!every||before!=MangoShareBefore()||horizontal||direction<=0)return NO;
 if(!MangoShareInitialized()){mangoShareStatus=@"未初始化：禁止触发分享";return NO;}
 if(mangoShareAutoMode){
  MangoShareAutoCheckExpiry();
  if(!mangoShareAutoRun||!MangoShareAutoValid()||v.window!=mangoShareAutoWindow){
   if(mangoShareAutoRun)MangoShareAutoPause(@"当前分享条件不符，已暂停分享；继续滑动");
   return NO;
  }
  if(CACurrentMediaTime()-mangoShareAutoLastAt<mangoShareAutoSessionInterval)return NO;
 }
 if(mangoHUDKeyboard){mangoShareStatus=@"键盘避让：未触发分享提示";return NO;}
 // "Before" means first confirmed entry into a visible video, not a
 // guarantee that the host player's autoplay has not yet started.
 id model=MangoShareVisibleModel(v);
 NSInteger kind=MangoAWEModelKind(model);
 if(kind==2||kind==4||(mangoStaticConfirmed&&(mangoTimedKind==5||mangoTimedKind==6))){mangoShareStatus=@"当前为直播、广告或特殊推荐卡，跳过分享辅助";return NO;}
 NSString *itemID=MangoShareCurrentVideo(v);
 if(!itemID.length||(!before&&(![itemID isEqualToString:mangoCurrentFeedID]||
    !isfinite(mangoCurrentFeedOffset)||fabs(v.contentOffset.y-mangoCurrentFeedOffset)>MAX(8,v.bounds.size.height*.15)))){
  mangoShareStatus=@"当前可见作品身份未确认，未触发分享提示";
  mangoShareTriggerInfo=[NSString stringWithFormat:@"当前模型 %@ · 作品ID %@ · 时机 %@",model?NSStringFromClass([model class]):@"未识别",itemID.length?@"已识别":@"未识别",before?@"进入作品":@"结束"];
  return NO;
 }
 if(!before&&(kind==1||kind==3)&&(!mangoStaticReady||mangoTimedKind!=kind)){
  mangoShareStatus=@"等待图文、文字或动图倒计时结束";return NO;
 }
 if(!mangoShareSeen)mangoShareSeen=[NSMutableSet set];
 if([mangoShareSeen containsObject:itemID])return NO;
 [mangoShareSeen addObject:itemID];
 if(++mangoShareCount<(NSUInteger)every){mangoShareTriggerInfo=[NSString stringWithFormat:@"分享间隔 %lu/%ld",(unsigned long)mangoShareCount,(long)every];return NO;}
 mangoShareCount=0;
 return MangoOpenSharePanel(v,itemID);
}
static __attribute__((unused)) void MangoTestSharePanel(UIWindow *w){
 if(!MangoShareFeatureEnabled)return;
 if(!MangoDouyin()||!MangoShareReady()||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
 UIScrollView *v=MangoShareFeedAtCenter(w);
 NSString *itemID=MangoShareCurrentVideo(v);
 if(v&&itemID.length&&MangoOpenSharePanel(v,itemID))return;
 mangoShareStatus=@"测试未打开分享：当前作品或前台页面未确认";
 mangoShareTriggerInfo=[NSString stringWithFormat:@"测试容器 %@ · 作品ID %@",v?NSStringFromClass(v.class):@"未找到",itemID.length?@"已识别":@"未识别"];
 UIViewController *vc=MangoSharePresenter(w);
 if(vc&&!vc.presentedViewController){
  UIAlertController *tip=[UIAlertController alertControllerWithTitle:@"未识别当前作品" message:@"请在抖音推荐页的普通作品上重新测试。测试不会发送消息。若仍失败，请复制芒果运行诊断。" preferredStyle:UIAlertControllerStyleAlert];
  [tip addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleCancel handler:nil]];
  [vc presentViewController:tip animated:YES completion:nil];
 }
}
// Dedicated jailbreak-local storage. Never treat per-app CFPreferences as shared data.
static NSString *mangoStoreStatus=@"尚未检查";
static int mangoSandyCode=-1;
static CFTimeInterval mangoSandyLast=0;
static NSString *MangoCareStoreRoot(void){
 NSString *mirror=MangoMirrorPath();NSString *dir=mirror.stringByDeletingLastPathComponent;
 return [(dir?:@"/var/jb/var/mobile/Library/Preferences") stringByAppendingPathComponent:@"com.mango.scroll.carememo"];
}
static BOOL MangoMemoShared(void){static CFTimeInterval last=0;static BOOL shared=YES;CFTimeInterval now=CACurrentMediaTime();if(now-last>.25){id v=MangoSharedSnapshot(Domain)[@"MemoShared"];shared=!v||[v boolValue];last=now;}return shared;}
static NSString *MangoMemoStorageRoot(void){return MangoMemoShared()?MangoCareStoreRoot():[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/MangoScroll/IndependentMemo"];}
static void MangoApplyStoreAccess(void){
 CFTimeInterval now=CACurrentMediaTime();if(mangoSandyCode==0||(mangoSandyLast>0&&now-mangoSandyLast<10))return;mangoSandyLast=now;
 Dl_info i={0};void *handle=NULL;if(dladdr((const void *)&MangoApplyStoreAccess,&i)&&i.dli_fname){NSString *image=[NSString stringWithUTF8String:i.dli_fname];NSString *folder=image.stringByDeletingLastPathComponent;NSString *linked=[folder stringByAppendingPathComponent:@".jbroot/usr/lib/libsandy.dylib"];handle=dlopen(linked.fileSystemRepresentation,RTLD_LAZY|RTLD_LOCAL);
  if(!handle){for(NSString *mark in @[@"/Library/MobileSubstrate/DynamicLibraries/",@"/usr/lib/TweakInject/"]){NSRange range=[image rangeOfString:mark];if(range.location!=NSNotFound){NSString *path=[[image substringToIndex:range.location] stringByAppendingString:@"/usr/lib/libsandy.dylib"];handle=dlopen(path.fileSystemRepresentation,RTLD_LAZY|RTLD_LOCAL);if(handle)break;}}}}
 if(!handle)handle=dlopen("/var/jb/usr/lib/libsandy.dylib",RTLD_LAZY|RTLD_LOCAL);
 typedef int (*Apply)(const char *);Apply apply=(Apply)dlsym(handle?:RTLD_DEFAULT,"libSandy_applyProfile");
 mangoSandyCode=apply?apply("com.mango.scroll.carememo"):-2;
}
static NSString *MangoStoreDiagnostics(void){return [NSString stringWithFormat:@"\n备忘录存储：%@ · %@ · 访问组件=%d",MangoMemoShared()?@"本机共享":@"应用独立",mangoStoreStatus,mangoSandyCode];}
@interface MangoCareStore : NSObject
+ (instancetype)shared;
- (id)objectForKey:(NSString *)key;
- (id)access:(NSString *)key value:(id)value write:(BOOL)write;
- (void)setObject:(id)value forKey:(NSString *)key;
- (void)removeObjectForKey:(NSString *)key;
- (BOOL)boolForKey:(NSString *)key;
- (NSInteger)integerForKey:(NSString *)key;
- (double)doubleForKey:(NSString *)key;
- (NSString *)stringForKey:(NSString *)key;
- (void)setBool:(BOOL)value forKey:(NSString *)key;
- (void)setInteger:(NSInteger)value forKey:(NSString *)key;
- (void)setDouble:(double)value forKey:(NSString *)key;
@end
static NSUInteger mangoStoreCacheGeneration=0;
@implementation MangoCareStore
+ (instancetype)shared{static MangoCareStore *s;static dispatch_once_t once;dispatch_once(&once,^{s=[MangoCareStore new];});return s;}
- (id)access:(NSString *)key value:(id)value write:(BOOL)write{
 BOOL shared=![key hasPrefix:@"MangoMemo"]||MangoMemoShared();NSString *root=[key hasPrefix:@"MangoMemo"]?MangoMemoStorageRoot():MangoCareStoreRoot();
 static NSMutableDictionary *cache,*expiry;static NSMutableSet *migrationChecked;
 if(!cache){cache=[NSMutableDictionary new];expiry=[NSMutableDictionary new];migrationChecked=[NSMutableSet new];}
 static NSUInteger generation=0;if(generation!=mangoStoreCacheGeneration){[cache removeAllObjects];[expiry removeAllObjects];generation=mangoStoreCacheGeneration;}
 NSString *cacheKey=[NSString stringWithFormat:@"%@/%@",root,key];CFTimeInterval now=CACurrentMediaTime();
 if(!write&&[expiry[cacheKey] doubleValue]>now){id v=cache[cacheKey];return v==NSNull.null?nil:v;}
 // Preserve last verified values when another process briefly owns the lock.
 NSFileManager *fm=NSFileManager.defaultManager;
 if(shared)MangoApplyStoreAccess();
 NSError *dirError=nil;[fm createDirectoryAtPath:root withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&dirError];
 int fd=open([[root stringByAppendingPathComponent:@"store.lock"] fileSystemRepresentation],O_CREAT|O_RDWR|O_NOFOLLOW,0600);
 if(fd<0){mangoStoreStatus=[NSString stringWithFormat:@"打开失败 errno=%d",errno];return nil;}
 if(flock(fd,LOCK_EX|LOCK_NB)!=0){int failure=errno;mangoStoreStatus=[NSString stringWithFormat:@"共享锁暂忙 errno=%d",failure];close(fd);if(!write){NSDictionary *stable=[NSDictionary dictionaryWithContentsOfFile:[root stringByAppendingPathComponent:@"settings.plist"]];id prior=stable?stable[key]:cache[cacheKey];return prior==NSNull.null||([prior isKindOfClass:NSDictionary.class]&&[prior[@"MangoDeleted"] boolValue])?nil:prior;}return nil;}
 NSString *path=[root stringByAppendingPathComponent:@"settings.plist"];
 NSDictionary *existing=[NSDictionary dictionaryWithContentsOfFile:path];if(!existing&&[fm fileExistsAtPath:path]){mangoStoreStatus=@"读取失败，保留原文件";flock(fd,LOCK_UN);close(fd);return nil;}
 NSMutableDictionary *p=[existing mutableCopy]?:[NSMutableDictionary dictionary];
 id result=p[key];BOOL changed=NO;
 if(!result&&!write&&![migrationChecked containsObject:cacheKey]){
  [migrationChecked addObject:cacheKey];
  NSString *legacyRoot=@"/var/mobile/Library/Preferences/com.mango.scroll.carememo";id old=nil;
  if(shared&&![root isEqual:legacyRoot])old=[NSDictionary dictionaryWithContentsOfFile:[legacyRoot stringByAppendingPathComponent:@"settings.plist"]][key];
  if(!old&&shared){CFStringRef dom=CFSTR("com.mango.scroll.carememo");CFPreferencesSynchronize(dom,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);old=CFBridgingRelease(CFPreferencesCopyValue((__bridge CFStringRef)key,dom,kCFPreferencesCurrentUser,kCFPreferencesAnyHost));}
  if(!old)old=[NSUserDefaults.standardUserDefaults objectForKey:key];
  if(old){result=old;p[key]=old;changed=YES;
   if([key isEqual:@"MangoMemoItems"]&&[old isKindOfClass:NSArray.class]){
    NSString *dest=[root stringByAppendingPathComponent:@"Memos"];[fm createDirectoryAtPath:dest withIntermediateDirectories:YES attributes:nil error:nil];
    for(NSString *src in @[[legacyRoot stringByAppendingPathComponent:@"Memos"],[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/MangoScroll/Memos"]])for(NSString *name in [fm contentsOfDirectoryAtPath:src error:nil])if([[NSUUID alloc]initWithUUIDString:name]){NSString *to=[dest stringByAppendingPathComponent:name];if(![fm fileExistsAtPath:to])[fm copyItemAtPath:[src stringByAppendingPathComponent:name] toPath:to error:nil];}
   }
  }
 }
 if(write){p[key]=value?:@{@"MangoDeleted":@YES};result=p[key];changed=YES;}
 BOOL ok=!changed||[p writeToFile:path atomically:YES];
 mangoStoreStatus=ok?@"真实文件读写正常":@"保存失败，未确认写入";
 flock(fd,LOCK_UN);close(fd);if(!ok)return nil;if(write){[cache removeAllObjects];[expiry removeAllObjects];}
 id decoded=[result isKindOfClass:NSDictionary.class]&&[result[@"MangoDeleted"] boolValue]?nil:result;
 cache[cacheKey]=decoded?:NSNull.null;expiry[cacheKey]=@(CACurrentMediaTime()+.75);
 return decoded;
}
- (id)objectForKey:(NSString *)k{return [self access:k value:nil write:NO];}
- (void)setObject:(id)v forKey:(NSString *)k{[self access:k value:v write:YES];}
- (void)removeObjectForKey:(NSString *)k{[self setObject:nil forKey:k];}
- (BOOL)boolForKey:(NSString *)k{return [[self objectForKey:k] boolValue];}
- (NSInteger)integerForKey:(NSString *)k{return [[self objectForKey:k] integerValue];}
- (double)doubleForKey:(NSString *)k{return [[self objectForKey:k] doubleValue];}
- (NSString *)stringForKey:(NSString *)k{id v=[self objectForKey:k];return [v isKindOfClass:NSString.class]?v:nil;}
- (void)setBool:(BOOL)v forKey:(NSString *)k{[self setObject:@(v) forKey:k];}
- (void)setInteger:(NSInteger)v forKey:(NSString *)k{[self setObject:@(v) forKey:k];}
- (void)setDouble:(double)v forKey:(NSString *)k{[self setObject:@(v) forKey:k];}
@end
static NSString *MangoOptionKey(NSString *bid,NSString *key){return [NSString stringWithFormat:@"MangoScrollApp.%@.%@",bid,key];}
static NSString *MangoOptionLegacy(NSString *key){
 if([key isEqualToString:@"speed"])return @"MangoLocalScrollSpeed";
 if([key isEqualToString:@"interval"])return MangoNovelApp()?MangoNovelIntervalKey:MangoDouyinIntervalKey;
 if([key isEqualToString:@"watch"])return @"MangoWatchFinishEnabled";
 if([key isEqualToString:@"ad"])return @"MangoAdInstant";
 return nil;
}
static id MangoAppOption(NSString *bid,NSString *key){
 if(!bid.length||!key.length)return nil;
 NSString *storage=MangoOptionKey(bid,key);id value=[[MangoCareStore shared] objectForKey:storage];
 if([value isKindOfClass:NSNumber.class])return value;
 if([bid isEqualToString:NSBundle.mainBundle.bundleIdentifier]){
  NSString *legacy=MangoOptionLegacy(key);id local=legacy?[NSUserDefaults.standardUserDefaults objectForKey:legacy]:nil;
  if([local isKindOfClass:NSNumber.class]){
   static NSMutableSet *attempted;if(!attempted)attempted=[NSMutableSet new];
   if(![attempted containsObject:storage]){[attempted addObject:storage];[[MangoCareStore shared] setObject:local forKey:storage];}
   return local;
  }
 }
 return nil;
}
static void MangoSetAppOption(NSString *bid,NSString *key,NSNumber *value){
 if(!bid.length||!key.length||!value)return;
 [[MangoCareStore shared] setObject:value forKey:MangoOptionKey(bid,key)];
 if([bid isEqualToString:NSBundle.mainBundle.bundleIdentifier]){NSString *legacy=MangoOptionLegacy(key);if(legacy)[NSUserDefaults.standardUserDefaults setObject:value forKey:legacy];}else if([NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"])notify_post("com.mango.scroll.slide.settings.v2");
}
static UIWindow *MangoGlobalReminderHost(void);
static BOOL MangoGlobalReminderProcess(void){return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"];}
static BOOL mangoGlobalCareTestPending=NO;
#import "MangoUILayout.h"
static NSString *MangoCareFront(void);
static BOOL MangoGameActive(void){
 NSString *bid=MangoGlobalReminderProcess()?MangoCareFront():NSBundle.mainBundle.bundleIdentifier;
 if(!bid.length||![bid containsString:@"."]||[bid isEqual:@"com.apple.springboard"])return NO;
 NSNumber *overrideValue=[[MangoCareStore shared] objectForKey:[@"MangoGameApp." stringByAppendingString:bid]];
 if([overrideValue isKindOfClass:NSNumber.class])return overrideValue.boolValue;
 static NSString *lastBid;static BOOL game;static CFTimeInterval checked;
 CFTimeInterval now=CACurrentMediaTime();
 if([lastBid isEqual:bid]&&now-checked<30)return game;
 lastBid=[bid copy];checked=now;game=NO;
 @try{
  Class cls=NSClassFromString(@"LSApplicationProxy");SEL get=NSSelectorFromString(@"applicationProxyForIdentifier:");
  id app=[cls respondsToSelector:get]?((id(*)(id,SEL,id))objc_msgSend)(cls,get,bid):nil;
  for(NSString *key in @[@"genreID",@"genreIDs",@"genre",@"applicationCategoryType",@"applicationTags"]){
   SEL sel=NSSelectorFromString(key);
   if(![app respondsToSelector:sel])continue;
   NSMethodSignature *sig=[app methodSignatureForSelector:sel];
   if(!sig||sig.methodReturnType[0]!='@')continue;
   id info=((id(*)(id,SEL))objc_msgSend)(app,sel);
   if(!info)continue;
   NSArray *values=[info isKindOfClass:NSArray.class]?info:@[info];
   for(id value in values){
    NSString *tag=[[value description] lowercaseString];
    if([@[@"6014",@"game",@"games",@"游戏",@"public.app-category.games"] containsObject:tag]||[tag hasSuffix:@"-games"]){game=YES;break;}
   }
   if(game)break;
  }
 }@catch(NSException *e){}
 MangoDiagEvent(@"游戏免打扰",[NSString stringWithFormat:@"%@ · 自动识别=%d",bid,game]);
 return game;
}
static BOOL MangoGameQuiet(BOOL memo){
 return MangoGameActive()&&![[MangoCareStore shared] boolForKey:memo?@"MangoMemoGameQuietOff":@"MangoCareGameQuietOff"];
}
#import "MangoMemoCore.h"
static BOOL mangoCareScheduledShow=NO;
static NSDictionary *mangoCareResumePayload;
static NSString *mangoCareNewSessionID,*mangoCareClosedID;
static __weak UIWindow *mangoCareSourceWindow;
static UIWindow *mangoCareHostWindow;
static const char *MangoSlideNotification="com.mango.scroll.slide.settings.v2";
static BOOL MangoPluginEnabled(void){id v=MangoSharedSnapshot(Domain)[@"Enabled"];return !v||[v boolValue];}
static BOOL MangoOrdinaryEnabled(void){static BOOL last=YES;id v=[[MangoCareStore shared] objectForKey:@"MangoOrdinarySlideOn"];if([v isKindOfClass:NSNumber.class])last=[v boolValue];return last;}
static BOOL MangoSlideAppEnabled(NSString *bid){id v=MangoAppOption(bid,@"slideEnabled");return !v||[v boolValue];}
static BOOL MangoSlideFeatureEnabled(NSString *feature){id v=[[MangoCareStore shared] objectForKey:[@"MangoSlideFeature." stringByAppendingString:feature]];return !v||[v boolValue];}
static BOOL MangoOrdinaryAllowed(void){return MangoPluginEnabled()&&MangoOrdinaryEnabled()&&MangoSlideAppEnabled(NSBundle.mainBundle.bundleIdentifier);}
static BOOL MangoSlideModeAllowed(NSInteger m){
 if(m==0||m==2)return MangoSlideFeatureEnabled(@"continuous");if(m==5)return MangoSlideFeatureEnabled(@"novel");
 if(m==1)return MangoSlideFeatureEnabled(@"timed");return YES;
}
static BOOL MangoAdOnlyPossible(void){return MangoPluginEnabled()&&(MangoDouyin()||MangoKSFeed(active))&&mangoDisplayLink&&active&&active.window&&!horizontal&&(mode==1||mode==4)&&!mangoHUDPaused&&[[config() objectForKey:@"enabled"] boolValue];}
static void MangoSlideCancelPending(void){
 gestureGeneration++;mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoManualContinuation=nil;mangoForegroundSession=nil;mangoRunningSession=nil;mangoInterruptedSession=nil;mangoDMReturnScroll=nil;mangoDMReturnPage=nil;mangoDMVisitedDetail=NO;mangoDetailPendingIndex=nil;mangoDetailPendingTable=nil;mangoHUDForceNext=NO;
}
static void MangoDYClearAdvance(void);
static void MangoBoundaryStop(NSString *reason){
 // End only Mango's automation lease. Native scrolling, controls, gestures,
 // window interaction, keyboard, and return routing remain untouched.
 NSString *axis=horizontal?@"横向":@"纵向";CGFloat sign=direction;
 NSString *owner=active?NSStringFromClass(active.class):@"自定义/无";
 MangoSlideCancelPending();MangoDYClearAdvance();stop();
 mangoStopTouch=NO;mangoTouchView=nil;mangoTouchWindow=nil;mangoTouchPage=nil;
 mangoInitialWorkScroll=nil;mangoInitialWorkOffset=0;mangoInitialKSCell=nil;mangoInitialKSIndex=nil;
 mangoInitialDYCaptured=NO;mangoInitialDYID=nil;mangoInitialDYIndex=nil;mangoInitialPhotoID=nil;mangoInitialWorkGeneration=0;
 mangoDYIntentScroll=nil;mangoDYIntentPan=NO;mangoDYIntentOffset=0;mangoDYGestureFront=nil;
 mangoSettingsPan=nil;[mangoNativeGenerations removeAllObjects];
 mangoGestureStatus=[NSString stringWithFormat:@"%@ · 仅停止芒果，原生交互已释放",reason];
 MangoDiagEvent(@"滚动边界",[NSString stringWithFormat:@"%@ · %@ · direction=%.0f · 容器=%@",mangoGestureStatus,axis,sign,owner]);
}
static void MangoSlideSync(void){
 BOOL allowed=MangoOrdinaryAllowed();
 if(!allowed){
  if(mangoDisplayLink&&MangoAdOnlyPossible()){
   if(!mangoSlideAdOnly){MangoSlideCancelPending();resetVideo();MangoHUDHide();mangoSlideAdOnly=YES;mangoGestureStatus=@"滑动关闭 · 仅保留已运行广告路径";}
  }else if(mangoDisplayLink||mangoForegroundSession||mangoManualContinuation||mangoRunningSession||mangoInterruptedSession||mangoGestureAllowed||mangoTrackedTouch){MangoSlideCancelPending();stop();mangoSlideAdOnly=NO;mangoGestureStatus=@"滑动已关闭";}
  else mangoSlideAdOnly=NO;
 }else if(mangoSlideAdOnly){MangoSlideCancelPending();stop();mangoSlideAdOnly=NO;}
 else if(mangoDisplayLink&&!MangoSlideModeAllowed(mode)){MangoSlideCancelPending();stop();mangoGestureStatus=@"当前滑动功能已关闭";}
}
static BOOL MangoSetSlideValue(NSString *key,BOOL on){id saved=[[MangoCareStore shared] access:key value:@(on) write:YES];if(![saved isKindOfClass:NSNumber.class]||[saved boolValue]!=on){MangoDiagEvent(@"滑动控制",@"共享配置保存失败，保持实际状态");return NO;}mangoStoreCacheGeneration++;MangoSlideCancelPending();MangoSlideSync();notify_post(MangoSlideNotification);[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.SlideStateChanged" object:nil];return YES;}
static void MangoSetOrdinaryEnabled(BOOL on){if(MangoPluginEnabled())MangoSetSlideValue(@"MangoOrdinarySlideOn",on);}
static void MangoSetSlideAppEnabled(NSString *bid,BOOL on){if(bid.length&&MangoPluginEnabled())MangoSetSlideValue(MangoOptionKey(bid,@"slideEnabled"),on);}
static void MangoSetSlideFeature(NSString *feature,BOOL on){if(MangoPluginEnabled()&&MangoOrdinaryEnabled())MangoSetSlideValue([@"MangoSlideFeature." stringByAppendingString:feature],on);}
static void MangoCareReset(void){[[MangoCareStore shared] setObject:NSUUID.UUID.UUIDString forKey:@"MangoCareClockRevision"];}
static NSString *MangoCareStatusText(void);
static BOOL MangoCareClockSnooze(NSString *sessionID,NSInteger minutes);
static NSString *MangoCareDiagnostics(void);
static NSInteger MangoCareMinutes(void){NSInteger n=[[MangoCareStore shared] integerForKey:@"MangoCareMinutes"];return n>=1&&n<=120?n:20;}
// Legacy strings stay intact. Only explicitly marked rows need metadata.
static NSArray *MangoCareRows(void){
 id stored=[[MangoCareStore shared] objectForKey:@"MangoCareMessages"];
 NSMutableArray *rows=[NSMutableArray array];
 if([stored isKindOfClass:NSArray.class])for(id row in stored){
  id text=[row isKindOfClass:NSDictionary.class]?row[@"text"]:row;
  if([text isKindOfClass:NSString.class]&&[text length])[rows addObject:row];
 }
 return rows;
}
static BOOL MangoCareUrgent(id row){
 return [row isKindOfClass:NSDictionary.class]&&[row[@"urgent"] boolValue];
}
static NSArray<NSString *> *MangoCareMessages(void){
 NSMutableArray *out=[NSMutableArray array];
 for(id row in MangoCareRows())[out addObject:[row isKindOfClass:NSDictionary.class]?row[@"text"]:row];
 return out;
}
static NSArray *MangoCareNewBuiltins(void){return @[@"忙碌了这么久，也该给自己一点休息时间啦。",@"记得喝口水，照顾好自己也是一件重要的事。",@"愿你忙碌的日子里，也有一刻属于自己的温柔。",@"揉揉眼睛，看看远方，让眼睛休息一下。",@"手机里的世界很精彩，窗外的风景也不错哦。",@"伸个懒腰，把疲惫轻轻赶走。",@"不必事事完美，开心一点就很好。",@"小芒偷偷提醒你，该活动一下肩膀啦。",@"再忙也别忘记按时吃饭。",@"给自己留一点时间，做些真正喜欢的事情。",@"今天有没有遇到什么值得开心的小事呢？",@"放下手机片刻，听听身边的声音。",@"愿你今天的疲惫，都能被晚风轻轻吹散。",@"慢慢来，生活不需要一直赶路。",@"别忘了，你也是需要被照顾的人。",@"累了就歇一会儿，休息也是生活的一部分。",@"小芒希望你每天都能睡个好觉。",@"记得眨眨眼睛，别让它们太辛苦。",@"抬起头，给自己的颈椎放个小假。",@"普普通通的一天，也可以有小小的幸福。",@"愿你的生活，多一点甜，少一点烦恼。",@"今天也要记得对自己好一点。",@"不开心的时候，去吃点喜欢的东西吧。",@"给自己一个微笑，今天已经很努力了。",@"把烦恼暂时放在一边，享受此刻的安静。",@"小芒送你一份不打扰的温柔。",@"有空就出去走走，让阳光陪陪你。",@"别让屏幕占满生活，记得看看真实的世界。",@"愿你忙有所获，闲有所乐。",@"喝杯温水，让今天多一点暖意。",@"生活偶尔需要暂停键，休息一下也很好。",@"希望你今天的快乐，比烦恼多一点。",@"小芒提醒你，坐久了记得起来走走。",@"不用急着完成所有事情，给自己留些余地。",@"愿你每一次努力，都能慢慢开花。",@"今天的好心情，记得留一份给自己。",@"如果有点累，就去听一首喜欢的歌吧。",@"把手机放一放，给眼睛几分钟自由时间。",@"愿你在平凡的日子里，遇见不平凡的小惊喜。",@"照顾好身体，才能去更多想去的地方。",@"小芒提醒你，别忘了补充一点水分。",@"偶尔发发呆，也是一种舒服的生活方式。",@"希望你喜欢的人和事，都能带给你快乐。",@"今天辛苦啦，记得给自己一点奖励。",@"愿你拥有喜欢的生活，也拥有休息的自由。",@"放松肩膀，调整坐姿，让身体舒服一点。",@"别忘记收藏生活里的那些小美好。",@"愿你的每一个明天，都比今天更值得期待。",@"小芒提醒你，健康比多看几个视频更重要。",@"找个舒服的姿势，让身体也开心一下。",@"愿你眼里有光，心里有暖，生活有甜。",@"有些快乐很简单，比如一杯喜欢的饮料。",@"今天也要好好吃饭，好好生活。",@"不妨看看天空，说不定会遇见漂亮的云。",@"小芒给你送来一份轻轻的关心。",@"希望你每天都有属于自己的快乐时光。",@"别把自己安排得太满，留一点空闲给生活。",@"愿你拥有安稳的睡眠和轻松的清晨。",@"无论今天过得怎样，都记得温柔地照顾自己。",@"小芒的关心不打烊，但你记得适当休息呀。"];}
static NSArray *MangoCareDefaultBuiltins(void){return [@[@"宝宝，看了好久啦，记得休息一下眼睛哦～",@"喝口水吧，今天也要水灵灵的。",@"伸个懒腰，给自己放个小假。",@"手机可以慢慢看，身体要好好照顾。",@"今天也要记得好好爱自己呀。",@"揉揉肩膀，别让自己太累啦。",@"快乐很重要，休息也很重要。",@"给眼睛一点时间，看看远方吧。",@"小芒提醒你，记得补充水分哦。",@"放松一下眉头，今天也要开开心心。",@"视频不会跑掉，休息一下也没关系。",@"偷偷给努力生活的你送一朵小花。",@"今天的你，也值得被温柔对待。",@"别忘了眨眨眼睛哦，小可爱。",@"抬抬头，让脖子也休息一会儿。",@"慢一点也没关系，舒服最重要。",@"给自己留一点发呆的时间吧。",@"记得吃饭，记得喝水，记得开心。",@"手机里的世界很精彩，窗外也是。",@"换个舒服的姿势，别一直低着头啦。",@"愿你今天的小烦恼都悄悄溜走。",@"休息几分钟，再继续收集快乐吧。",@"小芒送你一颗甜甜的糖，开心一点呀。",@"照顾好自己，是每天都要做的小事。",@"别只顾着看屏幕，也看看身边的美好。",@"今天有没有给自己一个甜甜的微笑？",@"如果有点累，就把手机放下一会儿吧。",@"愿你的生活像芒果一样甜甜的。",@"给疲惫的眼睛放个迷你假期吧。",@"世界很热闹，也别忘了享受自己的安静时光。"] arrayByAddingObjectsFromArray:MangoCareNewBuiltins()];}
static NSArray *MangoCareBuiltins(void){
 MangoCareStore *d=[MangoCareStore shared];id raw=[d objectForKey:@"MangoCareBuiltinsV2"];BOOL migrated=[raw isKindOfClass:NSArray.class];
 if(!migrated)raw=[d objectForKey:@"MangoCareBuiltins"];
 if(![raw isKindOfClass:NSArray.class])return MangoCareDefaultBuiltins();
 NSMutableArray *a=[NSMutableArray array];for(id x in raw)if([x isKindOfClass:NSString.class]&&[x length]&&![a containsObject:x])[a addObject:x];
 if(!migrated)for(NSString *x in MangoCareNewBuiltins())if(![a containsObject:x])[a addObject:x];return a;
}
static NSArray<NSString *> *MangoCarePool(void){
 NSInteger source=[[MangoCareStore shared] integerForKey:@"MangoCareSource"];NSArray *custom=MangoCareMessages(),*builtin=MangoCareBuiltins();
 NSArray *pool=source==1&&custom.count?custom:source==2?[builtin arrayByAddingObjectsFromArray:custom]:builtin;
 if(!pool.count)pool=@[@"记得好好照顾自己呀。"];return [NSOrderedSet orderedSetWithArray:pool].array;
}
static NSString *MangoCareDraw(NSSet *excluded){
 static NSArray *lastPool;static NSMutableArray *bag;NSArray *pool=MangoCarePool();
 if(![lastPool isEqual:pool]||!bag.count){lastPool=[pool copy];bag=[pool mutableCopy];}
 NSMutableArray *choices=[bag mutableCopy];[choices removeObjectsInArray:excluded.allObjects];
 if(!choices.count){choices=[pool mutableCopy];[choices removeObjectsInArray:excluded.allObjects];}
 if(!choices.count)choices=[bag mutableCopy];NSString *next=choices[arc4random_uniform((uint32_t)choices.count)];[bag removeObject:next];return next;
}
static NSInteger MangoCareStyle(void){return MAX(0,MIN(9,[[MangoCareStore shared] integerForKey:@"MangoCareStyle"]));}
static CGRect MangoCareSafe(UIWindow *w){if(w==mangoCareHostWindow&&mangoCareSourceWindow)w=mangoCareSourceWindow;return MangoUIReminderViewport(w);}
static CGPoint MangoCareCenter(CGRect safe,CGSize size,CGFloat factor){
 NSInteger p=MAX(0,MIN(2,[[MangoCareStore shared] integerForKey:@"MangoCarePosition"]));
 CGFloat half=size.height*factor*.5+8;
 CGFloat y=CGRectGetMinY(safe)+safe.size.height*(p==0?.25:p==1?.50:.78);
 return CGPointMake(CGRectGetMidX(safe),MAX(CGRectGetMinY(safe)+half,MIN(CGRectGetMaxY(safe)-half,y)));
}
@interface MangoCareTile : UIView
@property(nonatomic,strong) UIView *art,*mediaView,*veil;
@property(nonatomic,strong) UIImageView *expandedPhoto;
@property(nonatomic) NSInteger expandedPick;
@property(nonatomic) CGPoint deckPosition,dragStart;
@property(nonatomic) CGFloat deckAngle,deckScale;
@property(nonatomic) BOOL deckPlaced;
@property(nonatomic,strong) UILabel *heading,*body,*clock;
@property(nonatomic,strong) UIButton *close;
@property(nonatomic,strong) CAShapeLayer *ring;
@property(nonatomic,copy) NSArray<NSValue *> *originalFrames;
@property(nonatomic) NSInteger style;
- (void)applyCompact:(BOOL)compact size:(CGSize)size;
@end
@implementation MangoCareTile
- (void)applyCompact:(BOOL)compact size:(CGSize)size{
 if(!self.originalFrames.count)self.originalFrames=@[[NSValue valueWithCGRect:self.art.frame],[NSValue valueWithCGRect:self.heading.frame],[NSValue valueWithCGRect:self.body.frame],[NSValue valueWithCGRect:self.clock.frame],[NSValue valueWithCGRect:self.close.frame]];
 self.transform=CGAffineTransformIdentity;self.bounds=(CGRect){CGPointZero,size};CGFloat w=size.width,h=size.height;self.mediaView.frame=self.bounds;self.veil.frame=self.bounds;self.expandedPhoto.frame=self.bounds;self.expandedPhoto.hidden=YES;self.mediaView.hidden=NO;self.veil.hidden=(self.mediaView==nil);
 for(CALayer *layer in self.layer.sublayers)if([layer isKindOfClass:CAGradientLayer.class])layer.frame=self.bounds;
 for(CALayer *layer in self.mediaView.layer.sublayers)if([layer isKindOfClass:AVPlayerLayer.class])layer.frame=self.mediaView.bounds;
 self.art.transform=CGAffineTransformIdentity;
 if(compact){
 self.layer.cornerRadius=21;self.heading.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];self.heading.textAlignment=NSTextAlignmentCenter;self.heading.numberOfLines=1;self.heading.adjustsFontSizeToFitWidth=YES;self.heading.minimumScaleFactor=.8;
 self.body.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];self.body.textAlignment=NSTextAlignmentCenter;self.body.numberOfLines=0;self.body.adjustsFontSizeToFitWidth=YES;self.body.minimumScaleFactor=.77;
 CGRect af=[self.originalFrames[0] CGRectValue];self.art.bounds=(CGRect){CGPointZero,af.size};CGFloat icon=self.style>=5?MIN(21,MAX(15,h*.16)):MIN(36,MAX(20,h*.26));CGFloat scale=icon/MAX(1,MAX(af.size.width,af.size.height));self.art.center=CGPointMake(w/2,MAX(21,icon/2+8));self.art.transform=CGAffineTransformMakeScale(scale,scale);
 CGFloat y=self.style>=5?MAX(30,icon+8):MAX(39,icon+9);self.heading.frame=CGRectMake(8,y,w-16,19);self.body.frame=CGRectMake(10,y+20,w-20,MAX(16,h-y-27));
 self.clock.frame=CGRectMake(w-58,5,25,25);self.clock.font=[UIFont monospacedDigitSystemFontOfSize:9 weight:UIFontWeightSemibold];self.close.frame=CGRectMake(w-32,0,32,32);[self.close setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
 }else{
 self.layer.cornerRadius=self.style==2?35:self.style==1?30:28;self.art.frame=[self.originalFrames[0] CGRectValue];self.heading.frame=[self.originalFrames[1] CGRectValue];self.body.frame=[self.originalFrames[2] CGRectValue];self.clock.frame=[self.originalFrames[3] CGRectValue];self.close.frame=[self.originalFrames[4] CGRectValue];
 self.heading.font=[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];self.body.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];self.heading.textAlignment=self.body.textAlignment=(self.style==2||self.style==6||self.style==8)?NSTextAlignmentLeft:NSTextAlignmentCenter;self.heading.numberOfLines=0;self.heading.adjustsFontSizeToFitWidth=NO;self.body.adjustsFontSizeToFitWidth=YES;self.body.minimumScaleFactor=.72;self.clock.font=[UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightSemibold];[self.close setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
 }
 if(self.mediaView||self.style>=5){MangoReadableLabel(self.heading);MangoReadableLabel(self.body);if([self.mediaView isKindOfClass:UIImageView.class]){UIImage *photo=((UIImageView *)self.mediaView).image;MangoReadableImage(self.heading,photo);MangoReadableImage(self.body,photo);}}
 if(!self.ring){self.ring=[CAShapeLayer layer];self.ring.fillColor=UIColor.clearColor.CGColor;self.ring.lineWidth=1.3;self.ring.strokeColor=self.clock.textColor.CGColor;self.ring.lineCap=kCALineCapRound;[self.clock.layer addSublayer:self.ring];}
 if(self.style>=5){self.clipsToBounds=NO;for(CALayer *l in self.layer.sublayers)if([l isKindOfClass:CAGradientLayer.class])l.cornerRadius=self.layer.cornerRadius;self.mediaView.layer.cornerRadius=self.layer.cornerRadius;self.veil.layer.cornerRadius=self.layer.cornerRadius;self.veil.clipsToBounds=YES;self.expandedPhoto.layer.cornerRadius=self.layer.cornerRadius;self.expandedPhoto.clipsToBounds=YES;MangoMagicAtmosphere(self,self.art.layer,self.style,YES,YES);MangoMagicHalo(self,self.style,YES,YES);}
 self.ring.frame=self.clock.bounds;CGFloat radius=MAX(3,MIN(self.clock.bounds.size.width,self.clock.bounds.size.height)/2-2);self.ring.path=[UIBezierPath bezierPathWithArcCenter:CGPointMake(CGRectGetMidX(self.clock.bounds),CGRectGetMidY(self.clock.bounds)) radius:radius startAngle:-M_PI_2 endAngle:1.5*M_PI clockwise:YES].CGPath;
}
@end
static CGRect MangoCarePhotoTapRect(MangoCareTile *tile){
 if(!tile.mediaView||tile.mediaView.hidden)return CGRectNull;
 CGFloat d=MIN(72,MIN(tile.bounds.size.width,tile.bounds.size.height)*.46);
 return CGRectMake(CGRectGetMidX(tile.bounds)-d/2,CGRectGetMidY(tile.bounds)-d/2,d,d);
}
@interface MangoCareBanner : UIVisualEffectView <UIGestureRecognizerDelegate>
@property(nonatomic,strong) UIButton *closeButton;
@property(nonatomic,strong) UILabel *clock;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic) CFTimeInterval deadline;
@property(nonatomic) BOOL closing,deckEnabled,expanded,moving;
@property(nonatomic) NSInteger current;
@property(nonatomic) uint32_t layoutSeed;
@property(nonatomic) CGSize cardSize;
@property(nonatomic,strong) NSMutableArray<UIView *> *cards;
@property(nonatomic,strong) NSMutableArray<UILabel *> *clocks;
@property(nonatomic,strong) UIButton *expandButton,*allButton,*snooze20,*snooze30;
@property(nonatomic,strong) UIView *snoozePill;
- (void)layoutCareFooter:(CGFloat)width y:(CGFloat)y;
- (void)snoozeCare:(UIButton *)sender;
- (void)close;
@property(nonatomic,strong) UIScrollView *expandedScroll;
@property(nonatomic) CGRect deckCanvas;
@property(nonatomic) CGRect lastSafe,pendingSafe;
@property(nonatomic) CFTimeInterval safeChangedAt;
@property(nonatomic) BOOL geometryHold;
@property(nonatomic) CFTimeInterval geometryRemaining;
@property(nonatomic) NSInteger focusedIndex,basePhoto,careStyle;
@property(nonatomic,copy) NSString *sessionID,*careHeading;
@property(nonatomic,strong) NSDictionary *careMedia;
- (void)layoutCareDeck;
- (void)restorePreviewPicks:(NSArray *)picks;
- (void)restoreDeckPositions:(NSArray *)positions;
- (NSDictionary *)carePayload;
@end
@implementation MangoCareBanner
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event{
 if(self.hidden||self.alpha<.01||self.closing||!self.userInteractionEnabled)return nil;
 // Single and stacked cards share the same bounded hit regions.
 // The full-screen canvas is transparent to touches between cards.
 for(UIView *v in self.contentView.subviews.reverseObjectEnumerator){if(v.hidden||v.alpha<.01||!v.userInteractionEnabled)continue;
 if(v!=self.expandButton&&v!=self.allButton&&v!=self.snooze20&&v!=self.snooze30&&![self.cards containsObject:v])continue;
 UIView *hit=[v hitTest:[self convertPoint:point toView:v] withEvent:event];if(hit){
  if(!self.deckEnabled&&[self.cards containsObject:v]&&hit==v){MangoCareTile *tile=(MangoCareTile *)v;if(!CGRectContainsPoint(tile.body.bounds,[self convertPoint:point toView:tile.body])&&!CGRectContainsPoint(MangoCarePhotoTapRect(tile),[self convertPoint:point toView:tile]))continue;}
  return hit;
 }}
 return nil;
}
- (CGPoint)boundedDeckCenter:(CGPoint)p tile:(MangoCareTile *)tile{
 CGRect a=self.deckCanvas;CGFloat hw=MIN(a.size.width/2,tile.frame.size.width/2+3),hh=MIN(a.size.height/2,tile.frame.size.height/2+3);
 return CGPointMake(MAX(CGRectGetMinX(a)+hw,MIN(CGRectGetMaxX(a)-hw,p.x)),MAX(CGRectGetMinY(a)+hh,MIN(CGRectGetMaxY(a)-hh,p.y)));
}
- (void)restoreDeckPositions:(NSArray *)positions{
 for(NSUInteger j=0;j<self.cards.count;j++){MangoCareTile *t=(MangoCareTile *)self.cards[j];NSDictionary *p=j<positions.count&&[positions[j] isKindOfClass:NSDictionary.class]?positions[j]:nil;
 t.deckPlaced=[p[@"placed"] boolValue];if(t.deckPlaced){t.deckPosition=CGPointMake(MAX(0,MIN(1,[p[@"x"] doubleValue])),MAX(0,MIN(1,[p[@"y"] doubleValue])));t.deckAngle=MAX(-.23,MIN(.23,[p[@"angle"] doubleValue]));t.deckScale=MAX(.88,MIN(1,[p[@"scale"] doubleValue]));}}
}
- (void)layoutCareFooter:(CGFloat)width y:(CGFloat)y{
 BOOL deck=self.cards.count>1;CGFloat gap=4,pill=MIN(70,MAX(40,width*.30));
 CGFloat each=deck?MIN(88,MAX(1,(width-pill-3*gap-8)/2)):0;
 CGFloat total=deck?each*2+gap*2+pill:pill,x=(width-total)/2;
 self.expandButton.frame=CGRectMake(x,y,each,30);self.allButton.frame=CGRectMake(x+each+gap,y,each,30);
 if(deck)x+=2*each+2*gap;
 self.snoozePill.frame=CGRectMake(x,y+5,pill,20);
 self.snooze20.frame=CGRectMake(x,y,pill/2,30);self.snooze30.frame=CGRectMake(x+pill/2,y,pill/2,30);
 UIView *line=[self.snoozePill viewWithTag:924020];line.frame=CGRectMake(pill/2,4,.5,12);
 [self.contentView bringSubviewToFront:self.snoozePill];[self.contentView bringSubviewToFront:self.snooze20];[self.contentView bringSubviewToFront:self.snooze30];
}
- (void)layoutCareDeck{
 if(!self.window||!self.cards.count)return;
 CGRect safe=MangoCareSafe(self.window);if(safe.size.width<100||safe.size.height<100){self.hidden=YES;return;}self.lastSafe=safe;
 CGFloat cw=self.cardSize.width,ch=self.cardSize.height;NSInteger n=self.cards.count;self.current=MAX(0,MIN(self.current,n-1));
 BOOL expanded=self.expanded&&n>1;self.expanded=expanded;BOOL focus=expanded&&self.focusedIndex>=0&&self.focusedIndex<n;CGFloat footer=38;
 self.expandedScroll.hidden=YES;self.clipsToBounds=NO;self.contentView.clipsToBounds=NO;self.transform=CGAffineTransformIdentity;self.hidden=NO;
 if(expanded){
 self.bounds=(CGRect){CGPointZero,safe.size};self.center=CGPointMake(CGRectGetMidX(safe),CGRectGetMidY(safe));CGFloat w=safe.size.width,h=safe.size.height;
 self.deckCanvas=CGRectMake(5,4,MAX(1,w-10),MAX(1,h-footer-8));
 BOOL wide=w>h*1.4;
 NSInteger cols=wide?MIN(n,4):2,rows=(n+cols-1)/cols;
 CGFloat tw=MIN(183,MAX(44,(w-(wide?48:18))/MAX(1,cols))),th=MIN(165,MAX(44,(h-footer-28)/MAX(1,wide?rows:2)));
 if(wide){CGFloat fit=MIN(1,MIN((w-32)/MAX(1,cols*tw*1.20),(h-footer-20)/MAX(1,rows*th*1.20)));tw*=fit;th*=fit;}
 // Keep the initial scatter near the center, but the entire safe area
 // remains available for manual dragging and focus.
 CGFloat spreadX=wide?MIN(w*.37,245):MIN(w*.23,98),spreadY=wide?MIN(h*.08,18):MIN((h-footer)*.23,th*.48);
 CGFloat cx=CGRectGetMidX(self.deckCanvas),cy=CGRectGetMidY(self.deckCanvas);
 for(NSInteger j=0;j<n;j++){MangoCareTile *t=(MangoCareTile *)self.cards[j];if(t.superview!=self.contentView)[self.contentView addSubview:t];t.hidden=focus&&j!=self.focusedIndex;t.userInteractionEnabled=!t.hidden;
 if(!t.deckPlaced){
 NSInteger row=j/cols,slots=MIN(cols,n-row*cols),slot=(j%cols+(NSInteger)(self.layoutSeed%(uint32_t)MAX(1,slots)))%MAX(1,slots);
 CGFloat dx=wide?(slot-(slots-1)*.5)*MIN(tw*1.13,(w-40)/MAX(1,cols)):(j%2?1:-1)*spreadX;
 CGFloat dy=wide?(row-(rows-1)*.5)*MIN(th*1.18,(h-footer-20)/MAX(1,rows)):(j<2?-1:1)*spreadY;
 CGFloat jitterX=MangoDeckJitter(self.layoutSeed,j,1)*(wide?MIN(15,tw*.12):MIN(30,spreadX*.36)),jitterY=MangoDeckJitter(self.layoutSeed,j,2)*(wide?MIN(12,th*.09):MIN(38,spreadY*.35));
 CGPoint prior=t.deckPosition;CGFloat oldAngle=t.deckAngle,oldScale=t.deckScale;CGPoint next=CGPointMake((cx+dx+jitterX-CGRectGetMinX(self.deckCanvas))/self.deckCanvas.size.width,(cy+dy+jitterY-CGRectGetMinY(self.deckCanvas))/self.deckCanvas.size.height);if(oldScale>0&&hypot((next.x-prior.x)*self.deckCanvas.size.width,(next.y-prior.y)*self.deckCanvas.size.height)<10){next.x+=((prior.x<.5)?1:-1)*16/MAX(1,self.deckCanvas.size.width);next.y+=((prior.y<.5)?1:-1)*10/MAX(1,self.deckCanvas.size.height);}t.deckPosition=next;
 t.deckScale=.89+arc4random_uniform(12)*.01;if(oldScale>0&&fabs(t.deckScale-oldScale)<.025)t.deckScale=oldScale>.945?.90:.99;t.deckAngle=((NSInteger)arc4random_uniform(25)-12)*M_PI/180.;if(oldScale>0&&fabs(t.deckAngle-oldAngle)<4*M_PI/180.)t.deckAngle=oldAngle>=0?-11*M_PI/180.:11*M_PI/180.;t.deckPlaced=YES;}
 if(focus&&j==self.focusedIndex){[t applyCompact:NO size:self.cardSize];t.expandedPhoto.hidden=YES;t.mediaView.hidden=NO;t.veil.hidden=(t.mediaView==nil);CGFloat factor=MIN(1,MIN((w-20)/MAX(1,cw),(h-footer-20)/MAX(1,ch)));t.transform=CGAffineTransformMakeScale(factor,factor);t.center=CGPointMake(cx,cy);[self.contentView bringSubviewToFront:t];}
 else{CGFloat ratio=MIN(tw/MAX(1,cw),th/MAX(1,ch))*t.deckScale;[t applyCompact:YES size:CGSizeMake(cw*ratio,ch*ratio)];t.transform=CGAffineTransformMakeRotation(UIAccessibilityIsReduceMotionEnabled()?0:t.deckAngle);CGPoint pos=CGPointMake(CGRectGetMinX(self.deckCanvas)+t.deckPosition.x*self.deckCanvas.size.width,CGRectGetMinY(self.deckCanvas)+t.deckPosition.y*self.deckCanvas.size.height);t.center=[self boundedDeckCenter:pos tile:t];}
 }
 CGFloat bottom=0;for(UIView *card in self.cards)if(!card.hidden)bottom=MAX(bottom,CGRectGetMaxY(card.frame));
 CGFloat footerY=wide?h-34:MAX(4,MIN(h-34,bottom+12));[self layoutCareFooter:w y:footerY];
 }else{
 CGFloat peek=8*MIN(2,n-1),width=cw+peek*2,height=ch+peek+footer;
 CGFloat factor=MAX(.1,MIN(1,MIN((safe.size.width-16)/MAX(1,width),(safe.size.height-16)/MAX(1,height))));self.bounds=CGRectMake(0,0,width,height);self.center=MangoCareCenter(safe,self.bounds.size,factor);self.transform=CGAffineTransformMakeScale(factor,factor);
 for(NSInteger j=n-1;j>=0;j--){MangoCareTile *v=(MangoCareTile *)self.cards[(self.current+j)%n];if(v.superview!=self.contentView)[self.contentView addSubview:v];[v applyCompact:NO size:self.cardSize];v.hidden=j>2;v.userInteractionEnabled=j==0;CGFloat depth=MIN(j,2),a=UIAccessibilityIsReduceMotionEnabled()?0:MangoDeckJitter(self.layoutSeed,j,3)*.07*depth;v.center=CGPointMake(width/2+MangoDeckJitter(self.layoutSeed,j,4)*4*depth,ch/2+8*depth+MangoDeckJitter(self.layoutSeed,j,5)*3*depth);v.transform=CGAffineTransformScale(CGAffineTransformMakeRotation(a),1-.035*depth,1-.035*depth);[self.contentView bringSubviewToFront:v];}
 [self layoutCareFooter:width y:height-footer+4];
 }
 for(UILabel *clock in self.clocks)clock.hidden=expanded;for(MangoCareTile *tile in self.cards)tile.ring.hidden=expanded;
 self.expandButton.hidden=self.allButton.hidden=n<=1;MangoDisclosureButton(self.expandButton,expanded,YES);if(focus)[self.expandButton setTitle:@"‹ 返回卡片" forState:UIControlStateNormal];[self.contentView bringSubviewToFront:self.expandButton];[self.contentView bringSubviewToFront:self.allButton];
}
- (void)restorePreviewPicks:(NSArray *)picks{
 NSMutableArray *pool=[NSMutableArray array];for(NSUInteger j=0;j<MangoMemoPhotoCount;j++)[pool addObject:@(j)];
 for(NSUInteger j=0;j<self.cards.count;j++){MangoCareTile *tile=(MangoCareTile *)self.cards[j];if(!pool.count)for(NSUInteger k=0;k<MangoMemoPhotoCount;k++)[pool addObject:@(k)];if(!pool.count)break;
 NSInteger pick=j<picks.count?[picks[j] integerValue]:-1;if(pick<0||pick>=(NSInteger)MangoMemoPhotoCount){NSUInteger i=arc4random_uniform((uint32_t)pool.count);pick=[pool[i] integerValue];}[pool removeObject:@(pick)];tile.expandedPick=pick;
 if(!tile.expandedPhoto){tile.expandedPhoto=[[UIImageView alloc]initWithFrame:tile.bounds];tile.expandedPhoto.contentMode=UIViewContentModeScaleAspectFill;tile.expandedPhoto.clipsToBounds=YES;tile.expandedPhoto.userInteractionEnabled=NO;[tile insertSubview:tile.expandedPhoto belowSubview:tile.art];if(!tile.veil){tile.veil=[[UIView alloc]initWithFrame:tile.bounds];tile.veil.backgroundColor=tile.style==3?[UIColor colorWithRed:.12 green:.08 blue:.26 alpha:.65]:[UIColor colorWithWhite:1 alpha:.50];tile.veil.userInteractionEnabled=NO;[tile insertSubview:tile.veil aboveSubview:tile.expandedPhoto];}else [tile insertSubview:tile.expandedPhoto belowSubview:tile.veil];}
 tile.expandedPhoto.image=MangoMemoBuiltinPhoto((NSUInteger)pick);}
}
- (NSDictionary *)carePayload{
 NSMutableArray *messages=[NSMutableArray array],*picks=[NSMutableArray array],*positions=[NSMutableArray array];for(MangoCareTile *tile in self.cards){[messages addObject:tile.body.text?:@""];[picks addObject:@(tile.expandedPick)];[positions addObject:@{@"placed":@(tile.deckPlaced),@"x":@(tile.deckPosition.x),@"y":@(tile.deckPosition.y),@"angle":@(tile.deckAngle),@"scale":@(tile.deckScale)}];}
 NSMutableDictionary *d=[@{@"gameUrgent":@(!self.userInteractionEnabled),@"id":self.sessionID?:@"",@"messages":messages,@"picks":picks,@"positions":positions,@"layoutSeed":@(self.layoutSeed),@"heading":self.careHeading?:@"小芒关心你",@"style":@(self.careStyle),@"photo":@(self.basePhoto),@"expanded":@(self.expanded),@"focus":@(self.focusedIndex),@"current":@(self.current),@"remaining":@(self.geometryHold?self.geometryRemaining:MAX(0,MIN(5,self.deadline-CACurrentMediaTime()))),@"hold":@(self.expanded||self.moving||self.geometryHold),@"stamp":@(CACurrentMediaTime())} mutableCopy];if(self.careMedia)d[@"media"]=self.careMedia;return d;
}
- (void)careTileTap:(UITapGestureRecognizer *)g{
 if(g.state!=UIGestureRecognizerStateRecognized||self.closing)return;
 NSUInteger idx=[self.cards indexOfObjectIdenticalTo:g.view];if(idx==NSNotFound)return;
 MangoCareTile *visibleCard=(MangoCareTile *)g.view;
 // A direct central photo tap uses the existing independent preview. Text
 // outside that target keeps its original copy/focus behavior.
 if((self.expanded||idx==(NSUInteger)self.current)&&CGRectContainsPoint(MangoCarePhotoTapRect(visibleCard),[g locationInView:visibleCard])){
  if(MangoMemoIsVideo(self.careMedia)){MangoMemoOpenVideo(self.window,self.careMedia);return;}
  if(self.careMedia){MangoMemoOpenImage(self.window,self.careMedia);return;}
  UIImageView *iv=[visibleCard.mediaView isKindOfClass:UIImageView.class]?(UIImageView *)visibleCard.mediaView:nil;
  UIImage *photo=iv.image;if(!photo&&visibleCard.expandedPick>=0)photo=MangoMemoBuiltinPhoto((NSUInteger)visibleCard.expandedPick);
  if(photo){MangoMemoOpenPicture(self.window,photo);return;}
 }
 BOOL collapsedCopy=!self.expanded&&idx==(NSUInteger)self.current&&CGRectContainsPoint(visibleCard.body.bounds,[g locationInView:visibleCard.body]);
 if(!self.expanded&&!collapsedCopy)return;
 if(collapsedCopy||self.focusedIndex==(NSInteger)idx){
  MangoCareTile *card=(MangoCareTile *)g.view;
  NSString *message=card.body.text;
  if(!message.length)return;

  [UIPasteboard generalPasteboard].string=message;
  [[[UINotificationFeedbackGenerator alloc]init]
   notificationOccurred:UINotificationFeedbackTypeSuccess];

  if(!collapsedCopy)self.deadline=CACurrentMediaTime()+5;

  BOOL reduce=UIAccessibilityIsReduceMotionEnabled();

  UIView *previous=[card viewWithTag:924017];
  [previous removeFromSuperview];

  [card.layer removeAnimationForKey:@"mangoCareCopyPulse"];

  if(!reduce){
   CAKeyframeAnimation *pulse=
    [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
   pulse.values=@[@1,@.96,@1.03,@1];
   pulse.keyTimes=@[@0,@.25,@.65,@1];
   pulse.duration=.38;
   [card.layer addAnimation:pulse forKey:@"mangoCareCopyPulse"];
  }

  UIVisualEffectView *badge=[[UIVisualEffectView alloc]
   initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialLight]];

  badge.tag=924017;
  badge.bounds=CGRectMake(0,0,126,94);
  badge.center=CGPointMake(CGRectGetMidX(card.bounds),
                           CGRectGetMidY(card.bounds));

  badge.autoresizingMask=UIViewAutoresizingFlexibleLeftMargin|
   UIViewAutoresizingFlexibleRightMargin|
   UIViewAutoresizingFlexibleTopMargin|
   UIViewAutoresizingFlexibleBottomMargin;

  badge.userInteractionEnabled=NO;
  badge.layer.cornerRadius=24;
  badge.layer.masksToBounds=YES;
  badge.layer.borderWidth=.8;
  badge.layer.borderColor=UIColor.whiteColor.CGColor;

  badge.contentView.backgroundColor=
   [UIColor colorWithRed:1 green:.88 blue:.94 alpha:.48];

  UIColor *rose=
   [UIColor colorWithRed:.76 green:.29 blue:.48 alpha:1];

  UIImageView *icon=[[UIImageView alloc]initWithImage:
   [UIImage systemImageNamed:@"checkmark.circle.fill"]];

  icon.frame=CGRectMake(43,12,40,40);
  icon.tintColor=rose;
  icon.contentMode=UIViewContentModeScaleAspectFit;
  [badge.contentView addSubview:icon];

  UILabel *label=[[UILabel alloc]initWithFrame:
   CGRectMake(0,58,126,24)];

  label.text=@"已复制文案";
  label.textAlignment=NSTextAlignmentCenter;
  label.textColor=rose;
  label.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
  [badge.contentView addSubview:label];

  badge.alpha=0;
  if(!reduce){
   badge.transform=CGAffineTransformMakeScale(.82,.82);
  }

  [card addSubview:badge];

  [UIView animateWithDuration:reduce?.12:.25
   delay:0
   options:UIViewAnimationOptionAllowUserInteraction
   animations:^{
    badge.alpha=1;
    badge.transform=CGAffineTransformIdentity;
   } completion:^(BOOL finished){
    if(badge.superview!=card)return;
    if(!finished){
     [badge removeFromSuperview];
     return;
    }

    [UIView animateWithDuration:.25
     delay:1.2
     options:UIViewAnimationOptionAllowUserInteraction
     animations:^{
      badge.alpha=0;
     } completion:^(BOOL done){
      [badge removeFromSuperview];
     }];
   }];

  MangoDiagEvent(@"关心提醒",@"文案已复制");
  return;
 }

 self.focusedIndex=(NSInteger)idx;
 self.deadline=CACurrentMediaTime()+5;
 BOOL reduce=UIAccessibilityIsReduceMotionEnabled();if(reduce)[self layoutCareDeck];else{[self layoutCareDeck];UIView *tile=g.view;CGAffineTransform target=tile.transform;tile.transform=CGAffineTransformScale(target,.94,.94);[[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleSoft] impactOccurred];[UIView animateWithDuration:.34 delay:0 usingSpringWithDamping:.76 initialSpringVelocity:.3 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{tile.transform=target;} completion:nil];}
 MangoDiagEvent(@"关心提醒",self.focusedIndex>=0?@"单卡放大":@"返回四宫格");
}
- (void)careTilePan:(UIPanGestureRecognizer *)g{
 if(!self.expanded||self.closing)return;MangoCareTile *tile=(MangoCareTile *)g.view;BOOL reduce=UIAccessibilityIsReduceMotionEnabled();BOOL focused=self.focusedIndex>=0;
 if(g.state==UIGestureRecognizerStateBegan){self.moving=YES;tile.dragStart=tile.center;[self.contentView bringSubviewToFront:tile];[self.contentView bringSubviewToFront:self.expandButton];[self.contentView bringSubviewToFront:self.allButton];if(!reduce)[[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleSoft] impactOccurred];}
 if(g.state==UIGestureRecognizerStateBegan||g.state==UIGestureRecognizerStateChanged){CGPoint p=[g translationInView:self];CGPoint pos=CGPointMake(tile.dragStart.x+p.x,tile.dragStart.y+p.y);tile.center=[self boundedDeckCenter:pos tile:tile];if(!reduce&&!focused){tile.transform=CGAffineTransformMakeRotation(tile.deckAngle+MAX(-.045,MIN(.045,p.x*.0006)));}self.deadline=CACurrentMediaTime()+5;return;}
 self.moving=NO;self.deadline=CACurrentMediaTime()+5;
 CGPoint displacement=[g translationInView:self],velocity=[g velocityInView:self];if(focused&&g.state==UIGestureRecognizerStateEnded&&self.cards.count>1&&fabs(displacement.y)>MAX(45,fabs(displacement.x)*1.4)&&fabs(velocity.y)>280){tile.center=tile.dragStart;NSInteger count=self.cards.count;self.focusedIndex=(self.focusedIndex+(displacement.y<0?1:count-1))%count;[self layoutCareDeck];[[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleSoft] impactOccurred];return;}
 void (^restore)(void)=^{if(!focused)tile.transform=CGAffineTransformMakeRotation(reduce?0:tile.deckAngle);tile.center=[self boundedDeckCenter:tile.dragStart tile:tile];};if(reduce)restore();else [UIView animateWithDuration:.35 delay:0 usingSpringWithDamping:.73 initialSpringVelocity:.25 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:restore completion:nil];
}
- (void)toggleCareDeck{
 if(self.cards.count<2)return;
 if(self.focusedIndex>=0){self.focusedIndex=-1;[self layoutCareDeck];return;}
 self.expanded=!self.expanded;
 self.layoutSeed=MangoDeckNextSeed(self.layoutSeed);for(MangoCareTile *tile in self.cards)tile.deckPlaced=NO;
 NSMutableSet *oldText=[NSMutableSet new];for(MangoCareTile *tile in self.cards)if(tile.body.text.length)[oldText addObject:tile.body.text];
 NSMutableSet *drawn=[NSMutableSet new];for(MangoCareTile *tile in self.cards){NSMutableSet *avoid=[oldText mutableCopy];[avoid unionSet:drawn];NSString *next=MangoCareDraw(avoid);if([next isEqual:tile.body.text]&&MangoCarePool().count>1)next=MangoCareDraw([NSSet setWithObject:tile.body.text?:@""]);tile.body.text=next;[drawn addObject:next];}
 CGRect safe=MangoCareSafe(self.window);CGFloat width=self.cardSize.width,limit=MAX(100,safe.size.height-24),height=0;
 for(MangoCareTile *tile in self.cards){if(tile.originalFrames.count<5)continue;CGRect body=[tile.originalFrames[2] CGRectValue];CGFloat mh=ceil([tile.body.text boundingRectWithSize:CGSizeMake(body.size.width,CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingUsesFontLeading attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:15 weight:UIFontWeightMedium]} context:nil].size.height);height=MAX(height,CGRectGetMinY(body)+mh+10);}
 height=MIN(limit,MAX(self.careStyle==1?214:self.careStyle==2?126:160,height));self.cardSize=CGSizeMake(width,height);
 for(MangoCareTile *tile in self.cards){if(tile.originalFrames.count<5)continue;NSMutableArray *frames=[tile.originalFrames mutableCopy];CGRect body=[frames[2] CGRectValue];body.size.height=MAX(18,height-body.origin.y-8);frames[2]=[NSValue valueWithCGRect:body];if(tile.style==2){CGRect art=[frames[0] CGRectValue];art.origin.y=(height-art.size.height)/2;frames[0]=[NSValue valueWithCGRect:art];}tile.originalFrames=frames;}
 if(self.cards.count>1)self.current=(self.current+1+arc4random_uniform((uint32_t)self.cards.count-1))%self.cards.count;
 if(!self.careMedia&&(MangoValidPhoto(self.basePhoto)||MangoCareRandomMode())){NSMutableArray *pool=[NSMutableArray array];for(NSInteger i=0;i<(NSInteger)MangoMemoPhotoCount;i++)[pool addObject:@(i)];
  for(MangoCareTile *tile in self.cards){NSMutableArray *choices=[pool mutableCopy];[choices removeObject:@(tile.expandedPick)];if(!choices.count){for(NSInteger i=0;i<(NSInteger)MangoMemoPhotoCount;i++)if(i!=tile.expandedPick)[choices addObject:@(i)];}if(!choices.count)continue;NSInteger pick=[choices[arc4random_uniform((uint32_t)choices.count)] integerValue];[pool removeObject:@(pick)];tile.expandedPick=pick;
   __weak MangoCareTile *weakTile=tile;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *photo=MangoMemoBuiltinPhoto((NSUInteger)pick);dispatch_async(dispatch_get_main_queue(),^{MangoCareTile *t=weakTile;if(!t||t.expandedPick!=pick)return;if([t.mediaView isKindOfClass:UIImageView.class])((UIImageView *)t.mediaView).image=photo;t.expandedPhoto.image=photo;MangoReadableImage(t.heading,photo);MangoReadableImage(t.body,photo);});});
  }
 }
 MangoDiagEvent(@"魔法布局",@"关心主动展开/收纳 · 文案、背景与布局同步刷新");
 self.deadline=CACurrentMediaTime()+5;[self layoutCareDeck];if(!UIAccessibilityIsReduceMotionEnabled()){for(NSUInteger i=0;i<self.cards.count;i++){UIView *v=self.cards[i];if(v.hidden)continue;CGAffineTransform target=v.transform;v.alpha=.35;v.transform=CGAffineTransformScale(target,.85,.85);[UIView animateWithDuration:.34 delay:MIN(i,3)*.035 usingSpringWithDamping:.76 initialSpringVelocity:.25 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{v.alpha=1;v.transform=target;} completion:nil];if([(MangoCareTile *)v style]>=5)MangoMagicDepthTransition(v,[(MangoCareTile *)v style],YES,self.expanded);}}
}
- (void)closeCareCard:(UIButton *)sender{
 if(!self.deckEnabled){[self close];return;}
 UIView *card=sender.superview;NSUInteger idx=[self.cards indexOfObjectIdenticalTo:card];if(idx==NSNotFound)return;
 if(self.cards.count<=1){[self close];return;}
 self.focusedIndex=-1;
 [card removeFromSuperview];[self.cards removeObjectAtIndex:idx];[self.clocks removeObjectAtIndex:idx];if(self.current>=self.cards.count)self.current=0;self.deadline=CACurrentMediaTime()+5;[self layoutCareDeck];
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g{
 if(g.view!=self){
  if(self.closing)return NO;if(self.expanded)return YES;
  if(![g isKindOfClass:UITapGestureRecognizer.class]||self.current<0||self.current>=(NSInteger)self.cards.count||g.view!=self.cards[self.current])return NO;
  MangoCareTile *tile=(MangoCareTile *)g.view;return CGRectContainsPoint(tile.body.bounds,[g locationInView:tile.body])||CGRectContainsPoint(MangoCarePhotoTapRect(tile),[g locationInView:tile]);
 }
 if(!self.deckEnabled||self.expanded||self.cards.count<2||![g isKindOfClass:UIPanGestureRecognizer.class])return NO;CGPoint v=[(UIPanGestureRecognizer *)g velocityInView:self];return MAX(fabs(v.x),fabs(v.y))>5;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch{for(UIView *v=touch.view;v&&v!=self;v=v.superview)if([v isKindOfClass:UIControl.class])return NO;return YES;}
- (void)carePan:(UIPanGestureRecognizer *)g{
 if(self.expanded||self.closing||self.cards.count<2)return;
 CGPoint t=[g translationInView:self],velocity=[g velocityInView:self];BOOL vertical=fabs(t.y)>=fabs(t.x);CGFloat d=vertical?t.y:t.x,vel=vertical?velocity.y:velocity.x;BOOL reduce=UIAccessibilityIsReduceMotionEnabled();
 if(g.state==UIGestureRecognizerStateBegan||g.state==UIGestureRecognizerStateChanged){
 self.moving=YES;self.deadline=CACurrentMediaTime()+5;
 if(!reduce){CGFloat p=MIN(1,fabs(d)/MAX(1,self.cardSize.height*.6));for(NSInteger j=0;j<MIN(3,(NSInteger)self.cards.count);j++){UIView *tile=self.cards[(self.current+j)%self.cards.count];CGFloat depth=MIN(j,2),scale=1-.035*depth+(j? .025*p:0);
 tile.center=CGPointMake(self.bounds.size.width/2+(vertical?0:d*(j?.12:1)),self.cardSize.height/2+8*depth+(vertical?d*(j?.12:1):0));tile.transform=CGAffineTransformScale(CGAffineTransformMakeRotation(j?0:MAX(-.10,MIN(.10,d*.001))),scale,scale);}}
 return;}
 if(g.state!=UIGestureRecognizerStateEnded&&g.state!=UIGestureRecognizerStateCancelled&&g.state!=UIGestureRecognizerStateFailed)return;
 BOOL change=g.state==UIGestureRecognizerStateEnded&&(fabs(d)>25||fabs(vel)>350);NSInteger n=self.cards.count;
 if(change){NSInteger next=self.current+(d<0?1:-1);self.current=(next+n)%n;}
 if(change)[[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleSoft] impactOccurred];
 void (^finish)(void)=^{[self layoutCareDeck];};void (^done)(BOOL)=^(BOOL complete){self.moving=NO;self.deadline=CACurrentMediaTime()+5;};
 if(reduce){finish();done(YES);}else [UIView animateWithDuration:.40 delay:0 usingSpringWithDamping:.75 initialSpringVelocity:.30 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:finish completion:done];
}
- (void)snoozeCare:(UIButton *)sender{
 if(self.closing)return;NSInteger minutes=sender==self.snooze20?20:30;
 UIWindow *host=self.window;if(!host)return;
 BOOL ok=MangoCareClockSnooze(self.sessionID,minutes);
 [[host viewWithTag:924021] removeFromSuperview];
 UIVisualEffectView *badge=[[UIVisualEffectView alloc]initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialLight]];
 badge.tag=924021;badge.userInteractionEnabled=NO;badge.layer.cornerRadius=16;badge.clipsToBounds=YES;
 CGRect safe=MangoCareSafe(host);CGFloat bw=MIN(190,MAX(80,safe.size.width-20));badge.frame=CGRectMake(CGRectGetMidX(safe)-bw/2,CGRectGetMidY(safe)-17,bw,34);
 badge.contentView.backgroundColor=[UIColor colorWithRed:1 green:.88 blue:.94 alpha:.7];
 UILabel *label=[[UILabel alloc]initWithFrame:badge.bounds];label.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;label.text=ok?[NSString stringWithFormat:@"♡ %ld分钟后提醒",(long)minutes]:@"稍后提醒未保存，请重试";label.textAlignment=NSTextAlignmentCenter;label.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];label.textColor=[UIColor colorWithRed:.63 green:.25 blue:.42 alpha:1];[badge.contentView addSubview:label];
 [host addSubview:badge];badge.alpha=0;[[[UINotificationFeedbackGenerator alloc]init] notificationOccurred:ok?UINotificationFeedbackTypeSuccess:UINotificationFeedbackTypeWarning];
 [UIView animateWithDuration:.15 animations:^{badge.alpha=1;} completion:^(BOOL finished){[UIView animateWithDuration:.2 delay:1.2 options:UIViewAnimationOptionAllowUserInteraction animations:^{badge.alpha=0;} completion:^(BOOL done){[badge removeFromSuperview];}];}];
 if(ok){MangoDiagEvent(@"关心提醒",[NSString stringWithFormat:@"稍后提醒 · %ld分钟",(long)minutes]);[self close];}
}
- (void)close{
 if(self.closing)return;self.closing=YES;if(self.sessionID.length)mangoCareClosedID=self.sessionID;[self.timer invalidate];self.timer=nil;[mangoLocalVideo stopVideo];MangoDiagEvent(@"关心提醒",[NSString stringWithFormat:@"关闭 · 实例#%@ · 会话=%@",MangoDiagID(self),self.sessionID?:@"无"]);
 BOOL reduce=UIAccessibilityIsReduceMotionEnabled();
 [UIView animateWithDuration:.25 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{self.alpha=0;if(!reduce)self.transform=CGAffineTransformMakeScale(.96,.96);} completion:^(BOOL done){[self removeFromSuperview];if(mangoReminderBanner==self)mangoReminderBanner=nil;if(mangoCareHostWindow&&![mangoReminderBanner isKindOfClass:MangoCareBanner.class]){mangoCareHostWindow.hidden=YES;mangoCareHostWindow=nil;mangoCareSourceWindow=nil;}}];
}
- (void)tick:(NSTimer *)timer{
 if(self.closing)return;
 if(self.superview&&self.window&&!self.moving){CGRect safe=MangoCareSafe(self.window);CFTimeInterval now=CACurrentMediaTime();
 if(!CGRectEqualToRect(safe,self.pendingSafe)){self.pendingSafe=safe;self.safeChangedAt=now;}
 if(safe.size.width<100||safe.size.height<100){
  if(!self.geometryHold){self.geometryHold=YES;self.geometryRemaining=MAX(0,MIN(5,self.deadline-now));MangoDiagEvent(@"横竖屏提醒",@"关心显示空间不足 · 保留剩余倒计时");}
  self.hidden=YES;
 }else if((self.hidden||self.geometryHold||!CGRectEqualToRect(safe,self.lastSafe))&&now-self.safeChangedAt>=.20){
  CGRect previous=self.lastSafe;BOOL animate=!self.hidden&&!self.expanded&&!UIAccessibilityIsReduceMotionEnabled()&&MangoReminderVerticalReflow(previous,safe);
  if(animate)[UIView animateWithDuration:.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{[self layoutCareDeck];} completion:nil];
  else [UIView performWithoutAnimation:^{[self layoutCareDeck];}];
  MangoDiagEvent(@"提醒卡片定位",[NSString stringWithFormat:@"关心#%@ · %@ → %@",MangoDiagID(self),NSStringFromCGRect(previous),NSStringFromCGRect(self.lastSafe)]);
  if(self.geometryHold&&!self.hidden){self.deadline=now+self.geometryRemaining;self.geometryHold=NO;MangoDiagEvent(@"横竖屏提醒",@"关心恢复显示 · 继续剩余倒计时");}
 }}
 if(self.geometryHold)return;
 if(self.expanded||self.moving||mangoMemoPreviewOpen||mangoMemoFileShareOpen)self.deadline=CACurrentMediaTime()+5;
 NSInteger remaining=(NSInteger)MAX(0,ceil(self.deadline-CACurrentMediaTime()));
 if(!self.expanded&&!self.hidden){
  NSString *text=[NSString stringWithFormat:@"%lds",(long)remaining];
  if(![self.clock.text isEqual:text])self.clock.text=text;
  CGFloat progress=MAX(0,MIN(1,(self.deadline-CACurrentMediaTime())/5));
  [CATransaction begin];[CATransaction setDisableActions:YES];
  for(MangoCareTile *tile in self.cards)if(!tile.hidden){if(![tile.clock.text isEqual:text])tile.clock.text=text;if(fabs(tile.ring.strokeEnd-progress)>.005)tile.ring.strokeEnd=progress;}
  [CATransaction commit];
 }
 if(remaining<=0){MangoDiagEvent(@"关心提醒",@"关闭原因：倒计时结束");[self close];}
}
- (void)didMoveToSuperview{
 [super didMoveToSuperview];if(!self.superview){[self.timer invalidate];self.timer=nil;}
}
@end
@interface MangoCareOverlayWindow : UIWindow
@end
@implementation MangoCareOverlayWindow
- (BOOL)canBecomeKeyWindow{return NO;}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)event{if(self.hidden||self.alpha<.05||!self.userInteractionEnabled)return nil;UIView *v=mangoReminderBanner;if(v.window!=self||v.hidden||v.alpha<.05||!v.userInteractionEnabled)return nil;UIView *hit=[v hitTest:[self convertPoint:p toView:v] withEvent:event];return hit&&(hit==v||[hit isDescendantOfView:v])?hit:nil;}
@end
static void MangoCareDetachLocal(void){
 if(![mangoReminderBanner isKindOfClass:MangoCareBanner.class])return;MangoCareBanner *b=(MangoCareBanner *)mangoReminderBanner;[b.timer invalidate];b.timer=nil;[b removeFromSuperview];mangoReminderBanner=nil;
 if(mangoCareHostWindow){mangoCareHostWindow.hidden=YES;mangoCareHostWindow=nil;mangoCareSourceWindow=nil;}[mangoLocalVideo stopVideo];MangoDiagEvent(@"关心提醒",@"本地视图交接 · 保留全局会话");
}
static BOOL MangoCareCloseTouch(UITouch *touch){
 UIView *banner=mangoReminderBanner;
 if(![banner isKindOfClass:MangoCareBanner.class]||!touch.window||banner.window!=touch.window)return NO;
 MangoCareBanner *care=(MangoCareBanner *)banner;
 if(care.closing||care.hidden||care.alpha<.01)return NO;
 BOOL inside=touch.view&&(touch.view==care||[touch.view isDescendantOfView:care]);
 if(inside&&care.expanded)care.deadline=CACurrentMediaTime()+5;
 return inside;
}
static UIColor *MangoCarePalette(NSInteger style,BOOL ink){if(style==3)return ink?[UIColor colorWithRed:.96 green:.94 blue:1 alpha:1]:[UIColor colorWithRed:.17 green:.12 blue:.34 alpha:1];if(style==4)return ink?[UIColor colorWithRed:.39 green:.26 blue:.13 alpha:1]:[UIColor colorWithRed:.99 green:.91 blue:.76 alpha:1];return ink?[UIColor colorWithRed:.42 green:.17 blue:.30 alpha:1]:[UIColor colorWithRed:1 green:.86 blue:.92 alpha:1];}
static void MangoCareLuxuryLayer(UIView *card,NSInteger style,BOOL animate){
 if(style<3)return;if(style>=5){CAGradientLayer *magic=[CAGradientLayer layer];magic.frame=card.bounds;magic.cornerRadius=card.layer.cornerRadius;[card.layer insertSublayer:magic atIndex:0];MangoMagicGradient(magic,MangoMagicColors(style,YES),animate);MangoMagicAtmosphere(card,nil,style,YES,animate);MangoMagicHalo(card,style,YES,animate);return;}CAGradientLayer *g=[CAGradientLayer layer];g.frame=card.bounds;g.startPoint=CGPointMake(0,0);g.endPoint=CGPointMake(1,1);g.colors=style==3?@[(id)[UIColor colorWithRed:.10 green:.07 blue:.24 alpha:1].CGColor,(id)[UIColor colorWithRed:.33 green:.23 blue:.57 alpha:1].CGColor,(id)[UIColor colorWithRed:.12 green:.24 blue:.43 alpha:1].CGColor]:@[(id)[UIColor colorWithRed:1 green:.98 blue:.91 alpha:1].CGColor,(id)[UIColor colorWithRed:.92 green:.76 blue:.48 alpha:1].CGColor,(id)[UIColor colorWithRed:1 green:.96 blue:.86 alpha:1].CGColor];g.locations=@[@0,@.48,@1];[card.layer insertSublayer:g atIndex:0];card.layer.borderColor=(style==3?[UIColor colorWithRed:.81 green:.78 blue:1 alpha:.85]:[UIColor colorWithRed:.80 green:.58 blue:.24 alpha:.90]).CGColor;
 for(NSInteger k=0;k<12;k++){CGFloat x=(CGFloat)((k*37+13)%97)/100*card.bounds.size.width,y=(CGFloat)((k*61+7)%89)/100*card.bounds.size.height;CGFloat r=(k%4==0?2.5:1.2);CALayer *dot=[CALayer layer];dot.frame=CGRectMake(x,y,r*2,r*2);dot.cornerRadius=r;dot.backgroundColor=[UIColor colorWithWhite:1 alpha:.68].CGColor;dot.opacity=.5;[card.layer addSublayer:dot];if(animate){CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:@"opacity"];a.fromValue=@.12;a.toValue=@.95;a.duration=1.4+(k%4)*.35;a.autoreverses=YES;a.repeatCount=HUGE_VALF;a.beginTime=CACurrentMediaTime()+k*.11;[dot addAnimation:a forKey:@"mangoTwinkle"];}}
 if(animate){CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:@"locations"];a.fromValue=@[@0,@.32,@1];a.toValue=@[@0,@.68,@1];a.duration=2.8;a.autoreverses=YES;a.repeatCount=HUGE_VALF;[g addAnimation:a forKey:@"mangoSilk"];}
}
static UIView *MangoCareArtwork(NSInteger style,CGRect f){
 UIView *art=[[UIView alloc]initWithFrame:f];art.userInteractionEnabled=NO;
 CGFloat w=f.size.width,h=f.size.height,unit=MIN(w,h),r=unit*.42;CGPoint c=CGPointMake(w*.5,h*.5);
 if(style==1){for(NSInteger k=0;k<5;k++){CGFloat theta=(CGFloat)k*2*M_PI/5-M_PI_2;CGFloat d=unit*.24;UIView *petal=[[UIView alloc]initWithFrame:CGRectMake(0,0,r,r)];petal.center=CGPointMake(c.x+cos(theta)*d,c.y+sin(theta)*d);petal.layer.cornerRadius=r/2;petal.layer.borderWidth=.8;petal.layer.borderColor=UIColor.whiteColor.CGColor;CAGradientLayer *g=[CAGradientLayer layer];g.frame=petal.bounds;g.cornerRadius=r/2;g.colors=@[(id)[UIColor colorWithRed:1 green:.98 blue:1 alpha:1].CGColor,(id)[UIColor colorWithRed:1 green:.62 blue:.78 alpha:.9].CGColor];[petal.layer addSublayer:g];[art addSubview:petal];}}
 if(style==2){for(NSInteger k=0;k<2;k++){CAShapeLayer *ring=[CAShapeLayer layer];ring.path=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w*.10,h*(k?.24:.31),w*.80,h*.36)].CGPath;ring.fillColor=UIColor.clearColor.CGColor;ring.strokeColor=[UIColor colorWithRed:.90 green:.43 blue:.64 alpha:.70].CGColor;ring.lineWidth=MAX(1,unit*.035);ring.transform=CATransform3DMakeRotation(k?.30:-.30,0,0,1);[art.layer addSublayer:ring];}}
 CGFloat size=unit*(style>=5?.38:style==1?.48:.80);UIImageView *heart=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:style>=5?@[@"moon.stars.fill",@"sparkle",@"moon.circle",@"leaf",@"sparkles.rectangle.stack"][style-5]:style==3?@"sparkles":style==4?@"heart.circle.fill":@"heart.fill"]];heart.frame=CGRectMake(c.x-size/2,c.y-size/2,size,size);heart.contentMode=UIViewContentModeScaleAspectFit;heart.tintColor=style>=5?MangoMagicInk(MangoMagicTheme(style,YES)):style==3?[UIColor colorWithRed:.88 green:.91 blue:1 alpha:1]:style==4?[UIColor colorWithRed:.81 green:.55 blue:.22 alpha:1]:[UIColor colorWithRed:1 green:.50 blue:.70 alpha:1];heart.layer.shadowColor=[UIColor colorWithRed:.76 green:.25 blue:.49 alpha:1].CGColor;heart.layer.shadowOpacity=.28;heart.layer.shadowRadius=unit*.10;heart.layer.shadowOffset=CGSizeMake(0,unit*.05);[art addSubview:heart];
 UIImageView *shine=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"heart.fill"]];shine.frame=CGRectMake(c.x-size*.27,c.y-size*.33,size*.40,size*.40);shine.tintColor=[UIColor colorWithWhite:1 alpha:.68];shine.contentMode=UIViewContentModeScaleAspectFit;if(style<3)[art addSubview:shine];return art;
}
@interface MangoCareSampleView : UIView
@property(nonatomic) NSInteger style;
@property(nonatomic) BOOL tiny;
@property(nonatomic) CGSize drawnSize;
@end
@implementation MangoCareSampleView
- (void)layoutSubviews{
 [super layoutSubviews];if(CGSizeEqualToSize(self.drawnSize,self.bounds.size)||self.bounds.size.width<1)return;self.drawnSize=self.bounds.size;for(UIView *v in self.subviews.copy)[v removeFromSuperview];for(CALayer *l in self.layer.sublayers.copy)[l removeFromSuperlayer];CGFloat w=self.bounds.size.width,h=self.bounds.size.height;self.backgroundColor=self.style==1?[UIColor colorWithRed:1 green:.91 blue:.96 alpha:1]:self.style==2?[UIColor colorWithRed:1 green:.95 blue:.97 alpha:1]:[UIColor colorWithRed:1 green:.86 blue:.92 alpha:1];self.layer.cornerRadius=self.tiny?8:(self.style==2?35:30);self.layer.borderColor=UIColor.whiteColor.CGColor;self.layer.borderWidth=1;if(self.style>=3){self.clipsToBounds=YES;self.backgroundColor=MangoCarePalette(self.style,NO);MangoCareLuxuryLayer(self,self.style,!self.tiny&&!UIAccessibilityIsReduceMotionEnabled());}
 CGFloat aw=self.style==2?w*.29:MIN(w*.72,h*.48),ah=self.style==2?h*.72:h*.43;CGRect f=self.style==2?CGRectMake(w*.04,(h-ah)/2,aw,ah):CGRectMake((w-aw)/2,h*.06,aw,ah);UIView *art=MangoCareArtwork(self.style,f);[self addSubview:art];
 UILabel *title=[UILabel new],*body=[UILabel new];title.text=self.tiny?@"关心你":@"小芒关心你";body.text=self.tiny?@"记得休息":@"记得休息一下，好好照顾自己。";title.font=[UIFont systemFontOfSize:self.tiny?7:17 weight:UIFontWeightSemibold];body.font=[UIFont systemFontOfSize:self.tiny?6:14];title.textColor=MangoCarePalette(self.style,YES);body.textColor=title.textColor;title.textAlignment=body.textAlignment=self.style==2?NSTextAlignmentLeft:NSTextAlignmentCenter;body.numberOfLines=2;
 CGFloat x=self.style==2?w*.36:w*.06,tw=w-x-w*.06,y=self.style==2?h*.26:h*.53;title.frame=CGRectMake(x,y,tw,self.tiny?10:24);body.frame=CGRectMake(x,CGRectGetMaxY(title.frame)+2,tw,self.tiny?12:42);[self addSubview:title];[self addSubview:body];
 if(!self.tiny&&!UIAccessibilityIsReduceMotionEnabled()){CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:@"transform.scale"];a.fromValue=@1;a.toValue=@1.06;a.duration=1.0;a.autoreverses=YES;a.repeatCount=HUGE_VALF;[art.layer addAnimation:a forKey:@"previewPulse"];}
}
@end
static UIView *MangoCareVisualSample(NSInteger style,BOOL tiny){MangoCareSampleView *v=[MangoCareSampleView new];v.style=style;v.tiny=tiny;return v;}
static void MangoCareShow(UIWindow *w){
 if(!MangoGlobalReminderProcess()){notify_post("com.mango.scroll.care.global.test.v1");return;}
 w=MangoGlobalReminderHost();
 if(!w||w.hidden||(!mangoCareScheduledShow&&UIApplication.sharedApplication.applicationState!=UIApplicationStateActive))return;
 if(mangoReminderBanner.superview||mangoMemoPreviewOpen||mangoMemoFileShareOpen||(!mangoCareScheduledShow&&MangoControlSettingsBlocks()))return;
 MangoCareStore *d=[MangoCareStore shared];NSInteger source=[d integerForKey:@"MangoCareSource"];
 BOOL gameQuiet=MangoGameQuiet(NO);
 NSMutableArray *urgent=[NSMutableArray array];
 if(gameQuiet){
  if([d boolForKey:@"MangoCareGameUrgentOff"]||!(source==1||source==2))return;
  for(id row in MangoCareRows())if(MangoCareUrgent(row))[urgent addObject:row[@"text"]];
  if(!urgent.count)return;
 }
 NSString *message=gameQuiet?urgent[arc4random_uniform((uint32_t)urgent.count)]:MangoCareDraw([NSSet set]);
 NSMutableArray *messages=[NSMutableArray arrayWithObject:message];
 if(!gameQuiet&&[d boolForKey:@"MangoCareDeck"]){while(messages.count<4)[messages addObject:MangoCareDraw([NSSet setWithArray:messages])];}
 NSDictionary *resume=mangoCareResumePayload;if([resume[@"messages"] isKindOfClass:NSArray.class]&&[resume[@"messages"] count]){messages=[resume[@"messages"] mutableCopy];message=messages.firstObject;}
 NSString *heading=resume[@"heading"]?:[d stringForKey:@"MangoCareTitle"];if(!heading.length)heading=@"小芒关心你";
 if(gameQuiet){
  if(messages.count!=1||![urgent containsObject:message])return;
  if(!resume)heading=[@"紧急 · " stringByAppendingString:heading];
 }
 NSInteger style=resume?MAX(0,MIN(9,[resume[@"style"] integerValue])):MangoCareStyle();CGRect safe=MangoCareSafe(w);CGFloat width=MIN(safe.size.width-32,style==2?320:style==1?220:270),limit=safe.size.height-24;if(width<100||limit<100)return;
 UILabel *title=[UILabel new];title.text=heading;title.numberOfLines=0;title.textAlignment=NSTextAlignmentCenter;title.font=[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];title.textColor=[UIColor colorWithRed:.45 green:.18 blue:.32 alpha:1];
 UILabel *label=[UILabel new];label.numberOfLines=0;label.textAlignment=NSTextAlignmentCenter;label.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];label.textColor=[UIColor colorWithRed:.38 green:.22 blue:.32 alpha:1];label.text=message;
 CGFloat textWidth=width-(style==2?116:36);CGFloat th=ceil([title sizeThatFits:CGSizeMake(textWidth,CGFLOAT_MAX)].height),mh=0;for(NSString *msg in messages){label.text=msg;mh=MAX(mh,ceil([label sizeThatFits:CGSizeMake(textWidth,CGFLOAT_MAX)].height));}label.text=message;
 th=MIN(th,MAX(20,limit*.30));CGFloat top=style==2?42:style==1?105:78;CGFloat height=MIN(limit,MAX(style==1?214:style==2?126:160,top+th+mh+14));CGFloat available=MAX(18,height-top-th-8);
 MangoCareBanner *banner=[[MangoCareBanner alloc]initWithEffect:nil];banner.contentView.backgroundColor=[UIColor colorWithRed:1 green:.95 blue:.97 alpha:1];
 banner.frame=CGRectMake(CGRectGetMidX(safe)-width/2,CGRectGetMidY(safe)-height/2,width,height);banner.center=MangoCareCenter(safe,banner.bounds.size,1);banner.layer.cornerRadius=style==2?35:style==1?30:28;banner.layer.cornerCurve=kCACornerCurveContinuous;banner.clipsToBounds=YES;banner.userInteractionEnabled=YES;banner.layer.borderWidth=1;banner.layer.borderColor=[UIColor colorWithWhite:1 alpha:.85].CGColor;
 NSDictionary *media=resume?resume[@"media"]:[d objectForKey:@"MangoCareMedia"];NSInteger photo=resume?[resume[@"photo"] integerValue]:MangoCareResolvedPhoto(YES);
 banner.sessionID=resume[@"id"]?:mangoCareNewSessionID;banner.careMedia=media;banner.basePhoto=photo;banner.careHeading=heading;banner.careStyle=style;banner.focusedIndex=-1;banner.lastSafe=safe;banner.pendingSafe=safe;banner.safeChangedAt=CACurrentMediaTime();
 banner.deckEnabled=messages.count>1;banner.cards=[NSMutableArray array];banner.clocks=[NSMutableArray array];banner.cardSize=CGSizeMake(width,height);
 if(style>=5){banner.clipsToBounds=NO;banner.contentView.clipsToBounds=NO;}
 banner.contentView.backgroundColor=UIColor.clearColor;banner.layer.cornerRadius=0;banner.layer.borderWidth=0;banner.clipsToBounds=NO;
 BOOL reduce=UIAccessibilityIsReduceMotionEnabled();
 NSMutableArray<NSNumber *> *photoPool=[NSMutableArray array];for(NSInteger p=1;p<=(NSInteger)MangoMemoPhotoCount;p++)[photoPool addObject:@(p)];NSArray *savedPicks=resume[@"picks"];
 for(NSUInteger j=0;j<messages.count;j++){
 NSInteger cardPhoto=photo;if(!media&&MangoValidPhoto(photo)){NSInteger saved=j<savedPicks.count?[savedPicks[j] integerValue]+1:0;if(MangoValidPhoto(saved)&&[photoPool containsObject:@(saved)])cardPhoto=saved;else if(j>0&&photoPool.count)cardPhoto=[photoPool[arc4random_uniform((uint32_t)photoPool.count)] integerValue];[photoPool removeObject:@(cardPhoto)];}
 MangoCareTile *card=[[MangoCareTile alloc]initWithFrame:CGRectMake(0,0,width,height)];card.style=style;card.expandedPick=MangoValidPhoto(cardPhoto)?cardPhoto-1:-1;card.backgroundColor=[UIColor colorWithRed:1 green:.95 blue:.97 alpha:1];card.layer.cornerRadius=style==2?35:style==1?30:28;card.layer.cornerCurve=kCACornerCurveContinuous;card.layer.borderWidth=1;card.layer.borderColor=UIColor.whiteColor.CGColor;card.clipsToBounds=YES;[banner.contentView addSubview:card];[banner.cards addObject:card];
 CAGradientLayer *gradient=[CAGradientLayer layer];gradient.frame=card.bounds;gradient.colors=style==1?@[(id)[UIColor colorWithRed:1 green:.99 blue:1 alpha:1].CGColor,(id)[UIColor colorWithRed:.98 green:.78 blue:.93 alpha:.75].CGColor]:style==2?@[(id)UIColor.whiteColor.CGColor,(id)[UIColor colorWithRed:1 green:.85 blue:.92 alpha:.65].CGColor]:@[(id)[UIColor colorWithRed:1 green:.97 blue:.98 alpha:.72].CGColor,(id)[UIColor colorWithRed:1 green:.76 blue:.86 alpha:.58].CGColor];gradient.startPoint=CGPointMake(.15,0);gradient.endPoint=CGPointMake(.85,1);[card.layer insertSublayer:gradient atIndex:0];if(style>=3){[gradient removeFromSuperlayer];MangoCareLuxuryLayer(card,style,!reduce);}
 if([media isKindOfClass:NSDictionary.class]||cardPhoto>0){
  UIImageView *bg=[[UIImageView alloc]initWithFrame:card.bounds];bg.contentMode=UIViewContentModeScaleAspectFill;bg.clipsToBounds=YES;bg.userInteractionEnabled=NO;[card addSubview:bg];card.mediaView=bg;
  if(MangoMemoIsVideo(media)&&j==0)MangoMemoVideoIn(bg,media);else{__weak UIImageView *weakBG=bg;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *im=MangoMemoIsVideo(media)?MangoMemoMediaThumb(media,0):media?MangoMemoThumbnail(media,800):MangoMemoBuiltinPhoto((NSUInteger)cardPhoto-1);dispatch_async(dispatch_get_main_queue(),^{UIImageView *imageView=weakBG;if(!imageView||(!media&&card.expandedPick!=cardPhoto-1))return;imageView.image=im;UIView *owner=imageView.superview;for(UIView *child in owner.subviews)if([child isKindOfClass:UILabel.class]&&child.layer.shadowOpacity>.5)MangoReadableImage((UILabel *)child,im);});});}
  UIView *veil=[[UIView alloc]initWithFrame:card.bounds];veil.backgroundColor=style==3?[UIColor colorWithRed:.12 green:.08 blue:.26 alpha:.75]:[UIColor colorWithWhite:1 alpha:style>=5?.22:.40];veil.userInteractionEnabled=NO;[card addSubview:veil];card.veil=veil;
 }
 UIView *heart=MangoCareArtwork(style,style==2?CGRectMake(10,(height-82)/2,88,82):style==1?CGRectMake((width-94)/2,9,94,90):CGRectMake((width-70)/2,9,70,63));[card addSubview:heart];card.art=heart;if(style>=5)MangoMagicAtmosphere(card,heart.layer,style,YES,!reduce);
 UILabel *title=[UILabel new];title.text=heading;title.numberOfLines=0;title.font=[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];title.textColor=[UIColor colorWithRed:.45 green:.18 blue:.32 alpha:1];title.textAlignment=NSTextAlignmentCenter;
 UILabel *label=[UILabel new];label.text=messages[j];label.numberOfLines=0;label.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];label.textColor=[UIColor colorWithRed:.38 green:.22 blue:.32 alpha:1];label.textAlignment=NSTextAlignmentCenter;
 title.frame=CGRectMake(style==2?100:18,top,textWidth,th);if(style==2)title.textAlignment=NSTextAlignmentLeft;title.lineBreakMode=NSLineBreakByTruncatingTail;[card addSubview:title];card.heading=title;
 label.frame=CGRectMake(style==2?100:18,top+6+th,textWidth,MIN(mh,available));if(style==2)label.textAlignment=NSTextAlignmentLeft;label.lineBreakMode=NSLineBreakByTruncatingTail;[card addSubview:label];card.body=label;
 if(style>=3){title.textColor=MangoCarePalette(style,YES);label.textColor=title.textColor;}
 if(style>=5){title.textColor=MangoMagicInk(MangoMagicTheme(style,YES));title.font=[UIFont systemFontOfSize:style==7?18:17 weight:UIFontWeightSemibold];if(style==6||style==8){title.textAlignment=NSTextAlignmentLeft;label.textAlignment=NSTextAlignmentLeft;}}
 UIColor *accent=style>=3?MangoCarePalette(style,YES):[UIColor colorWithRed:.65 green:.29 blue:.43 alpha:1];
  UILabel *clock=[[UILabel alloc]initWithFrame:CGRectMake(width-82,9,35,28)];
 clock.font=[UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightSemibold];clock.textColor=accent;clock.textAlignment=NSTextAlignmentCenter;clock.text=@"5s";[card addSubview:clock];card.clock=clock;[banner.clocks addObject:clock];if(j==0)banner.clock=clock;
 UIButton *closeButton=[UIButton buttonWithType:UIButtonTypeSystem];closeButton.frame=CGRectMake(width-44,2,42,42);
 [closeButton setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
 closeButton.tintColor=accent;closeButton.accessibilityLabel=@"关闭小芒关心你";[closeButton addTarget:banner action:@selector(closeCareCard:) forControlEvents:UIControlEventTouchUpInside];[card addSubview:closeButton];card.close=closeButton;[card applyCompact:NO size:CGSizeMake(width,height)];if(j==0)banner.closeButton=closeButton;
 UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:banner action:@selector(careTileTap:)];tap.delegate=banner;[card addGestureRecognizer:tap];
  if(banner.deckEnabled){UIPanGestureRecognizer *drag=[[UIPanGestureRecognizer alloc]initWithTarget:banner action:@selector(careTilePan:)];drag.delegate=banner;drag.maximumNumberOfTouches=1;[card addGestureRecognizer:drag];[tap requireGestureRecognizerToFail:drag];}
 if(!reduce){CAKeyframeAnimation *pulse=[CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];pulse.values=@[@1,@1.07,@1.12,@1.07,@1];pulse.duration=2.0;pulse.repeatCount=HUGE_VALF;pulse.calculationMode=kCAAnimationLinear;pulse.timingFunctions=@[[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut]];[heart.layer addAnimation:pulse forKey:@"mangoCarePulse"];}
 }
 {
  banner.expandButton=[UIButton buttonWithType:UIButtonTypeSystem];banner.allButton=[UIButton buttonWithType:UIButtonTypeSystem];
  for(UIButton *b in @[banner.expandButton,banner.allButton]){b.backgroundColor=[UIColor colorWithRed:1 green:.91 blue:.96 alpha:.96];b.layer.cornerRadius=15;b.layer.borderWidth=.7;b.layer.borderColor=UIColor.whiteColor.CGColor;b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];b.tintColor=[UIColor colorWithRed:.59 green:.22 blue:.39 alpha:1];[banner.contentView addSubview:b];}
  [banner.expandButton addTarget:banner action:@selector(toggleCareDeck) forControlEvents:UIControlEventTouchUpInside];[banner.allButton setTitle:@"× 全部关闭" forState:UIControlStateNormal];[banner.allButton addTarget:banner action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
  banner.snoozePill=[UIView new];banner.snoozePill.userInteractionEnabled=NO;banner.snoozePill.backgroundColor=[UIColor colorWithRed:1 green:.91 blue:.96 alpha:.94];banner.snoozePill.layer.cornerRadius=10;banner.snoozePill.layer.borderWidth=.5;banner.snoozePill.layer.borderColor=UIColor.whiteColor.CGColor;[banner.contentView addSubview:banner.snoozePill];
  UIView *line=[UIView new];line.tag=924020;line.backgroundColor=[UIColor colorWithRed:.79 green:.48 blue:.63 alpha:.5];[banner.snoozePill addSubview:line];
  banner.snooze20=[UIButton buttonWithType:UIButtonTypeSystem];banner.snooze30=[UIButton buttonWithType:UIButtonTypeSystem];
  for(UIButton *b in @[banner.snooze20,banner.snooze30]){b.titleLabel.font=[UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];b.tintColor=[UIColor colorWithRed:.59 green:.22 blue:.39 alpha:1];[b setTitle:b==banner.snooze20?@"20分":@"30分" forState:UIControlStateNormal];b.accessibilityLabel=b==banner.snooze20?@"20分钟后提醒":@"30分钟后提醒";[b addTarget:banner action:@selector(snoozeCare:) forControlEvents:UIControlEventTouchUpInside];[banner.contentView addSubview:b];}
  if(banner.deckEnabled){UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc]initWithTarget:banner action:@selector(carePan:)];pan.delegate=banner;[banner addGestureRecognizer:pan];}
 }
 if(![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"]&&w.windowScene){MangoCareOverlayWindow *overlay=[[MangoCareOverlayWindow alloc]initWithWindowScene:w.windowScene];overlay.frame=w.windowScene.coordinateSpace.bounds;overlay.backgroundColor=UIColor.clearColor;overlay.windowLevel=UIWindowLevelNormal+2;UIViewController *host=[UIViewController new];host.view.backgroundColor=UIColor.clearColor;overlay.rootViewController=host;mangoCareSourceWindow=w;mangoCareHostWindow=overlay;overlay.hidden=NO;w=overlay;}
 if(gameQuiet){banner.userInteractionEnabled=NO;banner.layer.shadowColor=UIColor.systemRedColor.CGColor;banner.layer.shadowOpacity=.24;banner.layer.shadowRadius=10;}
 [w addSubview:banner];mangoReminderBanner=banner;MangoDiagEvent(@"全局卡片",[NSString stringWithFormat:@"关心实例#%@ · pid=%d · %@",MangoDiagID(banner),getpid(),MangoDiagWindow(w)]);MangoDiagEvent(@"横竖屏提醒",[NSString stringWithFormat:@"关心 · orientation=%ld · bounds=%@ · safe=%@",(long)MangoUIWindowOrientation(w),NSStringFromCGRect(w.bounds),NSStringFromCGRect(safe)]);if(banner.deckEnabled){banner.layoutSeed=[resume[@"layoutSeed"] unsignedIntValue]?:MangoDeckNextSeed(0);if(resume){banner.expanded=[resume[@"expanded"] boolValue];banner.focusedIndex=[resume[@"focus"] integerValue];banner.current=[resume[@"current"] integerValue];if(banner.expanded){[banner restoreDeckPositions:resume[@"positions"]];}}[banner layoutCareDeck];}else [banner layoutCareDeck];banner.alpha=1;if(!reduce&&!resume){CAKeyframeAnimation *pop=[CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];pop.values=@[@.68,@1.095,@.975,@1];pop.keyTimes=@[@0,@.52,@.78,@1];pop.duration=.62;[banner.layer addAnimation:pop forKey:@"mangoCareArrival"];CABasicAnimation *fade=[CABasicAnimation animationWithKeyPath:@"opacity"];fade.fromValue=@0;fade.toValue=@1;fade.duration=.24;[banner.layer addAnimation:fade forKey:@"mangoCareFade"];if(style>=5){for(UIView *tile in banner.cards)if(!tile.hidden)MangoMagicBurst(tile,CGPointMake(CGRectGetMidX(tile.bounds),CGRectGetMidY(tile.bounds)));}}
 MangoDiagEvent(@"关心提醒",[NSString stringWithFormat:@"样式=%ld 位置=%ld 来源=%ld 媒体=%@",(long)style,(long)[d integerForKey:@"MangoCarePosition"],(long)source,MangoMemoIsVideo(media)?@"视频":media||photo?@"图片":@"无"]);banner.deadline=CACurrentMediaTime()+(resume?MAX(.15,MIN(5,[resume[@"remaining"] doubleValue])):5);banner.timer=[NSTimer timerWithTimeInterval:.1 target:banner selector:@selector(tick:) userInfo:nil repeats:YES];[NSRunLoop.mainRunLoop addTimer:banner.timer forMode:NSRunLoopCommonModes];
}
// Resolve a nested recommendation card's scroll view to its enclosing full-screen feed.
static UIScrollView *MangoWatchFeedOwner(UIView *origin,UIWindow *w){
 if(!origin||!w||origin.window!=w)return nil;
 UIScrollView *best=nil;
 for(UIView *p=origin;p&&p!=w;p=p.superview){
  if(![p isKindOfClass:UIScrollView.class])continue;
  UIScrollView *v=(UIScrollView *)p;
  if(!usable(v,NO)||MangoDouyinMessageSurface(v)||!MangoDouyinFeedSurface(v))continue;
  NSString *containerName=NSStringFromClass(v.class);if([containerName isEqualToString:@"UIScrollView"]&&!MangoAWECurrentCell(v))continue;
  CGRect r=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);
  if(CGRectIsEmpty(r)||CGRectIsNull(r)||r.size.height<w.bounds.size.height*.45||r.size.width<w.bounds.size.width*.65)continue;
  UIView *cell=MangoAWECurrentCell(v);
  if(!MangoAWECenterCell(cell,v))continue;
  NSString *name=NSStringFromClass(v.class).lowercaseString;
  if([name containsString:@"awefeed"]||[name containsString:@"awemefeed"]||[name containsString:@"awerecommend"]||[name containsString:@"awemedetail"]||MangoAWEFeedController(v)||([name containsString:@"lynx"]&&MangoAWEItemID(MangoAWECellModel(cell)).length))best=v;
 }
 return best;
}
static UIScrollView *MangoWatchFeedAtCenter(UIWindow *w){
 if(!w)return nil;
 for(NSNumber *y in @[@.50,@.40,@.60]){
  CGPoint p=CGPointMake(CGRectGetMidX(w.bounds),CGRectGetMinY(w.bounds)+w.bounds.size.height*y.doubleValue);
  UIView *hit=[w hitTest:p withEvent:nil];UIScrollView *v=MangoWatchFeedOwner(hit,w);
  if(v)return v;
 }
 UIView *page=MangoPageView(w);if(!page||MangoEditingSurface(page))return nil;
 NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:page];NSUInteger scanned=0;UIScrollView *best=nil;CGFloat score=0;
 while(queue.count&&scanned++<1100){UIView *p=queue.lastObject;[queue removeLastObject];if(!MangoVisibleOnPage(p))continue;
 if([p isKindOfClass:UIScrollView.class]){
 UIScrollView *v=(UIScrollView *)p;NSString *n=NSStringFromClass(v.class).lowercaseString;
 BOOL named=[n containsString:@"awefeedtable"]||[n containsString:@"awemedetailtable"]||[n containsString:@"awefeedcollection"]||[n containsString:@"awemefeed"]||([n containsString:@"lynx"]&&MangoAWEItemID(MangoAWECellModel(MangoAWECurrentCell(v))).length);
 if(named&&usable(v,NO)&&!MangoDouyinMessageSurface(v)&&MangoAWECenterCell(MangoAWECurrentCell(v),v)){
 CGRect rect=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);CGFloat area=rect.size.width*rect.size.height;
 if(!CGRectIsNull(rect)&&rect.size.width>=w.bounds.size.width*.65&&rect.size.height>=w.bounds.size.height*.45&&area>score){best=v;score=area;}
 }}
 [queue addObjectsFromArray:p.subviews];}
 return best;
}
// Capture a real feed even while its private current-cell API is not ready.
static UIScrollView *MangoDYGestureFeed(UIView *hit,UIWindow *w){
 if(!w||MangoDYCommentOverlay(w))return nil;
 UIScrollView *best=nil;
 for(UIView *p=hit;p&&p!=w;p=p.superview)if([p isKindOfClass:UIScrollView.class]&&MangoDYWorkFeed((UIScrollView *)p))best=(UIScrollView *)p;
 if(best)return best;
 if(hit){
  // A concrete hit must belong to the actual feed; never bind an unrelated
  // header, notification, navigation item or preview to a central feed.
  UIScrollView *owner=MangoWatchFeedOwner(hit,w);
  return owner&&MangoDYWorkFeed(owner)?owner:nil;
 }
 best=MangoWatchFeedAtCenter(w);if(best)return best;
 UIView *page=MangoPageView(w);if(!page)return nil;
 NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:page];NSUInteger count=0;CGFloat area=0;
 while(q.count&&count++<1200){UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v))continue;
  if([v isKindOfClass:UIScrollView.class]&&MangoDYWorkFeed((UIScrollView *)v)){CGRect rr=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);CGFloat score=rr.size.width*rr.size.height;
   if(!CGRectIsNull(rr)&&rr.size.width>=w.bounds.size.width*.65&&rr.size.height>=w.bounds.size.height*.45&&CGRectContainsPoint(rr,CGPointMake(CGRectGetMidX(w.bounds),CGRectGetMidY(w.bounds)))&&score>area){best=(UIScrollView *)v;area=score;}}
  [q addObjectsFromArray:v.subviews];}
 return best;
}
static NSIndexPath *MangoDYCenteredIndex(UIScrollView *v){
 CGPoint p=CGPointMake(CGRectGetMidX(v.bounds),CGRectGetMidY(v.bounds));
 if([v isKindOfClass:UITableView.class])return [(UITableView *)v indexPathForRowAtPoint:p];
 if([v isKindOfClass:UICollectionView.class])return [(UICollectionView *)v indexPathForItemAtPoint:p];
 return nil;
}
static __weak UIScrollView *mangoDYAdvanceView;
static __weak UIView *mangoDYAdvanceCell;
static NSString *mangoDYAdvanceID,*mangoDYAdvanceObservedID;
static NSUInteger mangoDYAdvanceObservedCount;
static NSIndexPath *mangoDYAdvanceIndex;
static CGFloat mangoDYAdvanceOffset;
static CGSize mangoDYAdvanceSize;
static CFTimeInterval mangoDYAdvanceAt,mangoDYAdvanceStarted,mangoDYAdvanceSampleAt;
static NSUInteger mangoDYAdvanceGeneration;
static BOOL mangoDYAdvancePending,mangoDYAdvanceRetried,mangoDYAdvanceNativePager;
static NSString *MangoDYAdvanceIdentity(UIScrollView *v){
 UIView *cell=MangoAWECurrentCell(v);
 if(!MangoAWECenterCell(cell,v))return nil;
 NSString *identity=MangoAWEItemID(MangoAWECellModel(cell));
 if(!identity.length&&[NSStringFromClass(v.class) isEqualToString:@"AWEFeedSlidingScrollView"])
  identity=MangoAWEItemID(MangoAWEObject(MangoAWEFeedController(v),@"currentAweme"));
 return identity;
}
// A concrete, visible work feed can have no UIKit offset range. Only use
// its own implemented public accessibility paging method, never generic
// UIKit fallback or an unrelated accessibility element.
static BOOL MangoDYNativePagerAvailable(UIScrollView *v){
 if(!MangoDouyin()||!v.window||![NSStringFromClass(v.class) isEqualToString:@"AWEFeedSlidingScrollView"]||
    !v.userInteractionEnabled||!MangoVisibleOnPage(v)||v.bounds.size.width<60||v.bounds.size.height<60)return NO;
 Method own=class_getInstanceMethod(v.class,@selector(accessibilityScroll:));
 Method standard=class_getInstanceMethod(UIScrollView.class,@selector(accessibilityScroll:));
 return own&&standard&&method_getImplementation(own)!=method_getImplementation(standard);
}
static BOOL MangoDYExecutionUsable(UIScrollView *v,BOOL axisX,CGFloat sign,NSInteger strategy){
 if(usable(v,axisX))return YES;
 return !axisX&&sign>0&&(strategy==1||strategy==4)&&MangoDYNativePagerAvailable(v);
}
// Restrict a fallback to a unique related feed showing the same centered
// work. No screen-wide search, no unrelated list, no private selectors.
static UIScrollView *MangoDYRelatedExecutionOwner(UIScrollView *origin){
 if(!origin.window||![NSStringFromClass(origin.class) isEqualToString:@"AWEFeedSlidingScrollView"]||
    !MangoFrontMediaOwns(origin))return nil;
 if(usable(origin,NO))return origin;
 UIWindow *w=origin.window;UIView *page=MangoPageView(w);NSString *identity=MangoDYAdvanceIdentity(origin);
 if(!identity.length||!page||page.window!=w||(page!=w&&![origin isDescendantOfView:page]))return nil;
 NSMutableArray<UIView *> *q=[NSMutableArray arrayWithArray:origin.subviews];
 for(UIView *parent=origin.superview;parent&&parent!=w;parent=parent.superview){
  if([parent isKindOfClass:UIScrollView.class])[q addObject:parent];
  if(parent==page)break;
 }
 UIScrollView *found=nil;NSUInteger count=0;
 while(q.count&&count++<400){
  UIView *view=q.lastObject;[q removeLastObject];
  if(view.window!=w||!MangoVisibleOnPage(view))continue;
  if([view isKindOfClass:UIScrollView.class]){
   UIScrollView *candidate=(UIScrollView *)view;
   NSString *name=NSStringFromClass(candidate.class);
   BOOL known=[@[@"AWEFeedTableView",@"AWEFeedCollectionView",@"AWEAwemeDetailTableView"] containsObject:name];
   if(known&&(page==w||[candidate isDescendantOfView:page])&&usable(candidate,NO)&&MangoFrontMediaOwns(candidate)&&
      !MangoPrivatePlayback(candidate)&&[identity isEqualToString:MangoDYAdvanceIdentity(candidate)]){
    if(found&&found!=candidate)return nil;found=candidate;
   }
  }
  if([view isDescendantOfView:origin])[q addObjectsFromArray:view.subviews];
 }
 if(q.count)return nil;
 return found;
}
static BOOL MangoDYStartRejected(UIScrollView *v,NSString *reason){
 if(MangoDouyin()){
  NSString *detail=[NSString stringWithFormat:@"启动拒绝 · %@ · 容器=%@",reason,NSStringFromClass(v.class)?:@"无"];
  mangoAWELastStart=detail;mangoGestureStatus=detail;
  static NSString *lastReason;static CFTimeInterval lastAt;
  CFTimeInterval now=CACurrentMediaTime();
  if(![lastReason isEqualToString:detail]||now-lastAt>=1.0){lastReason=detail;lastAt=now;MangoDiagEvent(@"启动保护",detail);}
 }
 return NO;
}
static void MangoDYClearAdvance(void){
 mangoDYAdvancePending=NO;mangoDYAdvanceNativePager=NO;mangoDYAdvanceView=nil;mangoDYAdvanceCell=nil;mangoDYAdvanceID=nil;mangoDYAdvanceIndex=nil;mangoDYAdvanceObservedID=nil;mangoDYAdvanceObservedCount=0;
}
static void MangoDYResetWork(void){
 mangoStaticLastScan=0;mangoStaticConfirmed=NO;mangoStaticConsumed=NO;mangoStaticReady=NO;mangoStaticModel=nil;mangoStaticItemID=nil;mangoTimedAnchor=nil;mangoTimedOffset=NAN;mangoTimedKind=0;mangoStaticSince=0;MangoHUDClearSample();resetVideo();lastPageTarget=NAN;
}
static void MangoDYCaptureAdvance(UIScrollView *v,CFTimeInterval now){
 MangoDYClearAdvance();
 if(!MangoDouyin()||horizontal||direction<=0||!MangoDYWorkFeed(v))return;
 mangoDYAdvanceView=v;mangoDYAdvanceCell=MangoAWECurrentCell(v);mangoDYAdvanceID=[MangoDYAdvanceIdentity(v) copy];mangoDYAdvanceIndex=MangoDYCenteredIndex(v);
 mangoDYAdvanceOffset=v.contentOffset.y;mangoDYAdvanceSize=v.bounds.size;mangoDYAdvanceAt=now;mangoDYAdvanceSampleAt=0;mangoDYAdvanceStarted=startedAt;mangoDYAdvanceGeneration=gestureGeneration;mangoDYAdvanceRetried=NO;mangoDYAdvancePending=YES;
}
static BOOL MangoDYVerifyAdvance(UIScrollView *v,CFTimeInterval now){
 if(!mangoDYAdvancePending)return NO;
 if(mangoDYAdvanceGeneration!=gestureGeneration||mangoDYAdvanceStarted!=startedAt){MangoDYClearAdvance();return NO;}
 if(v!=mangoDYAdvanceView||!CGSizeEqualToSize(v.bounds.size,mangoDYAdvanceSize)){
  if(mangoDYAdvanceNativePager){MangoDYClearAdvance();MangoBoundaryStop(@"原生翻页期间原容器或尺寸变化 · 无法确认结果");return YES;}
  MangoDYClearAdvance();mangoAWELastAdvance=@"翻页期间容器变化 · 重新确认作品";MangoDYResetWork();return YES;
 }
 if(now-mangoDYAdvanceAt<.55||now-mangoDYAdvanceSampleAt<.10)return YES;
 mangoDYAdvanceSampleAt=now;
 NSString *identity=MangoDYAdvanceIdentity(v);NSIndexPath *index=MangoDYCenteredIndex(v);UIView *cell=MangoAWECurrentCell(v);
 CGFloat delta=v.contentOffset.y-mangoDYAdvanceOffset;
 BOOL ids=mangoDYAdvanceID.length&&identity.length;
 BOOL indexForward=mangoDYAdvanceIndex&&index&&[index compare:mangoDYAdvanceIndex]==NSOrderedDescending;
 BOOL sameID=ids&&[mangoDYAdvanceID isEqual:identity];
 BOOL moved=delta>MAX(24,v.bounds.size.height*.30);
 BOOL cellChanged=cell&&MangoAWECenterCell(cell,v)&&mangoDYAdvanceCell&&cell!=mangoDYAdvanceCell;
 BOOL changed=ids?!sameID&&(indexForward||moved):moved&&(indexForward||(!mangoDYAdvanceIndex&&!index&&cellChanged));
 BOOL samePosition=(!mangoDYAdvanceIndex&&!index)||(mangoDYAdvanceIndex&&[mangoDYAdvanceIndex isEqual:index]);
 if(mangoDYAdvanceNativePager){
  BOOL backward=mangoDYAdvanceIndex&&index&&[index compare:mangoDYAdvanceIndex]==NSOrderedAscending;
  changed=NO;
  if(ids&&!sameID&&!backward&&MangoAWECenterCell(cell,v)){
   if([identity isEqual:mangoDYAdvanceObservedID])mangoDYAdvanceObservedCount++;
   else{mangoDYAdvanceObservedID=[identity copy];mangoDYAdvanceObservedCount=1;}
   changed=mangoDYAdvanceObservedCount>=2;
  }else{mangoDYAdvanceObservedID=nil;mangoDYAdvanceObservedCount=0;}
 }else if(!changed&&ids&&!sameID&&samePosition&&fabs(delta)<4&&MangoAWECenterCell(cell,v)){
  if([identity isEqual:mangoDYAdvanceObservedID])mangoDYAdvanceObservedCount++;
  else{mangoDYAdvanceObservedID=[identity copy];mangoDYAdvanceObservedCount=1;}
  if(mangoDYAdvanceObservedCount>=2)changed=YES;
 }else if(!changed){mangoDYAdvanceObservedID=nil;mangoDYAdvanceObservedCount=0;}
 if(changed){
  mangoAWELastAdvance=[NSString stringWithFormat:@"翻页已确认 · 作品=%@ · 索引=%@ · 位移=%.1f",ids?@"已变化":@"未读取",index?:@"无",delta];
  MangoDiagEvent(@"翻页验证",mangoAWELastAdvance);MangoDYClearAdvance();MangoDYResetWork();return YES;
 }
 if(now-mangoDYAdvanceAt<1.30)return YES;
 BOOL sameIndex=mangoDYAdvanceIndex&&[mangoDYAdvanceIndex isEqual:index];
 if(!mangoDYAdvanceNativePager&&!mangoDYAdvanceRetried&&sameID&&sameIndex&&fabs(delta)<4&&MangoFrontMediaOwns(v)&&!MangoFrontComment(v.window)&&!MangoEditingWindow(v.window)&&MangoAdvanceCollection(v,NO,1)){
  mangoDYAdvanceRetried=YES;mangoDYAdvanceAt=now;mangoAWELastAdvance=@"仍为同一作品 · 已重新请求原生下一条";MangoDiagEvent(@"翻页验证",mangoAWELastAdvance);return YES;
 }
 mangoAWELastAdvance=[NSString stringWithFormat:@"翻页未确认 · 同作品=%d · 索引=%@ · 位移=%.1f",sameID,index?:@"无",delta];
 MangoDiagEvent(@"翻页验证",mangoAWELastAdvance);MangoDYClearAdvance();MangoBoundaryStop(@"作品翻页未确认，停止以避免误跳");return YES;
}
static void MangoDYCaptureGesture(UIScrollView *v,NSUInteger generation){
 if(!v||!MangoDYWorkFeed(v)||generation!=gestureGeneration||mangoInitialDYCaptured||MangoDYCommentOverlay(v.window))return;
 mangoInitialWorkScroll=v;mangoInitialWorkGeneration=generation;mangoInitialWorkOffset=v.contentOffset.y;
 mangoInitialDYIndex=MangoDYCenteredIndex(v);mangoInitialDYID=MangoAWEItemID(MangoAWECellModel(MangoAWECurrentCell(v)));
 if(!mangoInitialDYID.length)mangoInitialDYID=MangoAWEItemID(MangoAWEObject(MangoAWEFeedController(v),@"currentAweme"));
 mangoInitialDYCaptured=YES;
 MangoDiagEvent(@"启动保护",[NSString stringWithFormat:@"抖音手势起点 feed=%@ offset=%.1f id=%@ index=%@",NSStringFromClass(v.class),mangoInitialWorkOffset,mangoInitialDYID.length?@"有":@"无",mangoInitialDYIndex?:@"无"]);
}
static NSString *mangoPhotosIdentity,*mangoPhotosConsumedIdentity;
static CFTimeInterval mangoPhotosStart;
static double mangoPhotosPrevious=-1;
static __weak AVPlayerItem *mangoPhotosItem;
static BOOL MangoPhotosReady(UIScrollView *v,CFTimeInterval now){
 id asset=MangoPhotosAsset(v);NSString *identity=MangoAWEObject(asset,@"localIdentifier");NSInteger kind=MangoAWEInteger(asset,@"mediaType");
 if(!identity.length||(kind!=1&&kind!=2)){mangoVideoStatus=@"相册：未确认当前照片或视频";MangoHUDHide();return NO;}
 if(![identity isEqualToString:mangoPhotosIdentity]){mangoPhotosIdentity=[identity copy];mangoPhotosStart=now;mangoPhotosPrevious=-1;mangoPhotosItem=nil;}
 if([identity isEqualToString:mangoPhotosConsumedIdentity])return NO;
 if(kind==1){double remain=MAX(0,interval-(now-mangoPhotosStart));mangoVideoStatus=[NSString stringWithFormat:@"相册照片 · %.1fs",remain];MangoHUDReport(2,MAX(.01,remain));if(remain<=0)mangoPhotosConsumedIdentity=[identity copy];return remain<=0;}
 UIView *cell=MangoPhotosCenterCell(v);if(!cell){mangoVideoStatus=@"相册：等待当前视频视图";return NO;}
 NSMutableSet<AVPlayer *> *players=[NSMutableSet set];NSUInteger count=0;MangoFindVideoLayers(cell.layer,v.window.layer,v.window.bounds,players,0,&count);
 if(players.count!=1){mangoVideoStatus=@"相册：等待唯一当前视频时钟";return NO;}
 AVPlayer *player=players.anyObject;AVPlayerItem *item=player.currentItem;if(!item)return NO;double t=CMTimeGetSeconds(player.currentTime),d=CMTimeGetSeconds(item.duration);
 if(!isfinite(t)||!isfinite(d)||d<=0)return NO;if(mangoPhotosItem!=item){mangoPhotosItem=item;mangoPhotosPrevious=-1;}
 BOOL ended=mangoPhotosPrevious>=0&&((t>=d-.04&&t>mangoPhotosPrevious)||(mangoPhotosPrevious>=d-.3&&t<.3));NSNumber *end=[mangoEndTimes objectForKey:item];if(end&&end.doubleValue>=mangoPhotosStart&&mangoPhotosPrevious>=0)ended=YES;
 mangoPhotosPrevious=t;mangoVideoStatus=[NSString stringWithFormat:@"相册视频 %.2f/%.2f",t,d];MangoHUDReport(1,MAX(.01,d-t));if(ended)mangoPhotosConsumedIdentity=[identity copy];return ended;
}
@implementation MangoScrollDriver
- (BOOL)startCustom:(UIView *)host direction:(CGFloat)sign{
 if(!MangoOrdinaryAllowed())return NO;
 if(!host||!host.window||MangoNativeMenuActive()||MangoEditingWindow(host.window)||mangoMemoSettingsOpen||mangoMemoPreviewOpen||mangoMemoFileShareOpen)return NO;
 NSDictionary *c=config();NSInteger m=[c[@"mode"] integerValue];if(![c[@"enabled"] boolValue]||m<0||m==3||m>4)return NO;
 BOOL paged=m==1;if(m==4||(!paged&&!MangoCustomCanStep(host))){mangoGestureStatus=@"当前自定义容器不支持所选执行模式";MangoDiagEvent(@"通用滚动",mangoGestureStatus);return NO;}if(!MangoSlideModeAllowed(paged?1:0))return NO;stop();mangoSlideAdOnly=NO;mangoCustomHost=host;mangoCustomPaged=paged;horizontal=NO;direction=sign;speed=MAX(10,MIN(400,[c[@"speed"] doubleValue]));interval=MAX(2,MIN(4000,[c[@"interval"] doubleValue]));mode=paged?1:0;startedAt=CACurrentMediaTime();mangoCustomLast=startedAt;mangoCustomNext=startedAt+(paged?interval:.12);mangoCustomEngine=MangoCoreEngine(host);static NSMutableSet *reported;if(!reported)reported=[NSMutableSet new];NSString *hostClass=NSStringFromClass(host.class);if(![reported containsObject:hostClass]){[reported addObject:hostClass];MangoDiagEvent(@"容器识别",MangoCustomMethodReport(host));if(mangoCustomEngine)MangoDiagEvent(@"容器识别",MangoCustomMethodReport(mangoCustomEngine));UIViewController *flutter=MangoFlutterOwner(host);SEL selected=MangoFlutterDispatchSelector(flutter);if(flutter)MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"Flutter 接口=%@",selected?NSStringFromSelector(selected):@"无"]);}
 mangoDisplayLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];[mangoDisplayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
 mangoGestureStatus=[NSString stringWithFormat:@"自定义容器 %@ · %@",NSStringFromClass(host.class),paged?@"辅助滚动首步待执行":@"连续接口签名匹配，实际位移待验证"];MangoDiagEvent(@"通用滚动",mangoGestureStatus);return YES;
}
- (BOOL)startIn:(UIScrollView *)v axisX:(BOOL)axisX direction:(CGFloat)sign velocity:(CGFloat)velocity{
 if(!MangoOrdinaryAllowed())return MangoDYStartRejected(v,@"应用滑动权限关闭");
 if(MangoPhotosProcess()&&(!MangoPhotosPager(v)||!axisX||sign<=0)){mangoGestureStatus=@"相册仅在已确认的单张浏览页向下一张启动";return NO;}
 if(axisX&&(MangoKuaishou()||(MangoDouyin()&&!MangoDYMediaSurface(v))||[NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.openai.chat"]||MangoNavigationCarousel(v))){if(mangoDisplayLink)stop();mangoGestureStatus=@"横向栏目切换 · 保留原生手势";return NO;}
 if(MangoNativeMenuActive()||MangoEditingSurface(v)||MangoEditingWindow(v.window)||mangoMemoSettingsOpen||mangoMemoPreviewOpen||mangoMemoFileShareOpen)return MangoDYStartRejected(v,@"菜单/编辑/媒体保护");
 NSDictionary *c=config();NSInteger m=[c[@"mode"] integerValue];
 BOOL readingComment=MangoDYCommentList(v);
 if(MangoDouyin()&&(readingComment||MangoDYCommentOverlay(v.window))){
  if(axisX||sign<=0||!readingComment||!MangoHostFrontPoint(v,NULL)){stop();mangoGestureStatus=@"评论区仅允许已确认的前台列表向上滑动";return MangoDYStartRejected(v,mangoGestureStatus);}
 }else if(!axisX&&v.window&&MangoKuaishou()&&!MangoDYMediaSurface(v)){UIScrollView *list=MangoForegroundList(v.window);UIScrollView *feed=MangoKSForegroundFeed(v.window);if(feed&&!MangoCommentSurface(list))v=feed;else if(list)v=list;}
 if(MangoKuaishou()&&MangoNavigationCarousel(v)){mangoGestureStatus=@"快手导航容器 · 不启动";return NO;}
 if(MangoBlockedComment(v)){stop();mangoGestureStatus=@"评论区保护 · 暂停自动滑动";return MangoDYStartRejected(v,mangoGestureStatus);}
 if(MangoDouyin()&&!readingComment&&!MangoDYMediaSurface(v)&&!axisX&&sign>0&&v.window&&!MangoGridSurface(v)&&!MangoDouyinMessageSurface(v)){
  if([NSStringFromClass(v.class) isEqualToString:@"AWEFeedSlidingScrollView"]){
   if(!usable(v,NO)){
    UIScrollView *owner=MangoDYRelatedExecutionOwner(v);
    if(owner&&owner!=v){MangoDiagEvent(@"启动保护",[NSString stringWithFormat:@"同作品真实执行容器 %@ → %@",NSStringFromClass(v.class),NSStringFromClass(owner.class)]);v=owner;}
   }
  }else{
   UIScrollView *owner=MangoWatchFeedOwner(v,v.window);if(owner)v=owner;
   if([NSStringFromClass(v.class) isEqualToString:@"UIScrollView"]&&MangoDouyinMode(v)==4&&!MangoAWECenterCell(MangoAWECurrentCell(v),v))return MangoDYStartRejected(v,@"内部滚动容器未确认作品");
  }
 }
 if(![c[@"enabled"] boolValue]||m<0||m==3||m>5||(m==5&&(!MangoNovelApp()||axisX||sign<=0||!MangoNovelReaderSurface(v)))){
  if(m==5)mangoNovelStatus=@"未识别纵向连续阅读区";
  return MangoDYStartRejected(v,[NSString stringWithFormat:@"滑动配置拒绝 enabled=%d mode=%ld",[c[@"enabled"] boolValue],(long)m]);
 }
 BOOL standardUsable=usable(v,axisX);
 if(!standardUsable&&!(MangoDYExecutionUsable(v,axisX,sign,m==1?1:4)&&MangoDYAdvanceIdentity(v).length&&MangoFrontMediaOwns(v))){
  if(!v)return MangoDYStartRejected(v,@"执行容器不存在");
  UIEdgeInsets inset=v.adjustedContentInset;
  CGFloat range=v.contentSize.height+inset.top+inset.bottom-v.bounds.size.height;
  return MangoDYStartRejected(v,[NSString stringWithFormat:@"执行容器不可用 scroll=%d visible=%d bounds=%.0fx%.0f content=%.0fx%.0f range=%.1f nativePager=%d",v.scrollEnabled,MangoVisibleOnPage(v),v.bounds.size.width,v.bounds.size.height,v.contentSize.width,v.contentSize.height,range,MangoDYNativePagerAvailable(v)]);
 }
 if(!standardUsable)MangoDiagEvent(@"启动保护",@"真实信息流使用自身原生辅助翻页能力 · 禁止写入无效偏移");
 if(MangoDouyin()&&MangoShareReady()&&!axisX&&[NSStringFromClass(v.class) isEqualToString:@"AWEIMTabSkeletonCollectionView"]){
  UIScrollView *feed=MangoShareFeedAtCenter(v.window);
  if(!feed){mangoShareStatus=@"消息骨架容器不可作为分享来源，未启动";return MangoDYStartRejected(v,mangoShareStatus);}
  v=feed;
 }
 if(!readingComment&&MangoPrivatePlayback(v)){mangoDMVisitedDetail=YES;stop();mangoAWELastStart=@"私信分享视频独立播放页，暂停自动滑动";mangoGestureStatus=mangoAWELastStart;return MangoDYStartRejected(v,mangoGestureStatus);}
 if(MangoDouyin()&&MangoDouyinMode(v)==4&&!MangoFrontMediaOwns(v)){stop();return MangoDYStartRejected(v,@"未确认前台媒体归属");}stop();mangoSlideAdOnly=NO;active=v;mangoActivePage=MangoTouchedPage(MangoScrollHost(v),v.window);horizontal=axisX;direction=sign;
 if(MangoOwnPanel(v)||MangoTelegramScroller(v)||MangoWechatMoments(v)|| (m==4&&MangoChatSurface(v)))m=0;
 if(MangoWechatProcess()&&!axisX){for(UIResponder *r=v;r;r=r.nextResponder){NSString *n=NSStringFromClass(r.class).lowercaseString;if([n containsString:@"webview"]||[n containsString:@"webscroll"]||[n containsString:@"timeline"]||[n containsString:@"moments"]||[n containsString:@"sns"]){m=0;break;}if([r isKindOfClass:UIWindow.class])break;}}
 if(MangoDouyin()){
  mode=MangoDouyinMode(v);if(mode==4&&!MangoDYMediaSurface(v)&&m==1)mode=1;
  mangoAWESurface=NSStringFromClass(v.class);
  mangoAWELastStart=[NSString stringWithFormat:@"已启动 %@ · %@",mangoAWESurface,mode==4?@"等待播放完成":mode==1?@"定时切换":@"连续滑动"];mangoAWELastAdvance=@"尚未执行翻页";mangoHUDStatus=@"等待倒计时样本";mangoClockProbe=@"尚未读取";
  mangoVideoStatus=mode==0?@"抖音：消息或普通列表，连续滑动":mode==1?@"抖音：作品信息流，定时切换":@"抖音：作品信息流，等待识别及实际播放时钟";
  if(MangoShareReady()){
   mangoShareTriggerInfo=[NSString stringWithFormat:@"启动容器 %@ · 模式 %ld · %@ · 频率 %ld",NSStringFromClass(v.class),(long)mode,axisX?@"横向":@"纵向",(long)MangoShareEvery()];
   mangoShareStatus=mode!=4?@"当前不是作品智能切换模式，不触发分享":axisX?@"横向模式，不触发分享":MangoShareBefore()?@"滑动已启动，等待识别当前作品":@"滑动已启动，等待作品结束";
  }
 }else mode=(MangoTelegramProcess()&&!axisX)?0:((v.pagingEnabled&&m!=4&&m!=5)?1:m);
 if(MangoPhotosProcess()){mode=4;mangoPhotosIdentity=nil;mangoPhotosConsumedIdentity=nil;mangoPhotosStart=0;mangoPhotosPrevious=-1;mangoPhotosItem=nil;}
 if(MangoKSFeed(v)&&!axisX){mode=m==0?0:((m==4||MangoWatchEnabled())?4:1);mangoKSLastContainer=NSStringFromClass(v.class);mangoKSCell=nil;mangoKSClockObject=nil;mangoKSProbe=@"已绑定前台作品 · 等待识别";mangoVideoStatus=mode==4?@"快手：等待实际播放时钟":mode==1?@"快手：定时翻页":@"快手：连续切换";}
 else if(MangoKSListSurface(v)||(MangoKuaishou()&&!axisX&&MangoGridSurface(v))){mode=0;mangoKSLastContainer=NSStringFromClass(v.class);mangoKSCell=nil;mangoKSProbe=@"列表页面 · 不读取视频";mangoVideoStatus=mangoKSProbe;}
 else if(MangoKuaishou()&&!MangoKSFeed(v)){mode=0;mangoKSLastContainer=NSStringFromClass(v.class);mangoKSCell=nil;mangoKSClockObject=nil;mangoKSProbe=@"前台普通列表 · 不读取视频";mangoVideoStatus=mangoKSProbe;}
 if(m==1&&!readingComment&&!MangoPhotosProcess()&&!MangoDYMediaSurface(v))mode=1;
 if(readingComment){mode=0;mangoVideoStatus=@"抖音：前台评论列表，连续滑动";mangoAWELastStart=@"已绑定真实评论列表 · 禁止底层作品翻页";mangoGestureStatus=mangoAWELastStart;mangoDYReadingComment=v;MangoHUDHide();}
 if(!MangoSlideModeAllowed(mode)){NSInteger rejectedMode=mode;stop();return MangoDYStartRejected(v,[NSString stringWithFormat:@"执行模式权限关闭 mode=%ld",(long)rejectedMode]);}
 if(!standardUsable&&(mode!=1&&mode!=4)){stop();return MangoDYStartRejected(v,@"无偏移信息流仅允许作品翻页模式");}
 if(MangoTelegramProcess())mangoGestureStatus=[NSString stringWithFormat:@"Telegram 启动 %@ · host %@ · offset %.1f · content %.1f · bounds %.1f",NSStringFromClass(v.class),NSStringFromClass(MangoScrollHost(v).class),v.contentOffset.y,v.contentSize.height,v.bounds.size.height];
 speed=MAX(10,MIN(400,[c[@"speed"] doubleValue]));
 if(m==2)speed=MAX(10,MIN(400,speed*fmax(0.5,fabs(velocity)/150)));
 interval=MAX(2,MIN(4000,[c[@"interval"] doubleValue]));if(MangoPhotosProcess()){double value=[MangoAppOption(NSBundle.mainBundle.bundleIdentifier,@"photoInterval") doubleValue];interval=MAX(2,MIN(4000,value>0?value:5));}
 startedAt=CACurrentMediaTime();nextPage=startedAt+(MangoKSFeed(v)&&mode==0?MAX(.8,v.bounds.size.height/MAX(10,speed)):interval);
 mangoDisplayLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
 if(!mangoDisplayLink){stop();return MangoDYStartRejected(v,@"执行时钟创建失败");}
 [mangoDisplayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
 if(MangoDouyin())MangoDiagEvent(@"启动保护",[NSString stringWithFormat:@"执行引擎已启动 · %@ · mode=%ld · standard=%d",NSStringFromClass(v.class),(long)mode,standardUsable]);
 if(readingComment)MangoDiagEvent(@"评论区滑动",[NSString stringWithFormat:@"独立连续滑动启动 · %@",NSStringFromClass(v.class)]);
 MangoCaptureRunningSession();return YES;
}
- (BOOL)startFromWindow:(UIWindow *)window direction:(CGFloat)sign{
 if(!MangoOrdinaryAllowed())return NO;
 UIView *page=MangoPageView(window);if(!page||MangoQuickPanelView(page)||MangoProtectedMediaWindow(window))return NO;
 if(MangoDYCommentOverlay(window)){UIScrollView *comment=MangoFrontComment(window);return comment&&sign>0?[self startIn:comment axisX:NO direction:1 velocity:150]:NO;}
 UIScrollView *candidate=lastTouchedScroll;BOOL axisX=NO;
 if(MangoPhotosProcess()){UIScrollView *pager=MangoPhotosFindPager(window,nil);if(!pager){MangoDiagEvent(@"相册翻页",@"显式启动未识别单张浏览容器");return NO;}return [self startIn:pager axisX:YES direction:1 velocity:150];}
 if(candidate.window!=window||(!usable(candidate,NO)&&!usable(candidate,YES))||(MangoPanelVisible(page,0)&&!MangoOwnPanel(candidate)))candidate=nil;
 UIScrollView *list=MangoForegroundList(window);if(list&&!MangoDYMediaSurface(candidate))candidate=list;else if(!candidate)candidate=MangoKSForegroundFeed(window);
 if(MangoDouyin()&&MangoShareReady()){
  UIScrollView *feed=MangoShareFeedAtCenter(window);
  if(feed){candidate=feed;axisX=NO;mangoShareStatus=@"已优先匹配当前可见作品容器";}
  else if([NSStringFromClass(candidate.class) isEqualToString:@"AWEIMTabSkeletonCollectionView"])candidate=nil;
 }
 if(MangoDouyin()&&mangoVideoOnly&&candidate&&!MangoGridSurface(candidate)&&!MangoDouyinMessageSurface(candidate)){
  UIScrollView *owner=MangoWatchFeedOwner(candidate,window);if(owner)candidate=owner;
  if(!candidate||!MangoDouyinFeedSurface(candidate)||MangoDouyinMessageSurface(candidate))candidate=MangoWatchFeedAtCenter(window)?:MangoShareFeedAtCenter(window);
  if(!candidate){mangoAWELastStart=@"看完就滑：未找到当前视频信息流";return NO;}
  return [self startIn:candidate axisX:NO direction:sign velocity:150];
 }
 if(!MangoDouyin()&&!MangoNovelApp()&&!MangoIsSettings()){UIScrollView *tg=MangoTGFind(window);if(tg&&(!candidate||MangoTelegramProcess()))candidate=tg;}
 if(candidate)axisX=!usable(candidate,NO);
 if(!candidate){CGFloat score=0;findSurface(page,NO,YES,0,&candidate,&score);}
 if(!candidate){
  UIView *hit=[window hitTest:CGPointMake(CGRectGetMidX(window.bounds),CGRectGetMidY(window.bounds)) withEvent:nil];
  candidate=scrollAncestor(hit,NO,YES);
  if(!candidate){CGFloat score=0;findSurface(window,NO,YES,0,&candidate,&score);}
 }
 if(!candidate){CGFloat score=0;axisX=YES;findSurface(page,YES,YES,0,&candidate,&score);}
 BOOL ok=(!candidate&&(MangoWechatProcess()||MangoTelegramProcess()))?[self startCustom:MangoCustomFind(window,nil) direction:sign]:[self startIn:candidate axisX:axisX direction:sign velocity:150];
 if(!MangoDouyin()){MangoDiagEvent(@"通用滚动", [NSString stringWithFormat:@"启动 %@ 容器=%@ offset=%.1f",ok?@"成功":@"失败",candidate?NSStringFromClass(candidate.class):@"无",candidate.contentOffset.y]);if(!ok)mangoGestureStatus=candidate?[NSString stringWithFormat:@"通用容器 %@ 启动失败",NSStringFromClass(candidate.class)]:@"未找到有效滚动容器";}
 if(MangoDouyin()&&!ok)mangoAWELastStart=candidate?[NSString stringWithFormat:@"已找到 %@，启动失败",NSStringFromClass(candidate.class)]:@"启动失败：未找到滚动容器";
 return ok;
}
- (void)tick:(CADisplayLink *)s{
 if(!mangoDisplayLink||s!=mangoDisplayLink)return;
 if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){MangoSuspendForeground();return;}
 static CFTimeInterval frontLostAt=0;static __weak UIScrollView *frontLostView;
 if(MangoNativeMenuActive()){stop();return;}if(MangoDouyin()&&active&&(mode==4||(mode==1&&MangoDYWorkFeed(active)))&&s.timestamp>=mangoFrontCheck&&!MangoFrontMediaOwns(active)){
  if(mangoDYAdvancePending&&mangoDYAdvanceNativePager){MangoDYClearAdvance();MangoBoundaryStop(@"原生翻页确认期间失去前台归属");return;}
  UIScrollView *previous=active;UIWindow *window=previous.window;UIScrollView *owner=window?MangoWatchFeedAtCenter(window):nil;
  if(owner&&owner!=previous&&MangoFrontMediaOwns(owner)&&!MangoFrontComment(window)&&!MangoEditingWindow(window)){
   active=owner;mangoActivePage=MangoTouchedPage(MangoScrollHost(owner),window);last=0;MangoDYClearAdvance();MangoDYResetWork();mangoVideoCooldown=s.timestamp+.2;MangoDiagEvent(@"作品识别",@"媒体归属恢复 · 已重新绑定确认的信息流");return;
  }
  if(window&&MangoVisibleOnPage(previous)&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
     !mangoDYAdvancePending&&!MangoFrontComment(window)&&!MangoEditingWindow(window)&&!MangoKeyboardVisibleIn(window)&&
     !MangoDouyinMessageSurface(previous)&&MangoTouchedPage(MangoScrollHost(previous),window)==mangoActivePage){
   if(frontLostView!=previous||!frontLostAt){frontLostView=previous;frontLostAt=s.timestamp;MangoHUDHide();MangoHUDClearSample();}
   if(s.timestamp-frontLostAt<.85){last=0;return;}
  }
  frontLostAt=0;frontLostView=nil;MangoBoundaryStop(@"前台媒体容器失效，停止自动滑动");return;
 }
 static CFTimeInterval lastPolicyCheck=0;if(s.timestamp-lastPolicyCheck>=.12){lastPolicyCheck=s.timestamp;MangoSlideSync();if(!mangoDisplayLink)return;if(!MangoPluginEnabled()||(!MangoOrdinaryAllowed()&&!mangoSlideAdOnly)){stop();return;}}
 if(mangoCustomHost){
  UIView *host=mangoCustomHost;UIWindow *w=host.window;
  if(!w||!MangoVisibleOnPage(host)||MangoProtectedMediaWindow(w)||MangoEditingWindow(w)||mangoMemoSettingsOpen||mangoMemoPreviewOpen||mangoMemoFileShareOpen){MangoBoundaryStop(@"自定义页面离开或交互保护");return;}
  if(s.timestamp>=mangoFrontCheck){mangoFrontCheck=s.timestamp+.25;if(!MangoHostFrontPoint(host,NULL)){MangoBoundaryStop(@"自定义容器已被其他页面覆盖");return;}}
  if(!MangoOrdinaryAllowed()||!MangoSlideModeAllowed(mode)){stop();return;}
  if(s.timestamp<mangoCustomNext)return;
  CGFloat dt=MIN(.05,MAX(.008,s.timestamp-mangoCustomLast));mangoCustomLast=s.timestamp;
  BOOL physical=MangoCustomCanStep(host);
  if(mangoCustomPaged&&mangoCustomPageRemaining<=0){
   if(!physical){BOOL accepted=MangoCustomStep(host,direction,YES);MangoBoundaryStop(accepted?@"辅助翻页已执行一次 · 无独立位移证据":@"辅助翻页到达边界或接口不可用");return;}
   mangoCustomPageRemaining=MAX(32,host.bounds.size.height*.78);
  }
  CGFloat amount=MIN(3.0,MAX(.08,(mangoCustomPaged?MAX(150,speed):speed)*dt));
  if(mangoCustomPaged)amount=MIN(amount,mangoCustomPageRemaining);
  if(MangoWechatProcess()&&MangoFlutterOwner(host)){UIScrollView *native=MangoFlutterNativeScroll(host);if(native){if(mangoFlutterSample)MangoCustomEnd();UIEdgeInsets inset=native.adjustedContentInset;CGFloat lo=-inset.top,hi=MAX(lo,native.contentSize.height-native.bounds.size.height+inset.bottom),before=native.contentOffset.y;CGFloat target=MAX(lo,MIN(hi,before+direction*amount));if(fabs(target-before)<.01){MangoBoundaryStop(@"微信原生子容器已到边界");return;}[native setContentOffset:CGPointMake(native.contentOffset.x,target) animated:NO];if((native.contentOffset.y-before)*direction<.01){MangoBoundaryStop(@"微信原生子容器未确认位移");return;}mangoCustomUnverifiedSince=s.timestamp;mangoCustomUnverifiedTravel=0;return;}}
 BOOL corePan=MangoVoidObjectMethod(mangoCustomEngine,NSSelectorFromString(@"handlePan:"));
  CGFloat verifiedOffset=0;BOOL directOffset=MangoEngineOffset(mangoCustomEngine,&verifiedOffset)&&MangoCGFloatMethod(mangoCustomEngine,NSSelectorFromString(@"setOffset:"),@encode(void));
  if(!corePan&&!directOffset){
   BOOL flutterOnly=MangoWechatProcess()&&(mangoFlutterController||MangoFlutterOwner(host));BOOL verified=flutterOnly&&MangoFlutterMotionVerified(host,direction,s.timestamp);
   if(verified){mangoCustomUnverifiedSince=s.timestamp;mangoCustomUnverifiedTravel=0;}else{if(!mangoCustomUnverifiedSince)mangoCustomUnverifiedSince=s.timestamp;mangoCustomUnverifiedTravel+=amount;}
   CGFloat travelLimit=flutterOnly?MIN(112,host.bounds.size.height*.22):MIN(48,host.bounds.size.height*.12);double timeout=flutterOnly?1.6:1.2;
   if(mangoCustomUnverifiedTravel>=travelLimit||s.timestamp-mangoCustomUnverifiedSince>=timeout){MangoBoundaryStop(flutterOnly?@"微信 Flutter 无持续位移证据 · 安全停止":@"自定义容器缺少有效位移证据 · 安全停止");return;}
  }
  if(!MangoCustomStep(host,direction*amount,NO)){MangoBoundaryStop(@"自定义滚动无有效位移或到达边界");return;}
  if(mangoCustomPaged){
   mangoCustomPageRemaining=MAX(0,mangoCustomPageRemaining-amount);
   if(mangoCustomPageRemaining<=.01){
    if(mangoCoreProxy&&mangoPanEngine){MangoCoreSend(mangoPanEngine,mangoCoreProxy,UIGestureRecognizerStateEnded);mangoCoreProxy=nil;mangoPanEngine=nil;}
    if(mangoFlutterSample&&mangoFlutterController){MangoFlutterDeliver(mangoFlutterController,mangoFlutterSample,UITouchPhaseEnded);mangoFlutterSample=nil;mangoFlutterController=nil;}
    MangoCustomEnd();mangoCustomNext=s.timestamp+interval;
   }
  }
  return;
 }
 if(mangoSharePendingToken){
  if(mangoSharePendingToken==mangoShareProbeGeneration&&MangoShareReady()&&CACurrentMediaTime()<mangoSharePendingUntil)return;
  mangoSharePendingToken=0;mangoSharePendingUntil=0;mangoShareProbeGeneration++;
  mangoShareStatus=@"未确认分享面板，继续自动切换";
  mangoShareAvailability=@"分享入口未确认，已结束本次检查";
 }
 if(MangoProtectedMediaWindow(active.window)||MangoWechatSelectionWindow(active.window)){MangoSlideCancelPending();mangoManualContinuation=nil;gestureGeneration++;mangoGestureAllowed=NO;stop();mangoGestureStatus=@"图片/视频预览或编辑保护：已停止";MangoDiagEvent(@"媒体保护",@"进入预览/编辑，停止自动滑动");return;}
  if(active.window&&
    (MangoEditingWindow(active.window)||
     MangoKeyboardVisibleIn(active.window)||
     (MangoDouyin()&&active!=mangoDYReadingComment&&MangoDYCommentOverlay(active.window)))){
    
    MangoSlideCancelPending();
    mangoManualContinuation=nil;
    gestureGeneration++;
    mangoGestureAllowed=NO;
    mangoTrackedTouch=nil;
    stop();
    mangoGestureStatus=@"原生交互保护 · 已停止";
    MangoDiagEvent(@"交互保护",@"键盘、编辑或评论区活动，停止自动滑动");
    return;
 }
 if(MangoMemoInteractionActive()||MangoControlSettingsBlocks()||mangoMemoPreviewOpen||mangoMemoFileShareOpen){last=0;nextPage=s.timestamp+interval;MangoHUDHide();return;}
 if(mode==5&&MangoNovelTransitionTick(s.timestamp))return;
 // The comment session never rebinds to the underlying work feed. Stop
 // immediately on detach, and periodically confirm the exact visible owner.
 if(mangoDYReadingComment){
  UIScrollView *comment=mangoDYReadingComment;
  if(active!=comment||mode!=0||horizontal||direction<=0||!comment.window||!MangoVisibleOnPage(comment)){
   MangoBoundaryStop(@"评论列表离开 · 等待新的主动滑动");return;
  }
  static CFTimeInterval lastCommentCheck=0;
  if(s.timestamp-lastCommentCheck>=.12){
   lastCommentCheck=s.timestamp;
   if(!MangoDYCommentList(comment)||!MangoHostFrontPoint(comment,NULL)){MangoBoundaryStop(@"评论列表已关闭或失去前台归属");return;}
  }
  // Keep the native continuous offset/boundary engine, never run any
  // video identity, timed work advance, or foreground rebinding here.
  if(comment.tracking||comment.dragging||comment.decelerating){last=0;return;}
  UIEdgeInsets inset=comment.adjustedContentInset;
  CGFloat lo=-inset.top,hi=MAX(lo,comment.contentSize.height-comment.bounds.size.height+inset.bottom);
  CGPoint offset=comment.contentOffset;CGFloat current=offset.y;
  if(!isfinite(lo)||!isfinite(hi)||!isfinite(current)||hi-current<=2){MangoBoundaryStop(@"评论列表已到安全边界");return;}
  CGFloat dt=last?MIN(s.timestamp-last,.05):s.duration;last=s.timestamp;
  offset.y=MAX(lo,MIN(hi,current+speed*dt));
  if(offset.y-current<=.001){MangoBoundaryStop(@"评论列表无可用位移");return;}
  [comment setContentOffset:offset animated:NO];
  CGFloat actual=comment.contentOffset.y;
  if(!isfinite(actual)||actual<lo-2||actual>hi+2){MangoBoundaryStop(@"评论列表位移越界，不反写原生偏移");return;}
  if(actual-current<=.001){if(!stalledSince)stalledSince=s.timestamp;if(s.timestamp-stalledSince>.8)MangoBoundaryStop(@"评论列表无有效同向进展");}
  else stalledSince=0;
  return;
 }
 UIScrollView *v=active;
 if(!v||!MangoDYExecutionUsable(v,horizontal,direction,mode)||(!MangoIsSettings()&&(!mangoActivePage||!MangoVisibleOnPage(mangoActivePage)))){
  if(v.window&&MangoWechatProcess()&&!horizontal){UIView *host=MangoCustomFind(v.window,v);if(host&&MangoFlutterOwner(host)&&[self startCustom:host direction:direction])return;}
  mangoGestureStatus=@"滚动区域离开或不可用";
  if(mangoRunningSession&&(!v.window||v.window.windowScene.activationState!=UISceneActivationStateForegroundActive))MangoDetachForeground();
  else stop();
  return;
 }
 if(MangoIsSettings()){
  UIView *page=MangoPageView(v.window);
  if(MangoQuickPanelView(page)||MangoPanelVisible(page,0)!=MangoOwnPanel(v)){stop();return;}
 }
 static CFTimeInterval lastSurfaceCheck=0;
 if(s.timestamp-lastSurfaceCheck>.25){lastSurfaceCheck=s.timestamp;
 if(horizontal&&(MangoKuaishou()||(MangoDouyin()&&!MangoDYMediaSurface(v))||[NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.openai.chat"]||MangoNavigationCarousel(v))){stop();mangoGestureStatus=@"横向导航 · 已停止";return;}
 if(MangoKuaishou()&&MangoKSFeed(v)){UIScrollView *front=MangoVisibleVideoOrList(v.window,NO);if(front&&front!=v&&!MangoVisibleVideoOrList(v.window,YES)){MangoHUDHide();MangoHUDClearSample();mangoKSCell=nil;mangoKSClockObject=nil;mangoKSProbe=@"前台列表 · 已解除视频绑定";resetVideo();stop();mangoGestureStatus=@"快手已切换列表 · 等待主动滑动";return;}}
 BOOL mediaFeed=(MangoDouyin()&&(MangoDYMediaSurface(v)||(!MangoCommentSurface(v)&&MangoDouyinFeedSurface(v)&&!MangoDouyinMessageSurface(v)&&!MangoGridSurface(v))))||MangoKSFeed(v);
 BOOL frontOK=mediaFeed?MangoFrontMediaOwns(v):MangoHostFrontPoint(MangoScrollHost(v),NULL);
 if((MangoDouyin()||MangoKuaishou())&&!frontOK){
  MangoHUDHide();MangoHUDClearSample();
  if(frontLostView!=v||!frontLostAt){frontLostView=v;frontLostAt=s.timestamp;MangoDiagEvent(@"前台归属",[NSString stringWithFormat:@"待确认 %@ · window=%@ · page=%@",NSStringFromClass(v.class),NSStringFromClass(v.window.class),NSStringFromClass(MangoPageView(v.window).class)]);}
  if(s.timestamp-frontLostAt<.85)return;
  frontLostAt=0;frontLostView=nil;resetVideo();stop();mangoGestureStatus=@"前台页面变化 · 已清除旧滚动与时钟";return;
 }else if(frontLostAt){frontLostAt=0;frontLostView=nil;MangoDiagEvent(@"前台归属",@"容器重新确认");}
 if(MangoPrivatePlayback(v)){mangoDMVisitedDetail=YES;stop();mangoGestureStatus=@"私信分享视频独立播放页，暂停自动滑动";return;}
 if(!mangoSlideAdOnly&&!MangoDYMediaSurface(v)&&(MangoDouyin()||MangoKuaishou()||MangoWechatMoments(v))&&!horizontal&&!MangoQuickPanelView(MangoPageView(v.window))){
 UIScrollView *list=MangoForegroundList(v.window);if(list&&MangoBlockedComment(list)){stop();mangoGestureStatus=@"评论区保护 · 暂停自动滑动";return;}
 if(list&&list!=v){stop();mangoGestureStatus=@"页面类型变化 · 等待下一次主动滑动";return;}
 if(MangoBlockedComment(v)){stop();return;}
 if(MangoKuaishou()&&!MangoKSFeed(v)&&!list){UIScrollView *feed=MangoKSForegroundFeed(v.window);if(feed&&feed!=v){stop();mangoGestureStatus=@"快手已切换作品页 · 等待主动滑动";return;}}
 if((MangoDouyin()||(MangoKuaishou()&&!MangoKSFeed(v)))&&MangoGridSurface(v)&&mode!=0){mode=0;MangoHUDHide();resetVideo();mangoGestureStatus=@"双列推荐预览 · 连续滑动";}
 }}
 if(frontLostView==v&&frontLostAt)return;
 if(MangoPhotosProcess()&&(!MangoPhotosPager(v)||!horizontal||mode!=4||direction<=0)){stop();mangoGestureStatus=@"相册浏览保护 · 停止";return;}
 if(MangoDYWorkFeed(v)&&(horizontal||direction<=0||mode==0||mode==2)){MangoDiagEvent(@"抖音策略保护",[NSString stringWithFormat:@"拦截错误策略 mode=%ld axis=%@ direction=%.0f",(long)mode,horizontal?@"横":@"纵",direction]);stop();mangoGestureStatus=@"作品信息流禁止连续/反向自动滑动";return;}
 // Let HUD controls finish their native touch sequence before any paging.
 if(mangoHUDTouchPending)return;
 // A display-link tick can arrive before UIKit clears tracking after gesture end.
 if(v.tracking||v.dragging||v.decelerating){
  MangoHUDHide();
  if(s.timestamp-startedAt>5.0 && (v.tracking||v.dragging)){stop();return;}
  last=0;return;
 }
 static __weak UIScrollView *geometryScroll;static CGSize geometrySize;static UIEdgeInsets geometryInsets;static CFTimeInterval geometryUntil;
 if(geometryScroll!=v){geometryScroll=v;geometrySize=v.bounds.size;geometryInsets=v.adjustedContentInset;geometryUntil=0;}
 else if(!CGSizeEqualToSize(geometrySize,v.bounds.size)||!UIEdgeInsetsEqualToEdgeInsets(geometryInsets,v.adjustedContentInset)){geometrySize=v.bounds.size;geometryInsets=v.adjustedContentInset;geometryUntil=s.timestamp+.35;last=0;lastPageTarget=NAN;MangoHUDClearSample();mangoStaticLastScan=0;resetVideo();}
 if(s.timestamp<geometryUntil)return;
 if(!mangoSlideAdOnly&&MangoDetailVerify(v,s.timestamp))return;
 if(MangoDouyin()&&MangoDYVerifyAdvance(v,s.timestamp))return;
 UIEdgeInsets i=v.adjustedContentInset;
 CGFloat lo=horizontal?-i.left:-i.top;
 CGFloat hi=horizontal?MAX(lo,v.contentSize.width-v.bounds.size.width+i.right):MAX(lo,v.contentSize.height-v.bounds.size.height+i.bottom);
 CGPoint p=v.contentOffset;CGFloat current=horizontal?p.x:p.y;
 if(!isfinite(current)||!isfinite(hi)){stop();return;}
 if(mode==5&&MangoNovelAtBottom(v,s.timestamp,current,hi))return;
  BOOL rawBoundary=!isfinite(lo)||hi-lo<=2||(direction>0?hi-current<=2:current-lo<=2);BOOL dyWork=MangoDouyin()&&!horizontal&&direction>0&&(mode==4||mode==1)&&MangoDYWorkFeed(v);
 if(rawBoundary&&!dyWork){MangoBoundaryStop(@"原生容器已到安全边界");return;}
 if(rawBoundary&&dyWork){static CFTimeInterval lastProbe=0;if(s.timestamp-lastProbe>.45){lastProbe=s.timestamp;MangoDiagEvent(@"作品边界",[NSString stringWithFormat:@"保留当前作品读秒 · %@ offset=%.1f range=%.1f rowNext=%d",NSStringFromClass(v.class),current,hi-lo,MangoDYNextTableRow(v)!=nil]);}}
 BOOL ksContinuous=MangoKSFeed(v)&&mode==0&&!horizontal;
 if(mode==1||mode==4||ksContinuous){
  BOOL ordinary=MangoOrdinaryAllowed();static BOOL wasOrdinary=YES;
  if(wasOrdinary!=ordinary){wasOrdinary=ordinary;resetVideo();nextPage=s.timestamp+interval;MangoHUDHide();}
  BOOL ksAd=NO,ksAdReady=NO;if(ordinary&&MangoKSFeed(v)&&mode!=4&&!mangoHUDPaused&&s.timestamp>=mangoVideoCooldown)ksAdReady=MangoKSReady(v,s.timestamp,&ksAd,YES);
  if(ordinary&&ksAd){if(!ksAdReady){MangoHUDRender();return;}direction=1;MangoHUDHide();}
  else if(!ordinary){
   if((!MangoDouyin()&&!MangoKSFeed(v))||horizontal||mangoHUDPaused||s.timestamp<mangoVideoCooldown||MangoFrontComment(v.window)||MangoForegroundList(v.window)){MangoHUDHide();return;}
   BOOL recognized=NO;BOOL adReady=MangoKuaishou()?MangoKSReady(v,s.timestamp,&recognized,YES):MangoAWEStaticPhoto(v,s.timestamp,&recognized);
   if(!recognized||(MangoKuaishou()?mangoKSKind!=4:mangoTimedKind!=4)||!adReady){MangoHUDHide();return;}
   mangoHUDForceNext=NO;direction=1;if(MangoAdInstant()){MangoHUDReport(5,1);MangoHUDRender();}else MangoHUDHide();
  }else if(mode==4){
   if(s.timestamp<mangoVideoCooldown){MangoHUDRender();return;}
   if(mangoHUDPaused&&!mangoHUDForceNext){MangoHUDRender();return;}
   BOOL forced=mangoHUDForceNext;
   BOOL due=s.timestamp-lastProgressCheck>=.16;
   BOOL ready=forced||(MangoPhotosProcess()?MangoPhotosReady(v,s.timestamp):readyForVideoPage(v,s.timestamp));
   // Once the feed identity has been refreshed, offer entry-time sharing
   // without waiting for the end event. Never alter native playback.
   if(!forced&&due&&MangoDouyin()&&MangoShareBefore()&&MangoOfferShare(v,YES))return;
   if(!ready){
    if(due){if(!mangoHUDKind&&!MangoDYMediaSurface(v))MangoAWEClockHUD(v,s.timestamp);MangoHUDRender();}
    else if(!MangoDouyin()&&!MangoKuaishou()&&!mangoHUDReacquiring&&!MangoHUDFresh())MangoHUDRender();
    return;
   }
   if(!forced&&MangoDouyin()&&!MangoShareBefore()&&MangoOfferShare(v,NO))return;
   if(forced){
    mangoHUDForceNext=NO;direction=1;
    // Retire the clock for the skipped work, so it cannot trigger the next one.
    if(mangoTTObserved){mangoTTConsumed=mangoTTObserved;mangoTTConsumedDuration=mangoTTDuration;mangoTTConsumedOffset=current;}
    mangoTTArmed=NO;
    for(MangoAWEProgress *sample in mangoAWEProgress.objectEnumerator)if(MangoAWECurrentSource(sample.source,v))sample.consumed=YES;
    if(mangoStaticConfirmed)mangoStaticConsumed=YES;
    mangoGestureStatus=mangoHUDPaused?@"手动下一条，保持暂停":@"手动下一条，继续自动切换";
   }
   MangoHUDClearSample();MangoHUDRender();
  }else {if(ksContinuous){MangoHUDHide();if(!MangoSlideFeatureEnabled(@"continuous")||s.timestamp<nextPage)return;}else if(MangoDouyin()||MangoKuaishou()){if(mangoHUDPaused&&!mangoHUDForceNext){nextPage=s.timestamp+interval;MangoHUDRender();return;}BOOL timedRecognized=NO,timedReady=NO;if(MangoDouyin()&&s.timestamp<mangoVideoCooldown&&!mangoHUDForceNext){MangoHUDRender();return;}if(MangoDouyin()&&!MangoCommentSurface(v))timedReady=MangoAWEStaticPhoto(v,s.timestamp,&timedRecognized);if(!timedRecognized&&!MangoSlideFeatureEnabled(@"timed")){MangoHUDHide();return;}if(!mangoHUDForceNext&&((timedRecognized&&!timedReady)||(!timedRecognized&&s.timestamp<nextPage))){if(!timedRecognized)MangoHUDReport(9,MAX(0,nextPage-s.timestamp));MangoHUDRender();return;}mangoHUDForceNext=NO;MangoHUDClearSample();MangoHUDRender();}else{if(s.timestamp<nextPage){MangoHUDReport(9,MAX(0,nextPage-s.timestamp));MangoHUDRender();return;}MangoHUDRender();}}
  if(isfinite(lastPageTarget)){
   if(fabs(current-lastPageTarget)>MAX(12.0,(horizontal?v.bounds.size.width:v.bounds.size.height)*0.35))pageFailures++;else pageFailures=0;
   if(pageFailures>=2){MangoBoundaryStop(@"连续翻页未确认有效位移");return;}
  }
  if(mode==1&&MangoDouyin()){mangoVideoCooldown=s.timestamp+.8;if(mangoStaticReady){mangoStaticConsumed=YES;mangoStaticReady=NO;}}
  if(mode==4){mangoHUDReacquiring=NO;mangoConsumedItem=observedItem;mangoVideoCooldown=s.timestamp+.8;if(mangoAWEReadySample)mangoAWEReadySample.consumed=YES;mangoAWEReadySample=nil;if(mangoStaticReady){mangoStaticConsumed=YES;mangoStaticReady=NO;}}
  if(MangoKSAdvance(v,direction)){if(mangoKSKind==4)MangoDiagEvent(@"快手广告",@"已请求跳过当前广告，下一轮重新确认中心作品");mangoKSProbe=@"快手：原生表格翻至下一作品";lastPageTarget=NAN;nextPage=s.timestamp+(ksContinuous?MAX(.8,v.bounds.size.height/MAX(10,speed)):interval);mangoVideoCooldown=s.timestamp+.8;resetVideo();mangoKSCell=nil;return;}
  if(dyWork){MangoDYCaptureAdvance(v,s.timestamp);MangoDiagEvent(@"翻页请求",[NSString stringWithFormat:@"分类=%ld · 容器=%@ · 作品身份=%d · 索引=%@ · 偏移=%.1f",(long)mangoTimedKind,NSStringFromClass(v.class),mangoDYAdvanceID.length>0,mangoDYAdvanceIndex?:@"无",current]);}
   // Only a confirmed current work may request one native page action.
   // The existing identity verifier must confirm a different work before
   // another automatic request; no repeated AX fallback on failure.
   if(dyWork&&(rawBoundary||!usable(v,NO))&&MangoDYNativePagerAvailable(v)){
    if(!mangoDYAdvanceID.length||!MangoFrontMediaOwns(v)||MangoFrontComment(v.window)||MangoEditingWindow(v.window)||MangoNativeMenuActive()){
     MangoDYClearAdvance();MangoBoundaryStop(@"原生翻页缺少当前作品或前台归属");return;
    }
    mangoDYAdvanceNativePager=YES;
    NSUInteger requestGeneration=gestureGeneration;
    BOOL accepted=NO;
    @try{accepted=[v accessibilityScroll:UIAccessibilityScrollDirectionDown];}@catch(NSException *e){MangoDiagEvent(@"翻页验证",[NSString stringWithFormat:@"原生辅助翻页异常 %@",e.name]);}
    MangoDiagEvent(@"翻页请求",[NSString stringWithFormat:@"真实信息流自身原生辅助翻页 · accepted=%d",accepted]);
    if(requestGeneration!=gestureGeneration||!mangoDisplayLink||active!=v){MangoDYClearAdvance();return;}
    if(!accepted){MangoDYClearAdvance();MangoBoundaryStop(@"原生辅助翻页拒绝 · 保持停止");return;}
    mangoAWELastAdvance=@"原生辅助翻页已请求 · 等待作品身份验证";
    lastPageTarget=NAN;nextPage=s.timestamp+interval;mangoVideoCooldown=s.timestamp+.8;resetVideo();return;
   }
   if(!horizontal&&MangoDetailAdvance(v,direction,s.timestamp)){lastPageTarget=NAN;nextPage=s.timestamp+interval;mangoVideoCooldown=s.timestamp+.8;resetVideo();return;}
  if(MangoAdvanceCollection(v,horizontal,direction)){if(MangoDouyin())mangoAWELastAdvance=@"已请求集合列表翻页";lastPageTarget=NAN;nextPage=s.timestamp+interval;resetVideo();return;}
  CGFloat step=horizontal?v.bounds.size.width-i.left-i.right:v.bounds.size.height-i.top-i.bottom;
  if(step<1){MangoDYClearAdvance();stop();return;}
  CGFloat target=MAX(lo,MIN(hi,current+direction*step));
  if(fabs(target-current)<1){MangoDYClearAdvance();if(dyWork){UIScrollView *owner=MangoWatchFeedAtCenter(v.window);if(owner&&owner!=v&&MangoFrontMediaOwns(owner)){UIEdgeInsets insets=owner.adjustedContentInset;CGFloat end=owner.contentSize.height-owner.bounds.size.height+insets.bottom;if(end-owner.contentOffset.y>2){active=owner;mangoActivePage=MangoTouchedPage(MangoScrollHost(owner),owner.window);lastPageTarget=NAN;last=0;resetVideo();mangoVideoCooldown=s.timestamp+.2;MangoDiagEvent(@"作品边界",@"播放结束后重新绑定可翻页外层容器");return;}}MangoDiagEvent(@"作品边界",@"已完成当前作品 · 无确认的下一条路径");}MangoBoundaryStop(@"翻页边界");return;}
  lastPageTarget=target;
  if(horizontal)p.x=target;else p.y=target;
  [v setContentOffset:p animated:YES];if(MangoDouyin())mangoAWELastAdvance=[NSString stringWithFormat:@"已请求偏移翻页：%.0f → %.0f",current,target];nextPage=s.timestamp+interval;resetVideo();return;
 }
 CGFloat dt=last?MIN(s.timestamp-last,0.05):s.duration;last=s.timestamp;
 CGFloat target=MAX(lo,MIN(hi,current+direction*speed*dt));
 if(fabs(target-current)<0.001){MangoBoundaryStop(@"连续滑动边界");return;}
 if(horizontal)p.x=target;else p.y=target;
 [v setContentOffset:p animated:NO];
 CGFloat actual=horizontal?v.contentOffset.x:v.contentOffset.y;
 if(!isfinite(actual)||actual<lo-2||actual>hi+2){MangoBoundaryStop(@"实际位移超出安全边界，不反写原生偏移");return;}
 if((actual-current)*direction<=0.001){
   if(!stalledSince)stalledSince=s.timestamp;
   if(s.timestamp-stalledSince>.8){MangoBoundaryStop(@"滚动偏移无有效同向进展");return;}
 }
 else stalledSince=0;
}
- (void)requestStart:(UIScrollView *)v translation:(CGPoint)d velocity:(CGPoint)vel generation:(NSUInteger)generation{
 if(!MangoOrdinaryAllowed()){mangoGestureAllowed=NO;return;}
 // A tap is not a scroll request. Filter before any container discovery,
 // logging, configuration read or automatic page-start work.
 if(!isfinite(d.x)||!isfinite(d.y)||hypot(d.x,d.y)<.5)return;
 if(MangoDouyin()){
  // A reverse swipe is a native navigation/stop gesture, never a new
  // automatic reverse scroll. Small displacements are native taps.
  if(d.y>-MangoDYIntentMinimum||fabs(d.y)<1.15*fabs(d.x)){mangoGestureAllowed=NO;return;}
  UIScrollView *intent=mangoDYIntentScroll;
  BOOL moved=intent&&isfinite(intent.contentOffset.y)&&fabs(intent.contentOffset.y-mangoDYIntentOffset)>=3.0;
  if(!intent||intent.window!=mangoTouchWindow||(!mangoDYIntentPan&&!moved)){mangoGestureAllowed=NO;return;}
 }
 BOOL inspect=MangoWechatProcess()||MangoTelegramProcess();
 if(MangoDouyin()&&mangoManualContinuation&&mangoManualContinuation.generation==generation)return;
 if(MangoDouyin()&&mangoGestureAllowed&&generation==gestureGeneration&&generation!=mangoStartedGeneration){mangoAWELastStart=@"收到原生手势结束 · 正在检查启动条件";MangoDiagEvent(@"启动保护",[NSString stringWithFormat:@"抖音手势结束 dx=%.1f dy=%.1f generation=%lu",d.x,d.y,(unsigned long)generation]);}
 if(MangoWechatProcess()&&(MangoEditingSurface(mangoTouchView)||MangoWechatSelectionWindow(mangoTouchWindow))){mangoGestureAllowed=NO;return;}
 if(generation!=gestureGeneration||generation==mangoStartedGeneration||!mangoGestureAllowed||mangoStopTouch){if(inspect&&generation!=mangoStartedGeneration)MangoDiagEvent(@"通用滚动",@"启动被拦截：手势代次/停止状态");return;}
 UIWindow *window=mangoTouchWindow;UIView *page=mangoTouchPage;
 if(MangoEditingSurface(mangoTouchView)||MangoEditingWindow(window)||MangoBlockedTouch(mangoTouchView)){MangoSlideCancelPending();stop();return;}
 if(!window||!page||page.window!=window||!MangoVisibleOnPage(page)||MangoQuickPanelView(page)){if((!inspect&&!MangoDouyin())||!window)return;page=MangoPageView(window);if(!page||MangoQuickPanelView(page)||MangoEditingWindow(window)){MangoDiagEvent(@"通用滚动",@"启动被拦截：页面不可用或媒体保护");return;}mangoTouchPage=page;}
 NSDictionary *c=config();NSInteger m=[c[@"mode"] integerValue];
 if(![c[@"enabled"] boolValue]||m<0||m==3||m>5||(m==5&&!MangoNovelApp()))return;
 CGFloat sensitivity=MAX(0.5,MIN(5,[c[@"sensitivity"] doubleValue]));
 BOOL ultra=sensitivity>=3.0;
 BOOL axisX=fabs(d.x)>fabs(d.y)*(ultra?1.0:1.15);
 if((MangoKuaishou()||[NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.openai.chat"])&&fabs(d.x)>MAX(2,fabs(d.y)*.85)){mangoGestureAllowed=NO;stop();mangoGestureStatus=@"横向浏览/文字操作 · 保留原生手势";MangoDiagEvent(@"方向保护",@"拒绝横向自动滑动");return;}
 CGFloat distance=axisX?d.x:d.y,other=axisX?d.y:d.x,velocity=axisX?vel.x:vel.y;
 // Ultra mode: any intentional directional swipe of 2 pt or more; no speed or maximum-distance ceiling.
 if(!isfinite(distance)||!isfinite(other)||!isfinite(velocity))return;
 if((inspect||MangoDouyin()||MangoKuaishou())&&fabs(d.y)>=(inspect?8:18)&&fabs(d.y)>=1.15*fabs(d.x)){axisX=NO;distance=d.y;other=d.x;velocity=vel.y;ultra=YES;} // vertical intent only; do not relax horizontal or tap gestures
 if(ultra){
  if(fabs(distance)<(sensitivity>=4.5?1.5:2.0)||fabs(distance)<fabs(other))return;
 }else if(!MangoPhotosProcess()&&(fabs(distance)<MAX(4.0,8.0/sensitivity)||fabs(distance)>260*sensitivity||fabs(distance)<1.15*fabs(other)||fabs(velocity)>1300*sensitivity)){if(inspect)MangoDiagEvent(@"通用滚动",[NSString stringWithFormat:@"手势阈值未通过 d=%.1f v=%.1f other=%.1f axis=%@ sensitivity=%.1f",distance,velocity,other,axisX?@"横":@"纵",sensitivity]);return;}
 // A comment gesture must begin in that very list. Never promote a tap
 // or a swipe on the mask, editor, or underlying video to a comment start.
 UIScrollView *touchedComment=MangoDYCommentAtHit(mangoTouchView,window);
 if(MangoDouyin()&&(touchedComment||MangoDYCommentOverlay(window))){
  if(axisX||distance>=0||!touchedComment||!MangoHostFrontPoint(touchedComment,NULL)){stop();mangoGestureAllowed=NO;mangoGestureStatus=@"评论区反向/非列表手势 · 保持停止";return;}
  __weak UIScrollView *weakComment=touchedComment;
  dispatch_async(dispatch_get_main_queue(),^{
   UIScrollView *comment=weakComment;
   if(!comment||generation!=gestureGeneration||generation==mangoStartedGeneration||!mangoGestureAllowed||mangoStopTouch||comment.window!=window||MangoEditingWindow(window)||MangoEditingSurface(mangoTouchView)||!MangoDYCommentList(comment)||!MangoHostFrontPoint(comment,NULL))return;
   if([self startIn:comment axisX:NO direction:1 velocity:velocity]){mangoStartedGeneration=generation;lastTouchedScroll=comment;}
  });
  return;
 }
 UIScrollView *candidate=MangoDouyin()?mangoDYIntentScroll:MangoResolveTouch(mangoTouchView,window,page,mangoTouchOrigin,axisX);
 if(!candidate&&!MangoDouyin()&&v.window==window&&usable(v,axisX))candidate=v;
 if(MangoDouyin()&&(!mangoTouchView||mangoTouchView.window!=window||(!candidate&&!MangoDYGestureFeed(mangoTouchView,window)))){mangoGestureAllowed=NO;return;}
 if(axisX&&!MangoPhotosProcess()&&MangoNavigationCarousel(candidate)){mangoGestureAllowed=NO;stop();mangoGestureStatus=@"横向导航 · 不触发自动滑动";return;}
 if(!candidate&&!axisX&&(MangoTelegramProcess()||MangoWechatProcess()))candidate=MangoTGFind(window);
 if(!MangoDouyin()&&!axisX&&!MangoDYMediaSurface(candidate)){UIScrollView *list=MangoForegroundList(window);UIScrollView *feed=MangoKuaishou()?MangoKSForegroundFeed(window):nil;if(feed&&!MangoCommentSurface(list))candidate=feed;else if(list)candidate=list;}
 if(MangoBlockedComment(candidate)){stop();mangoGestureAllowed=NO;mangoGestureStatus=@"评论区保护";return;}
 if(MangoDouyin()&&MangoShareReady()&&!axisX){
  UIScrollView *feed=MangoShareFeedAtHit(window,[window hitTest:mangoTouchOrigin withEvent:nil]);
  if(feed)candidate=feed;
 }
 if(MangoDouyin()&&!MangoDYMediaSurface(candidate)&&!axisX&&(!candidate||(!MangoGridSurface(candidate)&&!MangoDouyinMessageSurface(candidate)))){UIScrollView *owner=MangoWatchFeedOwner(mangoTouchView,window)?:MangoWatchFeedOwner(candidate,window);if(owner)candidate=owner;}
 if(MangoWechatProcess()&&!axisX&&(!candidate||!usable(candidate,NO))){UIView *custom=MangoCustomFind(window,mangoTouchView);if(custom&&MangoFlutterOwner(custom)&&[self startCustom:custom direction:distance<0?1:-1]){mangoStartedGeneration=generation;return;}}
 if(MangoPhotosProcess()){if(axisX&&fabs(d.x)>=1.25*fabs(d.y)&&distance<-18)candidate=MangoPhotosFindPager(window,mangoTouchView);if(!axisX||fabs(d.x)<1.25*fabs(d.y)||distance>=-18||!MangoPhotosPager(candidate)){MangoDiagEvent(@"相册翻页",@"未确认向下一张滑动或单张容器");mangoGestureAllowed=NO;stop();return;}}
 if(!candidate){if(!axisX&&inspect){UIView *custom=MangoCustomFind(window,mangoTouchView);if(custom&&[self startCustom:custom direction:distance<0?1:-1]){mangoStartedGeneration=generation;return;}}mangoGestureStatus=@"识别手势，但当前页面未找到可滚动区域";return;}
 // A downward finger swipe on a vertical Douyin video feed is a request
 // to revisit the previous work, never to start reverse autoplay.
 if((MangoDouyin()||MangoKuaishou())&&!axisX&&distance>0&&(MangoDouyin()?MangoDouyinMode(candidate)==4:MangoKSFeed(candidate)&&m!=0)){
  stop();mangoStartedGeneration=generation;mangoGestureAllowed=NO;
  mangoGestureStatus=@"返回上一条作品，已停止自动切换";
  return;
 }
 if(MangoDouyin()&&!axisX&&!MangoFrontComment(window)&&!MangoDYMediaSurface(candidate)&&!MangoGridSurface(candidate)&&!MangoDouyinMessageSurface(candidate)){UIScrollView *feed=MangoDYGestureFeed(mangoTouchView,window);if(feed)candidate=feed;}
 if(MangoPhotosProcess()||(!axisX&&(MangoDYWorkFeed(candidate)||MangoKSFeed(candidate)))){
  BOOL dy=MangoDouyin()&&MangoDYWorkFeed(candidate);
  BOOL valid=dy?(mangoInitialDYCaptured&&generation==mangoInitialWorkGeneration&&candidate.window==window):(generation==mangoInitialWorkGeneration&&mangoInitialWorkScroll&&candidate==mangoInitialWorkScroll);
  if(distance>=-18||!valid){mangoGestureAllowed=NO;mangoGestureStatus=@"未确认主动换页 · 保持停止";MangoDiagEvent(@"启动保护",[NSString stringWithFormat:@"%@ · 距离=%.1f 初始代次=%lu 当前代次=%lu 起点=%@ 已采样=%d",mangoGestureStatus,distance,(unsigned long)mangoInitialWorkGeneration,(unsigned long)generation,mangoInitialWorkScroll?NSStringFromClass(mangoInitialWorkScroll.class):@"无",mangoInitialDYCaptured]);return;}
  MangoManualContinuation *record=[MangoManualContinuation new];record.scroll=candidate;record.window=window;record.page=page;record.offset=mangoInitialWorkOffset;record.sign=1;record.generation=generation;record.ks=MangoKSFeed(candidate);record.ksCell=mangoInitialKSCell;record.ksIndex=mangoInitialKSIndex;record.photos=MangoPhotosProcess();record.photoID=mangoInitialPhotoID;record.dyID=mangoInitialDYID;record.dyIndex=mangoInitialDYIndex;record.dyInitialScroll=mangoInitialWorkScroll;record.swipeY=d.y;record.swipeX=d.x;mangoManualContinuation=record;mangoGestureAllowed=NO;MangoManualSchedule();return;
 }
 mangoGestureStatus=[NSString stringWithFormat:@"已识别：%@ · %@",NSStringFromClass(candidate.class),axisX?@"横向":@"纵向"];
 lastTouchedScroll=candidate;
 __weak UIScrollView *weakView=candidate;
 dispatch_async(dispatch_get_main_queue(),^{
  if(generation!=gestureGeneration||generation==mangoStartedGeneration||!mangoGestureAllowed||mangoStopTouch||!weakView||MangoEditingWindow(weakView.window)||MangoEditingSurface(mangoTouchView))return;
  if([self startIn:weakView axisX:axisX direction:distance<0?1:-1 velocity:velocity]){mangoStartedGeneration=generation;mangoGestureStatus=[NSString stringWithFormat:@"已启动：%@%@",NSStringFromClass(weakView.class),MangoDouyin()?(mode==4?@" · 看完再滑":@" · 连续滑动"):@""];}
  else mangoGestureStatus=@"容器已识别，但启动未成功";
 });
}
- (void)pan:(UIPanGestureRecognizer *)g{
 if(mangoFlutterDispatching)return;
 if(!MangoOrdinaryAllowed()){mangoManualContinuation=nil;return;}
 UIScrollView *v=MangoPanOwner(g);
 if(v&&v==mangoManualContinuation.scroll&&(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled)){if(g.state==UIGestureRecognizerStateCancelled){mangoManualContinuation=nil;return;}CGPoint d=[g translationInView:v];if(fabs(d.y)>fabs(mangoManualContinuation.swipeY))mangoManualContinuation.swipeY=d.y;MangoManualSchedule();return;}
 if(MangoDouyin()&&(g.state==UIGestureRecognizerStateBegan||(g.state==UIGestureRecognizerStateChanged&&fabs([g translationInView:v].y)<=20))&&mangoGestureAllowed&&v.window==mangoTouchWindow&&MangoDYWorkFeed(v)&&!MangoEditingWindow(v.window))MangoDYCaptureGesture(v,gestureGeneration);
 if(!v||mangoStopTouch)return;
 if(MangoWechatProcess()&&(MangoEditingSurface(v)||MangoWechatSelectionWindow(v.window)))return;
 if(MangoTelegramScroller(v)){
  if(g.state==UIGestureRecognizerStateBegan){
   if(!usable(v,NO)||MangoQuickPanelView(MangoScrollHost(v)))return;
   if(!mangoNativeGenerations)mangoNativeGenerations=[NSMapTable weakToStrongObjectsMapTable];
   [mangoNativeGenerations setObject:@(gestureGeneration) forKey:g];
  }else if(g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){
   [mangoNativeGenerations removeObjectForKey:g];
  }else if(g.state==UIGestureRecognizerStateEnded){
   NSNumber *token=[mangoNativeGenerations objectForKey:g];[mangoNativeGenerations removeObjectForKey:g];
   if(!token)return;
   CGPoint d=[g translationInView:MangoScrollHost(v)],vel=[g velocityInView:MangoScrollHost(v)];
   if(!isfinite(d.y)||!isfinite(vel.y)||fabs(d.y)<2||fabs(d.y)<fabs(d.x))return;
   NSUInteger generation=token.unsignedIntegerValue;
   __weak UIScrollView *weak=v;
   dispatch_async(dispatch_get_main_queue(),^{
    UIScrollView *sv=weak;
    if(mangoStopTouch||generation!=gestureGeneration||generation==mangoStartedGeneration||!usable(sv,NO))return;
    if([self startIn:sv axisX:NO direction:d.y<0?1:-1 velocity:vel.y]){
     mangoStartedGeneration=generation;lastTouchedScroll=sv;mangoGestureStatus=@"Telegram 原生消息列表已启动";
    }
   });
  }
  return;
 }
 BOOL wxNative=NO;if(MangoWechatProcess()&&v){for(UIResponder *r=v;r;r=r.nextResponder){NSString *n=NSStringFromClass(r.class).lowercaseString;if([n containsString:@"webview"]||[n containsString:@"webscroll"]||[n containsString:@"timeline"]||[n containsString:@"moments"]||[n containsString:@"sns"]||[n containsString:@"album"]){wxNative=YES;break;}if([r isKindOfClass:UIWindow.class])break;}if(MangoWechatMoments(v))wxNative=YES;}
 if(wxNative&&MangoWechatProcess()){
  if(g.state==UIGestureRecognizerStateEnded&&mangoGestureAllowed&&v.window==mangoTouchWindow&&!MangoWechatSelectionWindow(v.window)){CGPoint end=[g locationInView:v.window];[self requestStart:v translation:CGPointMake(end.x-mangoTouchOrigin.x,end.y-mangoTouchOrigin.y) velocity:[g velocityInView:v.window] generation:gestureGeneration];}return;
 }
 if(MangoIsSettings()){
  // Native settings recognizer only; do not independently start WeChat on a cancelled touch.
  if(g.state==UIGestureRecognizerStateBegan){
   if(active)stop();
   if(!v.window||MangoQuickPanelView(MangoPageView(v.window))||!usable(v,NO)||MangoEditingSurface(v)||MangoEditingWindow(v.window)||mangoMemoSettingsOpen||mangoMemoPreviewOpen||mangoMemoFileShareOpen)return;
   if(wxNative){mangoTGProbe=[NSString stringWithFormat:@"微信原生滚动手势：%@ · offset %.1f · range %.1f",NSStringFromClass(v.class),v.contentOffset.y,v.contentSize.height-v.bounds.size.height];MangoDiagEvent(@"通用滚动",@"微信原生容器已识别");}
   mangoSettingsPan=v;mangoSettingsPanGeneration=gestureGeneration;
  }else if(g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){
   if(mangoSettingsPan==v)mangoSettingsPan=nil;
  }else if(g.state==UIGestureRecognizerStateEnded&&mangoSettingsPan==v){
   NSUInteger generation=mangoSettingsPanGeneration;mangoSettingsPan=nil;
   CGPoint d=[g translationInView:v],vel=[g velocityInView:v];
   if(fabs(d.y)<2||fabs(d.y)<fabs(d.x)||!isfinite(d.y)||!isfinite(vel.y))return;
   __weak UIScrollView *weak=v;
   dispatch_async(dispatch_get_main_queue(),^{
    UIScrollView *sv=weak;
    if(mangoStopTouch||generation!=gestureGeneration||generation==mangoStartedGeneration||!usable(sv,NO)||MangoQuickPanelView(MangoPageView(sv.window)))return;
    if([self startIn:sv axisX:NO direction:d.y<0?1:-1 velocity:vel.y]){
     mangoStartedGeneration=generation;lastTouchedScroll=sv;
     mangoGestureStatus=[NSString stringWithFormat:@"%@原生列表已启动：%@",MangoWechatProcess()?@"微信":@"设置",NSStringFromClass(sv.class)];
    }
   });
  }
  return;
 }
 if(g.state!=UIGestureRecognizerStateEnded)return;
 if(!mangoGestureAllowed||v.window!=mangoTouchWindow)return;
 CGPoint end=[g locationInView:v.window],d=CGPointMake(end.x-mangoTouchOrigin.x,end.y-mangoTouchOrigin.y);
 [self requestStart:v translation:d velocity:[g velocityInView:v.window] generation:gestureGeneration];
}
- (void)videoEnd:(NSNotification *)n{
 id item=n.object;
 if(![item isKindOfClass:AVPlayerItem.class])return;
 CFTimeInterval when=CACurrentMediaTime();
 dispatch_async(dispatch_get_main_queue(),^{
  if(!mangoEndTimes)mangoEndTimes=[NSMapTable weakToStrongObjectsMapTable];
  [mangoEndTimes setObject:@(when) forKey:item];
  if(active&&mode==4&&item==observedItem)videoEnded=YES;
 });
}
- (void)inactive:(NSNotification *)n{MangoSuspendForeground();}
@end
static MangoScrollDriver *driver;
// Resume only after a user's real native send action and disappearance of
// the sheet. A dismissed sheet is not proof of server delivery.
static BOOL MangoShareSheetGone(UIWindow *w){
 NSMutableArray<UIView *> *q=[NSMutableArray arrayWithArray:w.subviews];NSUInteger n=0;
 while(q.count&&n++<3000){
  UIView *v=q.lastObject;[q removeLastObject];if(!MangoVisibleOnPage(v))continue;
  NSString *name=NSStringFromClass(v.class);
  if([name isEqualToString:@"AWEIMShareImpl.ShareContactListView"]||
     ([v isKindOfClass:UIControl.class]&&MangoSeparateButton((UIControl *)v)))return NO;
  [q addObjectsFromArray:v.subviews];
 }
 return q.count==0;
}
static void MangoResumeAfterManualSend(NSUInteger token,NSUInteger generation,CFTimeInterval deadline){
 if(!MangoShareFeatureEnabled)return;
 if(!mangoShareResumeArmed||token!=mangoShareResumeToken||token!=mangoShareProbeGeneration)return;
 UIScrollView *v=mangoShareResumeScroll;UIWindow *w=mangoShareResumeWindow;UIView *page=mangoShareResumePage;
 if(generation!=gestureGeneration||!v||!w||!page||v.window!=w||page.window!=w||
    !MangoShareReady()||mangoDisplayLink||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
    (w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)||CACurrentMediaTime()>=deadline){
  MangoClearShareResume();if(MangoShareAutoRegistered())MangoShareAutoPause(@"发送后未确认返回原作品，已暂停分享");mangoShareSendInfo=@"恢复取消或超时，保持停止";return;
 }
 if(MangoShareSheetGone(w)&&!MangoQuickPanelView(MangoPageView(w))&&!v.tracking&&!v.dragging&&!v.decelerating&&
    fabs(v.contentOffset.y-mangoShareResumeOffset)<MAX(8,v.bounds.size.height*.15)&&
    [MangoShareCurrentVideo(v) isEqualToString:mangoShareResumeID]&&MangoShareFeedAtCenter(w)==v){
  MangoClearShareResume();mangoShareProbeGeneration++;
  if([driver startIn:v axisX:NO direction:1 velocity:150]&&mode==4){
   mangoVideoCooldown=CACurrentMediaTime()+.35;
   mangoHUDTouchPending=NO;mangoHUDPaused=NO;mangoHUDReacquiring=YES;
   MangoHUDHide();MangoHUDClearSample();
   MangoHUDRender();
   NSUInteger resumedGeneration=gestureGeneration;
   __weak UIScrollView *resumedScroll=v;
   for(NSNumber *delay in @[@0.4,@0.8,@1.4]){
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(delay.doubleValue*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
     UIScrollView *current=resumedScroll;
     if(!current||active!=current||gestureGeneration!=resumedGeneration||!mangoDisplayLink||mode!=4||horizontal||mangoHUDTouchPending)return;
     if(!MangoShareSheetGone(current.window))return;
     MangoHUDRender();
    });
   }
   mangoShareStatus=@"确认发送后面板已关闭，恢复自动切换";
   mangoShareSendInfo=@"已恢复原作品；不代表服务器发送回执";
  }else{stop();if(MangoShareAutoRegistered())MangoShareAutoPause(@"原作品恢复失败，已暂停分享");mangoShareSendInfo=@"原作品恢复失败";}
  return;
 }
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,250*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoResumeAfterManualSend(token,generation,deadline);});
}
static __weak UITouch *mangoEnrollSnapshotTouch;
static __weak UIControl *mangoEnrollSnapshotControl;
static NSDictionary<NSString *,NSString *> *mangoEnrollSnapshot;
static NSString *mangoEnrollSnapshotReason;
static void MangoCaptureEnrollmentTouch(UITouch *touch){
 if(!MangoShareFeatureEnabled)return;
 mangoEnrollSnapshotTouch=nil;mangoEnrollSnapshotControl=nil;mangoEnrollSnapshot=nil;mangoEnrollSnapshotReason=nil;
 if(!touch||touch.phase!=UITouchPhaseEnded||!mangoShareAutoMode||mangoShareAutoEnrollUntil<=CACurrentMediaTime()||!MangoShareReady())return;
 for(UIView *v=touch.view;v&&v!=touch.window;v=v.superview){
  if(![v isKindOfClass:UIControl.class]||!MangoSeparateButton((UIControl *)v))continue;
  UIControl *c=(UIControl *)v;
  if(c.window!=touch.window||!CGRectContainsPoint(c.bounds,[touch locationInView:c]))return;
  NSString *why=nil;mangoEnrollSnapshot=MangoShareSelectedRecipients(c.window,&why);mangoEnrollSnapshotReason=why;
  mangoEnrollSnapshotTouch=touch;mangoEnrollSnapshotControl=c;return;
 }
}
static void MangoNoteManualSend(id sender,UIEvent *event){
 if(!MangoShareFeatureEnabled)return;
 // Some UIKit controls dispatch their action with a nil event. Accept
 // only the real single-touch event currently being delivered by UIKit.
 if(!event)event=mangoShareDispatchTouchEvent;
 if(![sender isKindOfClass:UIControl.class]||!event||event.type!=UIEventTypeTouches||event.allTouches.count!=1)return;
 UIControl *c=sender;UITouch *t=event.allTouches.anyObject;
 if(!c.window||t.window!=c.window||t.phase!=UITouchPhaseEnded||!MangoSeparateButton(c))return;
 CGPoint p=[t locationInView:c];if(!CGRectContainsPoint(c.bounds,p))return;
 UIView *hit=t.view;if(!hit||!(hit==c||[hit isDescendantOfView:c]))return;
 if(mangoShareAutoMode&&mangoShareAutoEnrollUntil>0){
  BOOL allowed=CACurrentMediaTime()<mangoShareAutoEnrollUntil&&MangoShareReady();
  mangoShareAutoEnrollUntil=0;
  NSString *why=nil;
  NSDictionary *chosen=allowed?MangoShareSelectedRecipients(c.window,&why):nil;
  BOOL sameTouch=mangoEnrollSnapshotTouch==t&&mangoEnrollSnapshotControl==c;
  if(allowed&&!chosen.count&&sameTouch&&mangoEnrollSnapshot.count&&[why hasPrefix:@"原生选中索引为0"]){
   chosen=mangoEnrollSnapshot;why=@"已使用同一次手动发送事件分发前的已核验选中快照";
  }else if(allowed&&!chosen.count&&sameTouch&&mangoEnrollSnapshotReason.length){
   why=[NSString stringWithFormat:@"分发前：%@；发送动作时：%@",mangoEnrollSnapshotReason,why?:@"未知"];
  }
  mangoEnrollSnapshotTouch=nil;mangoEnrollSnapshotControl=nil;mangoEnrollSnapshot=nil;mangoEnrollSnapshotReason=nil;
  if(chosen.count){
   mangoShareAutoEnrollTrace=[NSString stringWithFormat:@"原生发送动作已识别，已核验%lu名接收对象",(unsigned long)chosen.count];
   mangoShareAutoRecipients=chosen;mangoShareAutoWindow=c.window;
   mangoShareAutoRun=NO;mangoShareAutoUntil=0;mangoShareAutoRemaining=0;mangoShareAutoUnlimited=NO;
   mangoShareAutoLastAt=CACurrentMediaTime();
   mangoShareAutoInfo=[NSString stringWithFormat:@"已登记 %lu 名好友，尚未授权；请在分享辅助中手动授权",(unsigned long)chosen.count];
   if(!MangoShareAutoPersist()){mangoShareAutoEnrollTrace=@"好友登记写入失败";MangoShareAutoCancel(mangoShareAutoEnrollTrace);}
  }else{
   mangoShareAutoEnrollTrace=why?:@"登记超时或分享配置已变化";
   MangoShareAutoCancel(mangoShareAutoEnrollTrace);mangoShareAutoMode=NO;
  }
  __weak UIWindow *enrollWindow=c.window;
  NSString *enrollResult=MangoShareAutoRegistered()?@"登记成功，返回推荐页，打开芒果并点击手动授权。":@"好友登记未完成，抖音原生发送不受影响。详情已记录到运行诊断。";
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,600*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
   UIWindow *window=enrollWindow;
   if(window&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive){
    mangoShareFallbackNotified=NO;
    MangoShareManualHint(window,mangoShareProbeGeneration,enrollResult);
   }
  });
 }
 if(!mangoShareResumeToken||mangoShareResumeArmed||mangoShareResumeToken!=mangoShareProbeGeneration||c.window!=mangoShareResumeWindow)return;
 mangoShareResumeArmed=YES;mangoShareSendInfo=@"已观察用户分别发送动作，等待面板关闭";
 NSUInteger token=mangoShareResumeToken,generation=gestureGeneration;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoResumeAfterManualSend(token,generation,CACurrentMediaTime()+8);});
}
// Record the running feed at start time, before UIKit can detach its view or
// deliver the home-indicator touch. Only a real lifecycle transition may
// convert a recent interrupted record into a suspended session.
static void MangoCaptureRunningSession(void){
 UIScrollView *v=active;UIWindow *w=v.window;UIView *page=mangoActivePage;
 if(!MangoDouyin()||!mangoDisplayLink||mode!=4||horizontal||!v||!w||!page)return;
 MangoForegroundSession *record=[MangoForegroundSession new];
 record.scroll=v;record.page=page;record.window=w;record.front=MangoPageView(w);
 record.scene=w.windowScene;record.scrollClass=NSStringFromClass(v.class);
 record.sign=direction;record.wasPaused=mangoHUDPaused;
 mangoRunningSession=record;
}
static MangoForegroundSession *MangoRecentRunning(void){
 MangoForegroundSession *record=mangoRunningSession;
 if(record){record.wasPaused=mangoHUDPaused;record.sign=direction;record.interruptedAt=CACurrentMediaTime();}
 return record;
}
static void MangoDetachForeground(void){
 // A feed can detach before UIApplicationWillResignActive is delivered.
 // Keep a short-lived record, but never restart just because a view detached.
 MangoForegroundSession *record=MangoRecentRunning();
 if(!record){stop();return;}
 if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||
    (record.scene&&record.scene.activationState!=UISceneActivationStateForegroundActive)){
  MangoSuspendForeground();return;
 }
 stop();mangoInterruptedSession=record;
 mangoForegroundStatus=@"滚动视图暂时脱离，等待生命周期确认";
}
static void MangoSuspendForeground(void){
 if(mangoShareAutoMode){MangoShareAutoCheckExpiry();MangoShareAutoPause(@"应用离开前台，暂停分享；原授权时间继续计算");}
 mangoShareAutoEnrollUntil=0;MangoClearShareResume();mangoShareRecentAutoToken=0;
 MangoSlideCancelPending();stop();mangoForegroundStatus=@"离开前台 · 清除自动滑动授权";
}
static void MangoRestoreForeground(UIWindow *window){
 (void)window;mangoForegroundSession=nil;mangoInterruptedSession=nil;mangoRunningSession=nil;mangoForegroundStatus=@"返回前台 · 等待主动滑动";
}
static void MangoHUDCommand(BOOL next){
 if(!MangoHUDContextOK())return;
 if(mode==5){
  if(!mangoNovelDeadline||!mangoNovelNextButton)return;
  if(next){mangoHUDForceNext=YES;return;}
  CFTimeInterval now=CACurrentMediaTime();
  if(!mangoHUDPaused){mangoNovelRemaining=MAX(0,mangoNovelDeadline-now);mangoHUDPaused=YES;mangoHUDForceNext=NO;}
  else{mangoHUDPaused=NO;mangoNovelDeadline=now+MAX(.05,mangoNovelRemaining);}
  MangoHUDReport(6,MAX(.01,mangoNovelRemaining));MangoHUDRender();return;
 }
 if(next){mangoHUDForceNext=YES;return;}
 if(!mangoHUDPaused){
  mangoHUDPaused=YES;mangoHUDForceNext=NO;
  mangoGestureStatus=@"已暂停自动切换（视频播放不受影响）";
  MangoHUDRender();return;
 }
 // Re-arm from the current work and its current playback position.
 UIScrollView *v=active;BOOL axis=horizontal;CGFloat sign=direction;
 if([driver startIn:v axisX:axis direction:sign velocity:150]){
  mangoVideoCooldown=CACurrentMediaTime()+.25;
  mangoGestureStatus=@"已恢复自动切换";
 }
}
static void MangoFloatAnimation(CALayer *layer,BOOL enabled){
 if(!enabled||UIAccessibilityIsReduceMotionEnabled()){[layer removeAnimationForKey:@"mango.float"];return;}
 if([layer animationForKey:@"mango.float"])return;
 CAKeyframeAnimation *a=[CAKeyframeAnimation animationWithKeyPath:@"transform.translation.y"];a.values=@[@0,@(-2),@0,@2,@0];a.duration=3.4;a.repeatCount=HUGE_VALF;a.calculationMode=kCAAnimationCubic;[layer addAnimation:a forKey:@"mango.float"];
}
@interface MangoGlassButton : UIButton
@property(nonatomic,strong) UIVisualEffectView *mangoBlur;
@property(nonatomic,strong) CAGradientLayer *mangoShine;
@property(nonatomic,strong) UIButton *returnControl;
@property(nonatomic,strong) UIView *returnSeparator,*upperFeedback;
@property(nonatomic) BOOL mergedReturn;
@property(nonatomic) CGFloat upperHeight;
@end
@implementation MangoGlassButton
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)event{
 if(self.hidden||self.alpha<.01||!self.userInteractionEnabled)return NO;
 CGRect r=CGRectInset(self.bounds,-MAX(0,(44-self.bounds.size.width)*.5),-MAX(0,(44-self.bounds.size.height)*.5));return CGRectContainsPoint(r,p);
}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)event{
 if(![self pointInside:p withEvent:event])return nil;
 if(self.mergedReturn&&!self.returnControl.hidden&&p.y>=self.upperHeight&&p.y<=CGRectGetMaxY(self.bounds))return self.returnControl;
 return [super hitTest:p withEvent:event]?:self;
}
- (BOOL)beginTracking:(UITouch *)touch withEvent:(UIEvent *)event{CGPoint p=[touch locationInView:self];return [self pointInside:p withEvent:event]&&(!self.mergedReturn||p.y<self.upperHeight);}
- (BOOL)continueTracking:(UITouch *)touch withEvent:(UIEvent *)event{return YES;}
- (instancetype)initWithFrame:(CGRect)frame{
 if((self=[super initWithFrame:frame])){
  self.backgroundColor=UIColor.clearColor;self.clipsToBounds=YES;self.layer.cornerRadius=22;
  self.layer.cornerCurve=kCACornerCurveContinuous;self.layer.borderWidth=1;
  self.layer.borderColor=[UIColor colorWithWhite:1 alpha:.65].CGColor;
  self.mangoBlur=[[UIVisualEffectView alloc]initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
  self.mangoBlur.userInteractionEnabled=NO;[self insertSubview:self.mangoBlur atIndex:0];
  self.mangoShine=[CAGradientLayer layer];self.mangoShine.colors=@[(__bridge id)[UIColor colorWithRed:1 green:.84 blue:.92 alpha:.64].CGColor,(__bridge id)[UIColor colorWithRed:.72 green:.64 blue:1 alpha:.34].CGColor,(__bridge id)[UIColor colorWithRed:1 green:.95 blue:.85 alpha:.20].CGColor];
  self.mangoShine.startPoint=CGPointMake(0,0);self.mangoShine.endPoint=CGPointMake(1,1);self.mangoShine.colors=@[(id)[UIColor colorWithWhite:1 alpha:.20].CGColor,(id)[UIColor colorWithRed:1 green:.88 blue:.94 alpha:.09].CGColor,(id)[UIColor colorWithRed:.77 green:.74 blue:.90 alpha:.08].CGColor];
  [self.mangoBlur.contentView.layer addSublayer:self.mangoShine];
  [self setTitle:@"🥭" forState:UIControlStateNormal];self.titleLabel.font=[UIFont systemFontOfSize:23 weight:UIFontWeightMedium];
  self.accessibilityLabel=@"芒果自动滑动";
 }
 return self;
}
- (void)layoutSubviews{
 [super layoutSubviews];self.mangoBlur.frame=self.bounds;self.mangoShine.frame=self.bounds;
 self.layer.cornerRadius=MIN(self.bounds.size.width,self.bounds.size.height)*.5;
 if(self.mergedReturn){self.titleLabel.center=CGPointMake(CGRectGetMidX(self.bounds),self.upperHeight*.5);self.returnControl.frame=CGRectMake(0,self.upperHeight,self.bounds.size.width,MAX(0,self.bounds.size.height-self.upperHeight));CGFloat inset=MAX(5,self.bounds.size.width*.22);self.returnSeparator.frame=CGRectMake(inset,self.upperHeight-.5,MAX(0,self.bounds.size.width-2*inset),1.0/UIScreen.mainScreen.scale);self.upperFeedback.frame=CGRectMake(0,0,self.bounds.size.width,self.upperHeight);[self bringSubviewToFront:self.returnSeparator];[self bringSubviewToFront:self.returnControl];}
 BOOL expanded=self.bounds.size.width>30;self.titleLabel.layer.shadowColor=[UIColor colorWithRed:.45 green:.19 blue:.20 alpha:1].CGColor;self.titleLabel.layer.shadowOpacity=expanded?.35:0;self.titleLabel.layer.shadowOffset=CGSizeMake(0,2);self.titleLabel.layer.shadowRadius=2;
 MangoFloatAnimation(self.titleLabel.layer,expanded&&self.window&&!self.hidden);
}
- (void)setHighlighted:(BOOL)highlighted{[super setHighlighted:highlighted];if(self.mergedReturn)self.upperFeedback.alpha=highlighted?.30:0;if(UIAccessibilityIsReduceMotionEnabled())return;[UIView animateWithDuration:.18 delay:0 usingSpringWithDamping:.75 initialSpringVelocity:.3 options:UIViewAnimationOptionBeginFromCurrentState animations:^{self.titleLabel.transform=highlighted?CGAffineTransformMakeScale(.86,.86):CGAffineTransformIdentity;} completion:nil];}
- (void)didMoveToWindow{[super didMoveToWindow];MangoFloatAnimation(self.titleLabel.layer,self.window&&self.bounds.size.width>30&&!self.hidden);}
@end

@interface MangoOverlayWindow : UIWindow
@property(nonatomic,weak) UIView *mangoControl;
@property(nonatomic,weak) UIView *mangoReturnControl;
@end
@implementation MangoOverlayWindow
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)event{
 if(self.hidden||self.alpha<.05||!self.userInteractionEnabled)return nil;
 UIView *modal=self.rootViewController.presentedViewController.viewIfLoaded;if(modal&&modal.window==self&&!modal.hidden&&modal.alpha>=.05&&modal.userInteractionEnabled){UIView *hit=[modal hitTest:[self convertPoint:p toView:modal] withEvent:event];if(hit&&hit!=modal&&[hit isDescendantOfView:modal])return hit;}UIView *banner=mangoReminderBanner;if(banner.window==self&&!banner.hidden){UIView *hit=[banner hitTest:[self convertPoint:p toView:banner] withEvent:event];if(hit)return hit;}UIView *back=self.mangoReturnControl;if(back&&!back.hidden&&back.alpha>.01){CGPoint bp=[self convertPoint:p toView:back];if([back pointInside:bp withEvent:event])return [back hitTest:bp withEvent:event];}UIView *control=self.mangoControl;if(!control||control.hidden||control.alpha<.01)return nil;
 CGPoint q=[self convertPoint:p toView:control];
 return [control pointInside:q withEvent:event]?[control hitTest:q withEvent:event]:nil;
}
- (BOOL)canBecomeKeyWindow{return NO;}
@end
static UIWindow *MangoContentWindow(void){
 UIWindow *fallback=nil;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(![scene isKindOfClass:UIWindowScene.class]||(scene.activationState!=UISceneActivationStateForegroundActive&&![NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"]))continue;
  for(UIWindow *w in ((UIWindowScene *)scene).windows){
   if([w isKindOfClass:MangoCareOverlayWindow.class]||[w isKindOfClass:MangoOverlayWindow.class]||MangoMemoPreviewWindowIsOwned(w)||MangoVideoControlOwns(w)||w.hidden||w.alpha<.01||!w.rootViewController)continue;
   BOOL desktop=[NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"];
   if(w.windowLevel!=UIWindowLevelNormal&&!desktop)continue;
   if(desktop&&w.windowLevel>UIWindowLevelNormal+1)continue;
   if(w.isKeyWindow)return w;if(!fallback||fabs(w.windowLevel)<fabs(fallback.windowLevel))fallback=w;
  }
 }
 return fallback;
}
// The desktop uses a separate SpringBoard instance, never the application scrolling hooks.
static BOOL MangoDesktopProcess(void){return [NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.springboard"];}
static BOOL MangoSwitcherVisible(void){
 @try{Class cls=NSClassFromString(@"SBMainSwitcherController");SEL shared=NSSelectorFromString(@"sharedInstance"),vis=NSSelectorFromString(@"isVisible");id sw=[cls respondsToSelector:shared]?((id(*)(id,SEL))objc_msgSend)(cls,shared):nil;return [sw respondsToSelector:vis]&&((BOOL(*)(id,SEL))objc_msgSend)(sw,vis);}@catch(NSException *e){return NO;}
}
static BOOL MangoDesktopVisible(void){
 @try{
  UIApplication *app=UIApplication.sharedApplication;
  SEL front=NSSelectorFromString(@"_accessibilityFrontMostApplication");
  Class lockClass=NSClassFromString(@"SBLockScreenManager");SEL shared=NSSelectorFromString(@"sharedInstance"),locked=NSSelectorFromString(@"isUILocked");
  if(![lockClass respondsToSelector:shared])return NO;
  id lock=((id(*)(id,SEL))objc_msgSend)(lockClass,shared);
  if(![lock respondsToSelector:locked]||((BOOL(*)(id,SEL))objc_msgSend)(lock,locked))return NO;
  if([app respondsToSelector:front]&&((id(*)(id,SEL))objc_msgSend)(app,front))return NO;
  Class icons=NSClassFromString(@"SBIconController");
  id iconController=[icons respondsToSelector:shared]?((id(*)(id,SEL))objc_msgSend)(icons,shared):nil;
  SEL home=NSSelectorFromString(@"isShowingHomescreen");
  if([iconController respondsToSelector:home]){
   if(!((BOOL(*)(id,SEL))objc_msgSend)(iconController,home))return NO;
  }else if(![app respondsToSelector:front]){
   // Without either home or front-app state, require visible home-screen evidence.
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

// Persistent non-key SpringBoard host. No per-app reminder view transfer.
static UIWindow *mangoGlobalReminderWindow;
static UIWindow *MangoGlobalReminderHost(void){
 if(!MangoGlobalReminderProcess())return nil;
 if(!mangoGlobalReminderWindow){
  UIWindowScene *scene=MangoContentWindow().windowScene;
  if(!scene)for(UIScene *s in UIApplication.sharedApplication.connectedScenes)if([s isKindOfClass:UIWindowScene.class]&&((UIWindowScene *)s).screen==UIScreen.mainScreen){scene=(UIWindowScene *)s;break;}
  if(!scene)return nil;
  MangoCareOverlayWindow *w=[[MangoCareOverlayWindow alloc]initWithWindowScene:scene];w.backgroundColor=UIColor.clearColor;w.windowLevel=UIWindowLevelStatusBar+2;
  UIViewController *vc=[MangoUIHostController new];vc.view.backgroundColor=UIColor.clearColor;w.rootViewController=vc;w.frame=scene.coordinateSpace.bounds;mangoGlobalReminderWindow=w;MangoUIWindowSync(w);w.hidden=NO;
  MangoDiagEvent(@"全局卡片",[NSString stringWithFormat:@"SpringBoard 持久独立提醒窗口已创建 · pid=%d · %@",getpid(),MangoDiagWindow(w)]);
 }
 UIWindow *w=mangoGlobalReminderWindow;MangoUIWindowSync(w);
 return w;
}
static __weak UIWindow *mangoFallbackWindow;
static NSString *mangoFallbackFront;
#import "MangoCareClock.h"

// Retain the tested in-app glass button, use an independent touch-through window only on the desktop.

// Lightweight, adaptive glass card, presented by the current app rather than a separate key window.
// Shared visual treatment for Mango's own configuration subpages.
// These controls only replace presentation; the existing action handlers remain unchanged.
@interface MangoGlassAction : NSObject
@property(nonatomic,copy) NSString *title;
@property(nonatomic) UIAlertActionStyle style;
@property(nonatomic,copy) void (^handler)(MangoGlassAction *);
+ (instancetype)actionWithTitle:(NSString *)title style:(UIAlertActionStyle)style handler:(void (^)(MangoGlassAction *))handler;
@end
@implementation MangoGlassAction
+ (instancetype)actionWithTitle:(NSString *)title style:(UIAlertActionStyle)style handler:(void (^)(MangoGlassAction *))handler{
 MangoGlassAction *a=[self new];a.title=title;a.style=style;a.handler=handler;return a;
}
@end
// Passive visual feedback: no gesture recognizer and no event interception.
static char mangoPulseKey;
static void MangoAttachTapPulse(UIView *view){if(view)objc_setAssociatedObject(view,&mangoPulseKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}

// Panel-only inactivity timer. It never writes the reminder or scroll clocks.
static char MangoPanelTouchKey;

// Independent local return transport: atomic records, no care/memo settings lock.
static NSString *MangoReturnRecordPath(NSString *key){
 if(!key.length||[key containsString:@"/"]||[key containsString:@".."])return nil;
 return [[MangoCareStoreRoot() stringByAppendingPathComponent:@"ReturnRuntime-v2"] stringByAppendingPathComponent:[key stringByAppendingString:@".plist"]];
}
static NSDictionary *MangoReturnRead(NSString *key){
 MangoApplyStoreAccess();NSString *p=MangoReturnRecordPath(key);return p?[NSDictionary dictionaryWithContentsOfFile:p]:nil;
}
static BOOL MangoReturnWrite(NSString *key,NSDictionary *record){
 MangoApplyStoreAccess();NSString *p=MangoReturnRecordPath(key);if(!p||!record)return NO;
 NSError *error=nil;BOOL important=[key hasPrefix:@"back.request."]||[key hasPrefix:@"back.ack."]||[key hasPrefix:@"MangoGlobalCommand."]||[key hasPrefix:@"MangoGlobalAck."]||[key hasPrefix:@"diagnostic."];
 BOOL directory=[NSFileManager.defaultManager createDirectoryAtPath:p.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:&error];
 NSData *data=directory?[NSPropertyListSerialization dataWithPropertyList:record format:NSPropertyListBinaryFormat_v1_0 options:0 error:&error]:nil;
 if(data){
  for(NSUInteger attempt=0;attempt<(important?2u:1u);attempt++){
   error=nil;if([data writeToFile:p options:NSDataWritingAtomic error:&error])return YES;
  }
 }
 if(important)MangoDiagEvent(@"独立通信存储",[NSString stringWithFormat:@"%@ · %@ · code=%ld",key,error.domain?:@"unknown",(long)error.code]);
 return NO;
}
// A system activity extension is not a user-facing application scene.
// Keep normal Apple apps (including MobileTimer) eligible.
static BOOL MangoReturnApp(NSString *bid){
 if(![bid isKindOfClass:NSString.class]||!MangoCareIsApp(bid))return NO;
 NSString *n=bid.lowercaseString;
 if([@[@"com.apple.springboard",@"com.apple.inputui",@"com.apple.mediaremoteui",@"com.apple.uikitsystemapp",@"com.apple.clockangel",@"com.apple.siriactionsui",@"com.apple.siri",@"com.apple.siriui",@"com.apple.controlcenter",@"com.apple.systemstatusserver",@"com.apple.liveactivities",@"com.apple.systemaperture"] containsObject:n])return NO;
 for(NSString *prefix in @[@"com.apple.clockangel.",@"com.apple.systemaperture.",@"com.apple.liveactivities.",@"com.apple.siriui."])if([n hasPrefix:prefix])return NO;
 return YES;
}
static BOOL MangoReturnSystemSurfaceName(NSString *name){
 NSString *n=name.lowercaseString;
 for(NSString *part in @[@"systemaperture",@"clockangel",@"assistantwindow",@"assistantviewcontroller",@"siriwindow",@"siriviewcontroller",@"controlcenterwindow",@"controlcenterviewcontroller",@"notificationbanner",@"notificationcenterwindow",@"lockscreenwindow",@"keyboard",@"texteffects",@"remoteinput"])if([n containsString:part])return YES;
 return NO;
}
static BOOL MangoReturnWindow(UIWindow *w){
 if(!w||w.hidden||w.alpha<.05||!w.rootViewController||!w.userInteractionEnabled||!w.screen)return NO;
 if([w isKindOfClass:MangoCareOverlayWindow.class]||[w isKindOfClass:MangoOverlayWindow.class]||MangoMemoPreviewWindowIsOwned(w)||MangoVideoControlOwns(w)||MangoNativeMenuClass(w))return NO;
 NSString *name=NSStringFromClass(w.class).lowercaseString;
 if(MangoReturnSystemSurfaceName(name)||MangoReturnSystemSurfaceName(NSStringFromClass(w.rootViewController.class)))return NO;
 CGRect actual=[w convertRect:w.bounds toCoordinateSpace:w.screen.coordinateSpace],visible=CGRectIntersection(actual,w.screen.coordinateSpace.bounds);
 return !CGRectIsNull(visible)&&visible.size.width>=80&&visible.size.height>=80;
}
static BOOL MangoCompactActiveScene(UIWindow *w){
 if(!MangoReturnWindow(w)||!w.windowScene)return NO;

 CGRect screen=w.screen.coordinateSpace.bounds;
 CGRect scene=w.windowScene.coordinateSpace.bounds;
 CGRect actual=[w convertRect:w.bounds
            toCoordinateSpace:w.screen.coordinateSpace];

 CGRect native=w.screen.nativeBounds;
 CGFloat scale=w.screen.nativeScale;

 if(scale>0&&native.size.width>0&&native.size.height>0){
    CGFloat shortSide=MIN(native.size.width,native.size.height)/scale;
    CGFloat longSide=MAX(native.size.width,native.size.height)/scale;
    BOOL portrait=screen.size.height>=screen.size.width;

    screen.size.width=MAX(screen.size.width,
                          portrait?shortSide:longSide);
    screen.size.height=MAX(screen.size.height,
                           portrait?longSide:shortSide);
 }

 BOOL sceneCompact=
    scene.size.width>=120&&scene.size.height>=120&&
    (scene.size.width<screen.size.width*.90||
     scene.size.height<screen.size.height*.90);

 BOOL windowCompact=
    actual.size.width>=120&&actual.size.height>=120&&
    (actual.size.width<screen.size.width*.90||
     actual.size.height<screen.size.height*.90);

 return sceneCompact||windowCompact;
}
static __weak UIWindow *mangoLastRealTouchWindow;
static __weak UIWindow *mangoLastNoticeWindow;
static CFTimeInterval mangoLastNoticeTouch=0;
static CFTimeInterval mangoLastFocusHeartbeat=0;
static NSDictionary *mangoLocalFocusRecord;
static CFTimeInterval mangoLastRealTouchAt;
static NSString *mangoReturnFocusID;
static __weak UIWindow *mangoDormantTouchWindow;
static NSDictionary *mangoDormantTouchRecord;
static NSString *MangoReturnLiveKey(NSString *bid){return [@"live." stringByAppendingString:bid?:@""];}
static unsigned long long MangoReturnContextNumber(id object,NSString *key){
 if(!object)return 0;@try{
  SEL sel=NSSelectorFromString(key);if(![object respondsToSelector:sel])return 0;
  NSMethodSignature *sig=[object methodSignatureForSelector:sel];if(!sig||sig.numberOfArguments!=2)return 0;
  const char *type=sig.methodReturnType;if(!type||!type[0]||type[1])return 0;
  if(type[0]=='I')return ((unsigned int(*)(id,SEL))objc_msgSend)(object,sel);
  if(type[0]=='Q')return ((unsigned long long(*)(id,SEL))objc_msgSend)(object,sel);
  if(type[0]=='i'){int n=((int(*)(id,SEL))objc_msgSend)(object,sel);return n>0?(unsigned long long)n:0;}
 }@catch(NSException *e){}return 0;
}
// Publish only the actual interaction window's own context, not all process windows.
static NSArray<NSNumber *> *MangoReturnWindowContexts(UIWindow *w){
 if(!w||!MangoReturnWindow(w))return @[];
 NSMutableSet<NSNumber *> *ids=[NSMutableSet new];
 @try{
  for(id object in @[w,w.layer]){
   for(NSString *key in @[@"contextId",@"contextID",@"_contextId"]){unsigned long long n=MangoReturnContextNumber(object,key);if(n)[ids addObject:@(n)];}
   for(NSString *key in @[@"context",@"_context"]){
    SEL sel=NSSelectorFromString(key);if(![object respondsToSelector:sel])continue;
    NSMethodSignature *sig=[object methodSignatureForSelector:sel];if(!sig||sig.numberOfArguments!=2||sig.methodReturnType[0]!='@')continue;
    id ctx=((id(*)(id,SEL))objc_msgSend)(object,sel);
    if(!ctx||![NSStringFromClass([ctx class]).lowercaseString containsString:@"cacontext"])continue;
    for(NSString *name in @[@"contextId",@"contextID"]){unsigned long long n=MangoReturnContextNumber(ctx,name);if(n)[ids addObject:@(n)];}
   }
  }
 }@catch(NSException *e){}
 return [[ids allObjects] sortedArrayUsingSelector:@selector(compare:)];
}
static void MangoReturnInvalidateFocus(void){
 if(!mangoReturnFocusID.length)return;NSString *bid=NSBundle.mainBundle.bundleIdentifier;
 if(mangoLastRealTouchWindow&&[mangoLocalFocusRecord[@"window"] length]){mangoDormantTouchWindow=mangoLastRealTouchWindow;mangoDormantTouchRecord=[mangoLocalFocusRecord copy];}
 MangoReturnWrite(MangoReturnLiveKey(bid),@{@"id":mangoReturnFocusID,@"valid":@NO,@"pid":@(getpid())});
 mangoLastRealTouchWindow=nil;mangoLastRealTouchAt=0;mangoReturnFocusID=nil;mangoLastFocusHeartbeat=0;mangoLocalFocusRecord=nil;
}
static void MangoPublishSplitFocus(UIWindow *w,BOOL touched){
 if(MangoDesktopProcess())return;NSString *bid=NSBundle.mainBundle.bundleIdentifier;if(!MangoReturnApp(bid))return;
 if(!touched){
  if(!mangoReturnFocusID.length&&mangoDormantTouchRecord&&UIApplication.sharedApplication.applicationState!=UIApplicationStateBackground){
   UIWindow *prior=mangoDormantTouchWindow;CFTimeInterval stamp=CACurrentMediaTime();
   if(prior&&MangoReturnWindow(prior)&&prior.windowScene&&[MangoDiagID(prior) isEqual:mangoDormantTouchRecord[@"window"]]&&[mangoDormantTouchRecord[@"pid"] intValue]==getpid()&&stamp-[mangoDormantTouchRecord[@"at"] doubleValue]>=0&&stamp-[mangoDormantTouchRecord[@"at"] doubleValue]<1800&&(prior.windowScene.activationState==UISceneActivationStateForegroundActive||prior.windowScene.activationState==UISceneActivationStateForegroundInactive)){
    NSMutableDictionary *restored=[mangoDormantTouchRecord mutableCopy];restored[@"heartbeat"]=@(stamp);restored[@"sceneState"]=@(prior.windowScene.activationState);restored[@"compact"]=@(MangoCompactActiveScene(prior));restored[@"contexts"]=MangoReturnWindowContexts(prior);
    if(MangoReturnWrite(MangoReturnLiveKey(bid),restored)){mangoLocalFocusRecord=[restored copy];mangoReturnFocusID=restored[@"id"];mangoLastRealTouchAt=[restored[@"at"] doubleValue];mangoLastRealTouchWindow=prior;mangoLastFocusHeartbeat=stamp;mangoDormantTouchRecord=nil;mangoDormantTouchWindow=nil;MangoDiagEvent(@"分屏会话",@"原交互窗口恢复存活 · 等待宿主复核");}
   }else if(!prior||stamp-[mangoDormantTouchRecord[@"at"] doubleValue]>=1800){mangoDormantTouchRecord=nil;mangoDormantTouchWindow=nil;}
  }
  if(mangoReturnFocusID.length&&!MangoReturnWindow(mangoLastRealTouchWindow)){MangoReturnInvalidateFocus();return;}
  CFTimeInterval now=CACurrentMediaTime();UIWindow *liveWindow=mangoLastRealTouchWindow;
  if(mangoReturnFocusID.length&&liveWindow.windowScene&&(liveWindow.windowScene.activationState==UISceneActivationStateForegroundActive||liveWindow.windowScene.activationState==UISceneActivationStateForegroundInactive)){
   NSInteger state=liveWindow.windowScene.activationState;
   if(now-mangoLastFocusHeartbeat>=.85||[mangoLocalFocusRecord[@"sceneState"] integerValue]!=state){
    NSMutableDictionary *live=[mangoLocalFocusRecord mutableCopy];
    if([live[@"id"] isEqual:mangoReturnFocusID]&&[live[@"valid"] boolValue]){
     live[@"heartbeat"]=@(now);live[@"sceneState"]=@(state);live[@"compact"]=@(MangoCompactActiveScene(liveWindow));live[@"contexts"]=MangoReturnWindowContexts(liveWindow);
     if(MangoReturnWrite(MangoReturnLiveKey(bid),live)){mangoLocalFocusRecord=[live copy];mangoLastFocusHeartbeat=now;}
    }
   }
  }else if(mangoReturnFocusID.length){MangoReturnInvalidateFocus();}
  return;
 }
 if(!MangoReturnWindow(w))return;
 if([NSStringFromClass(w.class) isEqual:@"AWEInnerNotificationWindow"]){static CFTimeInterval lastNotice=0;CFTimeInterval stamp=CACurrentMediaTime();mangoLastNoticeWindow=w;mangoLastNoticeTouch=stamp;if(stamp-lastNotice>=2){lastNotice=stamp;MangoDiagEvent(@"小芒返回",@"应用内通知窗口 · 不替换内容交互焦点");}return;}
 CFTimeInterval now=CACurrentMediaTime();if(w==mangoLastRealTouchWindow&&now-mangoLastRealTouchAt<.025)return;
 NSString *nonce=NSUUID.UUID.UUIDString;NSDictionary *record=@{@"bid":bid,@"at":@(now),@"pid":@(getpid()),@"id":nonce,@"valid":@YES,@"compact":@(MangoCompactActiveScene(w)),@"window":MangoDiagID(w),@"heartbeat":@(now),@"contexts":MangoReturnWindowContexts(w),@"sceneState":@(w.windowScene?w.windowScene.activationState:UISceneActivationStateUnattached)};
 if(!MangoReturnWrite(MangoReturnLiveKey(bid),record)||!MangoReturnWrite(@"focus",record)){MangoDiagEvent(@"小芒返回",@"实际触摸焦点未保存");return;}
 BOOL changed=w!=mangoLastRealTouchWindow||now-mangoLastRealTouchAt>3;
 mangoLastRealTouchWindow=w;mangoLastRealTouchAt=now;mangoReturnFocusID=nonce;mangoLocalFocusRecord=record;mangoLastFocusHeartbeat=now;mangoDormantTouchWindow=nil;mangoDormantTouchRecord=nil;
 if(changed)MangoDiagEvent(@"小芒返回",[NSString stringWithFormat:@"实际触摸焦点 %@ · 窗口 %@ · compact=%d · screen=%@ · scene=%@ · actual=%@ · state=%ld",bid,NSStringFromClass(w.class),MangoCompactActiveScene(w),NSStringFromCGRect(w.screen.coordinateSpace.bounds),NSStringFromCGRect(w.windowScene.coordinateSpace.bounds),NSStringFromCGRect([w convertRect:w.bounds toCoordinateSpace:w.screen.coordinateSpace]),(long)w.windowScene.activationState]);
}
static UIWindow *MangoReturnCompactWindow(void){
 if(MangoDesktopProcess()||!MangoReturnApp(NSBundle.mainBundle.bundleIdentifier))return nil;UIWindow *best=nil;CGFloat area=0;
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){if(![scene isKindOfClass:UIWindowScene.class]||scene.activationState!=UISceneActivationStateForegroundActive)continue;
  for(UIWindow *w in ((UIWindowScene *)scene).windows){if(!MangoCompactActiveScene(w)||w.windowLevel!=UIWindowLevelNormal)continue;
   CGRect nativeScene=w.windowScene.coordinateSpace.bounds,screenSpace=w.screen.coordinateSpace.bounds;
   CGFloat nativeScale=w.screen.nativeScale;CGRect pixels=w.screen.nativeBounds;
   if(nativeScale>0&&pixels.size.width>0&&pixels.size.height>0){
    CGFloat shortSide=MIN(pixels.size.width,pixels.size.height)/nativeScale,longSide=MAX(pixels.size.width,pixels.size.height)/nativeScale;BOOL portrait=screenSpace.size.height>=screenSpace.size.width;
    screenSpace.size.width=MAX(screenSpace.size.width,portrait?shortSide:longSide);screenSpace.size.height=MAX(screenSpace.size.height,portrait?longSide:shortSide);
   }
   if(nativeScene.size.width>=screenSpace.size.width*.90&&nativeScene.size.height>=screenSpace.size.height*.90)continue;
   CGRect screen=w.screen.coordinateSpace.bounds,actual=CGRectIntersection([w convertRect:w.bounds toCoordinateSpace:w.screen.coordinateSpace],screen);CGFloat a=actual.size.width*actual.size.height;
   if(a<screen.size.width*screen.size.height*.16||actual.size.width<120||actual.size.height<120)continue;if(a>area){area=a;best=w;}
  }
 }return best;
}
static void MangoReturnPublishCompact(void){
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;if(!MangoReturnApp(bid)||MangoDesktopProcess())return;
 UIWindow *w=MangoReturnCompactWindow();static BOOL published=NO;static __weak UIWindow *lastWindow;static CFTimeInterval since=0;
 if(w){if(w!=lastWindow||!published){since=CACurrentMediaTime();lastWindow=w;}MangoReturnWrite([@"compact." stringByAppendingString:bid],@{@"bid":bid,@"pid":@(getpid()),@"at":@(CACurrentMediaTime()),@"since":@(since),@"window":MangoDiagID(w),@"valid":@YES});published=YES;}
 else if(published){MangoReturnWrite([@"compact." stringByAppendingString:bid],@{@"bid":bid,@"valid":@NO});published=NO;lastWindow=nil;}
}
static NSArray<NSDictionary *> *MangoReturnCompactCandidates(void){
 static NSArray *cached;static CFTimeInterval checked=0;CFTimeInterval now=CACurrentMediaTime();if(cached&&now-checked<.08)return cached;
 NSString *p=MangoReturnRecordPath(@"focus");MangoApplyStoreAccess();NSArray *files=[NSFileManager.defaultManager contentsOfDirectoryAtPath:p.stringByDeletingLastPathComponent error:nil];
 NSMutableArray *valid=[NSMutableArray new];for(NSString *file in files){if(![file hasPrefix:@"compact."]||![file hasSuffix:@".plist"])continue;
  NSDictionary *rec=MangoReturnRead([file stringByDeletingPathExtension]);double age=now-[rec[@"at"] doubleValue];NSString *bid=rec[@"bid"];
  if(![rec[@"valid"] boolValue]||age<0||age>1.5||!MangoReturnApp(bid)||[rec[@"pid"] intValue]<=0||![rec[@"window"] length])continue;
  NSDictionary *presence=MangoReturnRead([@"process." stringByAppendingString:bid]);double presenceAge=now-[presence[@"at"] doubleValue];
  if(![presence[@"pid"] isEqual:rec[@"pid"]]||!presence[@"state"]||presenceAge<0||presenceAge>5||[presence[@"state"] integerValue]==UIApplicationStateBackground)continue;
  [valid addObject:rec];
 }cached=[valid copy];checked=now;return cached;
}
static NSDictionary *MangoReturnCompactForBid(NSString *bid){for(NSDictionary *rec in MangoReturnCompactCandidates())if([rec[@"bid"] isEqual:bid])return rec;return nil;}
static BOOL MangoReturnObserveEvent(UIEvent *event){
 if(event.type!=UIEventTypeTouches)return NO;
 for(UITouch *t in event.allTouches)if(t.phase==UITouchPhaseBegan&&t.window){
  if(!MangoReturnWindow(t.window))return NO;
  MangoPublishSplitFocus(t.window,YES);return YES;
 }
 return NO;
}
static NSUInteger mangoExpandedHostCount=0;
static NSSet<NSString *> *mangoExpandedHostBids;
static NSSet<NSString *> *mangoBridgeHostBids;
static NSSet<NSString *> *mangoBridgeCollapsedBids;
static NSSet<NSString *> *mangoAmbiguousHostBids;
static NSUInteger mangoAnonymousHostCount=0;
static CFTimeInterval mangoLastDesktopInteraction=0;
static NSString *mangoHostProbeSummary;
static NSSet<NSString *> *mangoStructuralHostBids;
static NSString *mangoAnonymousSessionKey;
static NSSet<NSNumber *> *mangoAnonymousContexts;
static NSSet<NSNumber *> *mangoAnonymousBoundContexts;
static NSString *mangoAnonymousWindowID;
static CFTimeInterval mangoAnonymousSeenAt=0;
static CFTimeInterval mangoAnonymousLastValidAt=0;
static BOOL mangoUnresolvedRemoteHost=NO;
static BOOL MangoUIExternalSplitPresent(void){return mangoExpandedHostCount>0||mangoUnresolvedRemoteHost;}
static CFTimeInterval mangoLastRemotePresence=0;
static NSString *mangoReturnSystemFront;
static CFTimeInterval mangoReturnFrontChangedAt;
static CFTimeInterval mangoAnonymousSessionSince;
static NSString *mangoAnonymousSessionBid;
static int mangoAnonymousSessionPID=0;
static NSDictionary *mangoSuspendedStructural;
static CFTimeInterval mangoSuspendedAt=0;
static NSString *mangoAnonymousBoundWindow;
static BOOL mangoForceHostScan=NO;
static NSDictionary<NSString *,NSString *> *mangoKnownHostSessions;
static NSMutableDictionary<NSString *,NSNumber *> *mangoKnownHostSince;
static NSDictionary *mangoSelectedSplitFocus;
static NSString *mangoSelectedSplitSession;
static BOOL mangoSelectedSplit=NO;
static NSString *mangoLastTargetReject;
static NSHashTable<UIWindow *> *mangoObservedHostWindows;
// Only called from positive visibility notifications or live touch delivery.
// Never call this from a UIWindow setter/dealloc path: objc_storeWeak on a
// deallocating object is fatal, not an Objective-C exception.
static void MangoObserveLiveHostWindow(UIWindow *w){
 if(!NSThread.isMainThread||!MangoDesktopProcess()||!MangoReturnWindow(w))return;
 if(!mangoObservedHostWindows)mangoObservedHostWindows=[NSHashTable weakObjectsHashTable];
 if(![mangoObservedHostWindows containsObject:w])[mangoObservedHostWindows addObject:w];
}
static BOOL MangoHostSemanticName(NSString *name){
 NSString *n=name.lowercaseString;
 if([n containsString:@"switcher"]||[n containsString:@"snapshot"]||[n containsString:@"keyboard"]||[n containsString:@"mango"])return NO;
 for(NSString *key in @[@"floating",@"split",@"multitask",@"apphost",@"scenehost",@"remotehost",@"remoteview",@"contexthost"])if([n containsString:key])return YES;
 return NO;
}
static BOOL MangoVisibleSplitHostView(UIView *view){
 UIWindow *w=view.window;
 if([view isKindOfClass:UIWindow.class])w=(UIWindow *)view;
 if(!view||!MangoReturnWindow(w))return NO;
 if(w.windowScene&&(w.windowScene.activationState==UISceneActivationStateBackground||w.windowScene.activationState==UISceneActivationStateUnattached))return NO;
 if(!w.windowScene&&w.rootViewController.viewIfLoaded.window!=w)return NO;
 CGRect local=[view convertRect:view.bounds toView:w];
 for(UIView *a=view;a;a=a.superview){
  if(a.hidden||a.alpha<.05||!a.userInteractionEnabled)return NO;
  if(a.clipsToBounds)local=CGRectIntersection(local,[a convertRect:a.bounds toView:w]);
  if(a==w)break;
 }
 CGRect screen=w.screen.coordinateSpace.bounds;
 CGRect visible=CGRectIntersection([w convertRect:local toCoordinateSpace:w.screen.coordinateSpace],screen);
 if(CGRectIsNull(visible)||CGRectIsEmpty(visible))return NO;
 return visible.size.width>=120&&visible.size.height>=160&&visible.size.width*visible.size.height>=screen.size.width*screen.size.height*.12;
}
static NSArray<UIWindow *> *MangoHostWindows(void){
 NSMutableOrderedSet<UIWindow *> *windows=[NSMutableOrderedSet orderedSet];
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)
  if([scene isKindOfClass:UIWindowScene.class])[windows addObjectsFromArray:((UIWindowScene *)scene).windows];
 for(UIWindow *w in mangoObservedHostWindows.allObjects)if(w)[windows addObject:w];
 return windows.array;
}
static NSString *MangoHostedIdentifier(id obj){
 if(!obj)return nil;
 @try{for(NSString *name in @[@"applicationBundleIdentifier",@"bundleIdentifier",@"displayIdentifier"]){SEL sel=NSSelectorFromString(name);NSMethodSignature *sig=[obj methodSignatureForSelector:sel];if(![obj respondsToSelector:sel]||sig.numberOfArguments!=2||sig.methodReturnType[0]!='@')continue;id value=((id(*)(id,SEL))objc_msgSend)(obj,sel);if([value isKindOfClass:NSString.class]&&[value containsString:@"."]&&MangoReturnApp(value))return value;}}@catch(NSException *e){}
 return nil;
}
static NSString *MangoExplicitHostBid(UIWindow *window){
 NSMutableSet<NSString *> *bids=[NSMutableSet new];NSString *direct=MangoHostedIdentifier(window);if(direct)[bids addObject:direct];
 NSMutableArray<UIViewController *> *queue=[NSMutableArray new];if(window.rootViewController)[queue addObject:window.rootViewController];NSUInteger limit=0;
 while(queue.count&&limit++<24){UIViewController *vc=queue.firstObject;[queue removeObjectAtIndex:0];if(!vc.isViewLoaded||!vc.view.window||vc.view.hidden||vc.view.alpha<.05)continue;NSString *bid=MangoHostedIdentifier(vc);if(bid)[bids addObject:bid];[queue addObjectsFromArray:vc.childViewControllers];}
 return !queue.count&&bids.count==1?bids.anyObject:nil;
}
static id MangoHostObject(id obj,NSString *name){
 if(!obj)return nil;
 @try{SEL sel=NSSelectorFromString(name);if(![obj respondsToSelector:sel])return nil;
  NSMethodSignature *sig=[obj methodSignatureForSelector:sel];if(!sig||sig.numberOfArguments!=2||sig.methodReturnType[0]!='@')return nil;
  return ((id(*)(id,SEL))objc_msgSend)(obj,sel);
 }@catch(NSException *e){return nil;}
}
static NSString *MangoHostBoundIdentifier(id obj){
 NSString *bid=MangoHostedIdentifier(obj);if(bid)return bid;
 for(NSString *key in @[@"hostedApplication",@"application",@"hostedScene",@"scene"]){
  id bound=MangoHostObject(obj,key);
  if(!bound||bound==obj||[bound isKindOfClass:UIWindowScene.class])continue;
  bid=MangoHostedIdentifier(bound);if(bid)return bid;
  id app=MangoHostObject(bound,@"application");if(app&&app!=bound){bid=MangoHostedIdentifier(app);if(bid)return bid;}
 }
 return nil;
}
static BOOL MangoHostThirdPartyClass(Class cls){
 const char *image=cls?class_getImageName(cls):NULL;
 if(!image)return NO;NSString *path=[NSString stringWithUTF8String:image];
 return [path containsString:@"/DynamicLibraries/"]||[path containsString:@"/TweakInject/"]||[path containsString:@"/ElleKit/"];
}
static unsigned long long MangoHostRemoteContext(CALayer *layer){
 NSString *name=NSStringFromClass(layer.class).lowercaseString;
 if(![name containsString:@"layerhost"]&&![name containsString:@"remotecontext"]&&![name containsString:@"contextlayer"])return NO;
 @try{
  for(NSString *key in @[@"contextId",@"contextID"]){
   SEL sel=NSSelectorFromString(key);if(![layer respondsToSelector:sel])continue;
   NSMethodSignature *sig=[layer methodSignatureForSelector:sel];if(!sig||sig.numberOfArguments!=2)continue;
   const char *type=sig.methodReturnType;if(!type||!type[0]||type[1])continue;
   if(type[0]=='I'){unsigned int value=((unsigned int(*)(id,SEL))objc_msgSend)(layer,sel);if(value)return value;}
   if(type[0]=='Q'){unsigned long long value=((unsigned long long(*)(id,SEL))objc_msgSend)(layer,sel);if(value)return value;}
   if(type[0]=='i'){int value=((int(*)(id,SEL))objc_msgSend)(layer,sel);if(value>0)return (unsigned long long)value;}
  }
 }@catch(NSException *e){}
 return NO;
}
static BOOL MangoHostLargeRect(CGRect rect,UIWindow *w){
 CGRect screen=w.screen.coordinateSpace.bounds;
 CGRect visible=CGRectIntersection([w convertRect:rect toCoordinateSpace:w.screen.coordinateSpace],screen);
 return !CGRectIsNull(visible)&&!CGRectIsEmpty(visible)&&visible.size.width>=120&&visible.size.height>=160&&visible.size.width*visible.size.height>=screen.size.width*screen.size.height*.12;
}
static BOOL MangoHostVisualView(UIView *view,UIWindow *w){
 if(!view||view.window!=w)return NO;
 CGRect local=[view convertRect:view.bounds toView:w];
 for(UIView *a=view;a;a=a.superview){if(a.hidden||a.alpha<.05)return NO;if(a.clipsToBounds)local=CGRectIntersection(local,[a convertRect:a.bounds toView:w]);if(a==w)break;}
 return MangoHostLargeRect(local,w);
}
static BOOL MangoHostVisualLayer(CALayer *layer,UIWindow *w,CGRect *visibleOut){
 CALayer *display=layer.presentationLayer,*root=w.layer.presentationLayer;
 if(display&&root){
  BOOL attached=NO;for(CALayer *p=display;p;p=p.superlayer)if(p==root){attached=YES;break;}
  if(attached){CGRect shown=[display convertRect:display.bounds toLayer:root];for(CALayer *p=display;p;p=p.superlayer){if(p.hidden||p.opacity<.05)return NO;if(p.masksToBounds)shown=CGRectIntersection(shown,[p convertRect:p.bounds toLayer:root]);if(p==root){if(!MangoHostLargeRect(shown,w))return NO;break;}}}
 }
 CGRect local=[layer convertRect:layer.bounds toLayer:w.layer];
 for(CALayer *p=layer;p;p=p.superlayer){if(p.hidden||p.opacity<.05)return NO;if(p.masksToBounds)local=CGRectIntersection(local,[p convertRect:p.bounds toLayer:w.layer]);if(p==w.layer){if(!MangoHostLargeRect(local,w))return NO;CGRect clipped=CGRectIntersection(local,w.bounds);if(CGRectIsNull(clipped)||CGRectIsEmpty(clipped))return NO;if(visibleOut)*visibleOut=clipped;return [w hitTest:CGPointMake(CGRectGetMidX(clipped),CGRectGetMidY(clipped)) withEvent:nil]!=nil;}}
 return NO;
}
static BOOL MangoHostRectsOverlap(CGRect a,CGRect b){
 CGRect overlap=CGRectIntersection(a,b);if(CGRectIsNull(overlap)||CGRectIsEmpty(overlap))return NO;
 CGFloat area=MIN(a.size.width*a.size.height,b.size.width*b.size.height);
 return area>0&&overlap.size.width*overlap.size.height>=area*.72;
}
static NSDictionary *MangoProbeHostedWindow(UIWindow *w){
 // Only inspect actual attached, visible third-party or host-shaped windows.
 NSString *name=NSStringFromClass(w.class),*root=NSStringFromClass(w.rootViewController.class);
 BOOL observed=[name isEqual:@"p9jd8JD9KkXGK8hd"]&&[root isEqual:@"p9jd8JD9KKXGK8hd"];
 BOOL custom=observed||MangoHostThirdPartyClass(w.class)||MangoHostThirdPartyClass(w.rootViewController.class)||MangoHostSemanticName(name)||MangoHostSemanticName(root);
 if(!custom)return nil;
 if(!MangoVisibleSplitHostView(w)){return @{@"confirmed":@NO,@"bid":@"",@"remote":@0,@"detail":[NSString stringWithFormat:@"%@/%@ · 未通过展开可见性 · frame=%@ · level=%.0f · hidden=%d · alpha=%.2f · scene=%ld",name,root,NSStringFromCGRect(w.frame),w.windowLevel,w.hidden,w.alpha,(long)(w.windowScene?w.windowScene.activationState:-1)]};}
 NSMutableSet<NSString *> *ids=[NSMutableSet new],*carriers=[NSMutableSet new];
 NSString *direct=MangoHostBoundIdentifier(w),*controller=MangoHostBoundIdentifier(w.rootViewController);
 if(direct)[ids addObject:direct];if(controller)[ids addObject:controller];
 NSMutableArray<UIView *> *views=[NSMutableArray arrayWithArray:w.subviews];NSUInteger scanned=0;
 while(views.count&&scanned++<550){
  UIView *v=views.lastObject;[views removeLastObject];if(v.hidden||v.alpha<.05||v.window!=w)continue;
  NSString *vn=NSStringFromClass(v.class).lowercaseString;
  if(MangoHostVisualView(v,w)&&(MangoHostSemanticName(vn)||[vn containsString:@"fbsscene"]||[vn containsString:@"hostedscene"])){
   NSString *bid=MangoHostBoundIdentifier(v);if(bid)[ids addObject:bid];
   if([vn containsString:@"scenehost"]||[vn containsString:@"contexthost"]||[vn containsString:@"hostedscene"]||[vn containsString:@"remoteview"])[carriers addObject:NSStringFromClass(v.class)];
  }
  [views addObjectsFromArray:v.subviews];
 }
 NSMutableArray<CALayer *> *layers=[NSMutableArray arrayWithObject:w.layer];NSUInteger layerCount=0,remoteCount=0;
 NSMutableSet<NSNumber *> *contexts=[NSMutableSet new];NSMutableArray<NSValue *> *remoteRects=[NSMutableArray new];
 while(layers.count&&layerCount++<900){
  CALayer *layer=layers.lastObject;[layers removeLastObject];if(layer.hidden||layer.opacity<.05)continue;
  unsigned long long remote=MangoHostRemoteContext(layer);CGRect rect=CGRectZero;if(remote&&MangoHostVisualLayer(layer,w,&rect)){remoteCount++;[contexts addObject:@(remote)];[remoteRects addObject:[NSValue valueWithCGRect:rect]];[carriers addObject:NSStringFromClass(layer.class)];}
  [layers addObjectsFromArray:layer.sublayers?:@[]];
 }
 BOOL complete=!views.count&&!layers.count;
 // Multiple remote layers can describe the same visible app surface.
 // Require a single common dominant region or identical context; disjoint or
 // conflicting surfaces remain unresolved and must suppress full-screen routing.
 CGRect dominant=CGRectZero;CGFloat largest=0;
 for(NSValue *value in remoteRects){CGRect rect=value.CGRectValue;CGFloat area=rect.size.width*rect.size.height;if(area>largest){largest=area;dominant=rect;}}
 BOOL oneRegion=remoteCount>0;
 for(NSValue *value in remoteRects)if(!MangoHostRectsOverlap(dominant,value.CGRectValue)){oneRegion=NO;break;}
 BOOL confirmed=complete&&remoteCount>0&&contexts.count>0&&(contexts.count==1||oneRegion)&&ids.count<=1;
 NSString *bid=confirmed&&ids.count==1?ids.anyObject:nil;
 NSArray<NSNumber *> *ordered=[[contexts allObjects] sortedArrayUsingSelector:@selector(compare:)];
 NSMutableArray<NSString *> *contextStrings=[NSMutableArray new];for(NSNumber *number in ordered)[contextStrings addObject:number.stringValue];
 NSString *wid=MangoDiagID(w);
 CGRect screenRect=[w convertRect:w.bounds toCoordinateSpace:w.screen.coordinateSpace];
 return @{@"confirmed":@(confirmed),@"bid":bid?:@"",@"remote":@(remoteCount),@"ids":@(ids.count),@"complete":@(complete),@"contexts":ordered,@"window":wid,@"oneRegion":@(oneRegion),@"session":confirmed?[NSString stringWithFormat:@"%@:%@",wid,[contextStrings componentsJoinedByString:@","]]:@"",
  @"detail":[NSString stringWithFormat:@"%@/%@ · frame=%@ · level=%.0f · remote=%lu · contexts=%@ · 同区=%d · identity=%@ · complete=%d · carriers=%@",name,root,NSStringFromCGRect(screenRect),w.windowLevel,(unsigned long)remoteCount,[contextStrings componentsJoinedByString:@","],oneRegion,bid?:@"未知",complete,[[carriers allObjects] componentsJoinedByString:@","]]};
}
static BOOL MangoExternalSplitVisible(void){
 if(!MangoDesktopProcess())return NO;
 static CFTimeInterval scannedAt=0;static BOOL cachedVisible=NO;
 CFTimeInterval now=CACurrentMediaTime();
 if(!mangoForceHostScan&&scannedAt>0&&now-scannedAt<.40)return cachedVisible;
 scannedAt=now;
 NSMutableSet<NSString *> *bids=[NSMutableSet new],*bridgeBids=[NSMutableSet new],*structuralBids=[NSMutableSet new];
 NSMutableArray<NSString *> *probes=[NSMutableArray new];
 NSMutableArray<NSString *> *anonymousKeys=[NSMutableArray new];NSMutableDictionary<NSString *,NSString *> *knownKeys=[NSMutableDictionary new];
 NSMutableSet<NSString *> *sessions=[NSMutableSet new],*reported=[NSMutableSet new],*ambiguous=[NSMutableSet new];
 NSMutableArray<NSString *> *inventory=[NSMutableArray new],*details=[NSMutableArray new];
 NSUInteger anonymous=0;BOOL unresolved=NO;
 NSDictionary *anonymousProbe=nil;
 // V1 provider responds synchronously, so there is no persistent stale host record.
 NSMutableArray<NSDictionary *> *records=[NSMutableArray new];
 @try{[[NSNotificationCenter defaultCenter] postNotificationName:MANGO_SPLIT_BRIDGE_QUERY
   object:records userInfo:@{@"api":@(MANGO_SPLIT_BRIDGE_API)}];}
 @catch(NSException *e){[records removeAllObjects];MangoDiagEvent(@"分屏诊断",@"桥接提供者异常 · 本次记录丢弃");}
 NSUInteger received=0;
 for(id raw in [records copy]){
  if(++received>64)break;if(![raw isKindOfClass:NSDictionary.class])continue;
  NSDictionary *record=raw;id bid=record[@"bid"],session=record[@"session"],view=record[@"view"];
  if(![record[@"api"] isKindOfClass:NSNumber.class]||[record[@"api"] integerValue]!=MANGO_SPLIT_BRIDGE_API||
     ![record[@"expanded"] isKindOfClass:NSNumber.class]||
     ![bid isKindOfClass:NSString.class]||!MangoReturnApp(bid)||
     ![session isKindOfClass:NSString.class]||![session length]||
     ![view isKindOfClass:UIView.class]||[sessions containsObject:session])continue;
  [sessions addObject:session];[reported addObject:bid];
  if(![record[@"expanded"] boolValue]||!MangoVisibleSplitHostView(view))continue;
  if([bridgeBids containsObject:bid])[ambiguous addObject:bid];
  [bids addObject:bid];[bridgeBids addObject:bid];knownKeys[bid]=[NSString stringWithFormat:@"bridge:%@",session];
  [details addObject:[NSString stringWithFormat:@"桥接宿主 · %@ · %@",bid,NSStringFromClass([view class])]];
 }
 // Discover live host windows and embedded host views without depending on one class.
 for(UIWindow *w in MangoHostWindows()){
  if(!MangoReturnWindow(w))continue;
  NSString *name=NSStringFromClass(w.class),*controller=NSStringFromClass(w.rootViewController.class);
  if(inventory.count<24)[inventory addObject:[NSString stringWithFormat:@"%@/%@",name,controller]];
  BOOL named=MangoHostSemanticName(name)||MangoHostSemanticName(controller);
  BOOL legacy=[name isEqual:@"XMFloatingWindow"];
  NSString *explicitBid=named?MangoExplicitHostBid(w):nil;
  if(named&&MangoVisibleSplitHostView(w)&&(explicitBid.length||legacy)){
   if(explicitBid.length){if(![reported containsObject:explicitBid]){if(knownKeys[explicitBid])[ambiguous addObject:explicitBid];[bids addObject:explicitBid];knownKeys[explicitBid]=[NSString stringWithFormat:@"window:%@",MangoDiagID(w)];}}else{anonymous++;[anonymousKeys addObject:[NSString stringWithFormat:@"legacy:%@",MangoDiagID(w)]];}
   [details addObject:[NSString stringWithFormat:@"窗口宿主 · %@ · %@",name,explicitBid?:@"身份未知"]];
   continue;
  }
  NSDictionary *probe=MangoProbeHostedWindow(w);
  if(probe){
   [probes addObject:probe[@"detail"]];
   if([probe[@"confirmed"] boolValue]){
    NSString *pb=probe[@"bid"],*key=probe[@"session"];
    if(pb.length){if(![reported containsObject:pb]){if(knownKeys[pb])[ambiguous addObject:pb];[bids addObject:pb];[structuralBids addObject:pb];knownKeys[pb]=key;}}
    else{anonymous++;[anonymousKeys addObject:key];anonymousProbe=probe;}
    [details addObject:[@"结构宿主 · " stringByAppendingString:probe[@"detail"]]];continue;
   }
   if([probe[@"remote"] unsignedIntegerValue]>0||(probe[@"complete"]&&![probe[@"complete"] boolValue]&&[probe[@"window"] isEqual:mangoAnonymousWindowID])){unresolved=YES;[details addObject:[@"未确认远程承载 · 禁止底层返回 · " stringByAppendingString:probe[@"detail"]]];continue;}
  }
  // Some third-party hosts live inside a full-screen SpringBoard window.
  NSMutableArray<UIView *> *q=[NSMutableArray arrayWithArray:w.subviews];NSUInteger scanned=0;
  NSMutableSet<NSString *> *local=[NSMutableSet new];
  while(q.count&&scanned++<350){
   UIView *v=q.lastObject;[q removeLastObject];if(v.hidden||v.alpha<.05||!v.window)continue;
   if(MangoHostSemanticName(NSStringFromClass(v.class))&&MangoVisibleSplitHostView(v)){
    NSString *bid=MangoHostedIdentifier(v);
    if(bid.length&&![reported containsObject:bid])[local addObject:bid];
   }
   [q addObjectsFromArray:v.subviews];
  }
  if(!q.count){[bids unionSet:local];for(NSString *bid in local){if(knownKeys[bid])[ambiguous addObject:bid];knownKeys[bid]=[NSString stringWithFormat:@"embedded:%@:%@",MangoDiagID(w),bid];[details addObject:[NSString stringWithFormat:@"嵌入宿主 · %@ · %@",name,bid]];}}
 }
 [bids minusSet:ambiguous];[bridgeBids minusSet:ambiguous];[structuralBids minusSet:ambiguous];
 for(NSString *bid in ambiguous)[knownKeys removeObjectForKey:bid];
 if(!mangoKnownHostSince)mangoKnownHostSince=[NSMutableDictionary new];
 for(NSString *bid in mangoKnownHostSince.allKeys)if(!knownKeys[bid])[mangoKnownHostSince removeObjectForKey:bid];
 for(NSString *bid in knownKeys)if(![knownKeys[bid] isEqual:mangoKnownHostSessions[bid]])mangoKnownHostSince[bid]=@(now);
 mangoKnownHostSessions=[knownKeys copy];
 NSString *nextKey=anonymous==1&&anonymousKeys.count==1&&[anonymousKeys.firstObject length]&&!unresolved?anonymousKeys.firstObject:nil;
 NSSet<NSNumber *> *nextContexts=anonymousProbe?[NSSet setWithArray:anonymousProbe[@"contexts"]?:@[]]:nil;
 NSString *nextWindow=anonymousProbe[@"window"];
 BOOL sameRemote=nextKey&&mangoAnonymousSessionKey&&nextContexts.count&&mangoAnonymousContexts.count&&
  [nextContexts intersectsSet:mangoAnonymousContexts]&&(!mangoAnonymousBoundContexts.count||[nextContexts intersectsSet:mangoAnonymousBoundContexts])&&([nextWindow isEqual:mangoAnonymousWindowID]||(mangoReturnFrontChangedAt>0&&now-mangoReturnFrontChangedAt<1.2&&now-mangoAnonymousSeenAt<1.2));
 BOOL sceneTransition=mangoReturnFrontChangedAt>0&&now-mangoReturnFrontChangedAt<1.2;
 BOOL holdMissing=!nextKey&&mangoAnonymousSessionKey&&mangoAnonymousContexts.count&&now-mangoAnonymousSeenAt<(sceneTransition?1.2:.55);
 if(nextKey){
  if(!sameRemote&&![mangoAnonymousSessionKey isEqual:nextKey]){
   mangoAnonymousSessionKey=[nextKey copy];mangoAnonymousSessionSince=now;mangoAnonymousSessionBid=nil;mangoAnonymousSessionPID=0;mangoAnonymousLastValidAt=0;mangoAnonymousBoundContexts=nil;
   MangoDiagEvent(@"分屏会话",@"新承载会话 · 等待真实交互关联");
  }else if(sameRemote&&![nextContexts isEqualToSet:mangoAnonymousContexts]){
   MangoDiagEvent(@"分屏会话",@"承载图层数量变化 · 保持同一已验证上下文会话");
  }
  mangoAnonymousContexts=[nextContexts copy];mangoAnonymousWindowID=[nextWindow copy];mangoAnonymousSeenAt=now;
 }else if(!holdMissing&&mangoAnonymousSessionKey){
  if(!unresolved&&!anonymous&&!bids.count&&!ambiguous.count&&mangoAnonymousSessionBid.length&&mangoAnonymousBoundContexts.count&&mangoAnonymousWindowID.length){
   NSDictionary *live=MangoReturnRead(MangoReturnLiveKey(mangoAnonymousSessionBid));
   NSString *focusWindow=([live[@"pid"] intValue]==mangoAnonymousSessionPID&&[live[@"window"] length])?live[@"window"]:mangoAnonymousBoundWindow;
   if(focusWindow.length){
    mangoSuspendedStructural=@{@"bid":mangoAnonymousSessionBid,@"pid":@(mangoAnonymousSessionPID),@"contexts":mangoAnonymousContexts,@"window":mangoAnonymousWindowID,@"focusWindow":focusWindow};mangoSuspendedAt=now;
    MangoDiagEvent(@"分屏会话",@"收纳或承载消失 · 保留休眠身份，解除返回权限");
   }
  }
  mangoAnonymousSessionKey=nil;mangoAnonymousContexts=nil;mangoAnonymousBoundContexts=nil;mangoAnonymousWindowID=nil;mangoAnonymousSessionBid=nil;mangoAnonymousSessionPID=0;mangoAnonymousLastValidAt=0;
  MangoDiagEvent(@"分屏会话",@"远程承载已失效 · 清除分屏绑定");
 }
 if(anonymous||bids.count||ambiguous.count||unresolved)mangoLastRemotePresence=now;
 // Presence is distinct from routability. During a real front transition, a short
 // missing sample can block an unsafe fallback but cannot authorize a return.
 mangoUnresolvedRemoteHost=unresolved||holdMissing||(sceneTransition&&mangoLastRemotePresence>0&&now-mangoLastRemotePresence<.7&&!anonymous&&!bids.count&&!ambiguous.count);
 NSMutableSet<NSString *> *collapsed=[reported mutableCopy];[collapsed minusSet:bridgeBids];mangoBridgeCollapsedBids=[collapsed copy];
 mangoExpandedHostBids=[bids copy];mangoBridgeHostBids=[bridgeBids copy];mangoAmbiguousHostBids=[ambiguous copy];mangoAnonymousHostCount=anonymous;mangoStructuralHostBids=[structuralBids copy];
 mangoHostProbeSummary=probes.count?[[probes sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@"; "]:@"没有可检查的第三方宿主";
 mangoExpandedHostCount=anonymous+bids.count+ambiguous.count;cachedVisible=mangoExpandedHostCount>0||mangoUnresolvedRemoteHost;
 static NSString *lastDetails=nil;
 NSString *message=[NSString stringWithFormat:@"展开宿主=%lu · 接口=%lu · 歧义=%lu · %@ · 窗口清单：%@",(unsigned long)mangoExpandedHostCount,(unsigned long)bridgeBids.count,(unsigned long)ambiguous.count,[[details sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@"; "],[[inventory sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@"; "]];
 message=[message stringByAppendingFormat:@" · 未确认承载=%d · 结构探测：%@",mangoUnresolvedRemoteHost,mangoHostProbeSummary];
 static CFTimeInterval lastInventoryLog=0;
 if(![lastDetails isEqual:message]&&now-lastInventoryLog>=2){lastDetails=[message copy];lastInventoryLog=now;MangoDiagEvent(@"分屏诊断",message);}
 return cachedVisible;
}
static void MangoReturnTrackFront(NSString *front){
 if(![mangoReturnSystemFront isEqual:front]){
  if(mangoReturnSystemFront.length)mangoReturnFrontChangedAt=CACurrentMediaTime();
  mangoReturnSystemFront=[front copy];
 }
}
static NSDictionary *MangoFreshSplitFocus(NSString *bid,CFTimeInterval since,BOOL allowInactive){
 if(!MangoReturnApp(bid))return nil;
 NSDictionary *live=MangoReturnRead(MangoReturnLiveKey(bid));
 CFTimeInterval now=CACurrentMediaTime(),age=now-[live[@"heartbeat"] doubleValue],touchAt=[live[@"at"] doubleValue];
 NSInteger state=[live[@"sceneState"] integerValue];
 if(![live[@"bid"] isEqual:bid]||![live[@"valid"] boolValue]||![live[@"id"] length]||[live[@"pid"] intValue]<=0||
    !live[@"heartbeat"]||age<0||age>=1.5||touchAt<since||touchAt>now||
    !live[@"sceneState"]||(state!=UISceneActivationStateForegroundActive&&!(allowInactive&&state==UISceneActivationStateForegroundInactive)))return nil;
 return live;
}
static BOOL MangoSplitContextMatches(NSDictionary *live,NSSet<NSNumber *> *remote){
 NSArray *ids=live[@"contexts"];return [ids isKindOfClass:NSArray.class]&&ids.count&&remote.count&&[[NSSet setWithArray:ids] intersectsSet:remote];
}
static NSArray<NSDictionary *> *MangoSplitContextOwners(NSSet<NSNumber *> *remote,NSString *front){
 if(!remote.count)return @[];
 NSString *path=MangoReturnRecordPath(@"focus");MangoApplyStoreAccess();
 NSArray *files=[NSFileManager.defaultManager contentsOfDirectoryAtPath:path.stringByDeletingLastPathComponent error:nil];
 NSMutableArray *matches=[NSMutableArray new];NSUInteger scanned=0;
 for(NSString *file in files){
  if(![file hasPrefix:@"live."]||![file hasSuffix:@".plist"])continue;if(++scanned>256)return @[];
  NSString *bid=[[file stringByDeletingPathExtension] substringFromIndex:5];if(!MangoReturnApp(bid)||[bid isEqual:front]||[mangoBridgeCollapsedBids containsObject:bid])continue;
  NSDictionary *live=MangoFreshSplitFocus(bid,0,YES);if(!live||!MangoSplitContextMatches(live,remote))continue;
  NSDictionary *presence=MangoReturnRead([@"process." stringByAppendingString:bid]);double age=CACurrentMediaTime()-[presence[@"at"] doubleValue];
  if([presence[@"pid"] isEqual:live[@"pid"]]&&age>=0&&age<5&&[presence[@"state"] integerValue]!=UIApplicationStateBackground)[matches addObject:live];
 }
 return matches;
}
static NSString *MangoGlobalBackTarget(void){
 NSString *front=MangoCareFront();mangoLastTargetReject=nil;MangoReturnTrackFront(front);
 mangoSelectedSplit=NO;mangoSelectedSplitFocus=nil;mangoSelectedSplitSession=nil;
 if([front isEqual:@"locked"]||MangoSwitcherVisible()){mangoLastTargetReject=@"锁屏或多任务保护";mangoSuspendedStructural=nil;mangoSuspendedAt=0;mangoAnonymousSessionBid=nil;mangoAnonymousSessionPID=0;mangoAnonymousLastValidAt=0;mangoAnonymousBoundContexts=nil;return nil;}
 BOOL external=MangoExternalSplitVisible();
 NSArray *compact=MangoReturnCompactCandidates();
 if(mangoSuspendedStructural&&CACurrentMediaTime()-mangoSuspendedAt>=1800){mangoSuspendedStructural=nil;mangoSuspendedAt=0;}
 if(mangoBridgeCollapsedBids.count||(!external&&mangoSuspendedStructural[@"bid"])){
  NSMutableArray *filtered=[NSMutableArray new];
  for(NSDictionary *rec in compact)if(![mangoBridgeCollapsedBids containsObject:rec[@"bid"]]&&(external||![rec[@"bid"] isEqual:mangoSuspendedStructural[@"bid"]]))[filtered addObject:rec];
  compact=[filtered copy];
 }
 NSDictionary *touch=MangoReturnRead(@"focus");NSString *bid=touch[@"bid"];
 CFTimeInterval now=CACurrentMediaTime(),at=[touch[@"at"] doubleValue];
 NSMutableArray<NSDictionary *> *candidates=[NSMutableArray new];
 // Known live hosts are eligible independently of the full-screen foreground.
 for(NSString *hostBid in mangoExpandedHostBids){
  if([mangoAmbiguousHostBids containsObject:hostBid])continue;
  NSDictionary *live=MangoFreshSplitFocus(hostBid,0,YES);
  if(live&&mangoKnownHostSessions[hostBid])[candidates addObject:@{@"bid":hostBid,@"focus":live,@"session":mangoKnownHostSessions[hostBid],@"at":live[@"at"]}];
 }
 // A single anonymous CALayerHost may bind only from a fresh touch in an app
 // different from the full-screen foreground, after this host session appeared.
 if(external&&!mangoUnresolvedRemoteHost&&mangoExpandedHostCount==1&&mangoAnonymousHostCount==1&&mangoAnonymousSessionKey){
  BOOL structural=![mangoAnonymousSessionKey hasPrefix:@"legacy:"];
  NSArray *owners=structural?MangoSplitContextOwners(mangoAnonymousContexts,front):@[];
  if(owners.count==1){
   NSDictionary *owner=owners.firstObject;NSString *ownerBid=owner[@"bid"];
   if(![mangoAnonymousSessionBid isEqual:ownerBid]||mangoAnonymousSessionPID!=[owner[@"pid"] intValue]){
    mangoAnonymousSessionBid=[ownerBid copy];mangoAnonymousSessionPID=[owner[@"pid"] intValue];mangoAnonymousSessionSince=[owner[@"at"] doubleValue];mangoAnonymousLastValidAt=now;mangoAnonymousBoundContexts=[mangoAnonymousContexts copy];mangoAnonymousBoundWindow=[owner[@"window"] copy];mangoSuspendedStructural=nil;mangoSuspendedAt=0;
    MangoDiagEvent(@"分屏会话",[NSString stringWithFormat:@"实际展开CAContext归属确认 · %@ · 继承原页面",ownerBid]);
   }
  }else if(owners.count>1){mangoLastTargetReject=@"多个应用声称同一展开CAContext · 禁止猜测";return nil;}
  if(structural&&!mangoAnonymousSessionBid&&mangoSuspendedStructural){
   NSString *savedBid=mangoSuspendedStructural[@"bid"];
   NSDictionary *savedLive=MangoFreshSplitFocus(savedBid,0,YES);
   NSDictionary *presence=MangoReturnRead([@"process." stringByAppendingString:savedBid?:@""]);
   double age=now-[presence[@"at"] doubleValue];
   BOOL sameHost=[mangoAnonymousContexts isEqualToSet:mangoSuspendedStructural[@"contexts"]]&&[mangoAnonymousWindowID isEqual:mangoSuspendedStructural[@"window"]];
   if(sameHost&&now-mangoSuspendedAt<1800&&![savedBid isEqual:front]&&savedLive&&(![savedLive[@"contexts"] count]||MangoSplitContextMatches(savedLive,mangoAnonymousContexts))&&[savedLive[@"pid"] isEqual:mangoSuspendedStructural[@"pid"]]&&[savedLive[@"window"] isEqual:mangoSuspendedStructural[@"focusWindow"]]&&[presence[@"pid"] isEqual:savedLive[@"pid"]]&&age>=0&&age<5){
    mangoAnonymousSessionBid=[savedBid copy];mangoAnonymousSessionPID=[savedLive[@"pid"] intValue];mangoAnonymousSessionSince=[savedLive[@"at"] doubleValue];mangoAnonymousLastValidAt=now;mangoAnonymousBoundContexts=[mangoAnonymousContexts copy];
    mangoSuspendedStructural=nil;mangoSuspendedAt=0;MangoDiagEvent(@"分屏会话",@"重新展开 · 远程上下文、窗口及进程复核通过，恢复分屏身份");
   }else if(!sameHost||now-mangoSuspendedAt>=1800||(presence[@"pid"]&&![presence[@"pid"] isEqual:mangoSuspendedStructural[@"pid"]])){mangoSuspendedStructural=nil;mangoSuspendedAt=0;}
  }
  NSDictionary *bound=MangoFreshSplitFocus(mangoAnonymousSessionBid,mangoAnonymousSessionSince-.5,structural);
  BOOL contextMismatch=structural&&[bound[@"contexts"] count]&&!MangoSplitContextMatches(bound,mangoAnonymousContexts);
  if(bound&&[bound[@"pid"] intValue]==mangoAnonymousSessionPID&&!contextMismatch){mangoAnonymousLastValidAt=now;mangoAnonymousBoundWindow=[bound[@"window"] copy];}
  else{
   bound=nil;
   if(!structural||contextMismatch||now-mangoAnonymousLastValidAt>1.5){mangoAnonymousSessionBid=nil;mangoAnonymousSessionPID=0;mangoAnonymousBoundContexts=nil;}
  }
  NSDictionary *fresh=MangoFreshSplitFocus(bid,MAX(mangoAnonymousSessionSince-.5,mangoReturnFrontChangedAt-.25),NO);
  if(fresh&&(!structural||![fresh[@"contexts"] count]||MangoSplitContextMatches(fresh,mangoAnonymousContexts))&&[fresh[@"id"] isEqual:touch[@"id"]]&&[fresh[@"pid"] isEqual:touch[@"pid"]]&&
     ![bid isEqual:front]&&at>=mangoLastDesktopInteraction&&now-at>=0&&now-at<4){
   if(!mangoAnonymousSessionBid){
    mangoAnonymousSessionBid=[bid copy];mangoAnonymousSessionPID=[fresh[@"pid"] intValue];mangoAnonymousLastValidAt=now;mangoAnonymousBoundContexts=[mangoAnonymousContexts copy];mangoAnonymousBoundWindow=[fresh[@"window"] copy];bound=fresh;MangoDiagEvent(@"分屏会话",[NSString stringWithFormat:@"分屏优先绑定 · %@ · %@",bid,structural?@"CALayerHost":@"旧式宿主"]);
   }
  }
  if(bound&&(structural||(![mangoAnonymousSessionBid isEqual:front]&&now-[bound[@"at"] doubleValue]<4))){
   [candidates addObject:@{@"bid":mangoAnonymousSessionBid,@"focus":bound,@"session":mangoAnonymousSessionKey,@"at":bound[@"at"]}];
  }
 }else if(!mangoUnresolvedRemoteHost){mangoAnonymousSessionBid=nil;mangoAnonymousSessionPID=0;mangoAnonymousLastValidAt=0;mangoAnonymousBoundContexts=nil;}
 // Native compact scenes carry their own window and PID proof.
 for(NSDictionary *rec in compact){
  NSString *cb=rec[@"bid"];if(!MangoReturnApp(cb)||[mangoAmbiguousHostBids containsObject:cb]||(external&&![mangoExpandedHostBids containsObject:cb]))continue;
  BOOL already=NO;for(NSDictionary *entry in candidates)if([entry[@"bid"] isEqual:cb]){already=YES;break;}if(already)continue;
  NSDictionary *live=MangoFreshSplitFocus(cb,0,NO);
  if(live&&[live[@"compact"] boolValue]&&[live[@"pid"] isEqual:rec[@"pid"]]&&[live[@"window"] isEqual:rec[@"window"]])[candidates addObject:@{@"bid":cb,@"focus":live,@"session":[NSString stringWithFormat:@"compact:%@:%@",rec[@"pid"],rec[@"window"]],@"at":live[@"at"]}];
 }
 NSDictionary *best=nil;
 for(NSDictionary *entry in candidates)if(!best||[entry[@"at"] doubleValue]>[best[@"at"] doubleValue])best=entry;
 if(best&&!mangoUnresolvedRemoteHost){mangoSelectedSplit=YES;mangoSelectedSplitFocus=best[@"focus"];mangoSelectedSplitSession=best[@"session"];return best[@"bid"];}
 // Geometry alone never authorizes a native compact return. The focused
 // native compact candidate above already requires live PID/window proof.
 if(external||compact.count||[front isEqual:@"home"]){
  NSString *hosts=[[[mangoExpandedHostBids allObjects] sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@","];
  NSString *why=[NSString stringWithFormat:@"front=%@ · focus=%@ · host=%lu · hostBid=%@ · compact=%lu · session=%@ · bound=%@ · 候选=%lu",front,bid?:@"无",(unsigned long)mangoExpandedHostCount,hosts,(unsigned long)compact.count,mangoAnonymousSessionKey?:@"无",mangoAnonymousSessionBid?:@"无",(unsigned long)candidates.count];
  mangoLastTargetReject=[why stringByAppendingFormat:@" · 结构探测：%@",mangoHostProbeSummary?:@"无"];
  static NSString *lastSignature=nil;static CFTimeInterval lastLog=0;
  if(![lastSignature isEqual:why]&&now-lastLog>=2){lastSignature=[why copy];lastLog=now;MangoDiagEvent(@"分屏诊断",[@"分屏优先 · 未确认目标 · " stringByAppendingString:why]);}
  return nil;
 }
 return MangoReturnApp(front)?front:nil;
}
// Only consult the existing verified split selection; never invoke or
// change return routing for reminder placement.
static NSString *MangoReminderKeyboardScope(void){
 NSString *front=MangoUIFront();
 if([front isEqual:@"locked"]||MangoSwitcherVisible())return nil;
 if(!mangoUnresolvedRemoteHost&&mangoSelectedSplit&&mangoSelectedSplitSession.length){
  NSString *bid=mangoSelectedSplitFocus[@"bid"];NSDictionary *live=MangoFreshSplitFocus(bid,0,YES);
  if(live&&[live[@"id"] isEqual:mangoSelectedSplitFocus[@"id"]]&&[live[@"pid"] isEqual:mangoSelectedSplitFocus[@"pid"]]){
   NSDictionary *key=MangoReturnRead(MangoReminderKeyboardKey(bid));
   if([key[@"pid"] isEqual:live[@"pid"]]&&([key[@"state"] isEqual:@"visible"]||[key[@"state"] isEqual:@"hidden"])){
    NSDictionary *frontKey=MangoReturnApp(front)?MangoReturnRead(MangoReminderKeyboardKey(front)):nil;
    if(![frontKey[@"state"] isEqual:@"visible"]||[key[@"at"] doubleValue]>=[frontKey[@"at"] doubleValue])return bid;
   }
  }
 }
 return MangoReturnApp(front)?front:nil;
}
static const char *MangoGlobalCommandNotification="com.mango.scroll.global.command.v1";
static const char *MangoBackCommandNotification="com.mango.scroll.return.command.v2";
static NSString *MangoTargetCommandName(NSString *bid,BOOL back){return [(back?@"com.mango.scroll.return.target.v3.":@"com.mango.scroll.command.target.v3.") stringByAppendingString:bid?:@""];}
static void MangoPostTargetCommand(NSString *bid,BOOL back,BOOL fallback){
 uint32_t status=notify_post(MangoTargetCommandName(bid,back).UTF8String);
 if(status!=NOTIFY_STATUS_OK)MangoDiagEvent(@"全局通信",[NSString stringWithFormat:@"目标通知发送失败 · %@ · status=%u",bid,(unsigned int)status]);
 if(fallback||status!=NOTIFY_STATUS_OK)notify_post(back?MangoBackCommandNotification:MangoGlobalCommandNotification);
}
static NSString *MangoBackReceiptKey(NSString *bid){return [@"back.receipt." stringByAppendingString:bid?:@""];}
static NSString *MangoGlobalCommandKey(NSString *bid,BOOL back){return [(back?@"back.request.":@"MangoGlobalCommand.") stringByAppendingString:bid?:@""];}
static NSString *MangoGlobalAckKey(NSString *bid,BOOL back){return [(back?@"back.ack.":@"MangoGlobalAck.") stringByAppendingString:bid?:@""];}
// Both lanes use independent atomic files; their distinct keys preserve
// isolation without competing with care/memo's settings transaction.
static NSDictionary *MangoGlobalRead(NSString *key,BOOL back){(void)back;return MangoReturnRead(key);}
static BOOL MangoGlobalWrite(NSString *key,NSDictionary *record,BOOL back){
 (void)back;return MangoReturnWrite(key,record);
}
static NSMutableDictionary *mangoReturnPending,*mangoReturnQueued;
static BOOL MangoGlobalSend(NSString *bid,NSString *action,NSInteger value);
static const char *MangoReturnAckNotification="com.mango.scroll.return.ack.v2";
static void MangoGlobalCheckAck(NSString *bid,NSString *action,NSString *nonce,NSUInteger attempt){
 BOOL back=[action isEqual:@"back"];mangoStoreCacheGeneration++;
 if(back&&![mangoReturnPending[bid] isEqual:nonce])return;
 NSDictionary *ack=MangoGlobalRead(MangoGlobalAckKey(bid,back),back);
 if([ack[@"id"] isEqual:nonce]){
  if(back){
   [mangoReturnPending removeObjectForKey:bid];
   @try{[[NSNotificationCenter defaultCenter] postNotificationName:MANGO_SPLIT_BRIDGE_RESULT object:nil userInfo:@{@"api":@(MANGO_SPLIT_BRIDGE_API),@"bid":bid,@"id":nonce,@"ok":@([ack[@"ok"] boolValue]),@"reason":ack[@"reason"]?:@"未知"}];}@catch(NSException *e){MangoDiagEvent(@"分屏诊断",@"桥接结果观察者异常");}
  }
  MangoDiagEvent(@"全局指令",[NSString stringWithFormat:@"%@ · %@ · %@",action,bid,ack[@"reason"]?:([ack[@"ok"] boolValue]?@"执行成功":@"已接收但未执行")]);
  NSNumber *queued=back?mangoReturnQueued[bid]:nil;if(queued){[mangoReturnQueued removeObjectForKey:bid];if([ack[@"ok"] boolValue]&&CACurrentMediaTime()-queued.doubleValue<.8&&[MangoGlobalBackTarget() isEqual:bid])MangoGlobalSend(bid,@"back",0);}return;
 }
 if(attempt>=(back?28:4)){if(back){[mangoReturnPending removeObjectForKey:bid];[mangoReturnQueued removeObjectForKey:bid];}NSDictionary *receipt=back?MangoReturnRead(MangoBackReceiptKey(bid)):nil;BOOL received=[receipt[@"id"] isEqual:nonce];NSDictionary *presence=MangoReturnRead([@"process." stringByAppendingString:bid]);double presenceAge=CACurrentMediaTime()-[presence[@"at"] doubleValue];BOOL alive=presence&&presenceAge>=0&&presenceAge<5;MangoDiagEvent(@"全局指令",[NSString stringWithFormat:@"%@ · %@ %@ · 进程心跳=%@ · PID=%@ · 版本=%@",action,bid,received?@"已接收 · 执行结果未确认":@"未确认接收",alive?@"有效":@"无近期记录",presence[@"pid"]?:@"未知",presence[@"version"]?:@"未知"]);return;}
 if(!back)MangoPostTargetCommand(bid,back,YES);
 else if(attempt==3||attempt==8){
  NSDictionary *receipt=MangoReturnRead(MangoBackReceiptKey(bid));
  if(![receipt[@"id"] isEqual:nonce]){
   mangoForceHostScan=YES;NSString *target=MangoGlobalBackTarget();mangoForceHostScan=NO;
   NSDictionary *request=MangoGlobalRead(MangoGlobalCommandKey(bid,YES),YES);
   BOOL sameSession=[request[@"split"] boolValue]==mangoSelectedSplit&&(![request[@"session"] length]||[request[@"session"] isEqual:mangoSelectedSplitSession]);
   if([request[@"id"] isEqual:nonce]&&[target isEqual:bid]&&sameSession)MangoPostTargetCommand(bid,YES,YES);
   else{
    if([request[@"id"] isEqual:nonce]){NSMutableDictionary *expired=[request mutableCopy];expired[@"at"]=@0;MangoGlobalWrite(MangoGlobalCommandKey(bid,YES),expired,YES);}
    [mangoReturnPending removeObjectForKey:bid];[mangoReturnQueued removeObjectForKey:bid];MangoDiagEvent(@"小芒返回",@"重试前分屏目标已变化 · 取消未接收请求");return;
   }
  }
 }
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(back?65:450)*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoGlobalCheckAck(bid,action,nonce,attempt+1);});
}
static BOOL MangoGlobalSend(NSString *bid,NSString *action,NSInteger value){
 if(!MangoReturnApp(bid)||!action.length)return NO;BOOL back=[action isEqual:@"back"];mangoStoreCacheGeneration++;
 if(back){
  mangoForceHostScan=YES;NSString *confirmedTarget=MangoGlobalBackTarget();mangoForceHostScan=NO;
  if(![confirmedTarget isEqual:bid]){MangoDiagEvent(@"小芒返回",@"发送前目标变化 · 已取消");return NO;}
  if(!mangoReturnPending)mangoReturnPending=[NSMutableDictionary new];if(!mangoReturnQueued)mangoReturnQueued=[NSMutableDictionary new];
  NSString *old=mangoReturnPending[bid];
  if(old.length){mangoReturnQueued[bid]=@(CACurrentMediaTime());NSDictionary *ack=MangoReturnRead(MangoGlobalAckKey(bid,YES));if([ack[@"id"] isEqual:old])MangoGlobalCheckAck(bid,@"back",old,0);else MangoDiagEvent(@"小芒返回",@"连续点击 · 保留一条待确认返回");return YES;}
 }
 NSDictionary *touch=back?(mangoSelectedSplitFocus?:MangoReturnRead(@"focus")):nil;NSString *focus=([touch[@"bid"] isEqual:bid]&&(mangoSelectedSplitFocus||CACurrentMediaTime()-[touch[@"at"] doubleValue]<30))?touch[@"id"]:nil;
 NSString *front=back?MangoCareFront():nil;NSDictionary *compact=back?MangoReturnCompactForBid(bid):nil;
 BOOL hosted=back&&mangoSelectedSplit;BOOL sceneMatch=hosted&&[compact[@"bid"] isEqual:bid]&&(!mangoSelectedSplitSession.length||[mangoSelectedSplitSession hasPrefix:@"compact:"]);if(back&&!hosted&&![front isEqual:bid])return NO;
 if(hosted&&!focus.length&&!sceneMatch){MangoDiagEvent(@"小芒返回",@"分屏身份未确认 · 不操作底层应用");return NO;}
 NSString *nonce=NSUUID.UUID.UUIDString;NSDictionary *request=@{@"id":nonce,@"bid":bid,@"action":action,@"value":@(value),@"at":@(CACurrentMediaTime()),@"split":@(hosted),@"focus":focus?:@"",@"sceneWindow":sceneMatch?(compact[@"window"]?:@""):@"",@"scenePID":sceneMatch?(compact[@"pid"]?:@0):@0,@"hostIdentity":@(hosted&&[mangoExpandedHostBids containsObject:bid]),@"boundStructural":@(hosted&&mangoAnonymousContexts.count&&[mangoSelectedSplitSession isEqual:mangoAnonymousSessionKey]&&[mangoAnonymousSessionBid isEqual:bid]&&mangoAnonymousSessionPID==[touch[@"pid"] intValue]),@"bridge":@(hosted&&[mangoBridgeHostBids containsObject:bid]),@"structural":@(hosted&&[mangoStructuralHostBids containsObject:bid]),@"session":hosted?(mangoSelectedSplitSession?:@""):@"",@"focusPID":hosted?(touch[@"pid"]?:@0):@0};
 if(!MangoGlobalWrite(MangoGlobalCommandKey(bid,back),request,back)){MangoDiagEvent(@"全局指令",@"发送失败：独立请求未保存");return NO;}
 if(back)mangoReturnPending[bid]=nonce;
 MangoDiagEvent(@"全局指令",[NSString stringWithFormat:@"%@ → %@ · %@ · %@",action,bid,nonce,hosted?@"实际交互窗口":@"前台窗口"]);MangoPostTargetCommand(bid,back,NO);
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(back?30:450)*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoGlobalCheckAck(bid,action,nonce,0);});return YES;
}
static NSDictionary *MangoGlobalAppConfig(NSString *bid){
 NSDictionary *snapshot=MangoSharedSnapshot(Domain);NSDictionary *stored=[snapshot[@"Apps"][bid] isKindOfClass:NSDictionary.class]?snapshot[@"Apps"][bid]:@{};
 BOOL video=[@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif",@"com.kuaishou.nebula",@"com.smile.gifmaker",@"com.tencent.weishi"] containsObject:bid];
 NSMutableDictionary *c=[@{@"speed":@65,@"interval":@10,@"mode":@(video?4:0)} mutableCopy];
 for(NSString *key in c.allKeys){id v=MangoAppOption(bid,[key isEqual:@"mode"]?@"executionMode":key)?:stored[key];if([v isKindOfClass:NSNumber.class])c[key]=v;}
 if([bid isEqual:@"com.apple.mobileslideshow"]){c[@"mode"]=@4;c[@"interval"]=MangoAppOption(bid,@"photoInterval")?:@5;}
 if([MangoAppOption(bid,@"novelMode") boolValue])c[@"mode"]=@5;
 return c;
}
// Resolve the top visible layer before touching an underlying navigation stack.
static BOOL MangoBackOverlayName(NSString *name){
    if(!name.length)return NO;
    name=name.lowercaseString;
    if(MangoPreviewSurfaceName(name)||[name isEqualToString:@"ieseccommentviewcontrollerv2"])return YES;

    NSArray<NSString *> *parts=@[
        @"drawer",
        @"sidebar",
        @"sidepanel",
        @"slidemenu",
        @"bottomsheet",
        @"halfscreen",
        @"commentpanel",
        @"commentcontainer",
        @"overlaypanel",
        @"sheetcontainer",
        @"actionpanel",
        @"imagebrowser",
        @"imagepreview",
        @"imageviewer",
        @"photobrowser",
        @"photopreview",
        @"photoviewer",
        @"picturebrowser",
        @"picturepreview",
        @"mediapreview",
        @"videopreview",
        @"attachmentpreview",
        @"qlpreview",
        @"documentpreview",
        @"reliablefileimporterpresenter",
        @"uiactivitycontentviewcontroller"
    ];

    for(NSString *part in parts){
        if([name containsString:part])return YES;
    }
    return NO;
}
static BOOL MangoBackVisibleView(UIView *v,UIWindow *w){
 if(!v||!w||(v!=w&&v.window!=w)||v.hidden||v.alpha<.05)return NO;
 CGRect r=v==w?w.bounds:CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);if(CGRectIsNull(r)||r.size.width<8||r.size.height<8)return NO;
 for(UIView *p=v.superview;p&&p!=w;p=p.superview)if(p.hidden||p.alpha<.05)return NO;return YES;
}
static BOOL MangoBackHit(UIView *v,UIWindow *w,CGRect r){
 CGRect visible=CGRectIntersection(r,w.bounds);if(CGRectIsNull(visible)||CGRectIsEmpty(visible))return NO;
 UIView *hit=[w hitTest:CGPointMake(CGRectGetMidX(visible),CGRectGetMidY(visible)) withEvent:nil];return hit==v||[hit isDescendantOfView:v];
}
static UIViewController *MangoBackLeaf(UIWindow *w,UIViewController **modalOut,UINavigationController **navOut){
 UIViewController *vc=w.rootViewController,*modal=nil;UINavigationController *nav=nil;
 for(NSUInteger i=0;vc&&i<24;i++){
  if(vc.presentedViewController&&!vc.presentedViewController.isBeingDismissed){vc=vc.presentedViewController;modal=vc;nav=nil;continue;}
  if([vc isKindOfClass:UITabBarController.class]){UIViewController *c=((UITabBarController *)vc).selectedViewController;if(c){vc=c;continue;}}
  if([vc isKindOfClass:UINavigationController.class]){nav=(UINavigationController *)vc;UIViewController *c=nav.visibleViewController;if(c&&c!=vc){vc=c;continue;}}
  UIViewController *child=nil;
  if([vc isKindOfClass:UISplitViewController.class]){
   UISplitViewController *split=(UISplitViewController *)vc;
   UIViewController *selected=nil;
   for(UIViewController *candidate in split.viewControllers.reverseObjectEnumerator){
    UIView *view=candidate.viewIfLoaded;
    if(view&&view.window==w&&MangoBackVisibleView(view,w)){
     selected=candidate;
     break;
    }
   }
   if(selected&&selected!=vc){
    vc=selected;
    continue;
   }
  }
  for(UIViewController *candidate in vc.childViewControllers.reverseObjectEnumerator){UIView *v=candidate.viewIfLoaded;if(!MangoBackVisibleView(v,w))continue;if(!child)child=candidate;if(MangoBackHit(v,w,[v convertRect:v.bounds toView:w])){child=candidate;break;}}
  if(child&&child!=vc){vc=child;continue;}break;
 }
 if(!nav&&vc){for(UIViewController *p=vc;p;p=p.parentViewController){if([p isKindOfClass:UINavigationController.class]){nav=(UINavigationController *)p;break;}if(p.navigationController){nav=p.navigationController;break;}}}if(modalOut)*modalOut=modal;if(navOut)*navOut=vc.navigationController?:nav;return vc;
}
static BOOL MangoBackOverlayHit(UIView *v,UIWindow *w,CGRect rect){
 CGRect r=CGRectIntersection(rect,w.bounds);if(CGRectIsNull(r)||CGRectIsEmpty(r))return NO;
 NSUInteger hits=0;
 for(NSNumber *y in @[@.20,@.50,@.80])for(NSNumber *x in @[@.25,@.50,@.75]){
  UIView *hit=[w hitTest:CGPointMake(CGRectGetMinX(r)+r.size.width*x.doubleValue,CGRectGetMinY(r)+r.size.height*y.doubleValue) withEvent:nil];
  if(hit==v||[hit isDescendantOfView:v])hits++;
 }
 return hits>=2;
}
static BOOL MangoBackStructuralShell(UIView *v,UIWindow *w,UIViewController *leaf,UIViewController *modal){
 if(!v||modal)return NO;
 if(v==w||v==w.rootViewController.viewIfLoaded)return YES;
 for(UIViewController *p=leaf;p;p=p.parentViewController){
  UINavigationController *nav=[p isKindOfClass:UINavigationController.class]?(UINavigationController *)p:p.navigationController;
  UIView *nv=nav.viewIfLoaded;
  if(nv&&(nv==v||[nv isDescendantOfView:v]))return YES;
  if([p isKindOfClass:UITabBarController.class]){
   UIView *tv=p.viewIfLoaded;if(tv&&(tv==v||[tv isDescendantOfView:v]))return YES;
  }
 }
 return NO;
}
static BOOL MangoBackOverlayContent(UIView *v){
 if(!v||[v isKindOfClass:UIControl.class]||[v isKindOfClass:UIScrollView.class]||[v isKindOfClass:UITableViewCell.class]||[v isKindOfClass:UICollectionViewCell.class])return YES;
 NSString *name=NSStringFromClass(v.class).lowercaseString;
 return [name hasSuffix:@"cell"]||[name containsString:@"collectionviewcell"]||[name containsString:@"tableviewcell"];
}
// A visible media preview must outrank a containing comment sheet. Only
// inspect live controllers with frontmost hit ownership; never infer from a cell.
static UIViewController *MangoBackTopPreview(UIWindow *w){
 UIViewController *root=w.rootViewController;
 if(!root)return nil;
 NSMutableArray<UIViewController *> *q=[NSMutableArray arrayWithObject:root];
 UIViewController *best=nil;NSUInteger scanned=0;BOOL ambiguous=NO;
 while(q.count&&scanned++<160){
  UIViewController *c=q.lastObject;[q removeLastObject];UIView *v=c.viewIfLoaded;
  if(!MangoBackVisibleView(v,w)||c.isBeingDismissed)continue;
  if(c.presentedViewController&&!c.presentedViewController.isBeingDismissed)[q addObject:c.presentedViewController];
  [q addObjectsFromArray:c.childViewControllers];
  if(!MangoPreviewSurfaceName(NSStringFromClass(c.class))||MangoImageEditClass(c)||MangoBackOverlayContent(v))continue;
  CGRect rect=CGRectIntersection([v convertRect:v.bounds toView:w],w.bounds);
  if(rect.size.width<100||rect.size.height<100||!MangoBackOverlayHit(v,w,rect))continue;
  if(!best){best=c;continue;}
  UIView *prior=best.viewIfLoaded;
  if([v isDescendantOfView:prior])best=c;
  else if(![prior isDescendantOfView:v])ambiguous=YES;
 }
 return !q.count&&!ambiguous?best:nil;
}
static UIView *MangoBackOverlay(UIWindow *w,UIViewController *leaf,UIViewController *modal){
 UIView *root=modal.viewIfLoaded?:w;
 if(!w||!root)return nil;
 UIViewController *preview=MangoBackTopPreview(w);
 if(preview&&preview.viewIfLoaded!=w.rootViewController.viewIfLoaded)return preview.viewIfLoaded;
 for(UIViewController *p=leaf;p;p=p.parentViewController){
  UIView *v=p.viewIfLoaded;
  if(v&&!MangoBackOverlayContent(v)&&!MangoBackStructuralShell(v,w,leaf,modal)&&MangoBackOverlayName(NSStringFromClass(p.class))&&MangoBackVisibleView(v,w)){
   CGRect r=[v convertRect:v.bounds toView:w];
   if(r.size.width>=100&&r.size.height>=100&&MangoBackOverlayHit(v,w,r))return v;
  }
  if(p==modal)break;
 }
 // Known-shaped custom drawers are identified structurally, not by bundle ID.
 NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:root];UIView *best=nil;NSUInteger n=0;
 while(q.count&&n++<650){UIView *v=q.lastObject;[q removeLastObject];if(!MangoBackVisibleView(v,w))continue;
  CGRect r=[v convertRect:v.bounds toView:w];BOOL partial=r.size.width<w.bounds.size.width*.94||r.size.height<w.bounds.size.height*.88;
  BOOL shape=r.size.width>=100&&r.size.height>=100;
  if(shape&&!MangoBackOverlayContent(v)&&MangoBackOverlayName(NSStringFromClass(v.class))&&!MangoBackStructuralShell(v,w,leaf,modal)&&(partial?MangoBackHit(v,w,r):MangoBackOverlayHit(v,w,r))){if(!best||[best isDescendantOfView:v])best=v;}
  [q addObjectsFromArray:v.subviews.reverseObjectEnumerator.allObjects];
 }
  if(!best){
  for(UIViewController *p=leaf;p;p=p.parentViewController){
   UIView *v=p.viewIfLoaded;
   NSString *name=NSStringFromClass(p.class);
   if(MangoBackOverlayName(name)&&!MangoBackOverlayContent(v)&&!MangoBackStructuralShell(v,w,leaf,modal)&&
      MangoBackVisibleView(v,w)&&
      ![p isKindOfClass:UINavigationController.class]&&
      ![p isKindOfClass:UITabBarController.class]&&
      ![p isKindOfClass:UISplitViewController.class]){
    CGRect r=[v convertRect:v.bounds toView:w];
    BOOL partial=r.size.width<w.bounds.size.width*.94||
                 r.size.height<w.bounds.size.height*.88;
    BOOL shape=r.size.width>=100&&r.size.height>=100;
    if(shape&&(partial?MangoBackHit(v,w,r):MangoBackOverlayHit(v,w,r))){
     best=v;
     break;
    }
   }
   if(p==modal)break;
  }
 }
 if(!best){
  UIViewController *rootController=modal?:w.rootViewController;if(!rootController)return nil;
  NSMutableArray<UIViewController *> *controllers=[NSMutableArray arrayWithObject:rootController];NSUInteger scanned=0;
  while(controllers.count&&scanned++<120){
   UIViewController *p=controllers.lastObject;[controllers removeLastObject];UIView *v=p.viewIfLoaded;
   if(!MangoBackVisibleView(v,w))continue;
   CGRect r=[v convertRect:v.bounds toView:w];
   if(MangoBackOverlayName(NSStringFromClass(p.class))&&!MangoBackOverlayContent(v)&&!MangoBackStructuralShell(v,w,leaf,modal)&&r.size.width>=100&&r.size.height>=100&&MangoBackOverlayHit(v,w,r)){
    if(!best||[v isDescendantOfView:best])best=v;
   }
   [controllers addObjectsFromArray:p.childViewControllers];
  }
  if(controllers.count)best=nil;
 }
 return best;
}
static NSInteger MangoBackSemantic(NSString *label,NSString *ident,BOOL overlay){
 NSString *name=(label?:@"").lowercaseString,*idn=(ident?:@"").lowercaseString;
 if([@[@"返回",@"返回上一级",@"上一页",@"back",@"go back"] containsObject:name]||[@[@"backbutton",@"back_button",@"navigationbackbutton",@"nav_back",@"back",@"chevron.left"] containsObject:idn])return 1;
 if([@[@"关闭",@"关闭页面",@"关闭详情",@"close",@"dismiss",@"×",@"✕",@"✖",@"x"] containsObject:name]||[@[@"close",@"closebutton",@"close_button",@"dismiss",@"dismissbutton",@"dismiss_button",@"xmark",@"xmark.circle",@"xmark.circle.fill"] containsObject:idn])return 2;
 if(overlay&&([@[@"取消",@"完成",@"cancel",@"done"] containsObject:name]||[@[@"cancelbutton",@"cancel_button",@"donebutton",@"done_button"] containsObject:idn]))return 2;
 return 0;
}
static BOOL MangoBackNamedAction(id target){
 if(!target||!MangoBackOverlayName(NSStringFromClass([target class])))return NO;
 for(NSString *name in @[@"closeDrawer",@"dismissDrawer",@"hideDrawer",@"closeSidebar",@"closeSideBar",@"hideSidebar",@"dismissPanel",@"closePanel",@"hidePanel",@"closeCommentPanel",@"dismissCommentPanel",@"hideCommentPanel",@"closePreview",@"dismissPreview",@"closeImageBrowser",@"dismissImageBrowser"]){
  SEL sel=NSSelectorFromString(name);NSMethodSignature *signature=[target methodSignatureForSelector:sel];
  if(![target respondsToSelector:sel]||!signature||signature.numberOfArguments!=2||signature.methodReturnType[0]!='v')continue;
  ((void(*)(id,SEL))objc_msgSend)(target,sel);MangoDiagEvent(@"遮罩返回",[NSString stringWithFormat:@"原生关闭接口 %@.%@",NSStringFromClass([target class]),name]);return YES;
 }return NO;
}
static NSString *MangoBackFingerprint(UIWindow *w){
 if(!w)return @"no-window";

 UIViewController *modal=nil;
 UINavigationController *nav=nil;
 UIViewController *leaf=MangoBackLeaf(w,&modal,&nav);
 UIView *overlay=MangoBackOverlay(w,leaf,modal);

 NSMutableString *fingerprint=
  [NSMutableString stringWithFormat:
   @"%p/%p/%p/%lu/%p/%@/%d",
   (__bridge void *)leaf,
   (__bridge void *)modal,
   (__bridge void *)nav.topViewController,
   (unsigned long)nav.viewControllers.count,
   (__bridge void *)overlay,
   overlay?NSStringFromCGRect(
    [overlay convertRect:overlay.bounds toView:w]):@"—",
   modal.isBeingDismissed];

 UIView *page=leaf.viewIfLoaded;
 Class webClass=NSClassFromString(@"WKWebView");

 if(!page||!webClass)return fingerprint;

 NSMutableArray<UIView *> *queue=
  [NSMutableArray arrayWithObject:page];

 NSUInteger scanned=0;
 NSUInteger webCount=0;

 SEL listSelector=
  NSSelectorFromString(@"backForwardList");

 SEL currentSelector=
  NSSelectorFromString(@"currentItem");

 while(queue.count&&scanned++<1000){
  UIView *v=queue.lastObject;
  [queue removeLastObject];

  if(!MangoBackVisibleView(v,w))continue;

  if([v isKindOfClass:webClass]&&
     [v respondsToSelector:listSelector]){

   id list=((id(*)(id,SEL))objc_msgSend)
    (v,listSelector);

   id current=nil;

   if([list respondsToSelector:currentSelector]){
    current=((id(*)(id,SEL))objc_msgSend)
     (list,currentSelector);
   }

   [fingerprint appendFormat:
    @"|web:%p/current:%p",
    (__bridge void *)v,
    (__bridge void *)current];

   webCount++;
  }

  [queue addObjectsFromArray:v.subviews];
 }

 [fingerprint appendFormat:
  @"|webCount:%lu",
  (unsigned long)webCount];

 return fingerprint;
}
static BOOL MangoBackKeyboardVisible(UIWindow *w){
 if(!w)return NO;if(MangoKeyboardVisibleIn(w))return YES;
 if(mangoHUDKeyboard&&mangoKeyboardEndKnown){CGRect r=CGRectIntersection([w convertRect:mangoKeyboardEndFrame fromCoordinateSpace:w.screen.coordinateSpace],w.bounds);if(!CGRectIsNull(r)&&r.size.height>MAX(12,w.safeAreaInsets.bottom+8))return YES;}return NO;
}
static BOOL MangoBackActualEditor(UIViewController *vc,UIViewController *modal,UIView *overlay){
 for(UIViewController *p=vc;p;p=p.parentViewController){if(MangoImageEditClass(p))return YES;NSString *n=NSStringFromClass(p.class).lowercaseString;for(NSString *part in @[@"mediaedit",@"imageedit",@"photoedit",@"cropcontroller",@"markup",@"graffiti",@"mosaic",@"doodle"])if([n containsString:part])return YES;}return MangoImageEditClass(modal)||MangoImageEditClass(overlay);
}
#import "MangoBackTap.h"
typedef NS_ENUM(NSUInteger, MangoBackStrategy) {
    MangoBackStrategyNone = 0,
    MangoBackStrategyMenu,
    MangoBackStrategyKeyboard,
    MangoBackStrategyNavigation,
    MangoBackStrategyControlTouch,
    MangoBackStrategyControlPrimary,
    MangoBackStrategyControlAccessibility,
    MangoBackStrategyAccessibilityElement,
    MangoBackStrategyOverlay,
    MangoBackStrategyModal,
    MangoBackStrategyControllerEscape,
    MangoBackStrategyViewEscape,
    MangoBackStrategyWebHistory
};

static MangoBackStrategy mangoBackExecutedStrategy =
    MangoBackStrategyNone;

static NSString *mangoBackLearningKey = nil;

static NSString *MangoBackPageLearningKey(
    UIWindow *w,
    UIViewController *vc,
    UINavigationController *nav,
    UIViewController *modal,
    BOOL compact
){
    if(!w||!vc)return nil;

    NSBundle *bundle=NSBundle.mainBundle;
    NSString *bid=bundle.bundleIdentifier?:@"";
    NSString *version=[bundle objectForInfoDictionaryKey:
        @"CFBundleShortVersionString"]?:@"";
    NSString *build=[bundle objectForInfoDictionaryKey:
        @"CFBundleVersion"]?:@"";

    if(!bid.length)return nil;

    NSMutableArray<NSString *> *chain=
        [NSMutableArray array];

    UIViewController *p=vc;
    for(NSUInteger i=0;p&&i<12;i++){
        [chain addObject:NSStringFromClass(p.class)];
        p=p.parentViewController;
    }

    NSString *structure=
        [chain componentsJoinedByString:@">"];

    return [NSString stringWithFormat:
        @"%@|%@|%@|%@|%@|%@|%@|%@|%lu",
        bid,
        version,
        build,
        compact?@"split":@"normal",
        NSStringFromClass(w.class),
        structure,
        nav?NSStringFromClass(nav.class):@"none",
        modal?NSStringFromClass(modal.class):@"none",
        (unsigned long)nav.viewControllers.count];
}

static NSString * const MangoBackMemoryStoreKey =
    @"MangoBackAdaptiveMemoryV1";

static NSMutableDictionary *MangoBackMemory(void){
    static NSMutableDictionary *memory;
    static dispatch_once_t onceToken;

    dispatch_once(&onceToken, ^{
        NSDictionary *saved=
            [NSUserDefaults.standardUserDefaults
                dictionaryForKey:MangoBackMemoryStoreKey];

        memory=saved?[saved mutableCopy]:
            [NSMutableDictionary dictionary];
    });

    return memory;
}

static MangoBackStrategy MangoBackMemoryLookup(
    NSString *key
){
    if(!key.length)return MangoBackStrategyNone;

    NSDictionary *entry=MangoBackMemory()[key];

    if(![entry isKindOfClass:NSDictionary.class])
        return MangoBackStrategyNone;

    NSUInteger strategy=[entry[@"strategy"]
        unsignedIntegerValue];

    if(strategy<=MangoBackStrategyNone||
        strategy>MangoBackStrategyWebHistory)
        return MangoBackStrategyNone;

    return (MangoBackStrategy)strategy;
}

static void MangoBackMemorySave(
    NSString *key,
    MangoBackStrategy strategy
){
    if(!key.length||
        strategy<=MangoBackStrategyNone||
        strategy>MangoBackStrategyWebHistory)
        return;

    NSMutableDictionary *memory=MangoBackMemory();

    NSDictionary *old=memory[key];

    NSUInteger hits=
        [old[@"strategy"] unsignedIntegerValue]==strategy?
        [old[@"hits"] unsignedIntegerValue]:0;

    memory[key]=@{
        @"strategy":@(strategy),
        @"hits":@(MIN(hits,999999)+1),
        @"updated":@(
            NSDate.date.timeIntervalSince1970)
    };

    while(memory.count>500){
        NSString *oldestKey=nil;
        NSTimeInterval oldestTime=DBL_MAX;

        for(NSString *candidate in memory){
            NSTimeInterval updated=
                [memory[candidate][@"updated"]
                    doubleValue];

            if(updated<oldestTime){
                oldestTime=updated;
                oldestKey=candidate;
            }
        }

        if(!oldestKey)break;

        [memory removeObjectForKey:oldestKey];
    }

    [NSUserDefaults.standardUserDefaults
        setObject:memory
        forKey:MangoBackMemoryStoreKey];
}

static void MangoBackMemoryInvalidate(
    NSString *key,
    MangoBackStrategy strategy
){
    if(!key.length||
       strategy<=MangoBackStrategyNone||
       strategy>MangoBackStrategyWebHistory)
        return;

    NSMutableDictionary *memory=MangoBackMemory();
    NSDictionary *entry=memory[key];

    if(![entry isKindOfClass:NSDictionary.class])
        return;

    if([entry[@"strategy"] unsignedIntegerValue]!=strategy)
        return;

    [memory removeObjectForKey:key];

    [NSUserDefaults.standardUserDefaults
        setObject:memory
        forKey:MangoBackMemoryStoreKey];

    MangoDiagEvent(@"小芒返回",
        @"自适应学习 · 历史策略已失效");
}

static BOOL MangoBackMarkExecuted(
    MangoBackStrategy strategy
){
    mangoBackExecutedStrategy=strategy;
    return YES;
}

static BOOL MangoNativeBack(UIWindow *w){
    mangoBackExecutedStrategy = MangoBackStrategyNone;
    mangoBackLearningKey = nil;
 MangoBackTapReset();
 if(!MangoReturnWindow(w))return NO;
 if([NSStringFromClass(w.class) isEqual:@"AWEInnerNotificationWindow"]){MangoDiagEvent(@"小芒返回",@"通知浮层 · 无确认返回路径，保护底层页面");return NO;}
  for(UIWindow *menu in w.windowScene.windows){
  if(menu.hidden||menu.alpha<=.05)continue;
  UIViewController *root=menu.rootViewController;
  if(!MangoNativeMenuClass(menu)&&
     !MangoNativeMenuClass(root))continue;
  BOOL ok=[menu accessibilityPerformEscape];
  if(!ok&&root){
   UIViewController *presented=root.presentedViewController;
   if(presented&&!presented.isBeingDismissed){
    ok=[presented accessibilityPerformEscape];
   }
   if(!ok)ok=[root accessibilityPerformEscape];
  }
  MangoDiagEvent(@"小芒返回",
   [NSString stringWithFormat:@"原生菜单%@ · window=%@ · root=%@",
    ok?@"关闭请求":@"安全保护",
    NSStringFromClass(menu.class),
    root?NSStringFromClass(root.class):@"无"]);
  return ok;
 }
 if(MangoBackKeyboardVisible(w)){BOOL requested=[w endEditing:YES];MangoDiagEvent(@"小芒返回",[NSString stringWithFormat:@"键盘优先 · 已请求收起=%d",requested]);return requested;}

 UIViewController *modal=nil;UINavigationController *nav=nil;UIViewController *vc=MangoBackLeaf(w,&modal,&nav);UIView *overlay=MangoBackOverlay(w,vc,modal);
 UIViewController *topPreview=MangoBackTopPreview(w);
 if(topPreview&&MangoBackVisibleView(topPreview.viewIfLoaded,w)&&!topPreview.transitionCoordinator){
  // Restrict all subsequent action selection to the current preview only.
  vc=topPreview;overlay=topPreview.viewIfLoaded;
  modal=topPreview.presentingViewController?topPreview:nil;
  nav=topPreview.navigationController;
  MangoDiagEvent(@"返回诊断",[NSString stringWithFormat:@"最上层媒体预览 · %@ · %@",NSStringFromClass(vc.class),NSStringFromClass(w.class)]);
 }
 if(!vc||[vc isKindOfClass:UIAlertController.class]||[modal isKindOfClass:UIAlertController.class]||nav.transitionCoordinator||modal.transitionCoordinator){MangoDiagEvent(@"小芒返回",[NSString stringWithFormat:@"窗口安全保护 · %@ · leaf=%@ · modal=%@ · navTransition=%d",NSStringFromClass(w.class),vc?NSStringFromClass(vc.class):@"无",modal?NSStringFromClass(modal.class):@"无",nav.transitionCoordinator!=nil]);return NO;}
   for(UIViewController *p=vc;p;p=p.parentViewController){
  NSString *name=NSStringFromClass(p.class);
  if([name isEqualToString:@"_UIContextMenuActionsOnlyViewController"]&&
     MangoBackVisibleView(p.viewIfLoaded,w)){
   BOOL ok=[p accessibilityPerformEscape];
   if(ok){
    MangoSlideCancelPending();
    stop();
   }
   MangoDiagEvent(@"小芒返回",
    ok?@"原生上下文菜单关闭请求":@"原生上下文菜单安全保护");
   return ok;
  }
  if(p==modal)break;
 }
if(!overlay&&nav.viewControllers.count<=1){
  for(UIViewController *p=vc;p;p=p.parentViewController){
   UINavigationController *candidate=
    [p isKindOfClass:UINavigationController.class]?
    (UINavigationController *)p:p.navigationController;
   if(candidate&&
      candidate.viewControllers.count>1&&
      !candidate.transitionCoordinator&&
      MangoBackVisibleView(candidate.viewIfLoaded,w)){
    UIViewController *top=candidate.topViewController;
    BOOL contains=NO;
    for(UIViewController *child=vc;child;child=child.parentViewController){
     if(child==top){
      contains=YES;
      break;
     }
     if(child==modal)break;
    }
    if(contains){
     nav=candidate;
     break;
    }
   }
   if(p==modal)break;
  }
 }
// A generic navigation wrapper can contain hundreds of unrelated controls.
 // For the observed commerce comment controller, verify actual ownership and
 // confine the scan to its own live surface, without dismissing its parent.
 BOOL commerceComment=[NSStringFromClass(vc.class) isEqualToString:@"IESECCommentViewControllerV2"]&&MangoBackVisibleView(vc.viewIfLoaded,w)&&MangoBackOverlayHit(vc.viewIfLoaded,w,[vc.viewIfLoaded convertRect:vc.viewIfLoaded.bounds toView:w]);
 if(commerceComment&&!topPreview){overlay=vc.viewIfLoaded;if(modal!=vc)modal=nil;MangoDiagEvent(@"返回诊断",@"电商评论 · 当前控制器局部范围");}
 UIView *scope=overlay?:modal.viewIfLoaded?:w;
BOOL layered=overlay!=nil||modal!=nil;
BOOL editing=MangoBackActualEditor(vc,modal,overlay);
 if(!overlay&&MangoBackOverlayName(NSStringFromClass(w.rootViewController.class))&&nav.viewControllers.count>1)MangoDiagEvent(@"返回诊断",@"结构根容器不视为覆盖层 · 保留原生导航");
 if(overlay){
  MangoDiagEvent(@"返回诊断",[NSString stringWithFormat:@"当前覆盖层 %@ · leaf=%@ · frame=%@",NSStringFromClass(overlay.class),NSStringFromClass(vc.class),NSStringFromCGRect([overlay convertRect:overlay.bounds toView:w])]);
  if(!editing&&!modal){
   if(!topPreview&&!commerceComment&&MangoBackTapInvoke(w,vc,overlay,nav))return YES;
   for(UIResponder *responder=overlay;responder&&responder!=w;responder=responder.nextResponder){
    if([responder isKindOfClass:UIViewController.class]){
     UIViewController *owner=(UIViewController *)responder;UIView *ownerView=owner.viewIfLoaded;
     if(!MangoBackVisibleView(ownerView,w)||owner.transitionCoordinator)break;
     if(!MangoBackStructuralShell(ownerView,w,vc,modal)&&(ownerView==overlay||[overlay isDescendantOfView:ownerView])&&MangoBackOverlayName(NSStringFromClass(owner.class))&&MangoBackNamedAction(owner)){
      MangoSlideCancelPending();stop();MangoDiagEvent(@"小芒返回",@"已请求当前可见覆盖层原生关闭");return YES;
     }
     break;
    }
   }
  }
 }

MangoBackStrategy preferredStrategy=
    MangoBackStrategyNone;

if(!editing&&!layered){
    mangoBackLearningKey=MangoBackPageLearningKey(
        w,
        vc,
        nav,
        modal,
        MangoCompactActiveScene(w)
    );

    preferredStrategy=MangoBackMemoryLookup(
        mangoBackLearningKey
    );

    if(preferredStrategy!=MangoBackStrategyNone){
        MangoDiagEvent(@"小芒返回",
            [NSString stringWithFormat:
                @"自适应学习 · 历史策略命中=%lu",
                (unsigned long)preferredStrategy]);
    }
}
 NSMutableArray<UIControl *> *backs=[NSMutableArray new],*closes=[NSMutableArray new];NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:scope];NSUInteger n=0;
 while(q.count&&n++<1000){UIView *v=q.lastObject;[q removeLastObject];if(!MangoBackVisibleView(v,w)||!v.userInteractionEnabled)continue;
  if([v isKindOfClass:UIControl.class]&&((UIControl *)v).enabled){
   NSString *label=v.accessibilityLabel?:([v isKindOfClass:UIButton.class]?((UIButton *)v).currentTitle:nil);
   NSInteger type=MangoBackSemantic(label,v.accessibilityIdentifier,layered);
   if(!type&&[NSStringFromClass(v.class) isEqual:@"_UIButtonBarButton"]&&[label hasPrefix:@"返回"])type=1;
      if(!type&&nav&&nav.viewControllers.count>1&&
      !nav.navigationBarHidden&&
      [v isDescendantOfView:nav.navigationBar]){
    NSString *identifier=
     (v.accessibilityIdentifier?:@"").lowercaseString;
    NSString *className=
     NSStringFromClass(v.class).lowercaseString;
    if([className containsString:@"backbutton"]||
       [identifier isEqualToString:@"backbutton"]||
       [identifier isEqualToString:@"navigationbackbutton"]){
     type=1;
    }
   }
    if(!type&&!editing){
     UIControl *control=(UIControl *)v;
     if(control.allControlEvents&UIControlEventTouchUpInside){
      NSSet *backActions=[NSSet setWithArray:@[
       @"back",
       @"back:",
       @"goback",
       @"goback:",
       @"backaction",
       @"backaction:",
       @"backbuttonclicked:",
       @"backbuttontapped:",
       @"navigationback:",
       @"navigationbackaction:",
       @"didtapbackbutton:",
       @"onbackpressed:",
       @"onbackclick:",
       @"popviewcontroller:"
      ]];

      BOOL matched=NO;
      BOOL ambiguous=NO;

      for(id target in control.allTargets){
       NSArray *actions=
        [control actionsForTarget:target
         forControlEvent:UIControlEventTouchUpInside];

       for(NSString *action in actions){
        if([backActions containsObject:action.lowercaseString]){
         matched=YES;
        }else{
         ambiguous=YES;
        }
       }
      }

      if(matched&&!ambiguous){
       type=1;
      }
     }
    }
if(!type&&[NSBundle.mainBundle.bundleIdentifier isEqual:@"com.apple.AppStore"]){NSString *name=NSStringFromClass(v.class).lowercaseString;if([name containsString:@"closebutton"]||[name containsString:@"dismissbutton"])type=2;}
   CGRect r=[v convertRect:v.bounds toView:w],sr=[scope convertRect:scope.bounds toView:w];BOOL top=CGRectGetMidY(r)<CGRectGetMinY(sr)+MAX(100,w.safeAreaInsets.top+85);
   BOOL leading=CGRectGetMidX(r)<CGRectGetMinX(sr)+sr.size.width*.42,trailing=CGRectGetMidX(r)>CGRectGetMinX(sr)+sr.size.width*.58;
   // Done/Cancel only in navigation/header area, never form-body controls.
   if(editing&&!(type==2&&[@[@"取消",@"关闭",@"cancel",@"close",@"dismiss",@"×",@"✕",@"✖",@"x"] containsObject:(label?:@"").lowercaseString]))type=0;
   if(type&&top&&(leading||trailing)&&MangoBackHit(v,w,r)){if(type==2)[closes addObject:(UIControl *)v];else if(leading)[backs addObject:(UIControl *)v];}
  }[q addObjectsFromArray:v.subviews];
 }
 // Preserve native navigation and overlay priority.
if(!editing&&!overlay&&
   nav.viewControllers.count>1&&
   !nav.transitionCoordinator){

    MangoSlideCancelPending();
    stop();

    if([nav popViewControllerAnimated:YES]){
        MangoDiagEvent(@"小芒返回",
            @"原生导航栈返回");

        return MangoBackMarkExecuted(
            MangoBackStrategyNavigation);
    }
}

if(q.count){
    // Incomplete scans never authorize a partially discovered button.
    // Only the confirmed top controller may accept its native escape.
    if(!editing&&(topPreview||commerceComment)&&vc.viewIfLoaded==scope&&MangoBackVisibleView(scope,w)&&!vc.transitionCoordinator){
     NSString *before=MangoBackFingerprint(w);
     BOOL accepted=[vc accessibilityPerformEscape];
     if(accepted||vc.transitionCoordinator||![before isEqual:MangoBackFingerprint(w)]){
      MangoSlideCancelPending();stop();MangoDiagEvent(@"小芒返回",@"局部扫描未完成 · 当前控制器语义返回请求");return MangoBackMarkExecuted(MangoBackStrategyControllerEscape);
     }
    }
    MangoDiagEvent(@"小芒返回",
        @"安全保护 · 控件扫描未完成");
    return NO;
}

UIControl *chosen=
    closes.count==1&&(layered||!backs.count)?
    closes.firstObject:
    !closes.count&&backs.count==1?
    backs.firstObject:nil;

if(chosen){
    MangoSlideCancelPending();
    stop();

    UIControlEvents events=chosen.allControlEvents;

    BOOL preferPrimary=
        preferredStrategy==
        MangoBackStrategyControlPrimary;

    BOOL preferAccessibility=
        preferredStrategy==
        MangoBackStrategyControlAccessibility;

    if(!editing&&!layered&&preferAccessibility){
        MangoDiagEvent(@"小芒返回",
            @"自适应学习 · 优先使用历史语义策略");

        if(![chosen accessibilityActivate]){MangoDiagEvent(@"小芒返回",@"历史语义操作未接受 · 本次停止");return NO;}

        return MangoBackMarkExecuted(
            MangoBackStrategyControlAccessibility);
    }

    if(!editing&&!layered&&preferPrimary&&
       (events&UIControlEventPrimaryActionTriggered)){

        [chosen sendActionsForControlEvents:
            UIControlEventPrimaryActionTriggered];

        MangoDiagEvent(@"小芒返回",
            @"自适应学习 · 优先使用历史主操作策略");

        return MangoBackMarkExecuted(
            MangoBackStrategyControlPrimary);
    }

    if(events&UIControlEventTouchUpInside){

        [chosen sendActionsForControlEvents:
            UIControlEventTouchUpInside];

        MangoDiagEvent(@"小芒返回",
            @"控件策略A · 原生触摸事件");

        return MangoBackMarkExecuted(
            MangoBackStrategyControlTouch);
    }

    if(events&UIControlEventPrimaryActionTriggered){

        [chosen sendActionsForControlEvents:
            UIControlEventPrimaryActionTriggered];

        MangoDiagEvent(@"小芒返回",
            @"控件策略B · 原生主操作事件");

        return MangoBackMarkExecuted(
            MangoBackStrategyControlPrimary);
    }

    NSString *beforeControl=overlay&&!editing?MangoBackFingerprint(w):nil;
    if([chosen accessibilityActivate]){
     MangoDiagEvent(@"小芒返回",@"控件策略C · Accessibility激活请求");
     return MangoBackMarkExecuted(MangoBackStrategyControlAccessibility);
    }
    if(!beforeControl.length){MangoDiagEvent(@"小芒返回",@"Accessibility未接受操作 · 本次停止");return NO;}
    if(![beforeControl isEqual:MangoBackFingerprint(w)]||nav.transitionCoordinator||modal.transitionCoordinator||MangoBackKeyboardVisible(w)){
     MangoDiagEvent(@"小芒返回",@"语义返回后状态变化 · 等待结果，不执行第二次");
     return MangoBackMarkExecuted(MangoBackStrategyControlAccessibility);
    }
    MangoDiagEvent(@"小芒返回",@"Accessibility明确拒绝 · 检查当前覆盖层原生语义接口");
}

 if(!editing&&!backs.count&&!closes.count){
  NSMutableArray *aq=[NSMutableArray arrayWithObject:scope],*found=[NSMutableArray new];NSHashTable *seen=[NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];NSUInteger scanned=0;
  while(aq.count&&scanned++<650){id el=aq.lastObject;[aq removeLastObject];if(!el||[seen containsObject:el])continue;[seen addObject:el];
   if([el isKindOfClass:UIView.class]){UIView *v=el;if(!MangoBackVisibleView(v,w))continue;[aq addObjectsFromArray:v.subviews];}
   @try{NSInteger type=MangoBackSemantic([el accessibilityLabel],[el accessibilityIdentifier],layered);if(type&&([el accessibilityTraits]&UIAccessibilityTraitButton)){
    CGRect rr=[w convertRect:[el accessibilityFrame] fromCoordinateSpace:w.screen.coordinateSpace],sr=[scope convertRect:scope.bounds toView:w];CGPoint p=CGPointMake(CGRectGetMidX(rr),CGRectGetMidY(rr));
    if(CGRectContainsPoint(CGRectIntersection(sr,w.bounds),p)&&p.y<CGRectGetMinY(sr)+MAX(105,w.safeAreaInsets.top+85)&&(p.x<CGRectGetMinX(sr)+sr.size.width*.42||p.x>CGRectGetMinX(sr)+sr.size.width*.58))[found addObject:el];
   }id children=[el accessibilityElements];if([children isKindOfClass:NSArray.class]&&[children count]<200)[aq addObjectsFromArray:children];if([el respondsToSelector:@selector(accessibilityElementCount)]&&[el respondsToSelector:@selector(accessibilityElementAtIndex:)]){NSInteger count=[el accessibilityElementCount];if(count>0&&count!=NSNotFound)for(NSInteger i=0;i<MIN(count,100)&&aq.count<650;i++){id child=[el accessibilityElementAtIndex:i];if(child)[aq addObject:child];}}}@catch(NSException *e){}
  }
  if(!aq.count&&found.count==1&&
   [found.firstObject accessibilityActivate]){
    MangoSlideCancelPending();
    stop();

    MangoDiagEvent(@"小芒返回",
        @"已调用唯一明确的语义返回控件");

    return MangoBackMarkExecuted(
        MangoBackStrategyAccessibilityElement);
}
 }
 if(layered){
  // UIKit's native accessibility escape is the standard semantic dismissal.
  if((overlay&&[overlay accessibilityPerformEscape])||(vc&&[vc accessibilityPerformEscape])){MangoSlideCancelPending();stop();MangoDiagEvent(@"小芒返回",@"原生语义关闭");return YES;}
  if(overlay&&!editing){for(UIViewController *p=vc;p;p=(topPreview||commerceComment)?nil:p.parentViewController){if(!MangoBackStructuralShell(p.viewIfLoaded,w,vc,modal)&&MangoBackNamedAction(p)){MangoSlideCancelPending();stop();MangoDiagEvent(@"小芒返回",@"已调用当前覆盖层容器关闭接口");return YES;}if(p==modal)break;}for(UIView *p=overlay;p&&p!=w;p=(topPreview||commerceComment)?nil:p.superview)if(!MangoBackStructuralShell(p,w,vc,modal)&&MangoBackNamedAction(p)){MangoSlideCancelPending();stop();MangoDiagEvent(@"小芒返回",@"已调用当前覆盖层视图关闭接口");return YES;}}
  if(!editing&&modal&&modal.presentingViewController&&!modal.isModalInPresentation&&!modal.presentedViewController&&!modal.isBeingDismissed&&MangoBackVisibleView(modal.viewIfLoaded,w)&&!backs.count&&closes.count<=1){
   MangoSlideCancelPending();stop();[modal dismissViewControllerAnimated:YES completion:nil];MangoDiagEvent(@"小芒返回",@"当前原生模态页面关闭");return YES;
  }
  }else if(!editing&&!backs.count&&!closes.count){
  NSString *beforeEscape=MangoBackFingerprint(w);

  for(UIViewController *p=vc;p;p=p.parentViewController){
   if(!MangoBackVisibleView(p.viewIfLoaded,w))break;
   if(p.transitionCoordinator)return NO;

   BOOL handled=[p accessibilityPerformEscape];

   if(handled||
      ![beforeEscape isEqualToString:MangoBackFingerprint(w)]||
      p.transitionCoordinator){
    MangoSlideCancelPending();
    stop();
    MangoDiagEvent(@"小芒返回",
     [NSString stringWithFormat:
      @"多级语义返回 · 控制器=%@",
      NSStringFromClass(p.class)]);
    return MangoBackMarkExecuted(MangoBackStrategyControllerEscape);
   }

   if(p==w.rootViewController)break;
  }

  UIView *pageView=vc.viewIfLoaded;

  if(pageView&&MangoBackVisibleView(pageView,w)){
   BOOL handled=[pageView accessibilityPerformEscape];

   if(handled||
      ![beforeEscape isEqualToString:MangoBackFingerprint(w)]||
      vc.transitionCoordinator){
    MangoSlideCancelPending();
    stop();
    MangoDiagEvent(@"小芒返回",
     @"备用策略 · 当前页面视图语义返回");
    return MangoBackMarkExecuted(MangoBackStrategyViewEscape);
   }
  }
 }
  NSMutableArray<NSString *> *controllerChain=
  [NSMutableArray new];

 for(UIViewController *p=vc;
     p&&controllerChain.count<12;
     p=p.parentViewController){
  [controllerChain addObject:NSStringFromClass(p.class)];
 }

 NSMutableArray<UIView *> *inspect=
  [NSMutableArray arrayWithObject:scope];

 NSUInteger inspected=0;
 NSUInteger webCount=0;
  NSUInteger controlCount=0;
 NSUInteger webBackCount=0;
 UIView *webBackCandidate=nil;

 Class webClass=NSClassFromString(@"WKWebView");
 SEL canBackSelector=NSSelectorFromString(@"canGoBack");

 while(inspect.count&&inspected++<1000){
  UIView *item=inspect.lastObject;
  [inspect removeLastObject];

  if(!MangoBackVisibleView(item,w))continue;

  if(webClass&&[item isKindOfClass:webClass]){
   webCount++;

   if(item.userInteractionEnabled&&
      [item respondsToSelector:canBackSelector]&&
      [item respondsToSelector:NSSelectorFromString(@"goBack")]){

    BOOL canBack=
     ((BOOL(*)(id,SEL))objc_msgSend)
      (item,canBackSelector);

    if(canBack){
     webBackCount++;
     webBackCandidate=item;
    }
   }
  }

  if([item isKindOfClass:UIControl.class]){
   controlCount++;
  }

  [inspect addObjectsFromArray:item.subviews];
 }
 if(!layered&&!editing&&
    !backs.count&&!closes.count&&
    !inspect.count&&
    webCount==1&&webBackCount==1&&
    webBackCandidate&&
    nav.viewControllers.count<=1&&
    !vc.transitionCoordinator&&
    !MangoBackKeyboardVisible(w)){

  UIView *page=vc.viewIfLoaded;

  if(page&&
     webBackCandidate.window==w&&
     (webBackCandidate==page||
      [webBackCandidate isDescendantOfView:page])){

   CGRect visible=CGRectIntersection(
    [webBackCandidate convertRect:
     webBackCandidate.bounds toView:w],
    w.bounds);

   CGFloat windowArea=
    CGRectGetWidth(w.bounds)*CGRectGetHeight(w.bounds);

   CGFloat webArea=
    CGRectGetWidth(visible)*CGRectGetHeight(visible);

   if(!CGRectIsNull(visible)&&
      windowArea>0&&
      webArea>=windowArea*0.65&&
      MangoBackHit(webBackCandidate,w,visible)){

    SEL goBackSelector=NSSelectorFromString(@"goBack");

    if([webBackCandidate respondsToSelector:goBackSelector]&&
       ((BOOL(*)(id,SEL))objc_msgSend)
        (webBackCandidate,canBackSelector)){

     MangoSlideCancelPending();
     stop();

     id navigation=
      ((id(*)(id,SEL))objc_msgSend)
       (webBackCandidate,goBackSelector);

     MangoDiagEvent(@"小芒返回",
      navigation?
      @"备用策略 · WebView历史返回已请求":
      @"WebView历史返回未确认 · 安全停止");

     return navigation!=nil?MangoBackMarkExecuted(MangoBackStrategyWebHistory):NO;
    }
   }
  }
 }
 MangoDiagEvent(@"小芒返回",
  [NSString stringWithFormat:
   @"无唯一安全返回路径 · back=%lu close=%lu modal=%@ leaf=%@ overlay=%@",
   (unsigned long)backs.count,
   (unsigned long)closes.count,
   modal?NSStringFromClass(modal.class):@"无",
   NSStringFromClass(vc.class),
   overlay?NSStringFromClass(overlay.class):@"无"]);

 MangoDiagEvent(@"返回诊断",
  [NSString stringWithFormat:
   @"控制器链=%@ · 导航深度=%lu · 导航栏隐藏=%d · 编辑=%d",
   [controllerChain componentsJoinedByString:@" > "],
   (unsigned long)nav.viewControllers.count,
   nav?nav.navigationBarHidden:NO,
   editing]);

 MangoDiagEvent(@"返回诊断",
  [NSString stringWithFormat:
   @"页面视图=%@ · WebView=%lu · 控件=%lu · 扫描=%lu · compact=%d",
   NSStringFromClass(scope.class),
   (unsigned long)webCount,
   (unsigned long)controlCount,
   (unsigned long)inspected,
   MangoCompactActiveScene(w)]);

 return NO;
}
static void MangoReturnObserveResult(NSString *bid,NSString *nonce,UIWindow *window,NSString *before,BOOL keyboard,NSMutableDictionary *seen,NSUInteger attempt){
  NSDictionary *pending=seen[@(YES)];

 if(![pending[@"id"] isEqual:nonce]||
    ![pending[@"pending"] boolValue]){
  return;
 }
static const int delays[]={35,60,90,120,150,170,160};BOOL changed=window&&(keyboard?!MangoBackKeyboardVisible(window):MangoBackTapHasPending()?MangoBackTapResult():![before isEqual:MangoBackFingerprint(window)]);if(changed&&!keyboard){UIViewController *modal=nil;UINavigationController *nav=nil;MangoBackLeaf(window,&modal,&nav);if(nav.transitionCoordinator||modal.transitionCoordinator)changed=NO;}
 if(changed||attempt>=sizeof(delays)/sizeof(delays[0])){
  NSString *reason=changed?(keyboard?@"键盘关闭已确认":@"页面变化已确认"):(keyboard?@"已请求收起键盘 · 显示变化未确认":@"原生操作已调用 · 页面变化未确认");
  MangoBackTapComplete(changed);
   NSString *learningKey=pending[@"learningKey"];
MangoBackStrategy strategy=(MangoBackStrategy)
    [pending[@"strategy"] unsignedIntegerValue];

if(!keyboard&&
   learningKey.length&&
   strategy>MangoBackStrategyNone&&
   strategy<=MangoBackStrategyWebHistory){

    if(changed){
        MangoBackMemorySave(learningKey,strategy);

        MangoDiagEvent(@"小芒返回",
            [NSString stringWithFormat:
                @"自适应学习 · 成功策略已保存=%lu",
                (unsigned long)strategy]);
    }else{
        MangoBackMemoryInvalidate(
            learningKey,strategy);
    }
}

mangoBackLearningKey=nil;
mangoBackExecutedStrategy=MangoBackStrategyNone;

NSDictionary *ack=@{
    @"id":nonce,
    @"ok":@(changed),
    @"reason":reason
};

seen[@(YES)]=ack;
MangoGlobalWrite(MangoGlobalAckKey(bid,YES),ack,YES);
notify_post(MangoReturnAckNotification);
MangoDiagEvent(@"小芒返回",reason);
return;
 }
 __weak UIWindow *weakWindow=window;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)delays[attempt]*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoReturnObserveResult(bid,nonce,weakWindow,before,keyboard,seen,attempt+1);});
}
static void MangoGlobalReceiveLane(NSString *bid,BOOL back){
 if(!MangoReturnApp(bid))return;
 NSDictionary *r=MangoGlobalRead(MangoGlobalCommandKey(bid,back),back);
 static NSMutableDictionary *seen;if(!seen)seen=[NSMutableDictionary new];NSString *nonce=r[@"id"];double age=CACurrentMediaTime()-[r[@"at"] doubleValue];
 if(!nonce.length||![r[@"bid"] isEqual:bid]||age<0||age>(back?1.8:2.5))return;
NSDictionary *prior=seen[@(back)];

if([prior[@"id"] isEqual:nonce]){
    if([prior[@"pending"] boolValue])return;

    NSDictionary *persisted=MangoGlobalRead(
        MangoGlobalAckKey(bid,back),back);

    if(![persisted[@"id"] isEqual:nonce]){
        MangoGlobalWrite(
            MangoGlobalAckKey(bid,back),prior,back);
    }

    return;
}

static NSMutableSet<NSString *> *rejectedBackIDs;
if(!rejectedBackIDs){
    rejectedBackIDs=[NSMutableSet new];
}

if(back&&[r[@"action"] isEqual:@"back"]){
    if([rejectedBackIDs containsObject:nonce]){
        return;
    }

    if([prior[@"pending"] boolValue]){
        [rejectedBackIDs addObject:nonce];

        dispatch_after(
            dispatch_time(DISPATCH_TIME_NOW,
                          (int64_t)(3.0*NSEC_PER_SEC)),
            dispatch_get_main_queue(), ^{
                [rejectedBackIDs removeObject:nonce];
            });

        MangoDiagEvent(@"小芒返回",
            @"返回互斥保护 · 忽略重复请求");

        return;
    }
}
if(back){MangoReturnWrite(MangoBackReceiptKey(bid),@{@"id":nonce,@"pid":@(getpid()),@"at":@(CACurrentMediaTime())});}
MangoDiagEvent(@"全局通信",
  [NSString stringWithFormat:
   @"指令已接收 · action=%@ · id=%@ · age=%.3fs · state=%ld",
   r[@"action"]?:@"未知",
   nonce,
   age,
   (long)UIApplication.sharedApplication.applicationState]);
NSString *action=r[@"action"];UIWindow *candidate=MangoContentWindow();BOOL foreground=UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
 NSDictionary *focus=back?MangoReturnRead(@"focus"):nil;
 BOOL focusMatches=back&&[focus[@"bid"] isEqual:bid]&&[focus[@"id"] isEqual:mangoReturnFocusID]&&MangoReturnWindow(mangoLastRealTouchWindow)&&CACurrentMediaTime()-mangoLastRealTouchAt<30;
 BOOL requiresSession=back&&[r[@"split"] boolValue]&&[r[@"session"] length];
 BOOL sessionBack=requiresSession&&[r[@"focusPID"] intValue]==getpid();
 NSDictionary *localLive=sessionBack?MangoReturnRead(MangoReturnLiveKey(bid)):nil;
 CFTimeInterval localAge=CACurrentMediaTime()-[localLive[@"heartbeat"] doubleValue];
 BOOL sessionFocus=sessionBack&&UIApplication.sharedApplication.applicationState!=UIApplicationStateBackground&&[localLive[@"valid"] boolValue]&&[localLive[@"id"] isEqual:mangoReturnFocusID]&&
  [r[@"focus"] isEqual:mangoReturnFocusID]&&[localLive[@"pid"] intValue]==getpid()&&localAge>=0&&localAge<1.5&&MangoReturnWindow(mangoLastRealTouchWindow);
 BOOL hostedBack=back&&[r[@"split"] boolValue]&&(requiresSession?sessionFocus:(focusMatches&&[r[@"focus"] isEqual:mangoReturnFocusID]));
 if(hostedBack&&![r[@"sceneWindow"] length]&&!MangoCompactActiveScene(mangoLastRealTouchWindow)){UISceneActivationState state=mangoLastRealTouchWindow.windowScene.activationState;hostedBack=mangoLastRealTouchWindow.windowScene&&(sessionFocus||CACurrentMediaTime()-mangoLastRealTouchAt<([r[@"hostIdentity"] boolValue]?30:5))&&(state==UISceneActivationStateForegroundActive||(([r[@"hostIdentity"] boolValue]||([r[@"boundStructural"] boolValue]&&sessionFocus))&&state==UISceneActivationStateForegroundInactive));}
 BOOL switched=back&&[focus[@"at"] doubleValue]>[r[@"at"] doubleValue]&&![focus[@"bid"] isEqual:bid];
 UIWindow *compact=back&&[r[@"scenePID"] intValue]==getpid()?MangoReturnCompactWindow():nil;BOOL sceneMatches=compact&&[MangoDiagID(compact) isEqual:r[@"sceneWindow"]];
 UIWindow *w=switched?nil:(back&&[r[@"split"] boolValue])?(hostedBack?mangoLastRealTouchWindow:(!requiresSession&&sceneMatches)?compact:nil):(foreground?(focusMatches?mangoLastRealTouchWindow:candidate):nil);
 if(back&&mangoLastNoticeTouch>mangoLastRealTouchAt&&MangoReturnWindow(mangoLastNoticeWindow)&&CACurrentMediaTime()-mangoLastNoticeTouch<5){w=nil;MangoDiagEvent(@"小芒返回",@"当前通知浮层仍可见 · 不操作底层导航");}
 if(back){MangoDiagEvent(@"小芒返回",[NSString stringWithFormat:@"窗口路由 · split=%d · session=%d · touch=%@ · content=%@ · target=%@ · focus=%d · scene=%d", [r[@"split"] boolValue],sessionFocus,mangoLastRealTouchWindow?NSStringFromClass(mangoLastRealTouchWindow.class):@"无",candidate?NSStringFromClass(candidate.class):@"无",w?NSStringFromClass(w.class):@"无",focusMatches,sceneMatches]);}
 if(back&&w){UIViewController *leaf=MangoBackTopPreview(w)?:MangoBackLeaf(w,NULL,NULL);MangoDiagEvent(@"返回诊断",[NSString stringWithFormat:@"实时页面 · root=%@ · leaf=%@ · window=%@ · bounds=%@",NSStringFromClass(w.rootViewController.class),NSStringFromClass(leaf.class),MangoDiagID(w),NSStringFromCGRect(w.bounds)]);}
  BOOL keyboard=back&&w&&MangoBackKeyboardVisible(w);NSString *before=back&&w&&!keyboard?MangoBackFingerprint(w):nil;
 BOOL ok=NO;
 if([action isEqual:@"diagnostic"]){
  NSString *summary=[NSString stringWithFormat:MANGO_VERSION @" · %@ · App %@ · iOS %@\n手势：%@\n视频：%@\n运行：%@\n容器：%@\n启动：%@\n翻页：%@\n作品：%@\n倒计时：%@",bid,[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]?:@"未知",UIDevice.currentDevice.systemVersion,mangoGestureStatus?:@"—",mangoVideoStatus?:@"—",mangoDisplayLink?@"运行":@"停止",MangoDouyin()?mangoAWESurface:mangoTGProbe,mangoAWELastStart,mangoAWELastAdvance,mangoAWEContent,mangoHUDStatus];
   if(MangoDouyin()&&mangoModelProbe.length)summary=[summary stringByAppendingFormat:@"\n识别依据：%@",mangoModelProbe];
   summary=[summary stringByAppendingFormat:@"\n遮罩返回：%@",mangoBackTapDiagnostic];
   UIWindow *diagnosticWindow=MangoReturnWindow(mangoLastRealTouchWindow)?mangoLastRealTouchWindow:candidate;
   UIViewController *preview=MangoBackTopPreview(diagnosticWindow);
   UIViewController *visible=MangoBackLeaf(diagnosticWindow,NULL,NULL);
   summary=[summary stringByAppendingFormat:@"\n实时返回页面：%@ · leaf=%@ · 顶层预览=%@",diagnosticWindow?NSStringFromClass(diagnosticWindow.class):@"无",visible?NSStringFromClass(visible.class):@"无",preview?NSStringFromClass(preview.class):@"无"];
  NSDictionary *report=@{@"id":nonce,@"version":MANGO_VERSION,@"diagnostic":MANGO_DIAGNOSTIC_VERSION,@"build":MANGO_BUILD_NUMBER,@"sha":MANGO_BUILD_SHA,@"pid":@(getpid()),@"at":@(NSDate.date.timeIntervalSince1970),@"summary":summary};
  ok=MangoReturnWrite([@"diagnostic." stringByAppendingString:bid],report);
  if(!ok)MangoDiagEvent(@"运行诊断",@"实时诊断记录写入失败");
 }else if(w&&[action isEqual:@"back"]){
  // Reserve the nonce before executing, then acknowledge observed transition.
  seen[@(YES)]=@{
    @"id":nonce,
    @"pending":@YES
};

ok=MangoNativeBack(w);

if(ok){
    seen[@(YES)]=@{
        @"id":nonce,
        @"pending":@YES,
        @"learningKey":mangoBackLearningKey?:@"",
        @"strategy":@(mangoBackExecutedStrategy)
    };

    MangoReturnObserveResult(
        bid,nonce,w,before,keyboard,seen,0);
    return;
}

mangoBackLearningKey=nil;
mangoBackExecutedStrategy=MangoBackStrategyNone;
 }
 else if(w&&[action isEqual:@"stop"]){MangoSlideCancelPending();stop();ok=YES;}
 else if(w&&[action isEqual:@"start"]&&MangoOrdinaryAllowed()&&!MangoEditingWindow(w)&&!MangoNativeMenuActive()){
  NSInteger selected=[r[@"value"] integerValue];if([@[@0,@1,@4,@5,@6] containsObject:@(selected)]){
   mangoSessionMode=selected;mangoVideoOnly=NO;if([config()[@"selectionMissing"] boolValue])mangoSessionOptIn=YES;
   if(MangoNovelApp())[NSUserDefaults.standardUserDefaults setBool:selected==5 forKey:MangoNovelModeKey];
   if(MangoKuaishou())[NSUserDefaults.standardUserDefaults setInteger:selected forKey:@"MangoKSMode"];
   // Use the ordinary app's existing explicit start routine, not synthetic gestures.
   NSMutableDictionary *result=[NSMutableDictionary dictionary];[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoGlobalExplicitStart" object:w userInfo:@{@"result":result}];ok=[result[@"ok"] boolValue];
  }
 }
 NSString *reason=ok?@"已执行":!w?@"目标窗口不在前台":back?@"无可确认的安全返回路径":MangoEditingWindow(w)?@"编辑保护":MangoNativeMenuActive()?@"原生菜单保护":@"启动条件不满足";
 NSDictionary *ack=@{@"id":nonce,@"ok":@(ok),@"reason":reason};seen[@(back)]=ack;MangoGlobalWrite(MangoGlobalAckKey(bid,back),ack,back);if(back)notify_post(MangoReturnAckNotification);MangoDiagEvent(@"全局指令",[NSString stringWithFormat:@"%@ · %@",action?:@"未知",reason]);
}
static void MangoGlobalReceive(void){if(MangoDesktopProcess())return;NSString *bid=NSBundle.mainBundle.bundleIdentifier;if(!bid.length)return;
 MangoReminderKeyboardBootstrap(MangoContentWindow());
 static CFTimeInterval lastPresence=0;static NSDictionary *lastGeometry;CFTimeInterval now=CACurrentMediaTime();
 NSDictionary *geometry=MangoUIAppGeometry(MangoContentWindow());
 BOOL changed=geometry?![geometry isEqualToDictionary:lastGeometry]:lastGeometry!=nil;
 if(now-lastPresence>=2||(changed&&now-lastPresence>=.15)){
  lastPresence=now;lastGeometry=[geometry copy];
  NSMutableDictionary *record=[@{@"version":MANGO_VERSION,@"diagnostic":MANGO_DIAGNOSTIC_VERSION,@"build":MANGO_BUILD_NUMBER,@"sha":MANGO_BUILD_SHA,@"pid":@(getpid()),@"at":@(now),@"state":@(UIApplication.sharedApplication.applicationState)} mutableCopy];
  if(geometry)record[@"uiGeometry"]=geometry;
  BOOL saved=MangoReturnWrite([@"process." stringByAppendingString:bid],record);static NSInteger lastSaved=-1;if(lastSaved!=(NSInteger)saved){lastSaved=saved;MangoDiagEvent(@"全局通信",saved?@"进程心跳写入正常":@"进程心跳写入失败 · 检查共享目录");}}
 mangoStoreCacheGeneration++;MangoGlobalReceiveLane(bid,YES);MangoGlobalReceiveLane(bid,NO);
}


static void MangoPanelActivity(UIEvent *event){
 if(event.type!=UIEventTypeTouches)return;
 for(UITouch *t in event.allTouches)for(UIView *v=t.view;v;v=v.superview){
  NSMutableDictionary *state=objc_getAssociatedObject(v,&MangoPanelTouchKey);if(!state)continue;
  state[@"last"]=@(CACurrentMediaTime());
  NSHashTable *held=state[@"held"];if(t.phase==UITouchPhaseBegan||t.phase==UITouchPhaseMoved||t.phase==UITouchPhaseStationary)[held addObject:t];else [held removeObject:t];
  break;
 }
}

static void MangoPulseEvent(UIEvent *event){
 MangoPanelActivity(event);
 if(event.type!=UIEventTypeTouches||UIAccessibilityIsReduceMotionEnabled())return;
 for(UITouch *touch in event.allTouches){if(touch.phase!=UITouchPhaseEnded)continue;
  for(UIView *v=touch.view;v;v=v.superview){if(!objc_getAssociatedObject(v,&mangoPulseKey))continue;
   if(v.window){CAKeyframeAnimation *a=[CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];a.values=@[@1,@.99,@1.005,@1];a.keyTimes=@[@0,@.25,@.65,@1];a.duration=.18;[v.layer addAnimation:a forKey:@"MangoTapPulse"];}break;
  }
 }
}
@interface MangoGlassSheet : MangoUIHostController
@property(nonatomic,copy) NSString *message;
@property(nonatomic,strong) NSMutableArray<MangoGlassAction *> *actions;
@property(nonatomic,strong) NSMutableArray<UITextField *> *textFields;
@property(nonatomic,strong) UIVisualEffectView *card;
@property(nonatomic,strong) UIStackView *stack;
@property(nonatomic,strong) NSLayoutConstraint *heightRule;
@property(nonatomic,strong) NSLayoutConstraint *widthRule;
@property(nonatomic,strong) NSLayoutConstraint *panelCenterXRule,*panelCenterYRule;
@property(nonatomic) CGFloat fixedHeaderHeight;
@property(nonatomic) CGFloat returnRailWidth;
@property(nonatomic,strong) UIButton *sideReturnButton;
@property(nonatomic,weak) MangoReturnScrollView *returnScroll;
- (UIButton *)installSideReturn:(SEL)action;
- (void)setSideReturnVisible:(BOOL)visible;
@property(nonatomic) BOOL closing;
@property(nonatomic) BOOL compactChoices;
+ (instancetype)alertControllerWithTitle:(NSString *)title message:(NSString *)message preferredStyle:(UIAlertControllerStyle)style;
- (void)addAction:(MangoGlassAction *)action;
- (void)addTextFieldWithConfigurationHandler:(void (^)(UITextField *))handler;
@end
static UIView *MangoCredits(void){
 UILabel *dev=[UILabel new];dev.text=@"开发者 · 果妹";dev.font=[UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];dev.textColor=[UIColor colorWithRed:.66 green:.25 blue:.43 alpha:1];dev.textAlignment=NSTextAlignmentCenter;
 UILabel *tester=[UILabel new];tester.text=@"首位参与测试人员《落秋》";tester.font=[UIFont systemFontOfSize:9 weight:UIFontWeightRegular];tester.textColor=[UIColor colorWithRed:.53 green:.39 blue:.47 alpha:1];tester.textAlignment=NSTextAlignmentCenter;
 UIStackView *credits=[[UIStackView alloc]initWithArrangedSubviews:@[dev,tester]];credits.axis=UILayoutConstraintAxisVertical;credits.spacing=1;credits.userInteractionEnabled=NO;return credits;
}
@implementation MangoGlassSheet
+ (instancetype)alertControllerWithTitle:(NSString *)title message:(NSString *)message preferredStyle:(UIAlertControllerStyle)style{
 (void)style;MangoGlassSheet *s=[self new];s.title=title;s.message=message;
 s.actions=[NSMutableArray array];s.textFields=[NSMutableArray array];
 s.modalPresentationStyle=UIModalPresentationOverFullScreen;s.modalTransitionStyle=UIModalTransitionStyleCrossDissolve;
 return s;
}
- (void)addAction:(MangoGlassAction *)action{if(action)[self.actions addObject:action];}
- (void)addTextFieldWithConfigurationHandler:(void (^)(UITextField *))handler{
 UITextField *f=[UITextField new];if(handler)handler(f);[self.textFields addObject:f];
}
- (UILabel *)textLabel:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor *)color{
 UILabel *l=[UILabel new];l.text=text;l.numberOfLines=0;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;return l;
}
- (void)viewDidLoad{
 [super viewDidLoad];
 self.view.backgroundColor=UIColor.clearColor;
 self.card=[[UIVisualEffectView alloc]initWithEffect:nil];self.card.contentView.backgroundColor=[UIColor colorWithRed:1 green:.96 blue:.98 alpha:.98];
 self.card.translatesAutoresizingMaskIntoConstraints=NO;
 self.card.layer.cornerRadius=28;self.card.layer.cornerCurve=kCACornerCurveContinuous;self.card.clipsToBounds=YES;
 self.card.layer.borderWidth=.7;self.card.layer.borderColor=[UIColor colorWithWhite:1 alpha:.65].CGColor;
 UIView *canvas=MangoUIPanelCanvas(self.view);[canvas addSubview:self.card];
 // The same rectangle drives both fitting and position. Do not combine a
 // rotated window's computed landscape height with portrait safe-area rules.
 self.heightRule=[self.card.heightAnchor constraintEqualToConstant:440];
 self.widthRule=[self.card.widthAnchor constraintEqualToConstant:340];
 self.panelCenterXRule=[self.card.centerXAnchor constraintEqualToAnchor:canvas.leadingAnchor];
 self.panelCenterYRule=[self.card.centerYAnchor constraintEqualToAnchor:canvas.topAnchor];
 CGRect initial=canvas.bounds;
 self.panelCenterXRule.constant=CGRectGetMidX(initial)-CGRectGetMinX(initial);
 self.panelCenterYRule.constant=CGRectGetMidY(initial)-CGRectGetMinY(initial);
 [NSLayoutConstraint activateConstraints:@[self.heightRule,self.widthRule,self.panelCenterXRule,self.panelCenterYRule]];
 UIView *wash=[UIView new];wash.translatesAutoresizingMaskIntoConstraints=NO;wash.userInteractionEnabled=NO;
 wash.backgroundColor=[UIColor colorWithRed:.96 green:.74 blue:.88 alpha:.13];[self.card.contentView addSubview:wash];
 MangoReturnScrollView *scroll=[MangoReturnScrollView new];self.returnScroll=scroll;scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.showsVerticalScrollIndicator=NO;
 scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;[self.card.contentView addSubview:scroll];
 self.stack=[UIStackView new];self.stack.axis=UILayoutConstraintAxisVertical;self.stack.spacing=9;self.stack.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:self.stack];
 [NSLayoutConstraint activateConstraints:@[
  [wash.leadingAnchor constraintEqualToAnchor:self.card.contentView.leadingAnchor],[wash.trailingAnchor constraintEqualToAnchor:self.card.contentView.trailingAnchor],
  [wash.topAnchor constraintEqualToAnchor:self.card.contentView.topAnchor],[wash.bottomAnchor constraintEqualToAnchor:self.card.contentView.bottomAnchor],
  [scroll.leadingAnchor constraintEqualToAnchor:self.card.contentView.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:self.card.contentView.trailingAnchor],
  [scroll.topAnchor constraintEqualToAnchor:self.card.contentView.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:self.card.contentView.bottomAnchor],
  [self.stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:18],
  [self.stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-18],
  [self.stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
  [self.stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-18],
  [self.stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-36]]];
 UILabel *tag=[self textLabel:@"MANGO  ·  芒果设置" size:11 weight:UIFontWeightSemibold color:[UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits){
  return traits.userInterfaceStyle==UIUserInterfaceStyleDark?[UIColor colorWithRed:1 green:.71 blue:.86 alpha:1]:[UIColor colorWithRed:.57 green:.24 blue:.47 alpha:1];
 }]];
 UILabel *heading=[self textLabel:self.title?:@"设置" size:24 weight:UIFontWeightBold color:UIColor.labelColor];
 [self.stack addArrangedSubview:tag];[self.stack addArrangedSubview:heading];
 [self.stack setCustomSpacing:2 afterView:tag];
 if(self.message.length){
  UILabel *body=[self textLabel:self.message size:13 weight:UIFontWeightRegular color:UIColor.secondaryLabelColor];
  [self.stack addArrangedSubview:body];[self.stack setCustomSpacing:14 afterView:body];
 }
 for(UITextField *field in self.textFields){
  UILabel *caption=[self textLabel:field.placeholder?:@"数值" size:12 weight:UIFontWeightMedium color:UIColor.secondaryLabelColor];
  [self.stack addArrangedSubview:caption];
  field.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;field.borderStyle=UITextBorderStyleRoundedRect;
  field.textColor=UIColor.labelColor;field.font=[UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightMedium];
  field.clearButtonMode=UITextFieldViewModeWhileEditing;[field.heightAnchor constraintEqualToConstant:44].active=YES;
  [self.stack addArrangedSubview:field];[self.stack setCustomSpacing:12 afterView:field];
 }
 NSUInteger i=0;UIStackView *choiceRow=nil;
 for(MangoGlassAction *action in self.actions){
  UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.tag=(NSInteger)i++;
  BOOL cancel=action.style==UIAlertActionStyleCancel,destructive=action.style==UIAlertActionStyleDestructive;
  b.layer.cornerRadius=15;b.layer.cornerCurve=kCACornerCurveContinuous;
  b.backgroundColor=cancel?UIColor.tertiarySystemFillColor:[UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits){
   return traits.userInterfaceStyle==UIUserInterfaceStyleDark?[UIColor colorWithRed:.35 green:.20 blue:.31 alpha:.9]:[UIColor colorWithRed:1 green:.88 blue:.94 alpha:.92];
  }];
  UIColor *ink=cancel?UIColor.secondaryLabelColor:destructive?UIColor.systemRedColor:[UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits){
   return traits.userInterfaceStyle==UIUserInterfaceStyleDark?[UIColor colorWithRed:1 green:.83 blue:.93 alpha:1]:[UIColor colorWithRed:.36 green:.17 blue:.32 alpha:1];
  }];
  [b setTitle:action.title forState:UIControlStateNormal];[b setTitleColor:ink forState:UIControlStateNormal];
  b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
  b.titleLabel.numberOfLines=0;b.titleLabel.textAlignment=NSTextAlignmentCenter;b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;
  // Keep the button's minimum height and avoid deprecated UIButton insets.
  b.titleLabel.lineBreakMode=NSLineBreakByWordWrapping;
  [b.heightAnchor constraintGreaterThanOrEqualToConstant:43].active=YES;
  [b addTarget:self action:@selector(choose:) forControlEvents:UIControlEventTouchUpInside];
  if(self.compactChoices&&!cancel&&i<=6){if(!choiceRow||choiceRow.arrangedSubviews.count>=3){choiceRow=[UIStackView new];choiceRow.axis=UILayoutConstraintAxisHorizontal;choiceRow.distribution=UIStackViewDistributionFillEqually;choiceRow.spacing=8;[self.stack addArrangedSubview:choiceRow];}[choiceRow addArrangedSubview:b];if([action.title hasPrefix:@"✓ "]){b.layer.borderWidth=1.2;b.layer.borderColor=[UIColor colorWithRed:.86 green:.39 blue:.59 alpha:.75].CGColor;}}else [self.stack addArrangedSubview:b];
 }
 [self.stack addArrangedSubview:MangoCredits()];
 for(MangoGlassAction *action in self.actions)if(action.style==UIAlertActionStyleCancel){[self installSideReturn:@selector(returnFromSheet)];break;}
}
- (UIButton *)installSideReturn:(SEL)action{
 if(self.sideReturnButton)return self.sideReturnButton;
 MangoReturnScrollView *scroll=self.returnScroll;UIView *host=self.card.contentView;if(!scroll||!host)return nil;
 for(NSLayoutConstraint *c in host.constraints)if(c.firstItem==scroll&&c.firstAttribute==NSLayoutAttributeTrailing&&c.secondItem==host){c.constant=-MangoReturnRailWidth;break;}
 self.returnRailWidth=MangoReturnRailWidth;UIButton *button=MangoCreateSideReturn(self,action);[host addSubview:button];self.sideReturnButton=button;scroll.sideReturn=button;
 [self.view setNeedsLayout];return button;
}
- (void)setSideReturnVisible:(BOOL)visible{
 MangoReturnScrollView *scroll=self.returnScroll;UIView *host=self.card.contentView;
 if(!self.sideReturnButton||!scroll||!host)return;
 self.sideReturnButton.hidden=!visible;self.returnRailWidth=visible?MangoReturnRailWidth:0;
 for(NSLayoutConstraint *c in host.constraints)if(c.firstItem==scroll&&c.firstAttribute==NSLayoutAttributeTrailing&&c.secondItem==host){c.constant=-self.returnRailWidth;break;}
 [self.view setNeedsLayout];[scroll setNeedsLayout];
}
- (void)returnFromSheet{
 NSUInteger index=[self.actions indexOfObjectPassingTest:^BOOL(MangoGlassAction *a,NSUInteger i,BOOL *stop){return a.style==UIAlertActionStyleCancel;}];
 if(index!=NSNotFound){UIButton *b=[UIButton new];b.tag=(NSInteger)index;[self choose:b];}
}
- (void)viewDidLayoutSubviews{
 [super viewDidLayoutSubviews];
 CGRect full=MangoUIPanelViewport(self.view,NO),safe=MangoUIPanelViewport(self.view,YES);
 if(!MangoUIRectOK(full)||!MangoUIRectOK(safe))return;
 CGFloat width=MangoUIPanelWidth(full,580),available=MAX(1,safe.size.height-16);
 if(fabs(self.widthRule.constant-width)>.5)self.widthRule.constant=width;
 CGSize fit=[self.stack systemLayoutSizeFittingSize:CGSizeMake(MAX(1,width-36-self.returnRailWidth),UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
 CGFloat target=MAX(1,MIN(available,MIN(620,MAX(170,fit.height+38+self.fixedHeaderHeight))));
 UIView *canvas=MangoUIPanelCanvas(self.view);CGFloat cx=CGRectGetMidX(safe)-CGRectGetMinX(canvas.bounds),cy=CGRectGetMidY(safe)-CGRectGetMinY(canvas.bounds);
 if(fabs(self.panelCenterXRule.constant-cx)>.5)self.panelCenterXRule.constant=cx;
 if(fabs(self.panelCenterYRule.constant-cy)>.5)self.panelCenterYRule.constant=cy;
 if(fabs(self.heightRule.constant-target)>.5)self.heightRule.constant=target;
 // Resolve the same canvas/card constraint transaction before measuring
 // the rail or publishing diagnostics. The root is UIKit-managed.
 [canvas setNeedsLayout];[canvas layoutIfNeeded];[self.card layoutIfNeeded];
 MangoUpdateSideReturn(self.sideReturnButton,self.returnScroll);
 MangoUIPanelLayoutLog(self,safe,self.card,self.returnScroll);
}
- (void)choose:(UIButton *)sender{
 if(self.closing||sender.tag<0||(NSUInteger)sender.tag>=self.actions.count)return;
 self.closing=YES;[self.view endEditing:YES];
 MangoGlassAction *action=self.actions[(NSUInteger)sender.tag];
 // Preserve the sheet (including its input fields) until its original handler runs.
 [self dismissViewControllerAnimated:YES completion:^{
  if(action.handler)action.handler(action);
  self.closing=NO;
 }];
}
@end

static UIButton *MangoPanelCountdown(UIViewController *owner,BOOL (^home)(void),void (^close)(void)){

    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
    b.translatesAutoresizingMaskIntoConstraints=NO;
    b.backgroundColor=[UIColor colorWithRed:1 green:.83 blue:.91 alpha:.92];
    b.layer.cornerRadius=13;
    b.layer.borderWidth=.7;
    b.layer.borderColor=UIColor.whiteColor.CGColor;
    b.tintColor=[UIColor colorWithRed:.65 green:.20 blue:.42 alpha:1];
    b.titleLabel.font=[UIFont monospacedDigitSystemFontOfSize:10 weight:UIFontWeightSemibold];
    b.accessibilityLabel=@"控制面板自动关闭倒计时";

    [b.widthAnchor constraintEqualToConstant:58].active=YES;
    [b.heightAnchor constraintEqualToConstant:26].active=YES;

    NSMutableDictionary *state=[@{
        @"last":@(CACurrentMediaTime()-1.0),
        @"held":[NSHashTable weakObjectsHashTable]
    } mutableCopy];

    objc_setAssociatedObject(owner.view,&MangoPanelTouchKey,state,OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    __weak UIViewController *weakOwner=owner;
    __weak UIButton *weakButton=b;

    __block NSInteger setting=-1;
    __block double remaining=0;
    __block double previous=CACurrentMediaTime();

    __block BOOL wasHome=NO;
    __block BOOL wasPaused=NO;
    __block BOOL expired=NO;

    void (^setSeconds)(NSInteger)=^(NSInteger seconds){

        [[MangoCareStore shared] setInteger:seconds forKey:@"MangoPanelCloseSeconds"];

        setting=-1;
        expired=NO;

        MangoDiagEvent(@"面板倒计时",
            [NSString stringWithFormat:@"配置 %ld秒",(long)seconds]);
    };

    [b addAction:[UIAction actionWithHandler:^(UIAction *a){

        UIViewController *vc=weakOwner;

        if(!vc||vc.presentedViewController)return;

        MangoGlassSheet *menu=[MangoGlassSheet
            alertControllerWithTitle:@"自动关闭控制面板"
            message:@"仅在控制面板首页空闲时计时"
            preferredStyle:UIAlertControllerStyleAlert];

        NSInteger chosen=[[MangoCareStore shared]
            integerForKey:@"MangoPanelCloseSeconds"];

        menu.compactChoices=YES;

        for(NSNumber *n in @[@0,@5,@10,@15,@30,@60]){

            NSInteger value=n.integerValue;

            NSString *name=value
                ?[NSString stringWithFormat:@"%ld 秒",(long)value]
                :@"关闭";

            [menu addAction:[MangoGlassAction
                actionWithTitle:chosen==value
                    ?[NSString stringWithFormat:@"✓ %@",name]
                    :name
                style:UIAlertActionStyleDefault
                handler:^(MangoGlassAction *x){
                    setSeconds(value);
                }]];
        }

        [menu addAction:[MangoGlassAction
            actionWithTitle:@"自定义"
            style:UIAlertActionStyleDefault
            handler:^(MangoGlassAction *x){

                dispatch_async(dispatch_get_main_queue(),^{

                    UIViewController *v=weakOwner;
                    if(!v)return;

                    MangoGlassSheet *custom=[MangoGlassSheet
                        alertControllerWithTitle:@"自定义关闭时间"
                        message:@"输入 1–3600 秒"
                        preferredStyle:UIAlertControllerStyleAlert];

                    [custom addTextFieldWithConfigurationHandler:^(UITextField *field){
                        field.keyboardType=UIKeyboardTypeNumberPad;
                        field.placeholder=@"秒";
                    }];

                    __weak MangoGlassSheet *wc=custom;

                    [custom addAction:[MangoGlassAction
                        actionWithTitle:@"确定"
                        style:UIAlertActionStyleDefault
                        handler:^(MangoGlassAction *y){

                            NSInteger value=wc.textFields.firstObject.text.integerValue;

                            if(value>=1&&value<=3600){
                                setSeconds(value);
                            }
                        }]];

                    [custom addAction:[MangoGlassAction
                        actionWithTitle:@"取消"
                        style:UIAlertActionStyleCancel
                        handler:nil]];

                    [v presentViewController:custom animated:YES completion:nil];
                });
            }]];

        [menu addAction:[MangoGlassAction
            actionWithTitle:@"取消"
            style:UIAlertActionStyleCancel
            handler:nil]];

        [vc presentViewController:menu animated:YES completion:nil];

    }] forControlEvents:UIControlEventTouchUpInside];

    NSTimer *timer=[NSTimer timerWithTimeInterval:.25 repeats:YES block:^(NSTimer *t){

        UIViewController *vc=weakOwner;
        UIButton *button=weakButton;

        if(!vc||!button){
            [t invalidate];
            return;
        }

        double now=CACurrentMediaTime();
        double dt=MAX(0,MIN(.5,now-previous));

        previous=now;

        NSInteger value=MAX(0,MIN(3600,
            [[MangoCareStore shared] integerForKey:@"MangoPanelCloseSeconds"]));

        BOOL homepage=home();

        button.hidden=!homepage||vc.presentedViewController!=nil;

        BOOL visible=vc.viewIfLoaded.window&&!vc.viewIfLoaded.window.hidden;

        BOOL eligible=homepage
            &&visible
            &&!vc.presentedViewController
            &&!vc.isBeingDismissed
            &&!mangoMemoPreviewOpen
            &&!mangoMemoFileShareOpen;

        if(setting!=value||(!wasHome&&homepage)){

            setting=value;
            remaining=value;
            expired=NO;
            dt=0;

            if(value&&homepage){
                MangoDiagEvent(@"面板倒计时",@"首页计时开始");
            }
        }

        wasHome=homepage;

        BOOL paused=!eligible
            ||[(NSHashTable *)state[@"held"] count]>0
            ||now-[state[@"last"] doubleValue]<.7;

        if(value&&paused!=wasPaused){

            MangoDiagEvent(@"面板倒计时",
                paused?@"暂停":@"恢复");
        }

        wasPaused=paused;

        if(value&&!paused&&!expired){
            remaining=MAX(0,remaining-dt);
        }

        NSString *title=!value
            ?@"关·OFF"
            :[NSString stringWithFormat:@"关 %ld秒",(long)ceil(remaining)];

        if(![button.currentTitle isEqual:title]){
            [button setTitle:title forState:UIControlStateNormal];
        }

        if(value&&!paused&&!expired&&remaining<=0){

            expired=YES;

            MangoDiagEvent(@"面板倒计时",@"到期关闭首页");

            close();

            [t invalidate];
        }

    }];

    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];

    NSInteger initialSeconds=MAX(0,MIN(3600,
        [[MangoCareStore shared] integerForKey:@"MangoPanelCloseSeconds"]));

    NSString *initialTitle=initialSeconds>0
        ?[NSString stringWithFormat:@"关 %ld秒",(long)initialSeconds]
        :@"关·OFF";

    [b setTitle:initialTitle forState:UIControlStateNormal];

    return b;
}

@interface MangoVideoControlWindow : UIWindow
@property(nonatomic) BOOL editingKey;
@property(nonatomic,weak) UIWindow *previousKey;
@property(nonatomic,weak) UIView *inputTarget;
@property(nonatomic,strong) NSMapTable<UIWindow *,NSNumber *> *menuLevels;
@property(nonatomic) NSUInteger inputGeneration;
@property(nonatomic) BOOL inputRetrying;
@property(nonatomic) UIWindowLevel inputSavedWindowLevel;
@property(nonatomic) BOOL inputLevelAdjusted;
- (void)restoreInputKey;
- (void)syncInputMenu;
- (void)acquireInput:(UIView *)input retry:(BOOL)retry;
@end

#import "MangoCareMemoUI.h"

@implementation MangoVideoControlWindow

- (BOOL)canBecomeKeyWindow {
    return self.editingKey;
}

- (void)restoreMenuLevels {
    for (UIWindow *w in self.menuLevels) {
        NSNumber *level = [self.menuLevels objectForKey:w];
        if (level && w.windowLevel == self.windowLevel + 1) {
            w.windowLevel = level.doubleValue;
        }
    }
    [self.menuLevels removeAllObjects];
}

- (void)restoreInputKey {
    if (!self.editingKey) return;

    self.inputGeneration++;
    self.inputRetrying = NO;

    [self restoreMenuLevels];

    UIView *input = self.inputTarget;
    if (input.isFirstResponder) {
        [input resignFirstResponder];
    }

    self.inputTarget = nil;

    if (self.inputLevelAdjusted) {
        self.windowLevel = self.inputSavedWindowLevel;
        self.inputLevelAdjusted = NO;
    }

    self.editingKey = NO;

    UIWindow *previous = self.previousKey;
    self.previousKey = nil;

    if (self.isKeyWindow) {
        [self resignKeyWindow];

        if (previous && !previous.hidden &&
            previous.windowScene == self.windowScene) {
            [previous makeKeyWindow];
        }
    }

    MangoDiagEvent(@"键盘焦点",
                   @"编辑会话结束 · 已恢复窗口层级及焦点");
}

- (void)acquireInput:(UIView *)input retry:(BOOL)retry {
    if (!input || input.window != self ||
        self.hidden || !input.userInteractionEnabled) return;

    if (!self.editingKey) {
        for (UIWindow *w in self.windowScene.windows) {
            if (w.isKeyWindow && w != self && !w.hidden) {
                self.previousKey = w;
                break;
            }
        }
    }

    self.editingKey = YES;
    self.inputTarget = input;
    NSUInteger generation = ++self.inputGeneration;

    if (!self.inputLevelAdjusted) {
        [self restoreMenuLevels];
        self.inputSavedWindowLevel = self.windowLevel;
        self.inputLevelAdjusted = YES;
self.windowLevel = self.inputSavedWindowLevel;

        MangoDiagEvent(@"键盘层级",
            [NSString stringWithFormat:
                @"进入编辑 · 原层级=%.0f · 当前层级=%.0f",
                self.inputSavedWindowLevel,
                self.windowLevel]);
    }

    if (!self.isKeyWindow) {
        [self makeKeyWindow];
    }

    if (retry && input.isFirstResponder) {
        [input resignFirstResponder];
    }

    BOOL success = [input becomeFirstResponder];

    if (success) {
        [input reloadInputViews];
    }
 MangoDiagEvent(@"键盘焦点",[NSString stringWithFormat:@"%@ key=%d first=%d result=%d retry=%d scene=%ld · %@",NSStringFromClass(input.class),self.isKeyWindow,input.isFirstResponder,success,retry,(long)self.windowScene.activationState,MangoDiagWindow(self)]);
 __weak typeof(self) weakSelf=self;__weak UIView *weakInput=input;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
  MangoVideoControlWindow *s=weakSelf;UIView *v=weakInput;if(!s||!v||s.inputGeneration!=generation||s.inputTarget!=v||!s.editingKey||v.window!=s||s.hidden)return;
  BOOL shown=MangoKeyboardVisibleIn(s);CGRect guide=s.keyboardLayoutGuide.layoutFrame;NSMutableArray *hosts=[NSMutableArray new];
  for(UIScene *scene in UIApplication.sharedApplication.connectedScenes)if([scene isKindOfClass:UIWindowScene.class])for(UIWindow *kw in ((UIWindowScene *)scene).windows){NSString *name=NSStringFromClass(kw.class).lowercaseString;if([name containsString:@"keyboard"]||[name containsString:@"kbhost"]||[name containsString:@"texteffects"])if(hosts.count<12)[hosts addObject:[NSString stringWithFormat:@"%@ level=%.0f key=%d hidden=%d scene=%ld",NSStringFromClass(kw.class),kw.windowLevel,kw.isKeyWindow,kw.hidden,(long)scene.activationState]];}
  MangoDiagEvent(@"键盘会话",[NSString stringWithFormat:@"实际显示=%d guide=%.0f key=%d first=%d retry=%d hosts=%@",shown,guide.size.height,s.isKeyWindow,v.isFirstResponder,retry,[hosts componentsJoinedByString:@"; "]]);
  if(shown||retry||s.inputRetrying)return;if(!s.isKeyWindow){MangoDiagEvent(@"键盘会话",@"焦点被其他窗口占用 · 不强制抢占");return;}
  s.inputRetrying=YES;[v resignFirstResponder];
  dispatch_async(dispatch_get_main_queue(),^{MangoVideoControlWindow *live=weakSelf;UIView *target=weakInput;if(!live||!target||live.inputGeneration!=generation||live.inputTarget!=target||!live.editingKey||target.window!=live||!live.isKeyWindow){if(live)live.inputRetrying=NO;return;}live.inputRetrying=NO;[live acquireInput:target retry:YES];});
 });
}
- (void)syncInputMenu{
 UIView *input=self.inputTarget;if(!self.editingKey||!input||input.window!=self||!input.isFirstResponder){[self restoreMenuLevels];return;}
 if(!self.menuLevels)self.menuLevels=[NSMapTable weakToStrongObjectsMapTable];
 for(UIWindow *w in self.windowScene.windows){if(w==self||w.hidden||w.alpha<.01||MangoVideoControlOwns(w))continue;
 NSString *name=NSStringFromClass(w.class).lowercaseString;BOOL dedicated=[name containsString:@"editmenu"]||[name containsString:@"calloutbar"]||[name containsString:@"contextmenu"]||[name containsString:@"menuwindow"];BOOL menu=dedicated&&MangoNativeMenuClass(w);
 if(!menu&&([name containsString:@"texteffects"]||[name containsString:@"textselection"])){NSMutableArray *q=[NSMutableArray arrayWithArray:w.subviews];NSUInteger n=0;while(q.count&&n++<150){UIView *v=q.lastObject;[q removeLastObject];if(v.hidden||v.alpha<.05)continue;NSString *c=NSStringFromClass(v.class).lowercaseString;if([c containsString:@"editmenu"]||[c containsString:@"calloutbar"]){menu=YES;break;}[q addObjectsFromArray:v.subviews];}}
 if(menu&&w.windowLevel<=self.windowLevel){if(![self.menuLevels objectForKey:w])[self.menuLevels setObject:@(w.windowLevel) forKey:w];w.windowLevel=self.windowLevel+1;MangoDiagEvent(@"编辑菜单",[NSString stringWithFormat:@"原生菜单临时置于输入面板上方 · %@",MangoDiagWindow(w)]);}
 }
 for(UIWindow *w in self.menuLevels.keyEnumerator.allObjects)if(w.hidden||w.alpha<.01){NSNumber *old=[self.menuLevels objectForKey:w];if(w.windowLevel==self.windowLevel+1)w.windowLevel=old.doubleValue;[self.menuLevels removeObjectForKey:w];}
}
- (void)sendEvent:(UIEvent *)event {
    UIView *input = nil;

    if (event.type == UIEventTypeTouches) {
        for (UITouch *touch in event.allTouches) {
            if (touch.phase != UITouchPhaseBegan || touch.window != self) continue;
            if (touch.view && touch.view.window != self) continue;

            UIView *hit = touch.view ?:
                [self hitTest:[touch locationInView:self]
                    withEvent:event];

            for (UIView *v = hit; v; v = v.superview) {
                BOOL textField =
                    [v isKindOfClass:UITextField.class] &&
                    ((UITextField *)v).enabled;

                BOOL textView =
                    [v isKindOfClass:UITextView.class] &&
                    ((UITextView *)v).editable;

                if (textField || textView) {
                    input = v;
                    break;
                }
            }

            if (input) break;
        }
    }

    if (input && input.window == self) {
        if (!self.editingKey) {
            for (UIWindow *w in self.windowScene.windows) {
                if (w != self && w.isKeyWindow && !w.hidden) {
                    self.previousKey = w;
                    break;
                }
            }
        }

        self.editingKey = YES;
        self.inputTarget = input;
        self.inputGeneration++;
        self.inputRetrying = NO;

        if (!self.inputLevelAdjusted) {
            [self restoreMenuLevels];
            self.inputSavedWindowLevel = self.windowLevel;
            self.inputLevelAdjusted = YES;
self.windowLevel = self.inputSavedWindowLevel;
        }

        if (!self.isKeyWindow) {
            [self makeKeyWindow];
        }

        MangoDiagEvent(@"原生输入",
            [NSString stringWithFormat:
                @"准备输入 %@ · key=%d",
                NSStringFromClass(input.class),
                self.isKeyWindow]);
    }

    [super sendEvent:event];

    if (input) {
        __weak typeof(self) weakSelf = self;
        __weak UIView *weakInput = input;
        NSUInteger generation = self.inputGeneration;

        dispatch_after(
            dispatch_time(DISPATCH_TIME_NOW,
                          500 * NSEC_PER_MSEC),
            dispatch_get_main_queue(), ^{

            MangoVideoControlWindow *s = weakSelf;
            UIView *v = weakInput;

            if (!s || !v ||
                s.inputGeneration != generation ||
                s.inputTarget != v ||
                v.window != s ||
                !s.editingKey) return;

            MangoDiagEvent(@"原生输入",
                [NSString stringWithFormat:
                    @"UIKit 输入结果 · key=%d first=%d keyboard=%d",
                    s.isKeyWindow,
                    v.isFirstResponder,
                    MangoKeyboardVisibleIn(s)]);

            if (!v.isFirstResponder && s.isKeyWindow) {
                BOOL success = [v becomeFirstResponder];

                MangoDiagEvent(@"原生输入",
                    [NSString stringWithFormat:
                        @"补充焦点请求 · result=%d",
                        success]);
            }
        });
    }

    [self syncInputMenu];
}
- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)event{
 if(self.hidden||self.alpha<.05||!self.userInteractionEnabled)return nil;
 UIViewController *vc=self.rootViewController;while(vc.presentedViewController&&!vc.presentedViewController.isBeingDismissed)vc=vc.presentedViewController;
 UIView *root=vc.viewIfLoaded;if(!root||root.hidden||root.window!=self)return nil;
 if([NSStringFromClass(vc.class) isEqualToString:@"MangoQuickPanel"]||[vc isKindOfClass:MangoGlassSheet.class]){UIView *hit=[root hitTest:[self convertPoint:p toView:root] withEvent:event];return hit&&hit!=root&&[hit isDescendantOfView:root]?hit:nil;}
 return [super hitTest:p withEvent:event];
}
@end
static MangoVideoControlWindow *mangoVideoControlHost;
static BOOL MangoReminderOwnKeyboard(void){return MangoGlobalReminderProcess()&&mangoVideoControlHost.editingKey&&mangoVideoControlHost.inputTarget.isFirstResponder;}
static BOOL mangoVideoControlClosing=NO;
static BOOL MangoControlSettingsBlocks(void){
 if(!MangoVideoControlVisible())return mangoMemoSettingsOpen;
 // Only actual media editors, pickers and share surfaces are protected.
 UIViewController *vc=mangoVideoControlHost.rootViewController;
 while(vc){if(MangoImageEditClass(vc)||MangoProtectedMediaClass(vc,NSBundle.mainBundle.bundleIdentifier))return YES;vc=vc.presentedViewController;}
 return NO;
}
static void MangoCloseVideoControl(void){
 if(!mangoVideoControlHost)return;
 MangoVideoControlWindow *host=mangoVideoControlHost;
 mangoVideoControlHost=nil;mangoVideoControlWindow=nil;mangoVideoControlSource=nil;
 mangoVideoControlClosing=YES;[host endEditing:YES];[host restoreInputKey];host.hidden=YES;
 dispatch_async(dispatch_get_main_queue(),^{host.rootViewController=nil;mangoVideoControlClosing=NO;});
 mangoMemoSettingsOpen=NO;
 MangoDiagEvent(@"控制面板",[NSString stringWithFormat:@"关闭完成 · 窗口#%@ · 不重置时钟",MangoDiagID(host)]);
}
@interface MangoQuickPanel : MangoUIHostController
@property(nonatomic,copy) NSString *targetBid;
@property(nonatomic) NSInteger chosenMode,baseMode;
@property(nonatomic,strong) UISwitch *timedChoice;
@property(nonatomic,strong) UIView *speedRow;
@property(nonatomic,strong) UILabel *speedCaption;
@property(nonatomic) double seconds;
@property(nonatomic,copy) NSString *diagnostics;
@property(nonatomic,copy) void (^launch)(NSInteger);
@property(nonatomic,copy) void (^testShare)(void);
@property(nonatomic,strong) UIButton *startButton;
@property(nonatomic,strong) MangoGlassToggle *currentAppSwitch;
@property(nonatomic,strong) UIVisualEffectView *glassCard;
@property(nonatomic,strong) UISegmentedControl *choices;
@property(nonatomic,strong) UILabel *hint;
@property(nonatomic,strong) UIButton *timerEntry;
@property(nonatomic,strong) UIButton *shareEntry;
@property(nonatomic,strong) UIStackView *timerPage;
@property(nonatomic,copy) NSArray<UIView *> *mainRows;
@property(nonatomic,strong) NSArray<UIButton *> *timerPresets;
@property(nonatomic,strong) UIButton *timerCustom;
@property(nonatomic,strong) UILabel *timerValue;
@property(nonatomic) double timerDraft;
@property(nonatomic) BOOL editingTimer;
@property(nonatomic,strong) UISwitch *watchChoice;
@property(nonatomic,strong) UILabel *watchNote;
@property(nonatomic,strong) UIButton *fixedBack;
@property(nonatomic,strong) UILabel *fixedTitle;
@property(nonatomic,weak) UIScrollView *panelScroll;
@property(nonatomic,strong) NSLayoutConstraint *panelScrollTrailing;
@property(nonatomic,weak) UIStackView *contentStack;
@end
@implementation MangoQuickPanel
- (NSString *)panelBid{return self.targetBid?:NSBundle.mainBundle.bundleIdentifier;}
- (BOOL)panelNovel{return [@[@"com.dragon.read",@"com.yueyou.cyreader",@"m.qidian.QDReaderAppStore",@"com.tencent.qqreaderiphone"] containsObject:[self panelBid]];}
- (BOOL)panelDouyin{return [[self panelBid] isEqual:@"com.ss.iphone.ugc.Aweme"];}
- (BOOL)panelKuaishou{return [@[@"com.smile.gifmaker",@"com.jiangjia.gif",@"com.kuaishou.nebula"] containsObject:[self panelBid]];}
- (BOOL)panelPhotos{return [[self panelBid] isEqual:@"com.apple.mobileslideshow"];}
- (BOOL)panelWatch{id v=MangoAppOption([self panelBid],@"watch");return !v||[v boolValue];}
- (BOOL)panelAd{id v=MangoAppOption([self panelBid],@"ad");return !v||[v boolValue];}
- (NSDictionary *)panelConfig{return self.targetBid?MangoGlobalAppConfig(self.targetBid):config();}
- (void)stopTarget{if(self.targetBid)MangoGlobalSend(self.targetBid,@"stop",0);else if(mangoDisplayLink)stop();}
- (void)dismissViewControllerAnimated:(BOOL)animated completion:(void (^)(void))completion{
 if(MangoVideoControlVisible()&&mangoVideoControlHost.rootViewController==self&&!self.presentedViewController){MangoCloseVideoControl();if(completion)completion();return;}
 [super dismissViewControllerAnimated:animated completion:completion];
}
- (UILabel *)label:(NSString *)text size:(CGFloat)size bold:(BOOL)bold{
 UILabel *label=[UILabel new];label.text=text;label.numberOfLines=0;
 label.textAlignment=NSTextAlignmentCenter;label.font=[UIFont systemFontOfSize:size weight:bold?UIFontWeightSemibold:UIFontWeightRegular];
 label.textColor=bold?[UIColor colorWithRed:.28 green:.10 blue:.22 alpha:1]:[UIColor colorWithRed:.44 green:.23 blue:.36 alpha:1];return label;
}
- (UIButton *)timerButton:(NSString *)title action:(SEL)action{
 UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
 [b setTitle:title forState:UIControlStateNormal];
 [b setTitleColor:[UIColor colorWithRed:.36 green:.17 blue:.32 alpha:1] forState:UIControlStateNormal];
 b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.72;
 b.backgroundColor=[UIColor colorWithRed:1 green:.88 blue:.94 alpha:.76];
 b.layer.cornerRadius=15;b.layer.cornerCurve=kCACornerCurveContinuous;
 b.layer.borderWidth=.5;b.layer.borderColor=[UIColor colorWithWhite:1 alpha:.72].CGColor;
 [b.heightAnchor constraintEqualToConstant:37].active=YES;
 [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
 return b;
}
- (void)refreshTimerValue{
 NSString *value=[NSString stringWithFormat:@"%.0f 秒",self.timerDraft];
 self.timerValue.text=value;
 for(UIButton *b in self.timerPresets){
  BOOL selected=fabs(self.timerDraft-(double)b.tag)<.001;
  b.backgroundColor=selected?[UIColor colorWithRed:.98 green:.68 blue:.83 alpha:.96]:[UIColor colorWithRed:1 green:.88 blue:.94 alpha:.76];
  b.layer.borderColor=(selected?[UIColor colorWithRed:.77 green:.39 blue:.65 alpha:.65]:[UIColor colorWithWhite:1 alpha:.72]).CGColor;
  b.accessibilityTraits=UIAccessibilityTraitButton|(selected?UIAccessibilityTraitSelected:0);
 }
}
- (void)updateTimerEntry{
 [self.timerEntry setTitle:[NSString stringWithFormat:@"  定时与倒计时 · %.0f 秒  ›",self.seconds] forState:UIControlStateNormal];
}
- (void)updateShareEntry{
 NSInteger n=MangoShareEvery();
 NSString *value=!MangoShareInitialized()?@"未初始化":!n?@"关闭":n==1?@"每个作品":[NSString stringWithFormat:@"每 %ld 个作品",(long)n];
 [self.shareEntry setTitle:[NSString stringWithFormat:@"分享辅助 · %@ · %@  ›",value,MangoShareAutoStateText()] forState:UIControlStateNormal];
 self.shareEntry.titleLabel.adjustsFontSizeToFitWidth=YES;
 self.shareEntry.titleLabel.minimumScaleFactor=.75;
 [(MangoOrdinaryCapsule *)self.startButton refreshState];
 [self updateHint];
}
- (void)shareCustom{
 MangoGlassSheet *alert=[MangoGlassSheet alertControllerWithTitle:@"分享间隔" message:@"输入作品数量：1为每个作品，0为关闭分享辅助。" preferredStyle:UIAlertControllerStyleAlert];
 [alert addTextFieldWithConfigurationHandler:^(UITextField *field){field.keyboardType=UIKeyboardTypeNumberPad;field.placeholder=@"作品数量（0为关闭）";field.text=[NSString stringWithFormat:@"%ld",(long)MangoShareEvery()];}];
 __weak typeof(self) weakSelf=self;__weak MangoGlassSheet *weakAlert=alert;
 [alert addAction:[MangoGlassAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 [alert addAction:[MangoGlassAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
  NSString *value=weakAlert.textFields.firstObject.text;
  if(value.length&&value.length<=7&&[value rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location==NSNotFound&&value.integerValue>=0&&value.integerValue<=1000000){
   MangoSetShareEvery(value.integerValue);[weakSelf updateShareEntry];
  }
 }]];
 [self presentViewController:alert animated:YES completion:nil];
}
- (void)showShareTiming{
 MangoGlassSheet *alert=[MangoGlassSheet alertControllerWithTitle:@"分享时机" message:@"播放前：识别进入当前视频时提示，抖音可能已经自动播放。播放后：确认视频结束时提示。两种方式均直接使用抖音原生分别发送，无额外确认窗口，不修改原生播放器。" preferredStyle:UIAlertControllerStyleAlert];
 __weak typeof(self) weakSelf=self;
 for(NSNumber *value in @[@YES,@NO]){
  BOOL before=value.boolValue;
  NSString *title=before?@"播放前（进入视频时）":@"播放后（看完再分享）";
  if(before==MangoShareBefore())title=[title stringByAppendingString:@" ✓"];
  [alert addAction:[MangoGlassAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
   if(mangoShareAutoMode)MangoShareAutoPause(@"分享时机已修改，原授权保留");
   [NSUserDefaults.standardUserDefaults setBool:before forKey:MangoShareBeforeKey];
   mangoShareStatus=before?@"分享时机：进入视频时":@"分享时机：播放结束后";
   [weakSelf updateShareEntry];
  }]];
 }
 [alert addAction:[MangoGlassAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 [self presentViewController:alert animated:YES completion:nil];
}
- (void)showAutoShareLimits{
 MangoGlassSheet *alert=[MangoGlassSheet alertControllerWithTitle:@"自动发送设置" message:@"授权有效期1–120分钟；次数填0表示无限制；最短发送间隔1–60秒。保存后下次新授权生效，当前授权的期限、剩余次数及最短间隔保持不变。" preferredStyle:UIAlertControllerStyleAlert];
 [alert addTextFieldWithConfigurationHandler:^(UITextField *f){
  f.keyboardType=UIKeyboardTypeNumberPad;f.placeholder=@"授权有效期（1–120分钟）";
  f.text=[NSString stringWithFormat:@"%lu",(unsigned long)MangoShareAutoMinutesSetting()];
  f.clearButtonMode=UITextFieldViewModeWhileEditing;
 }];
 [alert addTextFieldWithConfigurationHandler:^(UITextField *f){
  f.keyboardType=UIKeyboardTypeNumberPad;f.placeholder=@"单次授权发送次数（0=无限制）";
  f.text=[NSString stringWithFormat:@"%lu",(unsigned long)MangoShareAutoCountSetting()];
  f.clearButtonMode=UITextFieldViewModeWhileEditing;
 }];
 [alert addTextFieldWithConfigurationHandler:^(UITextField *f){
  f.keyboardType=UIKeyboardTypeNumberPad;f.placeholder=@"最短发送间隔（1–60秒）";
  f.text=[NSString stringWithFormat:@"%lu",(unsigned long)MangoShareAutoIntervalSetting()];
  f.clearButtonMode=UITextFieldViewModeWhileEditing;
 }];
 __weak typeof(self) weakSelf=self;__weak MangoGlassSheet *weakAlert=alert;
 [alert addAction:[MangoGlassAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 [alert addAction:[MangoGlassAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
  NSArray<UITextField *> *fields=weakAlert.textFields;
  if(fields.count!=3)return;
  NSUInteger minutes=0,count=0,interval=0;
  BOOL valid=MangoShareAutoParseNumber(fields[0].text,1,120,&minutes)&&
   MangoShareAutoParseNumber(fields[1].text,0,INT32_MAX,&count)&&MangoShareAutoParseNumber(fields[2].text,1,60,&interval);
  if(!valid){
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
    MangoQuickPanel *panel=weakSelf;if(!panel)return;
    MangoGlassSheet *note=[MangoGlassSheet alertControllerWithTitle:@"输入超出范围" message:@"授权有效期请输入1–120分钟，次数请输入0或正整数（0表示无限制），间隔请输入1–60秒。原设置未修改。" preferredStyle:UIAlertControllerStyleAlert];
    [note addAction:[MangoGlassAction actionWithTitle:@"重新设置" style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *b){
     dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weakSelf showAutoShareLimits];});
    }]];
    [note addAction:[MangoGlassAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [panel presentViewController:note animated:YES completion:nil];
   });
   return;
  }
  [NSUserDefaults.standardUserDefaults setInteger:(NSInteger)minutes forKey:MangoShareAutoMinutesKey];
  [NSUserDefaults.standardUserDefaults setInteger:(NSInteger)count forKey:MangoShareAutoCountKey];
  [NSUserDefaults.standardUserDefaults setInteger:(NSInteger)interval forKey:MangoShareAutoIntervalKey];
  if(mangoShareAutoMode)MangoShareAutoPause(@"参数已保存，下次新授权生效；当前授权保留");
  mangoShareProbeGeneration++;
  [weakSelf updateShareEntry];
 }]];
 [self presentViewController:alert animated:YES completion:nil];
}
- (void)showShareSettings{
 if(!MangoShareFeatureEnabled)return;
 if(!MangoShareInitialized()){
  MangoGlassSheet *setup=[MangoGlassSheet alertControllerWithTitle:@"首次分享初始化" message:@"请先返回抖音，手动选择希望分享的好友并成功发送一次作品。发送完成后重新打开芒果快捷面板，在此确认。芒果不会代替你首次选择好友，也不会未经确认发送。" preferredStyle:UIAlertControllerStyleAlert];
  __weak typeof(self) weakSelf=self;
  [setup addAction:[MangoGlassAction actionWithTitle:@"我已手动完成首次分享" style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
   MangoSetShareInitialized(YES);[weakSelf updateShareEntry];
  }]];
  [setup addAction:[MangoGlassAction actionWithTitle:@"尚未分享，返回" style:UIAlertActionStyleCancel handler:nil]];
  [self presentViewController:setup animated:YES completion:nil];
  return;
 }
 MangoShareAutoCheckExpiry();
 NSString *state=[NSString stringWithFormat:@"状态：%@\n%@\n好友登记及授权本地保存。普通暂停不撤销授权；重启后可主动恢复原授权，不续期。",MangoShareAutoStateText(),mangoShareAutoInfo];
 MangoGlassSheet *alert=[MangoGlassSheet alertControllerWithTitle:@"分享辅助" message:state preferredStyle:UIAlertControllerStyleAlert];
 __weak typeof(self) weakSelf=self;
 NSInteger every=MangoShareEvery();
 NSString *interval=every?[NSString stringWithFormat:@"分享间隔 · 每 %ld 个作品  ›",(long)every]:@"分享间隔 · 关闭  ›";
 [alert addAction:[MangoGlassAction actionWithTitle:interval style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weakSelf shareCustom];});}]];
 NSString *timing=MangoShareBefore()?@"分享时机 · 播放前  ›":@"分享时机 · 播放后  ›";
 [alert addAction:[MangoGlassAction actionWithTitle:timing style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weakSelf showShareTiming];});}]];
 NSString *limits=[NSString stringWithFormat:@"自动发送 · %lu分/%@/%lu秒  ›",(unsigned long)MangoShareAutoMinutesSetting(),MangoShareAutoCountText(MangoShareAutoCountSetting(),MangoShareAutoCountSetting()==0),(unsigned long)MangoShareAutoIntervalSetting()];
 [alert addAction:[MangoGlassAction actionWithTitle:limits style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weakSelf showAutoShareLimits];});
 }]];
 if(MangoShareReady()){
  if(MangoShareAutoRegistered()){
   BOOL resumeOnly=MangoShareAutoAuthorized();
   NSString *grantTitle=resumeOnly?@"恢复分享（沿用原授权）":[NSString stringWithFormat:@"手动授权并开始 · %lu分钟 / %@ / %lu秒",(unsigned long)MangoShareAutoMinutesSetting(),MangoShareAutoCountText(MangoShareAutoCountSetting(),MangoShareAutoCountSetting()==0),(unsigned long)MangoShareAutoIntervalSetting()];
   [alert addAction:[MangoGlassAction actionWithTitle:grantTitle style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
     MangoQuickPanel *panel=weakSelf;
     if(!panel||!MangoShareAutoGrant(panel.view.window,resumeOnly)){
      if(panel){MangoShareAutoPause(@"当前窗口或授权条件不符，未恢复分享");[panel updateShareEntry];}
      return;
     }
     [panel start];
    });
   }]];
  }
  if(!MangoShareAutoAuthorized())[alert addAction:[MangoGlassAction actionWithTitle:(MangoShareAutoRegistered()?@"重新登记好友":@"登记好友") style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
   if(MangoShareAutoAuthorized())return;
   MangoShareAutoCancel(@"等待手动登记");mangoShareAutoMode=YES;
   mangoShareAutoEnrollUntil=CACurrentMediaTime()+300;
   mangoShareAutoEnrollTrace=@"已进入登记，等待用户选择并触发原生发送";
   mangoShareAutoDecision=@"尚未授予发送权限";
   mangoShareAutoInfo=@"5分钟内选择好友并手动分别发送一次，随后打开芒果手动授权";
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
    MangoQuickPanel *panel=weakSelf;if(!panel)return;
    void (^test)(void)=panel.testShare;
    [panel dismissViewControllerAnimated:YES completion:^{if(test)test();}];
   });
  }]];
  if(mangoShareAutoMode)[alert addAction:[MangoGlassAction actionWithTitle:@"停止分享（保留授权）" style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
   MangoShareAutoPause(@"已停止分享，原授权继续计时");[weakSelf updateShareEntry];
  }]];
  [alert addAction:[MangoGlassAction actionWithTitle:(mangoShareAutoMode?@"仅开始滑动":@"开始普通分享（手动发送）") style:UIAlertActionStyleDefault handler:^(__unused MangoGlassAction *a){
   if(mangoShareAutoMode)MangoShareAutoPause(@"仅开始滑动，分享暂停，保留授权");
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[weakSelf start];});
  }]];
 }
 if(MangoShareAutoAuthorized())[alert addAction:[MangoGlassAction actionWithTitle:@"紧急撤销授权" style:UIAlertActionStyleDestructive handler:^(__unused MangoGlassAction *a){
  MangoShareAutoRevokeAuthorization();[weakSelf updateShareEntry];
 }]];
 [alert addAction:[MangoGlassAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 [self presentViewController:alert animated:YES completion:nil];
}
- (void)timerPreset:(UIButton *)sender{self.timerDraft=sender.tag;[self refreshTimerValue];}
- (void)timerCustomInput{
 MangoGlassSheet *alert=[MangoGlassSheet alertControllerWithTitle:@"自定义倒计时" message:[self panelNovel]?@"输入 2–4000 秒，用于章末等待下一章。":@"输入 2–4000 秒，仅用于图文、动图和直播。" preferredStyle:UIAlertControllerStyleAlert];
 [alert addTextFieldWithConfigurationHandler:^(UITextField *field){
  field.keyboardType=UIKeyboardTypeNumberPad;
  field.text=[NSString stringWithFormat:@"%.0f",self.timerDraft];
  field.clearButtonMode=UITextFieldViewModeWhileEditing;
  field.placeholder=@"秒数";
 }];
 __weak typeof(self) weakSelf=self;__weak MangoGlassSheet *weakAlert=alert;
 [alert addAction:[MangoGlassAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 [alert addAction:[MangoGlassAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(MangoGlassAction *action){
  NSString *value=[weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  BOOL digits=value.length>0&&[value rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location==NSNotFound;
  NSInteger n=digits?value.integerValue:0;
  if(n>=2&&n<=4000){weakSelf.timerDraft=n;[weakSelf refreshTimerValue];}
  else{
   dispatch_async(dispatch_get_main_queue(),^{
    MangoGlassSheet *warning=[MangoGlassSheet alertControllerWithTitle:@"请输入 2–4000 秒" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [warning addAction:[MangoGlassAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
    [weakSelf presentViewController:warning animated:YES completion:nil];
   });
  }
 }]];
 [self presentViewController:alert animated:YES completion:nil];
}
- (void)adInstantChanged:(UISwitch *)sender{
 MangoSetAppOption([self panelBid],@"ad",@(sender.on));
 UILabel *caption=(UILabel *)[sender.superview.superview viewWithTag:74129];if([caption isKindOfClass:UILabel.class])caption.text=sender.on?@"识别推广后立即跳过":@"识别推广后 3 秒跳过";
}
- (UIStackView *)makeTimerPage{
 UILabel *symbol=[self label:@"◷" size:33 bold:YES];
 symbol.textColor=[UIColor colorWithRed:.68 green:.30 blue:.56 alpha:1];
 UILabel *heading=[self label:@"定时与倒计时" size:21 bold:YES];
 UILabel *description=[self label:[self panelNovel]?@"读到章末后等待设定时间\n仅在识别到下一章按钮时翻章":@"定时翻页与作品停留时间\n普通视频默认按实际播放完成切换" size:13 bold:NO];
 self.timerValue=[self label:@"10 秒" size:30 bold:YES];
 self.timerValue.font=[UIFont monospacedDigitSystemFontOfSize:30 weight:UIFontWeightSemibold];
 self.timerValue.textColor=[UIColor colorWithRed:.65 green:.24 blue:.50 alpha:1];
 NSMutableArray<UIButton *> *presets=[NSMutableArray array];
 for(NSNumber *n in ([self panelPhotos]?@[@3,@5,@10]:@[@3,@5,@8,@10,@15,@20])){
  UIButton *b=[self timerButton:[NSString stringWithFormat:@"%@秒",n] action:@selector(timerPreset:)];b.tag=n.integerValue;[presets addObject:b];
 }
 self.timerPresets=presets;
 UIStackView *row1=[[UIStackView alloc]initWithArrangedSubviews:[presets subarrayWithRange:NSMakeRange(0,3)]];
 UIStackView *row2=[[UIStackView alloc]initWithArrangedSubviews:(presets.count>=6?[presets subarrayWithRange:NSMakeRange(3,3)]:@[])];
 for(UIStackView *row in @[row1,row2]){row.axis=UILayoutConstraintAxisHorizontal;row.distribution=UIStackViewDistributionFillEqually;row.spacing=8;}
 self.timerCustom=[self timerButton:@"自定义时间  ›" action:@selector(timerCustomInput)];
 UIButton *apply=[self timerButton:@"应用时间" action:@selector(applyTimer)];
 apply.backgroundColor=[UIColor colorWithRed:1 green:.72 blue:.86 alpha:1];apply.titleLabel.font=[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
 UIButton *back=[UIButton buttonWithType:UIButtonTypeSystem];[back setTitle:@"返回" forState:UIControlStateNormal];[back setTitleColor:[UIColor colorWithRed:.44 green:.23 blue:.36 alpha:1] forState:UIControlStateNormal];
 [back.heightAnchor constraintEqualToConstant:30].active=YES;[back addTarget:self action:@selector(backFromTimer) forControlEvents:UIControlEventTouchUpInside];
 if([self panelPhotos]){[row1 addArrangedSubview:self.timerCustom];row2.hidden=YES;}
 UIStackView *page=[[UIStackView alloc]initWithArrangedSubviews:([self panelPhotos]?@[symbol,heading,description,self.timerValue,row1,apply]:@[symbol,heading,description,self.timerValue,row1,row2,self.timerCustom,apply])];
 if([self panelDouyin]){
  UILabel *adTitle=[self label:@"⚡ 广告秒滑" size:14 bold:YES];adTitle.textAlignment=NSTextAlignmentLeft;
  UILabel *adNote=[self label:[self panelAd]?@"识别推广后立即跳过":@"识别推广后 3 秒跳过" size:10 bold:NO];adNote.textAlignment=NSTextAlignmentLeft;adNote.tag=74129;
  UIStackView *adText=[[UIStackView alloc]initWithArrangedSubviews:@[adTitle,adNote]];adText.axis=UILayoutConstraintAxisVertical;adText.spacing=2;
  UISwitch *toggle=[MangoGlassToggle new];toggle.on=[self panelAd];[toggle addTarget:self action:@selector(adInstantChanged:) forControlEvents:UIControlEventValueChanged];
  UIStackView *adRow=[[UIStackView alloc]initWithArrangedSubviews:@[adText,[UIView new],toggle]];adRow.alignment=UIStackViewAlignmentCenter;adRow.spacing=6;adRow.layoutMargins=UIEdgeInsetsMake(5,12,5,12);adRow.layoutMarginsRelativeArrangement=YES;adRow.backgroundColor=[UIColor colorWithRed:1 green:.87 blue:.94 alpha:.86];adRow.layer.cornerRadius=15;[page insertArrangedSubview:adRow atIndex:4];
 }
 page.axis=UILayoutConstraintAxisVertical;page.spacing=6;
 [page setCustomSpacing:2 afterView:symbol];[page setCustomSpacing:12 afterView:description];[page setCustomSpacing:12 afterView:self.timerValue];
 return page;
}
- (void)testCare{UIWindow *w=mangoVideoControlSource?:self.view.window;[self dismissViewControllerAnimated:NO completion:^{MangoCareShow(w);}];}
- (void)openCareMemoPage:(NSInteger)page{
 MangoCareMemoPanel *p=[MangoCareMemoPanel alertControllerWithTitle:@"" message:nil preferredStyle:UIAlertControllerStyleAlert];p.page=page;p.targetWindow=self.view.window;p.parentCard=self.glassCard;
 if(self.presentedViewController||self.isBeingDismissed){MangoDiagEvent(@"页面跳转",@"拒绝：已有子页面或正在关闭");return;}
 MangoDiagEvent(@"页面跳转",[NSString stringWithFormat:@"请求 %@ · 面板#%@",page==5?@"小芒备忘录":@"小芒关心",MangoDiagID(self)]);
 __weak typeof(self) ws=self;__weak MangoCareMemoPanel *wp=p;
 [self presentViewController:p animated:NO completion:^{UIWindow *window=wp.viewIfLoaded.window;if(window){MangoUIPanelReconcile(window);[wp.view setNeedsLayout];[wp.view layoutIfNeeded];ws.glassCard.hidden=YES;MangoDiagEvent(@"页面跳转",@"子页面已显示");}}];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,700*NSEC_PER_MSEC),dispatch_get_main_queue(),^{if(ws&&!wp.viewIfLoaded.window){ws.glassCard.hidden=NO;MangoDiagEvent(@"页面跳转",@"子页面未挂载，恢复父面板");}});
}
- (void)showCare{[self openCareMemoPage:0];}
- (void)showMemo{[self openCareMemoPage:5];}
- (void)showTimer{
 self.timerDraft=MAX(2,MIN(4000,round(self.seconds)));
 self.editingTimer=YES;self.fixedBack.hidden=NO;self.panelScrollTrailing.constant=-MangoReturnRailWidth;self.fixedTitle.text=@"定时与倒计时";[self.panelScroll setContentOffset:CGPointZero animated:NO];
 for(UIView *v in self.mainRows)v.hidden=YES;
 self.timerPage.hidden=NO;[self refreshTimerValue];[self.view setNeedsLayout];
}
- (void)returnFromQuickPage{if(self.editingTimer)[self backFromTimer];else [self close];}
- (void)backFromTimer{
self.editingTimer=NO;self.timerPage.hidden=YES;self.fixedBack.hidden=YES;self.panelScrollTrailing.constant=0;self.fixedTitle.text=@"";[self.panelScroll setContentOffset:CGPointZero animated:NO];
 for(UIView *v in self.mainRows)v.hidden=NO;
 [self refreshWatchChoice];[self refreshSlideControls];
 [self.view setNeedsLayout];
}
- (void)applyTimer{
 self.seconds=MAX(2,MIN(4000,round(self.timerDraft)));
 MangoSetAppOption([self panelBid],[self panelPhotos]?@"photoInterval":@"interval",@(self.seconds));
 [self updateTimerEntry];[self updateHint];[self backFromTimer];
}
- (void)viewDidLoad{
 [super viewDidLoad];
 self.overrideUserInterfaceStyle=UIUserInterfaceStyleLight;self.view.backgroundColor=UIColor.clearColor;
 self.glassCard=[[UIVisualEffectView alloc]initWithEffect:nil];self.glassCard.contentView.backgroundColor=[UIColor colorWithRed:1 green:.96 blue:.98 alpha:.98];
 self.glassCard.layer.cornerRadius=30;self.glassCard.layer.cornerCurve=kCACornerCurveContinuous;
 self.glassCard.clipsToBounds=YES;self.glassCard.layer.borderWidth=1;
 self.glassCard.layer.borderColor=[UIColor colorWithWhite:1 alpha:.6].CGColor;
 [MangoUIPanelCanvas(self.view) addSubview:self.glassCard];
 UIView *tint=[UIView new];tint.backgroundColor=[UIColor colorWithRed:1 green:.79 blue:.88 alpha:.32];tint.userInteractionEnabled=NO;
 tint.translatesAutoresizingMaskIntoConstraints=NO;[self.glassCard.contentView addSubview:tint];
 [NSLayoutConstraint activateConstraints:@[
 [tint.leadingAnchor constraintEqualToAnchor:self.glassCard.contentView.leadingAnchor],
 [tint.trailingAnchor constraintEqualToAnchor:self.glassCard.contentView.trailingAnchor],
 [tint.topAnchor constraintEqualToAnchor:self.glassCard.contentView.topAnchor],
 [tint.bottomAnchor constraintEqualToAnchor:self.glassCard.contentView.bottomAnchor]]];
 MangoReturnScrollView *scroll=[MangoReturnScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;
 scroll.showsVerticalScrollIndicator=YES;scroll.alwaysBounceVertical=NO;
 [self.glassCard.contentView addSubview:scroll];self.panelScroll=scroll;
 UIView *nav=[UIView new];nav.translatesAutoresizingMaskIntoConstraints=NO;nav.backgroundColor=[UIColor colorWithRed:1 green:.94 blue:.98 alpha:1];[self.glassCard.contentView addSubview:nav];
 UIButton *navBack=MangoCreateSideReturn(self,@selector(returnFromQuickPage));[self.glassCard.contentView addSubview:navBack];self.fixedBack=navBack;scroll.sideReturn=navBack;navBack.hidden=YES;self.panelScrollTrailing=[scroll.trailingAnchor constraintEqualToAnchor:self.glassCard.contentView.trailingAnchor];
 UIButton *navClose=[UIButton buttonWithType:UIButtonTypeSystem];[navClose setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];navClose.tintColor=navBack.tintColor;navClose.accessibilityLabel=@"关闭芒果面板";navClose.translatesAutoresizingMaskIntoConstraints=NO;[navClose addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];[nav addSubview:navClose];
 __weak typeof(self) countdownOwner=self;UIButton *countdown=MangoPanelCountdown(self,^BOOL{return countdownOwner&&!countdownOwner.editingTimer;},^{[countdownOwner close];});[nav addSubview:countdown];
 [NSLayoutConstraint activateConstraints:@[[countdown.trailingAnchor constraintEqualToAnchor:navClose.leadingAnchor constant:-2],[countdown.centerYAnchor constraintEqualToAnchor:nav.centerYAnchor]]];
 UILabel *navTitle=[self label:@"" size:14 bold:YES];navTitle.translatesAutoresizingMaskIntoConstraints=NO;navTitle.numberOfLines=1;[nav addSubview:navTitle];self.fixedTitle=navTitle;
 [NSLayoutConstraint activateConstraints:@[[nav.topAnchor constraintEqualToAnchor:self.glassCard.contentView.topAnchor],[nav.leadingAnchor constraintEqualToAnchor:self.glassCard.contentView.leadingAnchor],[nav.trailingAnchor constraintEqualToAnchor:self.glassCard.contentView.trailingAnchor],[nav.heightAnchor constraintEqualToConstant:46],[navClose.trailingAnchor constraintEqualToAnchor:nav.trailingAnchor constant:-6],[navClose.centerYAnchor constraintEqualToAnchor:nav.centerYAnchor],[navClose.widthAnchor constraintEqualToConstant:44],[navClose.heightAnchor constraintEqualToConstant:44],[navTitle.centerYAnchor constraintEqualToAnchor:nav.centerYAnchor],[navTitle.leadingAnchor constraintEqualToAnchor:nav.leadingAnchor constant:50],[navTitle.trailingAnchor constraintEqualToAnchor:countdown.leadingAnchor constant:-3]]];
 UILabel *icon=[self label:@"🥭" size:32 bold:NO];icon.layer.shadowColor=[UIColor colorWithRed:.55 green:.22 blue:.28 alpha:1].CGColor;icon.layer.shadowOpacity=.32;icon.layer.shadowRadius=4;icon.layer.shadowOffset=CGSizeMake(0,3);MangoFloatAnimation(icon.layer,YES);
 UILabel *title=[self label:@"芒果自动滑动" size:21 bold:YES];
 title.userInteractionEnabled=YES;
 [title addGestureRecognizer:[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(copyInfo:)]];
 UILabel *subtitle=[self label:@"轻轻一滑，慢慢看" size:13 bold:NO];
 self.choices=[[UISegmentedControl alloc]initWithItems:[self panelNovel]?@[@"连续滑动",@"小说阅读"]:@[@"连续滑动",@"倒计时翻页",@"看完就滑"]];
 self.choices.selectedSegmentTintColor=[UIColor colorWithRed:.97 green:.73 blue:.86 alpha:.85];
 [self.choices setTitleTextAttributes:@{NSFontAttributeName:[UIFont systemFontOfSize:13 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
 self.choices.selectedSegmentIndex=[self panelNovel]?(self.chosenMode==5?1:0):self.chosenMode==4?2:self.chosenMode==1?1:0;
 [self.choices addTarget:self action:@selector(changeMode) forControlEvents:UIControlEventValueChanged];
 [self.choices.heightAnchor constraintEqualToConstant:36].active=YES;
 self.hint=[self label:@"" size:13 bold:NO];[self updateHint];
 MangoOrdinaryCapsule *start=[MangoOrdinaryCapsule new];self.startButton=start;
 [start refreshState];
 UIView *startRow=MangoOrdinaryCapsuleRow(start);[startRow.widthAnchor constraintEqualToConstant:128].active=YES;
 UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];[close setTitle:@"关闭" forState:UIControlStateNormal];
 [close setTitleColor:[UIColor colorWithRed:.44 green:.23 blue:.36 alpha:1] forState:UIControlStateNormal];
 close.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
 [close.heightAnchor constraintEqualToConstant:30].active=YES;
 [close addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
 UIStackView *brandText=[[UIStackView alloc]initWithArrangedSubviews:@[title,subtitle]];brandText.axis=UILayoutConstraintAxisVertical;brandText.spacing=2;title.font=[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];title.adjustsFontSizeToFitWidth=YES;title.minimumScaleFactor=.7;title.numberOfLines=1;UIStackView *brandRow=[[UIStackView alloc]initWithArrangedSubviews:@[icon,brandText,startRow]];brandRow.alignment=UIStackViewAlignmentCenter;brandRow.spacing=6;[icon setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];NSMutableArray<UIView *> *rows=[NSMutableArray arrayWithObject:brandRow];
 UILabel *appLabel=[self label:self.targetBid?[NSString stringWithFormat:@"目标 App · %@",self.targetBid]:@"当前 App 滑动" size:11 bold:NO];appLabel.adjustsFontSizeToFitWidth=YES;appLabel.minimumScaleFactor=.7;appLabel.textAlignment=NSTextAlignmentLeft;
 self.currentAppSwitch=[MangoGlassToggle new];self.currentAppSwitch.accessibilityLabel=@"当前 App 滑动";self.currentAppSwitch.on=MangoSlideAppEnabled([self panelBid]);[self.currentAppSwitch addTarget:self action:@selector(currentAppSlideChanged:) forControlEvents:UIControlEventValueChanged];[self.currentAppSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
 UIStackView *appRow=[[UIStackView alloc]initWithArrangedSubviews:@[appLabel,self.currentAppSwitch]];appRow.alignment=UIStackViewAlignmentCenter;appRow.spacing=4;[appRow.heightAnchor constraintEqualToConstant:32].active=YES;[rows addObject:appRow];
 if([self panelPhotos]){UILabel *photoLabel=[self label:@"相册智能翻页" size:13 bold:YES];photoLabel.textAlignment=NSTextAlignmentLeft;UISwitch *photo=[MangoGlassToggle new];photo.on=MangoPhotoOptionEnabled([self panelBid]);[photo addAction:[UIAction actionWithHandler:^(UIAction *a){MangoSetAppOption([self panelBid],@"photoSmart",@(((UISwitch *)a.sender).on));[self stopTarget];[self updateHint];}] forControlEvents:UIControlEventValueChanged];UIStackView *photoRow=[[UIStackView alloc]initWithArrangedSubviews:@[photoLabel,[UIView new],photo]];photoRow.alignment=UIStackViewAlignmentCenter;photoRow.spacing=6;[rows addObject:photoRow];}else [rows addObject:self.choices];
 // Watch switch lives in countdown settings only.
 [rows addObject:self.hint];
 UILabel *speedLabel=[self label:@"" size:13 bold:YES];
 UISlider *slider=[UISlider new];slider.minimumValue=1;slider.maximumValue=100;slider.value=MAX(1,MIN(100,([[self panelConfig][@"speed"] doubleValue]-10)/390*99+1));slider.minimumTrackTintColor=[UIColor colorWithRed:.88 green:.43 blue:.68 alpha:1];slider.maximumTrackTintColor=[UIColor colorWithRed:1 green:.81 blue:.91 alpha:.8];
 UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(30,30)];
 UIImage *thumb=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){CGRect rect=CGRectMake(2,2,26,26);UIBezierPath *p=[UIBezierPath bezierPathWithOvalInRect:rect];[[UIColor colorWithRed:1 green:.94 blue:.98 alpha:1] setFill];[p fill];[[UIColor colorWithRed:.88 green:.65 blue:.82 alpha:1] setStroke];p.lineWidth=1;[p stroke];[[UIColor whiteColor] setFill];[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(8,5,14,7)] fill];}];
 [slider setThumbImage:thumb forState:UIControlStateNormal];speedLabel.text=[NSString stringWithFormat:@"滑动速度 · %.0f%%",slider.value];
 [slider addAction:[UIAction actionWithHandler:^(UIAction *a){UISlider *s=(UISlider *)a.sender;CGFloat v=10+(s.value-1)*390/99;speed=v;MangoSetAppOption([self panelBid],@"speed",@(v));speedLabel.text=[NSString stringWithFormat:@"滑动速度 · %.0f%%",s.value];}] forControlEvents:UIControlEventValueChanged];
 UILabel *slow=[self label:@"慢" size:12 bold:NO],*fast=[self label:@"快" size:12 bold:NO];[slow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[fast setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[slider setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];[slider setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];[slider.heightAnchor constraintEqualToConstant:34].active=YES;
 UIStackView *speedRow=[[UIStackView alloc]initWithArrangedSubviews:@[slow,slider,fast]];speedRow.axis=UILayoutConstraintAxisHorizontal;speedRow.distribution=UIStackViewDistributionFill;speedRow.spacing=6;speedRow.alignment=UIStackViewAlignmentCenter;speedRow.layoutMargins=UIEdgeInsetsMake(0,3,0,3);speedRow.layoutMarginsRelativeArrangement=YES;self.speedRow=speedRow;self.speedCaption=speedLabel;[rows addObjectsFromArray:@[speedLabel,speedRow]];[self updateHint];
 {
  self.timerEntry=[self timerButton:@"" action:@selector(showTimer)];
  [self.timerEntry setImage:[UIImage systemImageNamed:@"clock.badge.checkmark"]?:[UIImage systemImageNamed:@"clock"] forState:UIControlStateNormal];
  self.timerEntry.tintColor=[UIColor colorWithRed:.63 green:.30 blue:.53 alpha:1];
  [self updateTimerEntry];[rows addObject:self.timerEntry];
  if(MangoShareFeatureEnabled&&[self panelDouyin]){self.shareEntry=[self timerButton:@"" action:@selector(showShareSettings)];[self updateShareEntry];[rows addObject:self.shareEntry];}
 }
 UIButton *diagnostic=[self timerButton:@"诊断信息 · 查看并复制  ›" action:@selector(showDiagnostics)];
 [diagnostic setImage:[UIImage systemImageNamed:@"waveform.path.ecg"] forState:UIControlStateNormal];diagnostic.tintColor=[UIColor colorWithRed:.63 green:.30 blue:.53 alpha:1];[rows addObject:diagnostic];
 UIButton *care=[self timerButton:@"小芒关心你  ›" action:@selector(showCare)],*memo=[self timerButton:@"小芒备忘录  ›" action:@selector(showMemo)];
 [care setImage:[UIImage systemImageNamed:@"heart.fill"] forState:UIControlStateNormal];[memo setImage:[UIImage systemImageNamed:@"note.text"] forState:UIControlStateNormal];
 care.tintColor=memo.tintColor=[UIColor colorWithRed:.72 green:.32 blue:.51 alpha:1];
 UIStackView *reminders=[[UIStackView alloc]initWithArrangedSubviews:@[care,memo]];reminders.axis=UILayoutConstraintAxisHorizontal;reminders.distribution=UIStackViewDistributionFillEqually;reminders.spacing=8;[rows addObject:reminders];
 self.mainRows=[rows copy];
 UIStackView *stack=[[UIStackView alloc]initWithArrangedSubviews:rows];self.contentStack=stack;
 self.timerPage=[self makeTimerPage];self.timerPage.hidden=YES;[stack addArrangedSubview:self.timerPage];[stack addArrangedSubview:MangoCredits()];
 [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshSlideControls) name:@"MangoScroll.SlideStateChanged" object:nil];[self refreshSlideControls];
 stack.translatesAutoresizingMaskIntoConstraints=NO;stack.axis=UILayoutConstraintAxisVertical;stack.spacing=5;
 [stack setCustomSpacing:8 afterView:brandRow];[stack setCustomSpacing:7 afterView:self.hint];
 [scroll addSubview:stack];
 [NSLayoutConstraint activateConstraints:@[
 [scroll.leadingAnchor constraintEqualToAnchor:self.glassCard.contentView.leadingAnchor],
 self.panelScrollTrailing,
 [scroll.topAnchor constraintEqualToAnchor:self.glassCard.contentView.topAnchor constant:46],
 [scroll.bottomAnchor constraintEqualToAnchor:self.glassCard.contentView.bottomAnchor],
 [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:18],
 [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-18],
 [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:12],
 [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-8],
 [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-36]]];
}
- (void)viewDidLayoutSubviews{
 [super viewDidLayoutSubviews];
 CGRect full=MangoUIPanelViewport(self.view,NO),safe=MangoUIPanelViewport(self.view,YES);
 if(!MangoUIRectOK(full)||!MangoUIRectOK(safe))return;
 CGFloat width=MangoUIPanelWidth(full,540),rail=self.editingTimer?MangoReturnRailWidth:0;
 CGFloat measured=[self.contentStack systemLayoutSizeFittingSize:CGSizeMake(MAX(1,width-36-rail),UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel].height;
 CGFloat desired=self.editingTimer?(measured>20?measured+66:540):MAX(424,measured+66);
 CGFloat height=MAX(1,MIN(MAX(160,desired),safe.size.height-24));
 CGRect next=CGRectMake(CGRectGetMidX(safe)-width/2,CGRectGetMidY(safe)-height/2,width,height);if(!CGRectEqualToRect(next,self.glassCard.frame))self.glassCard.frame=next;
 [self.glassCard setNeedsLayout];[self.glassCard layoutIfNeeded];
 MangoUpdateSideReturn(self.fixedBack,self.panelScroll);
 MangoUIPanelLayoutLog(self,safe,self.glassCard,self.panelScroll);
}
- (void)updateHint{
 self.hint.textColor=[UIColor colorWithRed:.44 green:.23 blue:.36 alpha:1];
 BOOL showSpeed=!self.editingTimer&&MangoOrdinaryEnabled();self.speedRow.hidden=self.speedCaption.hidden=!showSpeed;self.speedRow.alpha=self.speedCaption.alpha=self.chosenMode==0?1:.65;self.speedRow.userInteractionEnabled=self.chosenMode==0;if(self.chosenMode!=0)self.speedRow.hidden=self.speedCaption.hidden=YES;if([self panelPhotos])self.speedRow.hidden=self.speedCaption.hidden=YES;self.hint.numberOfLines=2;
 if(!MangoPluginEnabled()||!MangoOrdinaryEnabled()){self.hint.text=@"ⓘ 滑动总控未开启，请先开启右上角开关";self.hint.textColor=[UIColor colorWithRed:.56 green:.45 blue:.52 alpha:1];self.hint.font=[UIFont systemFontOfSize:12];return;}self.hint.font=[UIFont systemFontOfSize:13];
 if([self panelPhotos]){self.hint.text=MangoPhotoOptionEnabled([self panelBid])?@"照片按倒计时 · 视频看完就滑\n仅在已确认的单张浏览页生效":@"相册智能切换未开启";return;}
 if([self panelDouyin]&&self.chosenMode==0){self.hint.text=@"连续滑动 · 触摸即可暂停";return;}
 if(self.chosenMode==1){self.hint.text=[NSString stringWithFormat:@"倒计时翻页 · 每 %.0f 秒",self.seconds];return;}
 if([self panelDouyin]){self.hint.text=[NSString stringWithFormat:@"消息连续滑动 · %@\n图文、动图、直播每 %.0f 秒翻页%@",[self panelWatch]?@"视频看完再滑":@"视频定时翻页",self.seconds,mangoShareAutoMode?(MangoShareAutoAuthorized()?@"\n授权有效，分享辅助中可恢复":@"\n自动分享须在分享辅助中手动授权"):MangoShareReady()?@"\n分享设置已保存，请点击开始滑动并分享":@""];return;}
 if([self panelKuaishou]){self.hint.text=self.chosenMode==0?@"连续切换作品 · 不依赖播放时长":self.chosenMode==1||![self panelWatch]?[NSString stringWithFormat:@"每 %.0f 秒翻页",self.seconds]:@"视频播放结束后翻页";return;}
 if([self panelNovel]&&self.chosenMode==5){self.hint.text=[NSString stringWithFormat:@"章末等待 %.0f 秒后翻章（试验）\n请关闭自动订阅及自动购买",self.seconds];return;}
 if(self.chosenMode==4)self.hint.text=@"等待视频播放完毕，不提前跳过";
 else if(self.chosenMode==1)self.hint.text=[NSString stringWithFormat:@"每 %.0f 秒翻一页 · 间隔在设置中调整",self.seconds];
 else self.hint.text=@"适合阅读和聊天记录 · 触摸即可暂停";
}
- (void)changeMode{
 if([self panelPhotos])return;
 if([self panelNovel]){self.chosenMode=self.choices.selectedSegmentIndex==1?5:0;if(self.targetBid)MangoSetAppOption(self.targetBid,@"novelMode",@(self.chosenMode==5));else{mangoSessionMode=self.chosenMode;[NSUserDefaults.standardUserDefaults setBool:self.chosenMode==5 forKey:MangoNovelModeKey];}[self stopTarget];[self updateHint];return;}
 NSInteger selected=self.choices.selectedSegmentIndex;self.chosenMode=selected==2?4:selected==1?1:0;self.baseMode=self.chosenMode==4?4:0;
 NSString *bid=[self panelBid];MangoSetAppOption(bid,@"executionMode",@(self.chosenMode));MangoSetAppOption(bid,@"baseMode",@(self.baseMode));MangoSetAppOption(bid,@"timed",@(self.chosenMode==1));MangoSetAppOption(bid,@"watch",@(self.chosenMode==4));mangoSessionMode=self.chosenMode;
 if([self panelKuaishou])[NSUserDefaults.standardUserDefaults setInteger:self.chosenMode forKey:@"MangoKSMode"];
 [self stopTarget];[self refreshWatchChoice];[self updateHint];[self updateTimerEntry];
}
- (void)timedChanged:(UISwitch *)sender{NSString *bid=[self panelBid];MangoSetAppOption(bid,@"timed",@(sender.on));MangoSetAppOption(bid,@"baseMode",@(self.baseMode));self.chosenMode=sender.on?1:self.baseMode;mangoSessionMode=self.chosenMode;if([self panelKuaishou]){[NSUserDefaults.standardUserDefaults setInteger:self.chosenMode forKey:@"MangoKSMode"];MangoSetAppOption(bid,@"watch",@(self.chosenMode==4));}[self updateHint];[self updateTimerEntry];}
- (NSString *)mangoDiagnosticReport{
 mangoStoreCacheGeneration++;
 NSString *bid=self.targetBid;
 if(!bid.length)return self.diagnostics?:@"暂无诊断";
 NSDictionary *record=MangoReturnRead([@"diagnostic." stringByAppendingString:bid]);
 NSDictionary *request=MangoGlobalRead(MangoGlobalCommandKey(bid,NO),NO);
 NSString *summary=[record[@"summary"] isKindOfClass:NSString.class]?record[@"summary"]:nil;
 double age=NSDate.date.timeIntervalSince1970-[record[@"at"] doubleValue];
 NSDictionary *presence=MangoReturnRead([@"process." stringByAppendingString:bid]);
 double heartbeatAge=CACurrentMediaTime()-[presence[@"at"] doubleValue];
 BOOL live=presence&&heartbeatAge>=0&&heartbeatAge<5&&[presence[@"pid"] intValue]>0&&[presence[@"state"] integerValue]!=UIApplicationStateBackground;
 BOOL fresh=summary.length&&live&&[presence[@"pid"] isEqual:record[@"pid"]]&&[presence[@"version"] isEqual:record[@"version"]]&&[record[@"version"] isEqual:MANGO_VERSION]&&[record[@"diagnostic"] isEqual:MANGO_DIAGNOSTIC_VERSION]&&[presence[@"diagnostic"] isEqual:record[@"diagnostic"]]&&[record[@"sha"] isEqual:MANGO_BUILD_SHA]&&[presence[@"sha"] isEqual:record[@"sha"]]&&[record[@"build"] isEqual:MANGO_BUILD_NUMBER]&&[presence[@"build"] isEqual:record[@"build"]]&&[record[@"id"] isEqual:request[@"id"]]&&[request[@"action"] isEqual:@"diagnostic"]&&age>=0&&age<=30;
 NSString *state=fresh?@"实时（本次请求）":@"诊断未刷新 · 以下为历史缓存";
 if(!summary.length){
  id legacy=[[MangoCareStore shared] objectForKey:[@"MangoGlobalStatus." stringByAppendingString:bid]];
  if([legacy isKindOfClass:NSString.class])summary=legacy;
 }
 if(!summary.length)state=@"未取得目标进程诊断";
 NSString *targetVersion=[record[@"version"] isKindOfClass:NSString.class]?record[@"version"]:@"未知";
 NSString *time=record[@"at"]?[NSDate dateWithTimeIntervalSince1970:[record[@"at"] doubleValue]].description:@"未知";
 NSString *head=[NSString stringWithFormat:@"当前插件版本：%@\n当前诊断版本：%@ · 构建 #%@ · %@\n目标：%@ · 进程版本：%@ · PID：%@\n进程诊断版本：%@ · 构建 #%@ · %@\n诊断状态：%@\n生成时间：%@\n",MANGO_VERSION,MANGO_DIAGNOSTIC_VERSION,MANGO_BUILD_NUMBER,MANGO_BUILD_SHA,bid,targetVersion,record[@"pid"]?:@"未知",record[@"diagnostic"]?:@"旧版/未知",record[@"build"]?:@"未知",record[@"sha"]?:@"未知",state,time];
 if(live&&!fresh)head=[head stringByAppendingFormat:@"当前活跃进程：%@ · %@ · 构建 #%@ · PID：%@（历史内容不代表该进程）\n",presence[@"version"]?:@"未知",presence[@"diagnostic"]?:@"旧版/未知",presence[@"build"]?:@"未知",presence[@"pid"]];
 return [head stringByAppendingString:summary?:self.diagnostics?:@"暂无诊断"];
}
- (void)refreshDiagnosticPanel:(MangoCareMemoPanel *)report attempt:(NSUInteger)attempt{
 if(self.presentedViewController!=report||report.isBeingDismissed||report.page!=10)return;
 NSString *current=[[self mangoDiagnosticReport] stringByAppendingString:MangoStoreDiagnostics()];
 BOOL fresh=[current containsString:@"诊断状态：实时（本次请求）"];
 if(fresh||attempt>=9){
  if(![report.diagnosticText isEqual:current]){report.diagnosticText=current;[report render];}
  UIPasteboard.generalPasteboard.string=[[current stringByAppendingString:MangoMemoManagerSummary()] stringByAppendingString:MangoDiagHistory()];
  return;
 }
 __weak typeof(self) ws=self;__weak MangoCareMemoPanel *wr=report;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,220*NSEC_PER_MSEC),dispatch_get_main_queue(),^{if(ws&&wr)[ws refreshDiagnosticPanel:wr attempt:attempt+1];});
}
- (void)showDiagnostics{
 if(self.presentedViewController)return;
 if(self.targetBid.length&&[MangoGlobalBackTarget() isEqual:self.targetBid])MangoGlobalSend(self.targetBid,@"diagnostic",0);
 NSString *info=[[self mangoDiagnosticReport] stringByAppendingString:MangoStoreDiagnostics()];
 UIPasteboard.generalPasteboard.string=[[info stringByAppendingString:MangoMemoManagerSummary()] stringByAppendingString:MangoDiagHistory()];
 MangoCareMemoPanel *report=[MangoCareMemoPanel alertControllerWithTitle:@"" message:nil preferredStyle:UIAlertControllerStyleAlert];
 __weak typeof(self) ws=self;
 report.diagnosticProvider=^NSString *{return ws?[[ws mangoDiagnosticReport] stringByAppendingString:MangoStoreDiagnostics()]:nil;};
 report.page=10;report.diagnosticText=info;report.diagnosticCopied=YES;report.targetWindow=self.view.window;report.parentCard=self.glassCard;if(MangoVideoControlVisible()&&mangoVideoControlHost.rootViewController==self)report.diagnosticActionClose=^{MangoCloseVideoControl();};
 [self presentViewController:report animated:NO completion:^{if(report.viewIfLoaded.window){self.glassCard.hidden=YES;[self refreshDiagnosticPanel:report attempt:0];}}];
}
- (void)copyInfo:(UILongPressGestureRecognizer *)g{
 if(g.state==UIGestureRecognizerStateBegan){UIPasteboard.generalPasteboard.string=[[[[self mangoDiagnosticReport] stringByAppendingString:MangoStoreDiagnostics()] stringByAppendingString:MangoMemoManagerSummary()] stringByAppendingString:MangoDiagHistory()];[self close];}
}
- (void)refreshWatchChoice{BOOL on=[self panelWatch];self.watchChoice.on=on;self.watchNote.text=on?@"普通视频播放结束后切换":@"按设定倒计时自动切换";}
- (void)watchChanged:(UISwitch *)sender{if(sender.on!=[self panelWatch])[self toggleVideoOnly:nil];[self refreshWatchChoice];}
- (void)toggleVideoOnly:(UIButton *)sender{BOOL on=![self panelWatch];MangoSetAppOption([self panelBid],@"watch",@(on));if([self panelKuaishou]){self.chosenMode=on?4:1;self.baseMode=4;self.choices.selectedSegmentIndex=1;self.timedChoice.on=!on;MangoSetAppOption([self panelBid],@"timed",@(!on));mangoSessionMode=self.chosenMode;[NSUserDefaults.standardUserDefaults setInteger:self.chosenMode forKey:@"MangoKSMode"];}[self refreshWatchChoice];[self updateHint];if(![self panelDouyin]&&![self panelKuaishou]&&self.chosenMode==4&&![self panelWatch]){self.chosenMode=1;self.timedChoice.on=YES;MangoSetAppOption([self panelBid],@"timed",@YES);[self updateHint];}}
- (void)startVideoOnly{
 void (^launch)(NSInteger)=self.launch;
 [self dismissViewControllerAnimated:YES completion:^{if(launch)launch(6);}];
}
- (void)refreshSlideControls{BOOL plugin=MangoPluginEnabled(),master=plugin&&MangoOrdinaryEnabled();self.currentAppSwitch.on=MangoSlideAppEnabled([self panelBid]);self.currentAppSwitch.enabled=master;BOOL allowed=master&&self.currentAppSwitch.on;self.choices.hidden=self.editingTimer||!master;self.choices.enabled=allowed;self.choices.alpha=allowed?1:.55;self.choices.selectedSegmentTintColor=allowed?[UIColor colorWithRed:.97 green:.73 blue:.86 alpha:.85]:[UIColor colorWithWhite:.83 alpha:1];self.timerEntry.enabled=allowed;self.timerEntry.alpha=allowed?1:.45;self.speedRow.userInteractionEnabled=allowed;self.speedRow.alpha=self.speedCaption.alpha=allowed?1:.45;self.timerPage.userInteractionEnabled=allowed;self.timerPage.alpha=allowed?1:.45;[(MangoOrdinaryCapsule *)self.startButton refreshState];[self updateHint];[self.view setNeedsLayout];}
- (void)currentAppSlideChanged:(UISwitch *)sender{MangoSetSlideAppEnabled([self panelBid],sender.on);[self refreshSlideControls];}
- (void)toggleOrdinary{MangoSetOrdinaryEnabled(!MangoOrdinaryEnabled());[self refreshSlideControls];}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)start{
 void (^launch)(NSInteger)=self.launch;NSInteger m=self.chosenMode;if([self panelKuaishou]){[NSUserDefaults.standardUserDefaults setInteger:m forKey:@"MangoKSMode"];if(m!=0)MangoSetAppOption([self panelBid],@"watch",@(m==4));}else if(![self panelDouyin]&&m==4&&![self panelWatch])m=1;
 [self dismissViewControllerAnimated:YES completion:^{if(launch)launch(m);}];
}
- (void)close{[self dismissViewControllerAnimated:YES completion:nil];}
@end

// One shared overlay owner across injected processes; local windows alone cannot
// prevent duplicates when a third-party split-screen tweak keeps two apps alive.
static const char *MangoOwnerName="com.mango.scroll.overlay.owner.v2";
static int mangoOwnerToken=-1,mangoOverlayFD=-1;
static CFTimeInterval mangoOwnerClaimTime;
static BOOL mangoOwnerVerified=NO;
static int mangoPresenceToken=-1;
static uint32_t MangoPresenceHash(NSString *bid){uint32_t h=2166136261u;const unsigned char *s=(const unsigned char *)bid.UTF8String;if(!s)return 0;while(*s){h^=*s++;h*=16777619u;}return h;}
static void MangoPresencePublish(void){if(mangoPresenceToken<0)return;uint64_t v=((uint64_t)MangoPresenceHash(NSBundle.mainBundle.bundleIdentifier)<<32)|(uint32_t)CACurrentMediaTime();notify_set_state(mangoPresenceToken,v);}
static BOOL MangoPresenceFresh(NSString *bid){uint64_t v=0;if(mangoPresenceToken<0||notify_get_state(mangoPresenceToken,&v)!=NOTIFY_STATUS_OK)return NO;uint32_t now=(uint32_t)CACurrentMediaTime(),then=(uint32_t)v;return (uint32_t)(v>>32)==MangoPresenceHash(bid)&&now>=then&&now-then<=2;}
static __attribute__((unused)) BOOL MangoFallbackSurface(NSString *bid){
 if(!MangoCareIsApp(bid)||mangoPresenceToken<0||MangoPresenceFresh(bid))return NO;
 @try{Class cls=NSClassFromString(@"SBMainSwitcherController");SEL sh=NSSelectorFromString(@"sharedInstance"),vis=NSSelectorFromString(@"isVisible");id sw=[cls respondsToSelector:sh]?((id(*)(id,SEL))objc_msgSend)(cls,sh):nil;if(![sw respondsToSelector:vis]||((BOOL(*)(id,SEL))objc_msgSend)(sw,vis))return NO;}@catch(NSException *e){return NO;}return YES;
}
static uint64_t MangoReadOwner(void){
 uint64_t owner=0;
 if(mangoOwnerToken<0||notify_get_state(mangoOwnerToken,&owner)!=NOTIFY_STATUS_OK)return UINT64_MAX;
 return owner;
}
static BOOL MangoClaimOwner(void){
 uint64_t me=(uint64_t)getpid();
 if(MangoReadOwner()==me)return YES;
 if(mangoOwnerToken<0||notify_set_state(mangoOwnerToken,me)!=NOTIFY_STATUS_OK)return NO;
 mangoOwnerClaimTime=CACurrentMediaTime();
 notify_post(MangoOwnerName);
 mangoOwnerVerified=MangoReadOwner()==me;
 return mangoOwnerVerified;
}
static void MangoUnlockOverlay(void){
 if(mangoOverlayFD>=0){flock(mangoOverlayFD,LOCK_UN);close(mangoOverlayFD);mangoOverlayFD=-1;}
}
static __attribute__((unused)) BOOL MangoLockOverlay(void){
 if(mangoOverlayFD>=0)return YES;
 // A second independent mutual-exclusion guard where the jailbreak permits shared files.
 NSString *mirror=MangoMirrorPath();
 NSString *path=@"/var/mobile/Library/Preferences/com.mango.scroll.overlay.lock";
 int fd=open(path.fileSystemRepresentation,O_RDWR|O_CREAT|O_NOFOLLOW,0600);
 if(fd<0&&mirror){
  path=[[mirror stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"com.mango.scroll.overlay.lock"];
  fd=open(path.fileSystemRepresentation,O_RDWR|O_CREAT|O_NOFOLLOW,0600);
 }
 // If filesystem sandboxing prevents the lock, rely on verified notify ownership.
 if(fd<0)return MangoReadOwner()==(uint64_t)getpid();
 if(flock(fd,LOCK_EX|LOCK_NB)!=0){close(fd);return NO;}
 mangoOverlayFD=fd;return YES;
}
static void MangoRelinquishOwner(void){
 MangoUnlockOverlay();
 if(MangoReadOwner()==(uint64_t)getpid()){
  notify_set_state(mangoOwnerToken,0);notify_post(MangoOwnerName);
 }
 mangoOwnerVerified=NO;
}
static BOOL MangoRectValid(CGRect r){
 return !CGRectIsNull(r)&&!CGRectIsInfinite(r)&&!CGRectIsEmpty(r)&&isfinite(r.origin.x)&&isfinite(r.origin.y)&&isfinite(r.size.width)&&isfinite(r.size.height);
}
@interface MangoEdge : NSObject
@property(nonatomic,strong) UIButton *button;
@property(nonatomic,strong) UIButton *backButton;
@property(nonatomic) BOOL globalFloatVisible,mergedReturnEnabled;
@property(nonatomic,strong) MangoOverlayWindow *desktopWindow;
@property(nonatomic) BOOL desktopExpanded;
@property(nonatomic) NSUInteger collapseToken;
@property(nonatomic) CFTimeInterval collapseDeadline;
@property(nonatomic) CGRect lastEdgeBounds;
@property(nonatomic) UIInterfaceOrientation lastEdgeOrientation;
@property(nonatomic,weak) UIView *lastEdgeParent;
@property(nonatomic) BOOL edgeDragging;
@property(nonatomic) BOOL eligible;
@property(nonatomic) BOOL applicationSuspended;
@property(nonatomic) BOOL keyboardReported;
@property(nonatomic) BOOL keyboardFrameKnown;
@property(nonatomic) CGRect keyboardScreenFrame;
@property(nonatomic) BOOL keyboardTransition;
@property(nonatomic) CFTimeInterval desktopVisibleSince;
@property(nonatomic) BOOL refreshing;
@property(nonatomic,weak) UIViewController *ownedPanel;
@property(nonatomic) CFTimeInterval panelRequestAt;
- (void)refresh;
- (void)refreshOnce;
- (void)interaction;
- (void)keyboardChanged:(NSNotification *)note;
- (void)hideOverlay;
- (void)scheduleCollapse;
@end
@implementation MangoEdge
- (NSString *)positionKey { return @"com.mango.scroll.edge.position"; }
- (UIInterfaceOrientation)edgeOrientation:(UIWindow *)w{
 UIInterfaceOrientation o=MangoUIWindowOrientation(w);
 UIView *host=self.button.superview;CGSize s=host?host.bounds.size:w.bounds.size;
 if(s.width>s.height){return UIInterfaceOrientationIsLandscape(o)?o:UIInterfaceOrientationLandscapeRight;}
 return UIInterfaceOrientationIsPortrait(o)?o:UIInterfaceOrientationPortrait;
}
- (NSString *)positionKeyForWindow:(UIWindow *)w{
 UIInterfaceOrientation o=[self edgeOrientation:w];NSString *suffix=UIInterfaceOrientationIsLandscape(o)?(o==UIInterfaceOrientationLandscapeLeft?@"landscapeLeft":@"landscapeRight"):@"portrait";
 return [[self positionKey] stringByAppendingFormat:@".%@",suffix];
}
- (NSString *)positionKeyForWindow:(UIWindow *)w left:(BOOL)left{return [[self positionKeyForWindow:w] stringByAppendingString:left?@".left":@".right"];}
- (CGRect)safeBounds:(UIWindow *)w{
 UIView *host=self.button.superview;if(!host||host.window!=w)host=w;
 CGRect visible=host.bounds;
 CGRect win=[w convertRect:w.bounds toView:host];
 CGRect clipped=CGRectIntersection(visible,win);if(MangoRectValid(clipped))visible=clipped;
 CGRect safe=CGRectIntersection(visible,MangoUIViewport(host,NO));
 if(host==w){CGRect scene=[w convertRect:w.windowScene.coordinateSpace.bounds fromCoordinateSpace:w.windowScene.coordinateSpace];CGRect overlap=CGRectIntersection(safe,scene);if(MangoRectValid(overlap))safe=overlap;}
 return MangoRectValid(safe)?safe:visible;
}
- (CGRect)composerBounds:(UIWindow *)w host:(UIView *)host keyboardTop:(CGFloat)top{
 UIView *page=MangoPageView(w);if(!page)return CGRectNull;NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:page];CGRect result=CGRectNull;NSUInteger count=0;
 while(queue.count&&count++<1400){UIView *v=queue.lastObject;[queue removeLastObject];if(v.hidden||v.alpha<.05||!v.window||v==self.button)continue;
 CGRect r=[v convertRect:v.bounds toView:host];if(!MangoRectValid(r)||CGRectGetMaxY(r)<top-260||CGRectGetMinY(r)>top+6)continue;
 BOOL input=([v isKindOfClass:UITextView.class]&&((UITextView *)v).editable&&v.isUserInteractionEnabled)||[v isKindOfClass:UITextField.class];
 NSString *label=v.accessibilityLabel.lowercaseString?:@"";NSString *identifier=v.accessibilityIdentifier.lowercaseString?:@"";
 BOOL control=(v.accessibilityTraits&UIAccessibilityTraitButton)||[v isKindOfClass:UIControl.class];
 BOOL send=control&&([label containsString:@"发送"]||[label containsString:@"send"]||[label containsString:@"收起键盘"]||[label containsString:@"隐藏键盘"]||[label containsString:@"dismiss keyboard"]||[identifier containsString:@"sendbutton"]||[identifier containsString:@"send-button"]);
 if((input||send)&&r.size.height<260&&CGRectGetMaxY(r)>top-160){result=CGRectIsNull(result)?r:CGRectUnion(result,r);}
 [queue addObjectsFromArray:v.subviews];
 }
 return result;
}
- (NSArray<NSValue *> *)keyboardObstacles:(UIWindow *)w{
 NSMutableArray<NSValue *> *rects=[NSMutableArray array];
 UIView *host=self.button.superview;if(!host||host.window!=w)host=w;
 CGRect bounds=host.bounds;
 if(MangoDesktopProcess()){NSString *front=MangoCareFront();NSDictionary *owner=[[MangoCareStore shared] objectForKey:@"MangoGlobalKeyboardOwner"];NSString *keyboardBid=owner[@"bid"];NSDictionary *k=MangoCareIsApp(keyboardBid)?[[MangoCareStore shared] objectForKey:[@"MangoGlobalKeyboard." stringByAppendingString:keyboardBid]]:nil;if(![k[@"visible"] boolValue]||![k[@"pid"] isEqual:owner[@"pid"]])k=MangoCareIsApp(front)?[[MangoCareStore shared] objectForKey:[@"MangoGlobalKeyboard." stringByAppendingString:front]]:nil;if([k[@"visible"] boolValue]){CGRect screen=CGRectMake([k[@"x"] doubleValue],[k[@"y"] doubleValue],[k[@"w"] doubleValue],[k[@"h"] doubleValue]);CGRect obstacle=CGRectIntersection([w convertRect:[w convertRect:screen fromCoordinateSpace:w.screen.coordinateSpace] toView:host],bounds);if(MangoRectValid(obstacle))[rects addObject:[NSValue valueWithCGRect:CGRectInset(obstacle,-20,-20)]];}}
 if(self.keyboardFrameKnown){
  CGRect r=[w convertRect:self.keyboardScreenFrame fromCoordinateSpace:w.screen.coordinateSpace];r=[w convertRect:r toView:host];
  r=CGRectIntersection(r,bounds);
  if(MangoRectValid(r))[rects addObject:[NSValue valueWithCGRect:CGRectInset(r,-12,-12)]];
 }
 // Layout guide covers docked and floating keyboards, including keyboard frame
 // changes not delivered to this particular window. Ignore the resting safe-area strip.
 UIKeyboardLayoutGuide *guide=w.keyboardLayoutGuide;
 guide.followsUndockedKeyboard=YES;
 CGRect g=CGRectIntersection([w convertRect:guide.layoutFrame toView:host],bounds);
 if(MangoRectValid(g)&&g.size.height>MAX(12,w.safeAreaInsets.bottom+8)){
  [rects addObject:[NSValue valueWithCGRect:CGRectInset(g,-12,-12)]];
 }
 // Check keyboard windows owned by this scene as an additional source.
 for(UIWindow *kw in w.windowScene.windows){
  if(kw==w||kw.hidden||kw.alpha<.01)continue;
  NSString *name=NSStringFromClass(kw.class);
  if(![name containsString:@"RemoteKeyboard"]&&![name containsString:@"KeyboardWindow"])continue;
  CGRect r=CGRectIntersection([w convertRect:[kw convertRect:kw.bounds toWindow:w] toView:host],bounds);
  if(MangoRectValid(r))[rects addObject:[NSValue valueWithCGRect:CGRectInset(r,-12,-12)]];
 }
 if(rects.count){
 CGFloat top=CGFLOAT_MAX;for(NSValue *v in rects)top=MIN(top,CGRectGetMinY(v.CGRectValue)+12);
 if(isfinite(top)){
 CGRect composer=[self composerBounds:w host:host keyboardTop:top];
 CGFloat avoidTop=CGRectIsNull(composer)?top-80:MIN(top-12,CGRectGetMinY(composer)-12);
 CGRect strip=CGRectMake(CGRectGetMinX(bounds),MAX(CGRectGetMinY(bounds),avoidTop),bounds.size.width,MAX(0,top-MAX(CGRectGetMinY(bounds),avoidTop)+2));
 if(MangoRectValid(strip))[rects addObject:[NSValue valueWithCGRect:strip]];
 }
 }
 return rects;
}
- (CGRect)avoidKeyboard:(CGRect)preferred inWindow:(UIWindow *)w allowOtherSide:(BOOL)other{ return [self avoidObstacles:[self keyboardObstacles:w] preferred:preferred inWindow:w allowOtherSide:other]; }
- (CGRect)avoidObstacles:(NSArray<NSValue *> *)obstacles preferred:(CGRect)preferred inWindow:(UIWindow *)w allowOtherSide:(BOOL)other{
 CGRect safe=[self safeBounds:w];
 if(!MangoRectValid(safe)||safe.size.width<preferred.size.width||safe.size.height<preferred.size.height)return CGRectNull;
 // During a reported keyboard transition, do not guess an unknown keyboard position.
 if(self.keyboardReported&&!self.keyboardFrameKnown&&obstacles.count==0)return CGRectNull;
 CGFloat inset=preferred.size.width>30?4:0;
 CGFloat minX=CGRectGetMinX(safe)+inset,maxX=CGRectGetMaxX(safe)-preferred.size.width-inset;
 if(maxX<minX)return CGRectNull;
 CGFloat minY=CGRectGetMinY(safe),maxY=CGRectGetMaxY(safe)-preferred.size.height;
 preferred.origin.x=MAX(minX,MIN(maxX,preferred.origin.x));
 preferred.origin.y=MAX(minY,MIN(maxY,preferred.origin.y));
 NSMutableArray<NSNumber *> *ys=[NSMutableArray arrayWithArray:@[@(preferred.origin.y),@(minY),@(maxY)]];
 for(NSValue *value in obstacles){
  CGRect r=value.CGRectValue;
  [ys addObject:@(CGRectGetMinY(r)-preferred.size.height)];
  [ys addObject:@(CGRectGetMaxY(r))];
 }
 NSArray<NSNumber *> *xs=other?@[@(preferred.origin.x),@(minX),@(maxX)]:@[@(preferred.origin.x)];
 CGRect best=CGRectNull;CGFloat cost=CGFLOAT_MAX;
 for(NSNumber *x in xs)for(NSNumber *y in ys){
  CGRect r=CGRectMake(x.doubleValue,MAX(minY,MIN(maxY,y.doubleValue)),preferred.size.width,preferred.size.height);
  BOOL blocked=NO;
  for(NSValue *value in obstacles)if(CGRectIntersectsRect(r,value.CGRectValue)){blocked=YES;break;}
  if(blocked)continue;
  CGFloat score=fabs(r.origin.y-preferred.origin.y)+2*fabs(r.origin.x-preferred.origin.x);
  if(score<cost){best=r;cost=score;}
 }
 return best;
}
- (void)recordEdgeState:(UIWindow *)w{
 if(self.edgeDragging)return;
 NSString *state=[NSString stringWithFormat:@"按钮#%@ instance=%d %@ 合并返回=%d hidden=%d frame=%@ keyboard=%d known=%d moving=%d orientation=%ld side=%@ · %@",MangoDiagID(self.button),self.button.superview!=nil,self.desktopExpanded?@"展开":@"收纳",self.mergedReturnEnabled,self.button?self.button.hidden:YES,NSStringFromCGRect(self.button.frame),self.keyboardReported,self.keyboardFrameKnown,self.keyboardTransition,(long)(w?w.windowScene.interfaceOrientation:0),[[[MangoCareStore shared] objectForKey:@"MangoEdgeLeft"] boolValue]?@"左":@"右",MangoDiagWindow(w)];
 if(![mangoDiagEdgeState isEqualToString:state]){mangoDiagEdgeState=state;MangoDiagEvent(@"芒果悬浮",state);}
}
- (void)place:(UIWindow *)w {
 if(!w||!self.button||(!MangoDesktopProcess()&&MangoNativeMenuActive()))return;
 CGRect r=[self safeBounds:w];
 BOOL compact=!self.desktopExpanded;
 CGFloat width=self.mergedReturnEnabled?(compact?28:48):(compact?22:48),height=self.mergedReturnEnabled?(compact?72:84):48;
 CGFloat h=MAX(0,r.size.height-height);
 NSDictionary *legacy=[NSUserDefaults.standardUserDefaults dictionaryForKey:[self positionKeyForWindow:w]];
 if(!legacy&&UIInterfaceOrientationIsPortrait([self edgeOrientation:w]))legacy=[NSUserDefaults.standardUserDefaults dictionaryForKey:[self positionKey]];
 id side=[[MangoCareStore shared] objectForKey:@"MangoEdgeLeft"];BOOL left=side?[side boolValue]:[legacy[@"left"] boolValue];
 NSDictionary *p=[NSUserDefaults.standardUserDefaults dictionaryForKey:[self positionKeyForWindow:w left:left]];
 if(!p&&(!legacy||[legacy[@"left"] boolValue]==left))p=legacy;
 CGFloat f=p?MAX(0,MIN(1,[p[@"y"] doubleValue])):0.5;
 CGRect desired=CGRectMake(left?CGRectGetMinX(r):MAX(CGRectGetMinX(r),CGRectGetMaxX(r)-width),CGRectGetMinY(r)+h*f,width,height);if(self.edgeDragging){CGPoint c=self.button.center;desired.origin=CGPointMake(MAX(CGRectGetMinX(r),MIN(CGRectGetMaxX(r)-width,c.x-width*.5)),MAX(CGRectGetMinY(r),MIN(CGRectGetMaxY(r)-height,c.y-height*.5)));}
 CGRect frame=[self avoidKeyboard:desired inWindow:w allowOtherSide:NO];
 if(CGRectIsNull(frame)){self.button.hidden=YES;[self recordEdgeState:w];return;}
 BOOL actualLeft=CGRectGetMidX(frame)<CGRectGetMidX(r);
 MangoGlassButton *glass=(MangoGlassButton *)self.button;BOOL changed=glass.mergedReturn!=self.mergedReturnEnabled||glass.upperHeight!=(compact?38:48);
 glass.mergedReturn=self.mergedReturnEnabled;glass.upperHeight=compact?38:48;glass.returnControl.hidden=!glass.mergedReturn;glass.returnSeparator.hidden=!glass.mergedReturn;glass.upperFeedback.hidden=!glass.mergedReturn;if(!CGRectEqualToRect(self.button.frame,frame))self.button.frame=frame;
 NSString *title=compact?(glass.mergedReturn?@"🥭":(actualLeft?@"›":@"‹")):@"🥭";if(![self.button.currentTitle isEqual:title])[self.button setTitle:title forState:UIControlStateNormal];
 CGFloat size=compact?(glass.mergedReturn?15:18):23;if(self.button.titleLabel.font.pointSize!=size)self.button.titleLabel.font=[UIFont systemFontOfSize:size weight:UIFontWeightMedium];
 self.button.accessibilityLabel=glass.mergedReturn?@"打开芒果自动滑动":(compact?@"展开芒果自动滑动":@"芒果自动滑动");
 self.button.accessibilityHint=glass.mergedReturn?@"上部打开控制面板，下部返回上一页，拖动整体移动":nil;
 id opacity=[[MangoCareStore shared] objectForKey:@"MangoGlobalBackOpacity"];CGFloat alpha=opacity?MAX(.4,MIN(1,[opacity doubleValue]/100.0)):.93;self.backButton.imageView.alpha=alpha;
 if(changed||glass.mergedReturn)[glass setNeedsLayout];[glass layoutIfNeeded];self.button.hidden=NO;
 [self recordEdgeState:w];
}
- (void)scheduleCollapse{
 NSUInteger token=++self.collapseToken;self.collapseDeadline=CACurrentMediaTime()+3;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(3*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
  if(token!=self.collapseToken||!self.eligible)return;
  if(!MangoDesktopProcess()&&MangoNativeMenuActive())return;
  if(self.edgeDragging||self.button.tracking||self.backButton.tracking){[self scheduleCollapse];return;}
  self.collapseDeadline=0;self.desktopExpanded=NO;
  UIWindow *w=self.button.window;
  if(w)[UIView animateWithDuration:.20 animations:^{[self place:w];}];
 });
}
- (void)hideOverlay{
 // Ownership loss only hides the global edge launcher. Douyin's local
 // countdown has its own foreground/keyboard/page visibility policy.
 if(!mangoDisplayLink||(mode!=1&&mode!=4&&mode!=5))MangoHUDHide();else MangoHUDRender();
 BOOL wasAttached=self.button.superview!=nil;self.button.hidden=YES;self.edgeDragging=NO;self.lastEdgeParent=nil;self.lastEdgeBounds=CGRectZero;
 [self.button removeFromSuperview];
 if(self.desktopWindow&&!self.desktopWindow.hidden)self.desktopWindow.hidden=YES;
 if(wasAttached)[self recordEdgeState:nil];
 MangoUnlockOverlay();
}
- (void)interaction{
 if(!self.eligible||self.applicationSuspended||(!MangoDesktopProcess()&&MangoNativeMenuActive()))return;
 if(!MangoDesktopProcess()&&MangoReadOwner()!=(uint64_t)getpid()){
  if(MangoClaimOwner()){self.desktopExpanded=YES;[self scheduleCollapse];}
  [self refresh];
 }
}
- (void)keyboardChanged:(NSNotification *)note{
 NSString *name=note.name;
 MangoReminderKeyboardEvent(note,MangoReminderOwnKeyboard()?mangoVideoControlHost:MangoContentWindow());
 BOOL hiding=[name isEqualToString:UIKeyboardWillHideNotification],hidden=[name isEqualToString:UIKeyboardDidHideNotification];
 NSValue *endValue=note.userInfo[UIKeyboardFrameEndUserInfoKey];
 if(endValue){mangoKeyboardEndFrame=endValue.CGRectValue;mangoKeyboardEndKnown=MangoRectValid(mangoKeyboardEndFrame);}
 if(hidden){mangoHUDKeyboard=NO;mangoKeyboardEndKnown=NO;mangoKeyboardGraceUntil=0;}
 else{
  UIWindow *content=MangoContentWindow();
  CGRect intersection=content&&mangoKeyboardEndKnown?CGRectIntersection([content convertRect:mangoKeyboardEndFrame fromCoordinateSpace:content.screen.coordinateSpace],content.bounds):CGRectNull;
  BOOL onScreen=content&&!CGRectIsNull(intersection)&&!CGRectIsEmpty(intersection)&&intersection.size.height>MAX(12,content.safeAreaInsets.bottom+8);
  mangoHUDKeyboard=!hiding&&(onScreen||(!mangoKeyboardEndKnown&&[name isEqualToString:UIKeyboardWillShowNotification]));
  mangoKeyboardGraceUntil=CACurrentMediaTime()+.45;
  if(mangoDisplayLink&&(mode==1||mode==4||mode==5))MangoHUDRender();
 }
 if([name isEqualToString:UIKeyboardDidHideNotification]){
  if(MangoDesktopProcess()&&mangoVideoControlHost&&!mangoVideoControlHost.inputTarget.isFirstResponder)[mangoVideoControlHost restoreInputKey];self.keyboardReported=NO;self.keyboardFrameKnown=NO;self.keyboardTransition=NO;
 }else if([name isEqualToString:UIKeyboardWillHideNotification]){
  // Keep the old obstruction until the keyboard actually disappears.
  self.keyboardTransition=YES;
 }else{
  self.keyboardReported=YES;
  self.keyboardTransition=[name isEqualToString:UIKeyboardWillChangeFrameNotification]||[name isEqualToString:UIKeyboardWillShowNotification];
  NSValue *value=note.userInfo[UIKeyboardFrameEndUserInfoKey];
  CGRect frame=value?value.CGRectValue:CGRectNull;
  // During motion, avoid both old and new keyboard regions conservatively.
  if(MangoRectValid(frame)&&self.keyboardTransition&&self.keyboardFrameKnown&&MangoRectValid(self.keyboardScreenFrame))frame=CGRectUnion(frame,self.keyboardScreenFrame);
  self.keyboardFrameKnown=MangoRectValid(frame);self.keyboardScreenFrame=frame;
 }
 if(!MangoDesktopProcess()&&([name isEqual:UIKeyboardDidShowNotification]||[name isEqual:UIKeyboardDidHideNotification]||[name isEqual:UIKeyboardDidChangeFrameNotification])){NSString *bid=NSBundle.mainBundle.bundleIdentifier;CGRect frame=self.keyboardFrameKnown?self.keyboardScreenFrame:CGRectZero;BOOL visible=self.keyboardReported&&self.keyboardFrameKnown;[[MangoCareStore shared] setObject:@{@"visible":@(visible),@"pid":@(getpid()),@"x":@(frame.origin.x),@"y":@(frame.origin.y),@"w":@(frame.size.width),@"h":@(frame.size.height)} forKey:[@"MangoGlobalKeyboard." stringByAppendingString:bid?:@""]];if(visible&&MangoCareIsApp(bid))[[MangoCareStore shared] setObject:@{@"bid":bid,@"pid":@(getpid())} forKey:@"MangoGlobalKeyboardOwner"];notify_post("com.mango.scroll.global.keyboard.v1");}
 UIWindow *w=self.button.window;
 if(!MangoDesktopProcess()&&MangoNativeMenuActive())return;
 if(w)[self place:w];
 [self refresh];
}
- (void)globalBackTap{
 mangoStoreCacheGeneration++;NSString *front=MangoGlobalBackTarget();if(!MangoCareIsApp(front)){MangoDiagEvent(@"小芒返回",[NSString stringWithFormat:@"当前没有可返回的前台应用 · %@",mangoLastTargetReject?:@"目标状态未确认"]);return;}
 if(!self.mergedReturnEnabled||self.edgeDragging)return;if(!UIAccessibilityIsReduceMotionEnabled()){UIImageView *glyph=self.backButton.imageView;[UIView animateWithDuration:.09 animations:^{glyph.transform=CGAffineTransformMakeTranslation(-2,0);} completion:^(BOOL finished){[UIView animateWithDuration:.18 animations:^{glyph.transform=CGAffineTransformIdentity;}];}];}
 MangoGlobalSend(front,@"back",0);
}
- (void)globalBackMenu:(UILongPressGestureRecognizer *)g{
 if(g.state!=UIGestureRecognizerStateBegan)return;
 id saved=[[MangoCareStore shared] access:@"MangoGlobalBackOff" value:@YES write:YES];if(!saved){MangoDiagEvent(@"小芒返回",@"关闭设置未保存");return;}self.mergedReturnEnabled=NO;MangoDiagEvent(@"小芒返回",@"用户关闭合并返回区域");[self refresh];
}
- (void)ensureButton{
 if(self.button)return;
 self.button=[[MangoGlassButton alloc]initWithFrame:CGRectMake(0,0,48,48)];
 if(MangoDesktopProcess()){
  MangoGlassButton *glass=(MangoGlassButton *)self.button;UIButton *back=[UIButton buttonWithType:UIButtonTypeCustom];self.backButton=back;glass.returnControl=back;back.backgroundColor=UIColor.clearColor;back.layer.cornerRadius=12;back.layer.cornerCurve=kCACornerCurveContinuous;back.hidden=YES;back.accessibilityLabel=@"小芒返回上一页";back.accessibilityHint=@"独立返回操作，长按关闭，拖动整体移动";
  UIColor *ink=[UIColor colorWithRed:.67 green:.19 blue:.41 alpha:1],*pressed=[UIColor colorWithRed:.74 green:.21 blue:.46 alpha:.32];[back setImage:[UIImage systemImageNamed:@"arrow.left" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];back.tintColor=ink;
  [back addTarget:self action:@selector(globalBackTap) forControlEvents:UIControlEventTouchUpInside];
  [back addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *b=(UIButton *)a.sender;b.backgroundColor=pressed;b.tintColor=UIColor.whiteColor;if(!UIAccessibilityIsReduceMotionEnabled())b.imageView.transform=CGAffineTransformMakeScale(.90,.90);}] forControlEvents:UIControlEventTouchDown|UIControlEventTouchDragEnter];
  [back addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *b=(UIButton *)a.sender;[UIView animateWithDuration:.23 delay:0 usingSpringWithDamping:.76 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{b.backgroundColor=UIColor.clearColor;b.tintColor=ink;b.imageView.transform=CGAffineTransformIdentity;} completion:nil];}] forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel|UIControlEventTouchDragExit];
  UIView *separator=[UIView new];separator.backgroundColor=[UIColor colorWithWhite:1 alpha:.52];separator.userInteractionEnabled=NO;separator.hidden=YES;glass.returnSeparator=separator;[glass addSubview:separator];[glass addSubview:back];
  UIView *feedback=[UIView new];feedback.backgroundColor=[UIColor colorWithRed:.74 green:.21 blue:.46 alpha:1];feedback.alpha=0;feedback.userInteractionEnabled=NO;feedback.hidden=YES;glass.upperFeedback=feedback;[glass insertSubview:feedback aboveSubview:glass.mangoBlur];
  UILongPressGestureRecognizer *hold=[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(globalBackMenu:)];hold.minimumPressDuration=1.1;[back addGestureRecognizer:hold];
 }
 MangoDiagEvent(@"芒果悬浮",[NSString stringWithFormat:@"创建按钮#%@",MangoDiagID(self.button)]);
 [self.button addTarget:self action:@selector(edit) forControlEvents:UIControlEventTouchUpInside];
 UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(drag:)];
 pan.delaysTouchesBegan=NO;pan.delaysTouchesEnded=NO;pan.cancelsTouchesInView=YES;[self.button addGestureRecognizer:pan];
}
- (void)refresh {
 if(self.refreshing)return;self.refreshing=YES;
 @try{[self refreshOnce];}@finally{self.refreshing=NO;}
}
- (void)refreshOnce {
 BOOL desktop=MangoDesktopProcess();
 if(!desktop&&(self.applicationSuspended||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive))return;
 if(mangoMemoPreviewOpen||mangoMemoFileShareOpen){if(!desktop)return;}
 if(!desktop&&MangoNativeMenuActive()){
  if(mangoDisplayLink)stop();
  mangoForegroundSession=nil;mangoManualContinuation=nil;mangoGestureAllowed=NO;mangoTrackedTouch=nil;
  return;
 }
 UIWindow *content=MangoContentWindow();
 if(!desktop){
  NSDictionary *c=config();MangoPresencePublish();
  if(![c[@"enabled"] boolValue]&&mangoDisplayLink)stop();
  if(!content)return;
  if(!MangoMemoShared()&&!MangoQuickPanelView(MangoPageView(content)))MangoMemoTick(content);
 }else{
  BOOL switching=MangoSwitcherVisible();static BOOL wasSwitcher=NO;if(switching!=wasSwitcher){wasSwitcher=switching;MangoDiagEvent(@"后台多任务",switching?@"进入后台卡片":@"退出后台卡片");}
  NSString *front=MangoCareFront();MangoReturnTrackFront(front);BOOL locked=[front isEqual:@"locked"];
  static NSString *priorFront;if(![priorFront isEqual:front]){priorFront=[front copy];MangoDiagEvent(@"全局窗口",[NSString stringWithFormat:@"界面=%@ · 面板#%@ · 悬浮#%@",switching?@"后台多任务":front,MangoDiagID(mangoVideoControlHost),MangoDiagID(self.button)]);}
  if(mangoVideoControlHost&&mangoVideoControlHost.hidden!=locked)mangoVideoControlHost.hidden=locked;
  if(!locked){if(mangoVideoControlHost&&!mangoVideoControlHost.hidden)MangoUIWindowSync(mangoVideoControlHost);if(mangoMemoPreviewWindow&&!mangoMemoPreviewWindow.hidden)MangoUIWindowSync(mangoMemoPreviewWindow);}
  if(locked){if(self.desktopWindow)self.desktopWindow.hidden=YES;if(mangoMemoPreviewWindow)mangoMemoPreviewWindow.hidden=YES;return;}
  if(mangoMemoPreviewWindow&&mangoMemoPreviewWindow.hidden)mangoMemoPreviewWindow.hidden=NO;
  if(!self.desktopWindow&&!content.windowScene)return;
  NSDictionary *snapshot=MangoSharedSnapshot(Domain);id enabled=snapshot[@"DesktopMemoFloat"];if(!enabled)enabled=CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("DesktopMemoFloat"),(__bridge CFStringRef)Domain));
  NSDictionary *selected=[snapshot[@"Apps"][front] isKindOfClass:NSDictionary.class]?snapshot[@"Apps"][front]:nil;
  BOOL appSelected=[snapshot[@"AllApps"] boolValue]||(selected&&(!selected[@"enabled"]||[selected[@"enabled"] boolValue]));
  if(switching||[front isEqual:@"home"]||MangoCareIsApp(front))self.globalFloatVisible=switching||([front isEqual:@"home"]?(!enabled||[enabled boolValue]):appSelected);id backOff=[[MangoCareStore shared] objectForKey:@"MangoGlobalBackOff"];if([backOff isKindOfClass:NSNumber.class])self.mergedReturnEnabled=![backOff boolValue];else if(!self.button)self.mergedReturnEnabled=YES;BOOL show=mangoVideoControlHost||self.globalFloatVisible||self.mergedReturnEnabled;
  if(!show){if(self.desktopWindow)self.desktopWindow.hidden=YES;self.eligible=NO;return;}
  if(!self.eligible){self.eligible=YES;if(!self.button)self.desktopExpanded=NO;}
  if(MangoReadOwner()!=(uint64_t)getpid())MangoClaimOwner();
  // Existing global panel and preview synchronized before visibility checks.
 }
 if(!desktop&&MangoOrdinaryAllowed()&&MangoDouyin()&&mangoDMReturnScroll){
 UIView *front=MangoPageView(content);UIScrollView *saved=mangoDMReturnScroll;UIView *savedPage=mangoDMReturnPage;
 if(!mangoDMVisitedDetail&&CACurrentMediaTime()-mangoDMEntryAt<5&&front&&front!=savedPage){UIScrollView *candidate=nil;CGFloat score=0;findSurface(front,NO,YES,0,&candidate,&score);if(MangoPrivatePlayback(candidate))mangoDMVisitedDetail=YES;}
 if(mangoDMVisitedDetail&&!mangoDisplayLink&&saved.window==content&&savedPage.window==content&&MangoVisibleOnPage(savedPage)&&!MangoQuickPanelView(front)&&(front==savedPage||[savedPage isDescendantOfView:front])&&!MangoKeyboardVisibleIn(content)){
 mangoDMReturnScroll=nil;mangoDMReturnPage=nil;mangoDMVisitedDetail=NO;mangoGestureStatus=@"返回私信 · 等待主动滑动";
 }else if(!mangoDMVisitedDetail&&CACurrentMediaTime()-mangoDMEntryAt>=5){mangoDMReturnScroll=nil;mangoDMReturnPage=nil;}
 }
 if(!desktop){
  if(MangoOrdinaryAllowed()&&mangoForegroundSession)MangoRestoreForeground(content);
  if(mangoDisplayLink&&(mode==1||mode==4)&&!mangoHUDTouchPending)MangoHUDRender();
  return;
 }
 if(!self.edgeDragging&&(mangoMemoSettingsOpen||MangoVideoControlVisible()||MangoQuickPanelView(MangoPageView(content))||self.ownedPanel.presentingViewController)){self.desktopExpanded=NO;}
 [self ensureButton];
 UIWindow *target=content;
 UIView *parent=content.rootViewController.viewIfLoaded;
 if(!parent||parent.window!=content||!MangoRectValid(parent.bounds))parent=content;
 if(desktop){
  if(!self.desktopWindow){
   self.desktopWindow.hidden=YES;
   self.desktopWindow=[[MangoOverlayWindow alloc]initWithWindowScene:content.windowScene];
   self.desktopWindow.backgroundColor=UIColor.clearColor;self.desktopWindow.windowLevel=UIWindowLevelStatusBar+1;
   UIViewController *vc=[MangoUIHostController new];vc.view.backgroundColor=UIColor.clearColor;
   self.desktopWindow.rootViewController=vc;self.desktopWindow.mangoControl=self.button;self.desktopWindow.mangoReturnControl=nil;
   MangoDiagEvent(@"芒果悬浮",[NSString stringWithFormat:@"创建桌面悬浮窗口 · %@",MangoDiagWindow(self.desktopWindow)]);
  }
  CGFloat level=self.mergedReturnEnabled?UIWindowLevelStatusBar+8:UIWindowLevelStatusBar+1;if(self.mergedReturnEnabled)for(UIWindow *other in self.desktopWindow.windowScene.windows)if(other!=self.desktopWindow&&!other.hidden&&[NSStringFromClass(other.class) isEqual:@"XMFloatingWindow"])level=MAX(level,other.windowLevel+1);if(self.desktopWindow.windowLevel!=level)self.desktopWindow.windowLevel=level;
   MangoUIWindowSync(self.desktopWindow);
  target=self.desktopWindow;parent=target.rootViewController.view;
  [target layoutIfNeeded];[parent layoutIfNeeded];
 }else if(self.desktopWindow&&!self.desktopWindow.hidden)self.desktopWindow.hidden=YES;
 // A window change reparents the same instance, never creates a second button.
 if(self.button.superview!=parent){[self.button removeFromSuperview];[parent addSubview:self.button];MangoDiagEvent(@"芒果悬浮",[NSString stringWithFormat:@"按钮重新挂载 parent#%@ · %@",MangoDiagID(parent),MangoDiagWindow(target)]);}
 // Remove stale duplicate instances in this process (including previous scene windows).
 for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
  if(![scene isKindOfClass:UIWindowScene.class])continue;
  for(UIWindow *w in ((UIWindowScene *)scene).windows){
   for(UIView *child in [w.subviews copy])if(child!=self.button&&[child isKindOfClass:MangoGlassButton.class])[child removeFromSuperview];
  }
 }
 BOOL revealDesktop=desktop&&self.desktopWindow.hidden;
 CGRect geometry=[self safeBounds:target];UIInterfaceOrientation orientation=[self edgeOrientation:target];
 BOOL geometryChanged=self.lastEdgeParent!=parent||!CGRectEqualToRect(self.lastEdgeBounds,geometry)||self.lastEdgeOrientation!=orientation;
 if(geometryChanged){
  self.lastEdgeParent=parent;self.lastEdgeBounds=geometry;self.lastEdgeOrientation=orientation;
  [self.button.layer removeAllAnimations];self.button.transform=CGAffineTransformIdentity;
  if(self.edgeDragging){self.desktopExpanded=YES;self.collapseDeadline=0;}
 }
 // A deadline checked on every refresh survives animation/run-loop interruptions.
 if(self.desktopExpanded&&!self.edgeDragging&&!self.button.tracking&&!self.backButton.tracking&&self.collapseDeadline>0&&CACurrentMediaTime()>=self.collapseDeadline){self.desktopExpanded=NO;self.collapseDeadline=0;self.collapseToken++;}
 if(self.desktopExpanded&&self.collapseDeadline<=0&&!self.edgeDragging)[self scheduleCollapse];
 if((!self.edgeDragging&&!self.button.tracking&&!self.backButton.tracking)||geometryChanged){[UIView performWithoutAnimation:^{[self place:target];}];}
 else{CGRect f=[self avoidKeyboard:self.button.frame inWindow:target allowOtherSide:YES];if(!CGRectIsNull(f)){self.button.frame=f;self.button.hidden=NO;}else self.button.hidden=YES;}
 [parent bringSubviewToFront:self.button];
 if(!self.mergedReturnEnabled&&(!self.globalFloatVisible||mangoMemoSettingsOpen||MangoVideoControlVisible()||self.ownedPanel.presentingViewController))self.button.hidden=YES;
 if(revealDesktop){[UIView performWithoutAnimation:^{self.desktopWindow.hidden=NO;}];}

}
- (void)drag:(UIPanGestureRecognizer *)g {
 UIWindow *w=self.button.window;if(!w)return;
 CGRect r=[self safeBounds:w];
 UIView *host=self.button.superview;if(!host)return;
 if(g.state==UIGestureRecognizerStateBegan){
  self.edgeDragging=YES;self.collapseToken++;self.collapseDeadline=0;self.desktopExpanded=YES;
  [UIView performWithoutAnimation:^{[self place:w];}];
 }
 if(!self.edgeDragging)return;
 CGPoint t=[g translationInView:host], c=self.button.center;
 CGFloat hw=self.button.bounds.size.width*.5,hh=self.button.bounds.size.height*.5;
 c.x=MAX(CGRectGetMinX(r)+hw,MIN(CGRectGetMaxX(r)-hw,c.x+t.x));
 c.y=MAX(CGRectGetMinY(r)+hh,MIN(CGRectGetMaxY(r)-hh,c.y+t.y));
 CGRect desired=CGRectMake(c.x-hw,c.y-hh,hw*2,hh*2);
 CGRect safe=[self avoidKeyboard:desired inWindow:w allowOtherSide:YES];
 if(CGRectIsNull(safe))self.button.hidden=YES;
 else{self.button.hidden=NO;self.button.frame=safe;}
 [g setTranslation:CGPointZero inView:host];
 if(g.state==UIGestureRecognizerStateEnded || g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){
  self.edgeDragging=NO;
  if(g.state==UIGestureRecognizerStateEnded&&!CGRectIsNull(safe)){
   CGFloat f=(CGRectGetMidY(safe)-CGRectGetMinY(r)-hh)/MAX(1,r.size.height-2*hh);
   BOOL left=CGRectGetMidX(safe)<CGRectGetMidX(r);[[MangoCareStore shared] setBool:left forKey:@"MangoEdgeLeft"];
   if(![self keyboardObstacles:w].count)[NSUserDefaults.standardUserDefaults setObject:@{@"left":@(left),@"y":@(MAX(0,MIN(1,f)))} forKey:[self positionKeyForWindow:w left:left]];
  }
  [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:.18 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{[self place:w];} completion:nil];[self scheduleCollapse];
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
 if(!MangoDesktopProcess()||!self.eligible||mangoVideoControlClosing)return;
 if(mangoVideoControlHost){MangoDiagEvent(@"控制面板",@"已有全局面板，保持当前页面");return;}
 if(mangoManagerActive||mangoManagerPhase!=0){MangoDiagEvent(@"防重入",@"备忘录管理器活动");return;}
 CFTimeInterval now=CACurrentMediaTime();if(now-self.panelRequestAt<.35)return;self.panelRequestAt=now;
 UIWindow *w = self.desktopWindow;
for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
    if (![scene isKindOfClass:UIWindowScene.class] ||
        scene.activationState != UISceneActivationStateForegroundActive) {
        continue;
    }

    for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
        if (candidate.hidden || candidate.alpha < .01 ||
            !candidate.rootViewController) {
            continue;
        }

        if ([NSStringFromClass(candidate.class)
             isEqualToString:@"SBHomeScreenWindow"]) {
            w = candidate;
            break;
        }
    }

    if ([NSStringFromClass(w.class)
         isEqualToString:@"SBHomeScreenWindow"]) {
        break;
    }
}

if (!w.windowScene) return;
 NSString *front=MangoGlobalBackTarget();BOOL app=MangoReturnApp(front)&&!MangoSwitcherVisible();
 MangoVideoControlWindow *host=[[MangoVideoControlWindow alloc]initWithWindowScene:w.windowScene];host.frame=w.windowScene.coordinateSpace.bounds;host.backgroundColor=UIColor.clearColor;host.windowLevel=UIWindowLevelStatusBar+4;
 mangoVideoControlHost=host;mangoVideoControlWindow=host;mangoVideoControlSource=w;
 UIViewController *root;
 if(app){
  MangoQuickPanel *p=[MangoQuickPanel new];p.targetBid=front;NSDictionary *c=MangoGlobalAppConfig(front);NSInteger current=[c[@"mode"] integerValue];p.chosenMode=[@[@0,@1,@4,@5] containsObject:@(current)]?current:0;p.baseMode=p.chosenMode==1?([MangoAppOption(front,@"baseMode") integerValue]==4?4:0):p.chosenMode;p.seconds=MAX(2,MIN(4000,[c[@"interval"] doubleValue]));p.diagnostics=[NSString stringWithFormat:MANGO_VERSION @" · 全局 SpringBoard · 目标 %@%@",front,MangoCareDiagnostics()];p.launch=^(NSInteger selected){if([MangoGlobalBackTarget() isEqual:front]&&!MangoSwitcherVisible())MangoGlobalSend(front,@"start",selected);else MangoDiagEvent(@"全局指令",@"目标已离开前台，取消滑动启动");};root=p;MangoGlobalSend(front,@"diagnostic",0);
 }else{
  MangoCareMemoPanel *p=[MangoCareMemoPanel alertControllerWithTitle:@"" message:nil preferredStyle:UIAlertControllerStyleAlert];p.page=9;p.targetWindow=host;p.independentClose=^{MangoCloseVideoControl();};root=p;
 }
 self.ownedPanel=root;self.desktopExpanded=NO;
 objc_setAssociatedObject(host,&mangoUIPanelWindowKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
 host.rootViewController=root;MangoUIWindowSync(host);
 [root loadViewIfNeeded];
 [root.view setNeedsLayout];host.hidden=NO;MangoUIWindowSync(host);
 [host layoutIfNeeded];[root.view layoutIfNeeded];
 MangoDiagEvent(@"控制面板",[NSString stringWithFormat:@"SpringBoard 全局打开 · 目标=%@ · %@ · 根控制器#%@",app?front:@"桌面",MangoDiagWindow(host),MangoDiagID(root)]);
}

@end
static MangoEdge *edge;
static void MangoInstallPan(UIScrollView *view){
 if(!view||!view.window||!driver)return;
 // WeChat uses the passive event observer only: never attach additional actions
 // to its native recognizers, including menu/selection recognizers.
 if(!MangoTelegramProcess())return;
 UIPanGestureRecognizer *pan=view.panGestureRecognizer;
 if(MangoTelegramScroller(view)){
  if(!mangoPanOwners)mangoPanOwners=[NSMapTable weakToWeakObjectsMapTable];
  [mangoPanOwners setObject:view forKey:pan];
 }
 if(objc_getAssociatedObject(view,&installed))return;
 // Passive native end observation restricted to supported media feeds.
 // No target attached to any app-owned recognizer. The original UIKit
 // dispatch is the only gesture driver; Mango observes completed touches.
 objc_setAssociatedObject(view,&installed,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void MangoInstallSettingsPans(UIView *view,NSUInteger depth,NSUInteger *count){
 if(!view||depth>32||(*count)++>=1800||!view.window)return;
 BOOL tg=[view isKindOfClass:UIScrollView.class]&&MangoTelegramScroller((UIScrollView *)view);
 if(!tg&&(view.hidden||view.alpha<.01)&&!MangoTelegramProcess())return;
 if([view isKindOfClass:UIScrollView.class])MangoInstallPan((UIScrollView *)view);
 for(UIView *child in view.subviews)MangoInstallSettingsPans(child,depth+1,count);
}
%hook AVPlayer
- (void)play{ %orig; MangoRememberPlayer(self); }
- (void)playImmediatelyAtRate:(float)rate{ %orig; MangoRememberPlayer(self); }
- (void)setRate:(float)rate{ %orig; if(rate>0)MangoRememberPlayer(self); }
- (void)replaceCurrentItemWithPlayerItem:(AVPlayerItem *)item{ %orig; if(item)MangoRememberPlayer(self); }
%end
%hook AVPlayerLayer
- (void)setPlayer:(AVPlayer *)player{ %orig; MangoRememberPlayer(player); }
%end
%hook UIScrollView
- (void)didMoveToWindow{
 %orig;
 if(!self.window){if(active==self){if(mode==5&&mangoNovelTransitionAt)return;if(mangoRunningSession)MangoDetachForeground();else stop();}return;}
 MangoInstallPan(self);
}
%end
%hook UIViewController
- (void)viewDidAppear:(BOOL)animated{
 %orig;
 if(MangoIsSettings()||MangoTelegramProcess()){
  UIView *view=self.viewIfLoaded;
  if(view.window){NSUInteger count=0;MangoInstallSettingsPans(view,0,&count);}
 }
}
%end
// Both dispatch entry points share one observation pass per synchronous event.
static void MangoStopForTouch(void){
 UIScrollView *v=active;
 // Cancel only an animation started by Mango's own paging engine, at its displayed offset.
 // Do not cancel native motion by writing a content offset on a touch.
 // Stopping our display link is sufficient to release the engine.
 (void)v;
 stop();
 mangoGestureStatus=@"触摸停止，下一次滑动才重新启动";mangoHUDStatus=@"已停止 · 等待重新启动";
}
static BOOL MangoHUDHit(UITouch *t){
 if(!mangoCountdownHUD.window||t.window!=mangoCountdownHUD.window)return NO;
 UIView *hit=t.view?:[t.window hitTest:[t locationInView:t.window] withEvent:nil];
 return hit&&(hit==mangoCountdownHUD||[hit isDescendantOfView:mangoCountdownHUD]);
}
static void MangoManualCheck(MangoManualContinuation *record){
 if(!MangoOrdinaryAllowed()){mangoManualContinuation=nil;return;}
 if(!record||record!=mangoManualContinuation)return;
 if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive&&mangoInterruptedSession){MangoSuspendForeground();return;}
  UIScrollView *v=record.scroll;
 UIView *page=record.page;
 UIWindow *w=record.window;
 if(record.dyOriginBound&&(!w||!v||v!=record.dyInitialScroll||!page||page.window!=w||MangoPageView(w)!=page||
    v.window!=w||(page!=w&&![v isDescendantOfView:page])||!MangoVisibleOnPage(v)||!MangoDYWorkFeed(v)||
    MangoNativeMenuActive()||MangoProtectedMediaWindow(w)||mangoMemoSettingsOpen||mangoMemoPreviewOpen||mangoMemoFileShareOpen)){
  mangoManualContinuation=nil;mangoGestureAllowed=NO;
  MangoDiagEvent(@"启动保护",@"原生换页观察终止 · 原容器或页面已变化");return;
 }
 if(w&&(MangoKeyboardVisibleIn(w)||
        MangoEditingWindow(w)||
        (MangoDouyin()&&MangoDYCommentOverlay(w)))){
    mangoManualContinuation=nil;
    gestureGeneration++;
    mangoGestureAllowed=NO;
    mangoTrackedTouch=nil;
    mangoGestureStatus=@"原生交互保护 · 取消延迟换页";
    MangoDiagEvent(@"交互保护",@"键盘或评论区活动，取消延迟换页");
    return;
 }
 if(MangoDouyin()&&!record.dyOriginBound&&!record.photos&&!record.ks&&w&&!MangoFrontComment(w)){
  UIScrollView *front=(v&&v.window==w&&MangoVisibleOnPage(v)&&MangoDYWorkFeed(v))?v:MangoDYGestureFeed(nil,w);if(front&&MangoDYWorkFeed(front)){v=front;page=MangoPageView(w);record.scroll=v;record.page=page;}
 }
 if(MangoDouyin()&&!record.dyOriginBound&&record.generation==gestureGeneration&&w&&!MangoEditingWindow(w)&&!MangoFrontComment(w)&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&CACurrentMediaTime()<record.deadline&&(!v||!page||v.window!=w||page.window!=w||!MangoVisibleOnPage(v)||!MangoVisibleOnPage(page))){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,80*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoManualCheck(record);});return;}
 if(record.generation!=gestureGeneration||!v||!page||!w||v.window!=w||page.window!=w||
    !MangoVisibleOnPage(page)||!MangoVisibleOnPage(v)||MangoQuickPanelView(MangoPageView(w))||
    MangoEditingWindow(w)||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||(mangoDisplayLink&&!(record.photos&&mangoHUDPaused&&active==v))){
  mangoManualContinuation=nil;if(MangoDouyin()){mangoAWELastStart=@"手动换页确认被页面/手势/交互保护拒绝";MangoDiagEvent(@"启动保护",mangoAWELastStart);}return;
 }
 if(record.photos){
  BOOL settling=v.tracking||v.dragging||v.decelerating;NSString *identity=MangoAWEObject(MangoPhotosAsset(v),@"localIdentifier");
  if(!settling&&record.swipeX<-18&&record.photoID.length&&identity.length&&![identity isEqualToString:record.photoID]&&v.contentOffset.x-record.offset>=MAX(24,v.bounds.size.width*.25)&&MangoPhotosPager(v)){mangoManualContinuation=nil;if([driver startIn:v axisX:YES direction:1 velocity:150]){mangoStartedGeneration=record.generation;mangoGestureStatus=@"相册已确认下一张 · 重新计时";}return;}
  if(CACurrentMediaTime()>=record.deadline){mangoManualContinuation=nil;mangoGestureStatus=@"相册未确认下一张 · 保持暂停";return;}
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW,80*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoManualCheck(record);});return;
 }
 // Increasing vertical offset means the next work; decreasing offset
 // means the previous work. Wait for UIKit's native page to settle.
 if(MangoFrontComment(w)||(!MangoDYWorkFeed(v)&&!MangoKSFeed(v)&&MangoForegroundList(w))){mangoManualContinuation=nil;return;}
 if(record.ks){UIScrollView *candidate=MangoKSForegroundFeed(w);if(candidate&&candidate.window==w)v=candidate;}
 CGFloat delta=v.contentOffset.y-record.offset;
 CGFloat threshold=MAX(32,v.bounds.size.height*(record.ks?.26:.45));
 UIView *current=record.ks?MangoKSCurrentCell(v):nil;NSIndexPath *idx=nil;
 if(record.ks&&[v isKindOfClass:UITableView.class]&&[current isKindOfClass:UITableViewCell.class])idx=[(UITableView *)v indexPathForCell:(UITableViewCell *)current];
 NSComparisonResult order=idx&&record.ksIndex?[idx compare:record.ksIndex]:NSOrderedSame;
 BOOL forward=delta>=threshold||(record.ks&&order==NSOrderedDescending&&record.swipeY<-12);
 BOOL backward=delta<=-threshold||(record.ks&&order==NSOrderedAscending&&record.swipeY>12);
 if(MangoDYWorkFeed(v)&&!record.ks){
  UIView *cell=MangoAWECurrentCell(v);NSString *identity=MangoAWEItemID(MangoAWECellModel(cell));if(!identity.length)identity=MangoAWEItemID(MangoAWEObject(MangoAWEFeedController(v),@"currentAweme"));
  NSIndexPath *idx=MangoDYCenteredIndex(v);BOOL same=record.dyInitialScroll==v;
  BOOL changed=record.dyID.length&&identity.length&&![identity isEqualToString:record.dyID];
  BOOL indexForward=same&&idx&&record.dyIndex&&[idx compare:record.dyIndex]==NSOrderedDescending;
  BOOL indexBackward=same&&idx&&record.dyIndex&&[idx compare:record.dyIndex]==NSOrderedAscending;
  forward=record.swipeY<-18&&MangoDYWorkFeed(v)&&((MangoAWECenterCell(cell,v)&&(changed||indexForward))||(same&&delta>=threshold&&(!v.tracking&&!v.dragging&&!v.decelerating)));
  backward=record.swipeY>18&&(indexBackward||(same&&delta<=-threshold));
 }
 if(record.ks&&idx&&record.ksIndex&&order!=NSOrderedSame){forward=order==NSOrderedDescending&&record.swipeY<=0;backward=order==NSOrderedAscending&&record.swipeY>=0;}
 if(record.ks&&current&&record.ksCell&&current!=record.ksCell&&(!idx||!record.ksIndex)){forward=forward||record.swipeY<-24;backward=backward||record.swipeY>24;}
 BOOL settling=v.tracking||v.dragging||v.decelerating;
 if(!settling&&backward){
  stop();mangoStartedGeneration=record.generation;mangoGestureAllowed=NO;
  mangoGestureStatus=@"返回上一条作品，已停止自动切换";
  return;
 }
 if(!settling&&forward&&record.swipeY<-18){
  if(MangoDouyin()&&record.dyNextStartAttempt>CACurrentMediaTime()&&CACurrentMediaTime()<record.deadline){
   dispatch_after(dispatch_time(DISPATCH_TIME_NOW,80*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoManualCheck(record);});return;
  }
  if(MangoDouyin())record.dyNextStartAttempt=CACurrentMediaTime()+.45;
  if(record.dyOriginBound&&!MangoFrontMediaOwns(v)){
   if(CACurrentMediaTime()<record.deadline&&!MangoNativeMenuActive()&&!MangoFrontComment(w)&&!MangoDouyinMessageSurface(v)){
    mangoAWELastStart=@"作品已变化 · 等待原容器前台确认";
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,80*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoManualCheck(record);});return;
   }
   mangoManualContinuation=nil;MangoDiagEvent(@"启动保护",@"作品变化已观察 · 前台归属未确认，保持停止");return;}
  if(record.dyOriginBound)MangoDiagEvent(@"启动保护",@"原容器原生作品变化已确认 · 申请正常启动");
  BOOL paused=record.wasPaused;
  mangoManualContinuation=nil;
  if([driver startIn:v axisX:NO direction:1 velocity:150]){
   mangoStartedGeneration=record.generation;mangoHUDPaused=paused;mangoVideoCooldown=CACurrentMediaTime()+.35;if(MangoDouyin())MangoDiagEvent(@"启动保护",@"已确认真实换页 · 自动切换已启动");
   mangoGestureStatus=paused?@"手动切换下一条，保持暂停":@"手动切换下一条，自动切换继续";return;
  }
  if((record.ks||MangoDouyin())&&CACurrentMediaTime()<record.deadline&&record.generation==gestureGeneration){mangoManualContinuation=record;}else{if(MangoDouyin()){mangoAWELastStart=[NSString stringWithFormat:@"手动换页已确认，但%@",mangoAWELastStart?:@"启动入口拒绝"];MangoDiagEvent(@"启动保护",mangoAWELastStart);}return;}
 }
 if(CACurrentMediaTime()>=record.deadline){mangoManualContinuation=nil;mangoGestureStatus=@"换页未确认，保持停止";MangoDiagEvent(@"启动保护",[NSString stringWithFormat:@"换页未确认 delta=%.1f threshold=%.1f settling=%d swipe=%.1f",delta,threshold,settling,record.swipeY]);return;}
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,80*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoManualCheck(record);});
}
static void MangoManualSchedule(void){
 if(!MangoOrdinaryAllowed()){mangoManualContinuation=nil;return;}
 MangoManualContinuation *record=mangoManualContinuation;
 if(!record||record.scheduled)return;
 if(MangoDouyin()&&!record.photos&&!record.ks&&(record.swipeY>-MangoDYIntentMinimum||fabs(record.swipeY)<1.15*fabs(record.swipeX))){mangoManualContinuation=nil;return;}
 record.scheduled=YES;record.deadline=CACurrentMediaTime()+((record.ks||MangoDouyin())?6.0:2.5);if(MangoDouyin()){mangoAWELastStart=@"等待原生换页确认";MangoDiagEvent(@"启动保护",mangoAWELastStart);}
 // Observe the native swipe settling; do not synthesize a second swipe.
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(MangoDouyin()?230:150)*NSEC_PER_MSEC),dispatch_get_main_queue(),^{MangoManualCheck(record);});
}
// Explicit native controls and navigation chrome are not scroll origins.
static BOOL MangoNativeEntry(UIView *hit){
 if(!hit)return NO;
 BOOL crossedScroll=NO;
 for(UIView *v=hit;v&&![v isKindOfClass:UIWindow.class];v=v.superview){
  if([v isKindOfClass:UIScrollView.class]){if(!MangoDouyin())break;crossedScroll=YES;continue;}
  if([v isKindOfClass:UIControl.class]||[v isKindOfClass:UINavigationBar.class]||[v isKindOfClass:UITabBar.class])return YES;
  // Above a scroll ancestor only concrete UIKit controls/bars are evidence.
  if(crossedScroll)continue;
  NSString *n=NSStringFromClass(v.class).lowercaseString;
  if([n containsString:@"button"]||[n containsString:@"searchbar"]||[n containsString:@"searchbox"]||[n containsString:@"navigationbar"]||[n containsString:@"tabbar"])return YES;
  if(MangoDouyin()&&([n containsString:@"topbar"]||[n containsString:@"bottomtab"]||[n containsString:@"tabitem"]||[n containsString:@"searchentrance"]||[n containsString:@"mallentrance"]))return YES;
  if(![v isKindOfClass:UICollectionViewCell.class]&&![v isKindOfClass:UITableViewCell.class]&&v.isAccessibilityElement&&(v.accessibilityTraits&UIAccessibilityTraitButton))return YES;
 }
 return NO;
}
// A private feed may recycle its offset before native dispatch returns.
// Only allow read-only work-change verification in the original page/owner.
static BOOL MangoDYCanObserveWork(UIScrollView *owner,UIWindow *w,NSUInteger generation){
 UIView *front=mangoDYGestureFront;
 return owner&&w&&w==mangoTouchWindow&&owner==mangoInitialWorkScroll&&owner==mangoDYIntentScroll&&owner.window==w&&
  generation==gestureGeneration&&generation==mangoInitialWorkGeneration&&generation!=mangoStartedGeneration&&
  mangoInitialDYCaptured&&(mangoInitialDYID.length||mangoInitialDYIndex)&&
  front&&front.window==w&&MangoPageView(w)==front&&(front==w||[owner isDescendantOfView:front])&&
  MangoDYWorkFeed(owner)&&MangoVisibleOnPage(owner);
}
static BOOL MangoDYHasScrollOrigin(UITouch *t){
 if(!t.window||!t.view||t.view.window!=t.window||!MangoReturnWindow(t.window))return NO;
 for(UIView *v=t.view;v&&v!=t.window;v=v.superview)if([v isKindOfClass:UIScrollView.class])return YES;
 return NO;
}
static BOOL MangoDYOwnTouchView(UIView *v){
 if(!v)return NO;
 if(MangoOwnPanel(v)||MangoQuickPanelView(v))return YES;
 if(mangoCountdownHUD&&(v==mangoCountdownHUD||[v isDescendantOfView:mangoCountdownHUD]))return YES;
 if(mangoReminderBanner&&(v==mangoReminderBanner||[v isDescendantOfView:mangoReminderBanner]))return YES;
 for(UIView *p=v;p&&p!=v.window;p=p.superview)if([p isKindOfClass:MangoGlassButton.class])return YES;
 return NO;
}
static void MangoDYReleaseNativeEntry(void){
 // Release only our automation lease, not UIKit's touch or scroll state.
 BOOL pending=mangoDisplayLink||mangoGestureAllowed||mangoTrackedTouch||mangoManualContinuation||mangoForegroundSession||mangoRunningSession||mangoInterruptedSession;
 MangoSlideCancelPending();MangoDYClearAdvance();
 if(mangoDisplayLink)stop();
 mangoStopTouch=YES;mangoTouchView=nil;mangoTouchWindow=nil;mangoTouchPage=nil;
 mangoDYIntentScroll=nil;mangoDYIntentOffset=0;mangoDYIntentPan=NO;mangoDYGestureFront=nil;
 mangoInitialWorkScroll=nil;mangoInitialWorkOffset=0;mangoInitialWorkGeneration=0;
 mangoInitialDYCaptured=NO;mangoInitialDYID=nil;mangoInitialDYIndex=nil;
 if(pending){mangoAWELastStart=@"原生入口 · 已释放滑动授权";mangoGestureStatus=@"原生入口优先 · 保持停止";}
}
static UIScrollView *MangoDYNativeIntentOwner(UITouch *t){
 if(!MangoDouyin()||!MangoDYHasScrollOrigin(t))return nil;
 if(MangoNativeEntry(t.view)||MangoBlockedTouch(t.view))return nil;
 UIScrollView *comment=MangoDYCommentAtHit(t.view,t.window);if(comment)return comment;
 UIScrollView *feed=MangoDYGestureFeed(t.view,t.window);if(feed)return feed;
 if(MangoDYCommentOverlay(t.window))return nil;
 // A real, scrollable ancestor is necessary for an ordinary list; do not
 // choose an unrelated view based on geometry or the center of the screen.
 UIScrollView *list=scrollAncestor(t.view,NO,NO);
 return list&&list.window==t.window&&!MangoNavigationCarousel(list)?list:nil;
}
static void MangoDYObserveIntent(UITouch *t){
 if(!MangoDouyin()||!t||t!=mangoTrackedTouch||t.window!=mangoTouchWindow)return;
 UIScrollView *owner=mangoDYIntentScroll;if(!owner||owner.window!=t.window)return;
 UIPanGestureRecognizer *pan=owner.panGestureRecognizer;
 if(pan&&(pan.state==UIGestureRecognizerStateBegan||pan.state==UIGestureRecognizerStateChanged||pan.state==UIGestureRecognizerStateEnded))mangoDYIntentPan=YES;
}
// Keep a touch native until its terminal phase, even if the menu moves windows.
static BOOL MangoDYPrivateView(UIView *view){
 if(!MangoDouyin()||!view||MangoDYOwnTouchView(view))return NO;
 UIResponder *r=view;
 for(int i=0;r&&i<40;i++,r=r.nextResponder){
  NSString *name=NSStringFromClass(r.class);
  if([name containsString:@"AwemeDetail"]||[name hasPrefix:@"AWEFeedTableView"])break;
  if([name hasPrefix:@"AWEIM"]||[name hasPrefix:@"IESIM"]||[name hasPrefix:@"AWEMsg"]||
     [name containsString:@"IMForward"]||[name containsString:@"IMSharePanel"])return YES;
 }
 return NO;
}
static BOOL MangoDYPrivateEvent(UIEvent *event){
 if(!MangoDouyin())return NO;
 static NSHashTable<UITouch *> *nativeTouches;
 BOOL bypass=NO;
 for(UITouch *touch in event.allTouches){
  if(touch.phase==UITouchPhaseBegan)[nativeTouches removeObject:touch];
  if(![nativeTouches containsObject:touch]&&!MangoDYPrivateView(touch.view))continue;
  bypass=YES;
  if(touch.phase==UITouchPhaseEnded||touch.phase==UITouchPhaseCancelled)[nativeTouches removeObject:touch];
  else{
   if(!nativeTouches)nativeTouches=[NSHashTable weakObjectsHashTable];
   [nativeTouches addObject:touch];
  }
 }
 if(bypass&&(mangoDisplayLink||mangoManualContinuation||mangoGestureAllowed||mangoTrackedTouch||mangoInterruptedSession||mangoForegroundSession||mangoRunningSession))MangoDYReleaseNativeEntry();
 return bypass;
}
static BOOL MangoDYMatchesIntent(UITouch *t,UIScrollView *v){
 UIScrollView *origin=MangoDYNativeIntentOwner(t);
 return origin&&(origin==v||(origin.window==v.window&&MangoDYWorkFeed(origin)&&MangoDYRelatedExecutionOwner(origin)==v));
}
static void MangoBeginTouch(UITouch *t){
 if(mangoFlutterDispatching)return;
if(MangoCareCloseTouch(t)||MangoQuickPanelView(t.view))return;
if(!MangoOrdinaryAllowed()){
    if(mangoDisplayLink)stop();
    mangoSlideAdOnly=NO;
    mangoGestureAllowed=NO;
    mangoTrackedTouch=nil;
    mangoManualContinuation=nil;
    return;
}
 if(MangoVideoControlOwns(t.window)||MangoVideoControlOwns(t.view.window))return;
 if(MangoDouyin()&&!MangoDYOwnTouchView(t.view)&&(MangoNativeEntry(t.view)||!MangoDYHasScrollOrigin(t))){
  MangoDYReleaseNativeEntry();mangoLastBeganTouch=t;mangoLastBeganTimestamp=t.timestamp;return;
 }
 if(!MangoHUDHit(t)&&MangoNativeEntry(t.view)){
  // Yield without writing contentOffset or cancelling UIKit's touch.
  if(mangoDisplayLink)stop();
  if(mangoGestureAllowed||mangoManualContinuation)MangoSlideCancelPending();
  mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoManualContinuation=nil;mangoStopTouch=YES;
  mangoDYIntentScroll=nil;mangoDYIntentPan=NO;mangoDYIntentOffset=0;mangoDYGestureFront=nil;
  mangoLastBeganTouch=t;mangoLastBeganTimestamp=t.timestamp;
  return;
 }
 if(t.window){BOOL chrome=NO;for(UIView *v=t.view;v&&v!=t.window;v=v.superview){NSString *n=NSStringFromClass(v.class).lowercaseString;if([v isKindOfClass:UINavigationBar.class]||[n containsString:@"splitheader"]||[n containsString:@"floatingheader"]||[n containsString:@"windowtitlebar"]){chrome=YES;break;}}if(chrome){if(mangoDisplayLink)stop();MangoSlideCancelPending();gestureGeneration++;mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoManualContinuation=nil;return;}}
 if(MangoProtectedMediaView(t.view)||MangoProtectedMediaWindow(t.window)||MangoWechatSelectionWindow(t.window)){MangoSlideCancelPending();if(mangoDisplayLink)stop();mangoGestureStatus=@"媒体保护：禁止自动滑动";MangoDiagEvent(@"媒体保护",@"拦截预览/编辑手势");gestureGeneration++;mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoManualContinuation=nil;return;}
  if(MangoEditingSurface(t.view)||
    MangoEditingWindow(t.window)||
    mangoMemoSettingsOpen||
    mangoMemoPreviewOpen||
    mangoMemoFileShareOpen){
    if(mangoDisplayLink){
        
        stop();
    }
    MangoSlideCancelPending();
    gestureGeneration++;
    mangoGestureAllowed=NO;
    mangoTrackedTouch=nil;
    mangoManualContinuation=nil;
    mangoGestureStatus=@"文字/编辑保护 · 保持停止";
    MangoDiagEvent(@"交互保护",@"输入、编辑或附件区域禁止启动");
    return;
 }
 
 for(UIView *v=t.view;v;v=v.superview)if([v isKindOfClass:MangoGlassButton.class])return;
 // User interaction always wins over any pending recent-share navigation.
 mangoShareRecentAutoToken=0;
 if(!t.window&&mangoDisplayLink)return; // the post-dispatch hook can resolve the real hit view
 if(t.window&&mangoForegroundSession&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive){
  CGPoint point=[t locationInView:t.window];
  if(point.y<CGRectGetMaxY(t.window.bounds)-MAX(72,t.window.safeAreaInsets.bottom+24))mangoForegroundSession=nil;
 }
 if(mangoHUDTouchPending&&t==mangoHUDTouch)return;
 if(MangoPhotosProcess()&&mangoDisplayLink&&MangoPhotosPager(active)&&!MangoHUDHit(t)){
  if(t==mangoLastBeganTouch&&t.timestamp==mangoLastBeganTimestamp)return;
  mangoLastBeganTouch=t;mangoLastBeganTimestamp=t.timestamp;gestureGeneration++;mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoStopTouch=YES;mangoHUDPaused=YES;mangoHUDForceNext=NO;
  MangoManualContinuation *record=[MangoManualContinuation new];record.photos=YES;record.scroll=active;record.page=mangoActivePage;record.window=t.window;record.touch=t;record.origin=[t locationInView:t.window];record.offset=active.contentOffset.x;record.photoID=MangoAWEObject(MangoPhotosAsset(active),@"localIdentifier");record.generation=gestureGeneration;mangoManualContinuation=record;
  mangoGestureStatus=@"相册触摸暂停 · 等待手动切换下一张";MangoHUDRender();return;
 }
 if(mangoDisplayLink&&MangoHUDHit(t)){
  mangoHUDTouchPending=YES;mangoHUDTouch=t;mangoStopTouch=YES;mangoGestureAllowed=NO;mangoTrackedTouch=nil;
  mangoLastBeganTouch=t;mangoLastBeganTimestamp=t.timestamp;gestureGeneration++;
  return;
 }
 if(t==mangoLastBeganTouch&&t.timestamp==mangoLastBeganTimestamp){
  if(mangoStopTouch||mangoGestureAllowed||mangoManualContinuation||(MangoDouyin()&&mangoInitialDYCaptured))return;
 }else{
  mangoLastBeganTouch=t;mangoLastBeganTimestamp=t.timestamp;
  mangoDYIntentScroll=nil;mangoDYIntentPan=NO;mangoDYIntentOffset=0;mangoDYGestureFront=nil;
  mangoStopTouch=mangoDisplayLink!=nil;
  gestureGeneration++;mangoManualContinuation=nil;
  if(mangoStopTouch){
   // In Douyin smart mode only a real forward manual page change continues the session.
   // Ordinary taps still stop, and other apps retain their original touch policy.
   UIScrollView *v=active;UIView *page=mangoActivePage;UIWindow *w=t.window;
   CGPoint point=[t locationInView:w];
   CGRect visible=v.window==w?[v convertRect:v.bounds toView:w]:CGRectNull;
   BOOL eligible=(MangoDouyin()||MangoKSFeed(v))&&(mode==4||MangoKSFeed(v))&&!horizontal&&v&&page&&w&&v.window==w&&
    MangoVisibleOnPage(v)&&CGRectContainsPoint(visible,point)&&!MangoKeyboardVisibleIn(w)&&
    !MangoDouyinMessageSurface(v)&&!MangoQuickPanelView(MangoPageView(w))&&(!MangoDouyin()||(!MangoDYCommentOverlay(w)&&MangoDYMatchesIntent(t,v)));
   CGFloat sign=direction;BOOL paused=mangoHUDPaused;
   if(MangoDouyin()&&v&&mode==0&&!MangoDetailSurface(v)&&MangoDouyinMessageSurface(v)&&v.window==w&&CGRectContainsPoint(visible,point)){
    mangoDMReturnScroll=v;mangoDMReturnPage=page;mangoDMReturnDirection=sign;mangoDMEntryAt=CACurrentMediaTime();mangoDMVisitedDetail=NO;
   }
   // The home indicator is outside AWEFeedTableView. Save a separate short-
   // lived edge interruption even when this touch is not inside the feed.
   BOOL bottomEdge=MangoDouyin()&&mode==4&&!horizontal&&w&&v.window==w&&
    point.y>=CGRectGetMaxY(w.bounds)-MAX(72,w.safeAreaInsets.bottom+24);
   MangoForegroundSession *edgeRecord=bottomEdge?MangoRecentRunning():nil;
   MangoStopForTouch();
   if(edgeRecord)mangoInterruptedSession=edgeRecord;
   if(eligible){
    MangoManualContinuation *record=[MangoManualContinuation new];
    record.scroll=v;record.page=page;record.window=w;record.touch=t;
    record.offset=v.contentOffset.y;record.sign=sign;record.wasPaused=paused;record.generation=gestureGeneration;record.origin=point;record.ks=MangoKSFeed(v);
    if(record.ks){record.ksCell=MangoKSCurrentCell(v);if([v isKindOfClass:UITableView.class]&&[record.ksCell isKindOfClass:UITableViewCell.class])record.ksIndex=[(UITableView *)v indexPathForCell:(UITableViewCell *)record.ksCell];}
    record.bottomEdge=bottomEdge;
    if(MangoDouyin()&&MangoDYWorkFeed(v)){record.dyInitialScroll=v;record.dyIndex=MangoDYCenteredIndex(v);record.dyID=MangoAWEItemID(MangoAWECellModel(MangoAWECurrentCell(v)));}
    mangoManualContinuation=record;mangoGestureStatus=@"等待确认手动换页";
   }
  }
 }
 lastTouchedScroll=nil;mangoTrackedTouch=nil;mangoGestureAllowed=NO;mangoSettingsPan=nil;
 [mangoNativeGenerations removeAllObjects];
 if(mangoStopTouch)return;
 mangoTouchView=nil;mangoTouchPage=nil;mangoTouchWindow=nil;
 UIWindow *w=t.window;
 if(!w)return;
 CGPoint p=[t locationInView:w];UIView *hit=t.view?:[w hitTest:p withEvent:nil];
 if(MangoBlockedTouch(hit))return;
 UIView *page=MangoTouchedPage(hit,w);
 if(!page||MangoQuickPanelView(page))return;
 if(MangoDouyin()){
  UIScrollView *intent=MangoDYNativeIntentOwner(t);
  if(!intent){MangoDYReleaseNativeEntry();return;}
  mangoDYIntentScroll=intent;mangoDYIntentOffset=intent.contentOffset.y;mangoDYIntentPan=NO;mangoDYGestureFront=MangoPageView(w);
 }
 mangoTouchWindow=w;mangoTouchPage=page;mangoTouchView=hit;
 mangoInitialWorkScroll=nil;mangoInitialKSCell=nil;mangoInitialKSIndex=nil;mangoInitialPhotoID=nil;mangoInitialDYID=nil;mangoInitialDYIndex=nil;mangoInitialDYCaptured=NO;mangoInitialWorkGeneration=gestureGeneration;
 if(MangoDouyin())MangoDYCaptureGesture(MangoDYGestureFeed(hit,w),gestureGeneration);
 else if(MangoKuaishou()){UIScrollView *feed=MangoKSForegroundFeed(w);if(feed&&(hit==feed||[hit isDescendantOfView:feed]))mangoInitialWorkScroll=feed;}
 else if(MangoPhotosProcess()){mangoInitialWorkScroll=MangoPhotosFindPager(w,hit);if(!mangoInitialWorkScroll)MangoDiagEvent(@"相册翻页",@"触摸起点未识别单张照片容器");}
 if(mangoInitialWorkScroll){UIScrollView *feed=mangoInitialWorkScroll;mangoInitialWorkOffset=MangoPhotosProcess()?feed.contentOffset.x:feed.contentOffset.y;if(MangoPhotosProcess())mangoInitialPhotoID=MangoAWEObject(MangoPhotosAsset(feed),@"localIdentifier");else if(MangoDYWorkFeed(feed)){/* captured before movement */}else if(MangoKSFeed(feed)){mangoInitialKSCell=MangoKSCurrentCell(feed);if([feed isKindOfClass:UITableView.class]&&[mangoInitialKSCell isKindOfClass:UITableViewCell.class])mangoInitialKSIndex=[(UITableView *)feed indexPathForCell:(UITableViewCell *)mangoInitialKSCell];}}
 mangoTrackedTouch=t;mangoTouchOrigin=p;mangoTouchTime=t.timestamp;
 mangoGestureAllowed=YES;mangoGestureStatus=@"已记录当前页面手势";
}
typedef struct { BOOL ended; BOOL hudEnded; BOOL dyObserveWork; CGPoint delta; CGPoint velocity; NSUInteger generation; } MangoTouchResult;
static void MangoYieldNativeMenu(void){
 if(mangoDisplayLink)stop();
 if(mangoGestureAllowed||mangoTrackedTouch||mangoManualContinuation)gestureGeneration++;
 mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoManualContinuation=nil;mangoForegroundSession=nil;mangoStopTouch=NO;
}
static MangoTouchResult MangoObserve(UIEvent *event){
 MangoTouchResult result={0};
 if(event.type!=UIEventTypeTouches||MangoControlEvent(event))return result;
 if(!MangoOrdinaryAllowed()&&!mangoDisplayLink&&!mangoManualContinuation)return result;
 if(MangoNativeMenuTouch(event)){MangoYieldNativeMenu();return result;}
 if(MangoMemoTouchEvent(event)){gestureGeneration++;mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoManualContinuation=nil;return result;}
 NSSet<UITouch *> *touches=event.allTouches;
 NSUInteger live=0;
 for(UITouch *t in touches)if(t.phase!=UITouchPhaseEnded&&t.phase!=UITouchPhaseCancelled)live++;
 if(MangoShareFeatureEnabled&&touches.count==1){UITouch *t=touches.anyObject;if(t.phase==UITouchPhaseEnded){
  if(MangoDouyin()&&mangoShareAutoEnrollUntil>CACurrentMediaTime()){
   for(UIView *v=t.view;v&&v!=t.window;v=v.superview){
    if([v isKindOfClass:UIControl.class]&&MangoSeparateButton((UIControl *)v)){
     mangoShareAutoEnrollTrace=@"检测到用户点击分别发送，等待原生动作确认";break;
    }
   }
  }
  if(MangoDouyin())MangoCaptureEnrollmentTouch(t);
  MangoObserveManualShare(t);
 }}
 for(UITouch *t in touches)if(t.phase==UITouchPhaseBegan){
  if(mangoShareAutoRun)MangoShareAutoPause(@"检测到用户操作，暂停分享，保留授权");
  mangoShareRecentAutoToken=0;
 }
 if(live>1||touches.count>1){mangoManualContinuation=nil;mangoGestureAllowed=NO;mangoTrackedTouch=nil;gestureGeneration++;mangoStopTouch=YES;if(mangoDisplayLink)MangoStopForTouch();return result;}
 for(UITouch *t in touches){
  if(t.phase==UITouchPhaseBegan)MangoBeginTouch(t);
  else if(mangoHUDTouchPending&&t==mangoHUDTouch&&(t.phase==UITouchPhaseEnded||t.phase==UITouchPhaseCancelled))result.hudEnded=YES;
  else if(mangoManualContinuation&&t==mangoManualContinuation.touch&&(t.phase==UITouchPhaseEnded||t.phase==UITouchPhaseCancelled)){MangoManualContinuation *r=mangoManualContinuation;CGPoint end=[t locationInView:r.window];r.swipeY=end.y-r.origin.y;r.swipeX=end.x-r.origin.x;if(t.phase==UITouchPhaseCancelled){mangoManualContinuation=nil;}else if(r.photos&&(r.swipeX>=-18||fabs(r.swipeX)<1.2*fabs(r.swipeY))){mangoManualContinuation=nil;}else MangoManualSchedule();}
  else if(t==mangoTrackedTouch){
   MangoDYObserveIntent(t);
   if(t.phase==UITouchPhaseMoved&&MangoDouyin()&&!mangoInitialDYCaptured&&mangoGestureAllowed&&t.window==mangoTouchWindow){CGPoint q=[t locationInView:t.window];if(hypot(q.x-mangoTouchOrigin.x,q.y-mangoTouchOrigin.y)<=20)MangoDYCaptureGesture(MangoDYGestureFeed(t.view,t.window),gestureGeneration);}
   if(t.phase==UITouchPhaseCancelled){
    if(MangoDouyin()){MangoDiagEvent(@"启动保护",@"原生触摸取消 · 不授权自动滑动");MangoDYReleaseNativeEntry();}
    else{mangoGestureAllowed=NO;mangoTrackedTouch=nil;}
   }
   else if(t.phase==UITouchPhaseEnded){
    CGPoint p=[t locationInView:mangoTouchWindow];
    result.delta=CGPointMake(p.x-mangoTouchOrigin.x,p.y-mangoTouchOrigin.y);
    CFTimeInterval elapsed=t.timestamp-mangoTouchTime;CGFloat dt=MAX(.03,elapsed);
    result.velocity=CGPointMake(result.delta.x/dt,result.delta.y/dt);
    result.ended=mangoGestureAllowed&&elapsed>=0&&elapsed<5.0;
    if(hypot(result.delta.x,result.delta.y)<(MangoDouyin()?MangoDYIntentMinimum:8)){result.ended=NO;mangoGestureAllowed=NO;}
     if(MangoDouyin()){
      UIScrollView *owner=mangoDYIntentScroll;
      BOOL moved=owner&&isfinite(owner.contentOffset.y)&&fabs(owner.contentOffset.y-mangoDYIntentOffset)>=3.0;
      BOOL forward=result.ended&&isfinite(result.delta.x)&&isfinite(result.delta.y)&&result.delta.y<=-MangoDYIntentMinimum&&fabs(result.delta.y)>=1.15*fabs(result.delta.x);
      BOOL originOK=owner&&owner.window==t.window&&t.window==mangoTouchWindow;
      result.dyObserveWork=forward&&originOK&&!mangoDYIntentPan&&!moved&&MangoDYCanObserveWork(owner,t.window,gestureGeneration);
      if(!forward||!originOK||(!mangoDYIntentPan&&!moved&&!result.dyObserveWork)){
       MangoDiagEvent(@"启动保护",[NSString stringWithFormat:@"手势结束拒绝 · dx=%.1f dy=%.1f · origin=%d pan=%d moved=%d feed=%d · gen=%lu",result.delta.x,result.delta.y,originOK,mangoDYIntentPan,moved,mangoInitialDYCaptured,(unsigned long)gestureGeneration]);
       result.ended=NO;MangoDYReleaseNativeEntry();
      }else if(result.dyObserveWork){MangoDiagEvent(@"启动保护",@"真实信息流上滑 · Pan/偏移未确认 · 仅等待作品变化");}
     }
     if(elapsed>.45&&hypot(result.delta.x,result.delta.y)<30){result.ended=NO;mangoGestureAllowed=NO;MangoDiagEvent(@"通用滚动",@"全局长按或文字选择保护");}result.generation=gestureGeneration;mangoTrackedTouch=nil;
   }
  }
 }
 return result;
}
static BOOL MangoDYQueueBoundWork(UIEvent *event,MangoTouchResult result){
 if(!result.dyObserveWork||!result.ended||event.allTouches.count!=1)return NO;
 UITouch *t=event.allTouches.anyObject;UIWindow *w=t.window;UIScrollView *owner=mangoDYIntentScroll;
 UIView *front=mangoDYGestureFront;UIView *hit=t.view;
 NSDictionary *c=config();NSInteger selected=[c[@"mode"] integerValue];
 BOOL allowed=MangoOrdinaryAllowed()&&[c[@"enabled"] boolValue]&&selected>=0&&selected<=5&&selected!=3&&(selected!=5||MangoNovelApp())&&
  mangoGestureAllowed&&!mangoStopTouch&&!mangoDisplayLink&&t.phase==UITouchPhaseEnded&&
  MangoDYCanObserveWork(owner,w,result.generation)&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&
  !MangoNativeMenuActive()&&!MangoKeyboardVisibleIn(w)&&!MangoEditingWindow(w)&&!MangoProtectedMediaWindow(w)&&!MangoDYCommentOverlay(w)&&
  !MangoQuickPanelView(front)&&!mangoMemoSettingsOpen&&!mangoMemoPreviewOpen&&!mangoMemoFileShareOpen;
 if(hit&&hit.window==w&&(MangoNativeEntry(hit)||MangoBlockedTouch(hit)||MangoProtectedMediaView(hit)||MangoEditingSurface(hit)))allowed=NO;
 if(!allowed){MangoDiagEvent(@"启动保护",@"原生换页观察拒绝 · 页面/入口/授权保护");MangoDYReleaseNativeEntry();return YES;}
 MangoManualContinuation *record=[MangoManualContinuation new];
 record.scroll=owner;record.dyInitialScroll=owner;record.dyOriginBound=YES;record.window=w;record.page=front;
 record.offset=mangoInitialWorkOffset;record.dyID=mangoInitialDYID;record.dyIndex=mangoInitialDYIndex;
 record.sign=1;record.generation=result.generation;record.swipeY=result.delta.y;record.swipeX=result.delta.x;
 mangoManualContinuation=record;mangoGestureAllowed=NO;
 MangoManualSchedule();return YES;
}
static void MangoAfterEvent(UIEvent *event,MangoTouchResult result){
 if(MangoControlEvent(event)||(!result.ended&&!result.hudEnded))return;
 // Focus is captured independently in the outer UIKit dispatch hook.
 if(MangoNativeMenuTouch(event)){MangoYieldNativeMenu();return;}
 if(MangoMemoTouchEvent(event)){gestureGeneration++;mangoGestureAllowed=NO;mangoTrackedTouch=nil;mangoManualContinuation=nil;return;}
 if(result.hudEnded){mangoHUDTouchPending=NO;mangoHUDTouch=nil;}
 if(MangoDouyin()&&MangoDYQueueBoundWork(event,result))return;
 if(event.type==UIEventTypeTouches&&event.allTouches.count==1){
  UITouch *touch=event.allTouches.anyObject;
  if(result.ended&&hypot(result.delta.x,result.delta.y)>=18&&touch.window&&touch.window.windowLevel==UIWindowLevelNormal&&!MangoBlockedTouch(touch.view))[edge interaction];
 }
 // Began events have already been observed once, after native dispatch.
 if(result.ended&&event.allTouches.anyObject.view&&!MangoNativeEntry(event.allTouches.anyObject.view)&&!MangoProtectedMediaView(event.allTouches.anyObject.view)&&!MangoProtectedMediaWindow(event.allTouches.anyObject.window)&&!MangoEditingSurface(event.allTouches.anyObject.view)&&!MangoEditingWindow(event.allTouches.anyObject.window)&&!mangoMemoSettingsOpen&&!mangoMemoPreviewOpen&&!mangoMemoFileShareOpen)[driver requestStart:nil translation:result.delta velocity:result.velocity generation:result.generation];
}
// Bounded read-only actual touch evidence; no extra hit tests or native actions.
static uintptr_t mangoDYTraceToken=0;
static CGPoint mangoDYTraceOrigin;
static NSTimeInterval mangoDYTraceTime;
static NSString *mangoDYTraceWindow,*mangoDYTracePath;
static NSUInteger mangoDYTraceActions;
static void MangoDYTraceTouch(UIEvent *event){
 if(!MangoDouyin()||event.type!=UIEventTypeTouches)return;
 if(event.allTouches.count!=1){mangoDYTraceToken=0;return;}
 UITouch *t=event.allTouches.anyObject;uintptr_t token=(uintptr_t)(__bridge void *)t;
 if(t.phase==UITouchPhaseBegan&&t.window){
  mangoDYTraceToken=token;mangoDYTraceOrigin=[t locationInView:t.window];mangoDYTraceTime=t.timestamp;mangoDYTraceActions=0;
  mangoDYTraceWindow=NSStringFromClass(t.window.class);
  NSMutableArray<NSString *> *path=[NSMutableArray new];
  for(UIView *v=t.view;v&&v!=t.window&&path.count<5;v=v.superview)[path addObject:NSStringFromClass(v.class)];
  mangoDYTracePath=[path componentsJoinedByString:@"/"];return;
 }
 if(token!=mangoDYTraceToken)return;
 if(t.phase==UITouchPhaseCancelled||t.phase==UITouchPhaseEnded){
  mangoDYTraceToken=0;if(!t.window||t.timestamp-mangoDYTraceTime>1.2)return;
  CGPoint end=[t locationInView:t.window];if(hypot(end.x-mangoDYTraceOrigin.x,end.y-mangoDYTraceOrigin.y)>12)return;
  static CFTimeInterval last=0;CFTimeInterval now=CACurrentMediaTime();if(now-last<.2)return;last=now;
  MangoDiagEvent(@"原生点击",[NSString stringWithFormat:@"%@ · 命中=%@ · 终态=%@ · action=%lu · 滑动=%d",mangoDYTraceWindow?:@"无",mangoDYTracePath.length?mangoDYTracePath:@"无",t.phase==UITouchPhaseEnded?@"结束":@"取消",(unsigned long)mangoDYTraceActions,mangoDisplayLink!=nil]);
 }
}
%hook UINavigationController
- (void)pushViewController:(UIViewController *)vc animated:(BOOL)animated{
 if(MangoDouyin()&&vc&&(MangoMessageController(self.topViewController)||[objc_getAssociatedObject(self.topViewController,&mangoDMOriginKey) boolValue])){
 objc_setAssociatedObject(vc,&mangoDMOriginKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
 if(mangoDMReturnScroll&&[NSStringFromClass(vc.class) containsString:@"AwemeDetail"])mangoDMVisitedDetail=YES;
 }%orig;
}
%end
%hook UIApplication
- (BOOL)sendAction:(SEL)action to:(id)target from:(id)sender forEvent:(UIEvent *)event{
 if(MangoShareFeatureEnabled&&MangoDouyin())MangoNoteManualSend(sender,event);
 if(MangoShareFeatureEnabled&&MangoDouyin()&&mangoShareManualTraceUntil>CACurrentMediaTime()&&action&&target&&[NSStringFromClass([target class]) hasPrefix:@"AWE"]){
  NSString *entry=[NSString stringWithFormat:@"\n实际分发：%@.%@ · 来源 %@",NSStringFromClass([target class]),NSStringFromSelector(action),sender?NSStringFromClass([sender class]):@"无"];
  if(mangoShareManualTrace.length<4000&&![mangoShareManualTrace containsString:entry])mangoShareManualTrace=[mangoShareManualTrace stringByAppendingString:entry];
 }
 BOOL nativeTouchAction=MangoDouyin()&&NSThread.isMainThread&&event&&event.type==UIEventTypeTouches&&event.allTouches.count==1&&[sender isKindOfClass:UIControl.class];
 UIView *nativeSender=nativeTouchAction?(UIView *)sender:nil;
 BOOL nativeEntry=nativeSender&&!MangoDYPrivateView(nativeSender)&&MangoReturnWindow(nativeSender.window)&&!MangoDYOwnTouchView(nativeSender);
 NSString *entryName=nativeEntry?NSStringFromClass(nativeSender.class):nil;
 BOOL accepted=%orig;
 if(nativeEntry){
  MangoDYReleaseNativeEntry();
  if(mangoDYTraceToken&&mangoDYTraceToken==(uintptr_t)(__bridge void *)event.allTouches.anyObject)mangoDYTraceActions++;
  MangoDiagEvent(@"原生动作",[NSString stringWithFormat:@"%@ · %@ · accepted=%d",entryName,action?NSStringFromSelector(action):@"无",accepted]);
 }
 MangoBackTapNoteDispatch(action,target,sender,accepted);return accepted;
}
- (void)sendEvent:(UIEvent *)event{
 BOOL outer=mangoDispatchDepth++==0;
 @try{%orig;}@finally{mangoDispatchDepth--;}
 if(outer&&event.type==UIEventTypeTouches&&NSThread.isMainThread){
  if(MangoDYPrivateEvent(event))return;
  MangoDYTraceTouch(event);
  if(MangoNativeMenuTouch(event)){MangoYieldNativeMenu();return;}
  MangoBackTapObserve(event);
  BOOL newTouch=MangoReturnObserveEvent(event);
  static CFTimeInterval lastReturnPoll=0;CFTimeInterval now=CACurrentMediaTime();
  if(newTouch&&now-lastReturnPoll>.65){lastReturnPoll=now;dispatch_async(dispatch_get_main_queue(),^{MangoGlobalReceive();});}
  MangoTouchResult result=MangoObserve(event);
  MangoAfterEvent(event,result);
 }
}
%end
%hook UIWindow
- (void)sendEvent:(UIEvent *)event{
 BOOL outer=mangoDispatchDepth++==0;
 @try{%orig;}@finally{mangoDispatchDepth--;}
 if(outer&&event.type==UIEventTypeTouches&&NSThread.isMainThread){
  if(MangoDYPrivateEvent(event))return;
  MangoDYTraceTouch(event);
  if(MangoNativeMenuTouch(event)){MangoYieldNativeMenu();return;}
  MangoBackTapObserve(event);
  BOOL newTouch=MangoReturnObserveEvent(event);
  static CFTimeInterval lastReturnPoll=0;CFTimeInterval now=CACurrentMediaTime();
  if(newTouch&&now-lastReturnPoll>.65){lastReturnPoll=now;dispatch_async(dispatch_get_main_queue(),^{MangoGlobalReceive();});}
  MangoTouchResult result=MangoObserve(event);
  MangoAfterEvent(event,result);
 }
}
%end
// Optional, Douyin-only SDK hook. If the class is not loaded, leave all other code unchanged.
@interface TTVideoEngine : NSObject
- (void)play;
@end
%group MangoShareGesture
%hook UIGestureRecognizer
- (instancetype)initWithTarget:(id)target action:(SEL)action{
 UIGestureRecognizer *g=%orig;
 MangoShareRememberTap(g,target,action);
 return g;
}
- (void)addTarget:(id)target action:(SEL)action{
 %orig;
 MangoShareRememberTap(self,target,action);
}
- (void)removeTarget:(id)target action:(SEL)action{
 %orig;
 MangoShareForgetTap(self,target,action);
}
%end
%end

%group MangoTT
%hook TTVideoEngine
- (void)play{ %orig; MangoRememberTT(self); }
%end
%end
// The progress callback is present in published Douyin compatibility headers/code.
// Install only on exact runtime signature; no assumed ivar offsets or delegate replacement.
@interface AWEPlayInteractionProgressController : UIView
- (void)updateProgressSliderWithTime:(CGFloat)time totalDuration:(CGFloat)duration;
@end
%group MangoAWE
%hook AWEPlayInteractionProgressController
- (void)updateProgressSliderWithTime:(CGFloat)time totalDuration:(CGFloat)duration{
 %orig;
 MangoAWERecord(self,time,duration);
}
%end
%end
static void MangoInstallAWE(void){
 if(mangoAWEHookInstalled||!MangoDouyin())return;
 Class cls=NSClassFromString(@"AWEPlayInteractionProgressController");
 if(!cls||![cls isSubclassOfClass:UIView.class])return;
 Method method=class_getInstanceMethod(cls,@selector(updateProgressSliderWithTime:totalDuration:));
 if(!method||method_getNumberOfArguments(method)!=4)return;
 char ret[8]={0},a[8]={0},b[8]={0};
 method_getReturnType(method,ret,sizeof(ret));method_getArgumentType(method,2,a,sizeof(a));method_getArgumentType(method,3,b,sizeof(b));
 if(ret[0]!='v'||a[0]!=@encode(CGFloat)[0]||b[0]!=@encode(CGFloat)[0])return;
 %init(MangoAWE,AWEPlayInteractionProgressController=cls);
 mangoAWEHookInstalled=YES;
}
static void MangoInstallTT(void){
 if(mangoTTHookInstalled||!MangoDouyin())return;
 Class cls=NSClassFromString(@"TTVideoEngine");
 if(!cls)return;
 Method play=class_getInstanceMethod(cls,@selector(play));
 if(!play||method_getNumberOfArguments(play)!=2)return;
 char type[8]={0};method_getReturnType(play,type,sizeof(type));
 if(type[0]!='v')return;
 %init(MangoTT,TTVideoEngine=cls);
 mangoTTHookInstalled=YES;
}
%group MangoDesktopPulse
%hook UIWindow
- (void)sendEvent:(UIEvent *)event{
 // Actual began touches are live; do not register on window destruction,
 // root-controller replacement, hidden setters or other lifecycle callbacks.
 if(event.type==UIEventTypeTouches)for(UITouch *touch in event.allTouches)if(touch.phase==UITouchPhaseBegan&&touch.window==self){MangoObserveLiveHostWindow(self);break;}
 if([NSStringFromClass(self.class) isEqual:@"SBHomeScreenWindow"]&&event.type==UIEventTypeTouches){for(UITouch *touch in event.allTouches)if(touch.phase==UITouchPhaseBegan&&touch.window==self){mangoLastDesktopInteraction=CACurrentMediaTime();break;}}
 %orig;
 if(event.type==UIEventTypeTouches&&event.allTouches.count==1&&self.windowLevel>UIWindowLevelAlert){
  UITouch *touch=event.allTouches.anyObject;
  if(touch.window==self&&touch.phase==UITouchPhaseEnded){
   static CFTimeInterval last=0;CFTimeInterval now=CACurrentMediaTime();if(now-last>=.3){last=now;MangoDiagEvent(@"高层触摸",[NSString stringWithFormat:@"实际分发窗口=%@ · level=%.0f · 命中=%@",NSStringFromClass(self.class),self.windowLevel,touch.view?NSStringFromClass(touch.view.class):@"无"]);}
  }
 }
 MangoMemoTouchEvent(event);MangoPulseEvent(event);
 if(mangoVideoControlHost.editingKey)[mangoVideoControlHost syncInputMenu];
}
%end
%end
%ctor{
 NSString *bid=NSBundle.mainBundle.bundleIdentifier;

 if (!bid.length) return;

 if (!MangoDesktopProcess()&&!MangoReturnApp(bid)) {
     return;
 }

 if (!MangoDesktopProcess() &&
     (![NSBundle.mainBundle.bundlePath.pathExtension.lowercaseString isEqualToString:@"app"] ||
      !NSClassFromString(@"UIApplication"))) {
     return;
 }
 if(MangoDesktopProcess()){MangoInstallNoticeStart();%init(MangoDesktopPulse);}
 if(!MangoDesktopProcess()){
  driver=[MangoScrollDriver new]; %init; %init(MangoShareGesture); MangoInstallTT();MangoInstallAWE();
  [[NSNotificationCenter defaultCenter] addObserver:driver selector:@selector(videoEnd:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:driver selector:@selector(inactive:) name:UIApplicationWillResignActiveNotification object:nil];
 }
 dispatch_async(dispatch_get_main_queue(), ^{
  if(MangoShareFeatureEnabled&&MangoDouyin())MangoShareAutoRestore();
  if(MangoDesktopProcess()){
   [[NSNotificationCenter defaultCenter] addObserverForName:UIWindowDidBecomeVisibleNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
    if([n.object isKindOfClass:UIWindow.class])MangoObserveLiveHostWindow((UIWindow *)n.object);
   }];
  }
  edge=[MangoEdge new];MangoApplyStoreAccess();if(MangoDesktopProcess())MangoDiagWatchStart();MangoDiagEvent(@"生命周期",@"插件进程初始化 " MANGO_VERSION @" · " MANGO_DIAGNOSTIC_VERSION @" · #" MANGO_BUILD_NUMBER @" · " MANGO_BUILD_SHA);
  for(NSNotificationName name in @[UIWindowDidBecomeKeyNotification,UIWindowDidResignKeyNotification]){
   [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
    UIWindow *w=[n.object isKindOfClass:UIWindow.class]?n.object:nil;
    if(!MangoDesktopProcess()&&MangoNativeMenuClass(w)){mangoNativeMenuUntil=CACurrentMediaTime()+.30;MangoYieldNativeMenu();}
    MangoDiagEvent(@"状态栏观察",[NSString stringWithFormat:@"%@ · %@",[n.name isEqualToString:UIWindowDidBecomeKeyNotification]?@"成为主窗口":@"退出主窗口",MangoDiagWindow(w)]);
   }];
  }
  if(MangoIsSettings()){
   [[NSNotificationCenter defaultCenter] addObserverForName:@"MangoScroll.GlobalDiagnostics" object:nil queue:nil usingBlock:^(NSNotification *note){NSMutableDictionary *r=note.userInfo[@"request"];if([r isKindOfClass:NSMutableDictionary.class]){MangoApplyStoreAccess();r[@"text"]=MangoDiagSharedHistory([r[@"detailed"] boolValue]);}}];
   [[NSNotificationCenter defaultCenter] addObserverForName:@"MangoScroll.BackSetting" object:nil queue:nil usingBlock:^(NSNotification *note){NSMutableDictionary *request=note.userInfo[@"request"];if(![request isKindOfClass:NSMutableDictionary.class])return;MangoCareStore *store=[MangoCareStore shared];if(request[@"enabled"]){id saved=[store access:@"MangoGlobalBackOff" value:@(![request[@"enabled"] boolValue]) write:YES];request[@"ok"]=@(saved!=nil);notify_post("com.mango.scroll.global.keyboard.v1");}request[@"enabled"]=@(![store boolForKey:@"MangoGlobalBackOff"]);}];
   [[NSNotificationCenter defaultCenter] addObserverForName:@"MangoScroll.OpenSettings" object:nil queue:nil usingBlock:^(NSNotification *note){
    UIViewController *vc=[note.object isKindOfClass:UIViewController.class]?note.object:nil;NSMutableDictionary *request=note.userInfo[@"request"];
    if(!vc||vc.presentedViewController||![request isKindOfClass:NSMutableDictionary.class])return;
    MangoCareMemoPanel *p=[MangoCareMemoPanel alertControllerWithTitle:@"" message:nil preferredStyle:UIAlertControllerStyleAlert];p.page=[request[@"photoDirect"] boolValue]?22:20;p.settingsEntry=YES;p.settingsApps=request[@"apps"];if(p.page==22){p.settingsBid=@"com.apple.mobileslideshow";p.settingsName=@"照片 · 系统相册";}p.targetWindow=vc.view.window;request[@"handled"]=@YES;[vc presentViewController:p animated:YES completion:nil];
   }];
   [[NSNotificationCenter defaultCenter] addObserverForName:@"MangoScroll.AppOption" object:nil queue:nil usingBlock:^(NSNotification *note){
    NSMutableDictionary *r=note.userInfo[@"request"];if(![r isKindOfClass:NSMutableDictionary.class])return;NSString *bid=r[@"bid"],*key=r[@"key"];
    if(![@[@"speed",@"interval",@"watch",@"ad",@"timed",@"baseMode",@"photoSmart",@"photoInterval"] containsObject:key]||!bid.length)return;
    if([r[@"value"] isKindOfClass:NSNumber.class])MangoSetAppOption(bid,key,r[@"value"]);
    id v=MangoAppOption(bid,key);if(v)r[@"result"]=v;
   }];
  }
  if(!MangoDesktopProcess()){
   static int command=-1;
uint32_t commandStatus=notify_register_dispatch(
 MangoGlobalCommandNotification,
 &command,
 dispatch_get_main_queue(),
 ^(int changed){
  MangoGlobalReceive();
 }
);
static int scopedBack=-1,scopedGeneral=-1;
uint32_t scopedBackStatus=notify_register_dispatch(MangoTargetCommandName(bid,YES).UTF8String,&scopedBack,dispatch_get_main_queue(),^(int changed){
 NSDictionary *request=MangoReturnRead(MangoGlobalCommandKey(bid,YES));
 if(!request[@"id"])MangoDiagEvent(@"全局通信",@"目标返回通知已到 · 请求记录不可读");
 MangoGlobalReceiveLane(bid,YES);
});
uint32_t scopedGeneralStatus=notify_register_dispatch(MangoTargetCommandName(bid,NO).UTF8String,&scopedGeneral,dispatch_get_main_queue(),^(int changed){MangoGlobalReceive();});
MangoDiagEvent(@"全局通信",[NSString stringWithFormat:@"独立应用通道 · back=%u · general=%u",(unsigned int)scopedBackStatus,(unsigned int)scopedGeneralStatus]);
static int backCommand=-1;uint32_t backStatus=notify_register_dispatch(MangoBackCommandNotification,&backCommand,dispatch_get_main_queue(),^(int changed){
  MangoGlobalReceiveLane(bid,YES);
 });
 MangoDiagEvent(@"全局通信",[NSString stringWithFormat:@"独立返回监听 status=%u",(unsigned int)backStatus]);
MangoDiagEvent(@"全局通信",
 [NSString stringWithFormat:@"指令监听%@ · status=%u",
  commandStatus==NOTIFY_STATUS_OK?@"注册成功":@"注册失败",
  (unsigned int)commandStatus]);
NSTimer *commandTimer=[NSTimer
 timerWithTimeInterval:0.35
 repeats:YES
 block:^(NSTimer *t){
  CFTimeInterval focusAge=CACurrentMediaTime()-mangoLastRealTouchAt;
BOOL recentFocus=mangoReturnFocusID.length>0&&
    focusAge>=0&&focusAge<30.0&&
    MangoReturnWindow(mangoLastRealTouchWindow);

if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive||
    recentFocus||
    MangoReturnCompactWindow()){
   MangoGlobalReceive();
  }
 }];
[NSRunLoop.mainRunLoop addTimer:commandTimer
 forMode:NSRunLoopCommonModes];
   [[NSNotificationCenter defaultCenter] addObserverForName:@"MangoGlobalExplicitStart" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){UIWindow *w=[n.object isKindOfClass:UIWindow.class]?n.object:nil;if(w&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive){BOOL started=[driver startFromWindow:w direction:1];NSMutableDictionary *result=n.userInfo[@"result"];if([result isKindOfClass:NSMutableDictionary.class])result[@"ok"]=@(started);MangoDiagEvent(@"启动保护",started?@"全局面板显式启动成功":@"全局面板显式启动未找到有效容器");}}];
  }else{
   int returnAck=-1;notify_register_dispatch(MangoReturnAckNotification,&returnAck,dispatch_get_main_queue(),^(int changed){for(NSString *bid in mangoReturnPending.allKeys.copy){NSString *nonce=mangoReturnPending[bid];NSDictionary *ack=MangoReturnRead(MangoGlobalAckKey(bid,YES));if([ack[@"id"] isEqual:nonce])MangoGlobalCheckAck(bid,@"back",nonce,0);}});
   int keyboard=-1;notify_register_dispatch("com.mango.scroll.global.keyboard.v1",&keyboard,dispatch_get_main_queue(),^(int changed){mangoStoreCacheGeneration++;mangoReminderKeyboardReadAt=0;[edge refresh];});
  }
  int token=-1;
  if(notify_register_dispatch(MangoOwnerName,&token,dispatch_get_main_queue(),^(int changed){[edge refresh];})==NOTIFY_STATUS_OK)mangoOwnerToken=token;
   notify_register_check("com.mango.scroll.overlay.presence.v1",&mangoPresenceToken);
   int slideToken=-1;notify_register_dispatch(MangoSlideNotification,&slideToken,dispatch_get_main_queue(),^(int changed){mangoStoreCacheGeneration++;MangoSlideSync();[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.SlideStateChanged" object:nil];[edge refresh];});
  for(NSString *name in @[UIKeyboardWillShowNotification,UIKeyboardDidShowNotification,UIKeyboardWillChangeFrameNotification,UIKeyboardDidChangeFrameNotification,UIKeyboardWillHideNotification,UIKeyboardDidHideNotification]){
   [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){if(MangoDesktopProcess()&&mangoVideoControlHost.editingKey){CGRect rect=[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];MangoDiagEvent(@"键盘通知",[NSString stringWithFormat:@"%@ · 高度 %.0f · key=%d first=%d",n.name,rect.size.height,mangoVideoControlHost.isKeyWindow,mangoVideoControlHost.inputTarget.isFirstResponder]);}[edge keyboardChanged:n];}];
  }
  NSTimer *timer=[NSTimer timerWithTimeInterval:.5 repeats:YES block:^(NSTimer *t){if(MangoDesktopProcess()){static CFTimeInterval lastSplitPoll=0;CFTimeInterval stamp=CACurrentMediaTime();if(stamp-lastSplitPoll>=.5){lastSplitPoll=stamp;(void)MangoGlobalBackTarget();}MangoDiagWatchPulse(MangoVideoControlVisible(),MangoDiagID(mangoVideoControlHost));[mangoVideoControlHost syncInputMenu];if(mangoVideoControlHost.editingKey&&(!mangoVideoControlHost.inputTarget||mangoVideoControlHost.inputTarget.window!=mangoVideoControlHost))[mangoVideoControlHost restoreInputKey];}MangoCareClockPulse();MangoSlideSync();if(!MangoDesktopProcess()){MangoPublishSplitFocus(MangoContentWindow(),NO);MangoReturnPublishCompact();if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive||mangoReturnFocusID.length||MangoReturnCompactWindow()){mangoStoreCacheGeneration++;MangoGlobalReceiveLane(NSBundle.mainBundle.bundleIdentifier,YES);}}MangoInstallTT();MangoInstallAWE();[edge refresh];}];
  [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
  [[NSNotificationCenter defaultCenter] addObserverForName:UIDeviceOrientationDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){if(MangoDesktopProcess()){MangoUIWindowSync(mangoGlobalReminderWindow);MangoUIWindowSync(mangoVideoControlHost);MangoUIWindowSync(mangoMemoPreviewWindow);}else{MangoUIWindowSync(mangoMemoPreviewWindow);MangoGlobalReceive();}[edge refresh];}];
  [[UIDevice currentDevice] beginGeneratingDeviceOrientationNotifications];
  for(NSString *name in @[UIApplicationDidBecomeActiveNotification,UIApplicationWillResignActiveNotification,UIApplicationDidEnterBackgroundNotification,UIApplicationWillEnterForegroundNotification,UIWindowDidBecomeKeyNotification,UIWindowDidBecomeVisibleNotification,UISceneDidActivateNotification,UISceneWillDeactivateNotification]){
   [[NSNotificationCenter defaultCenter] addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
    if([n.object isKindOfClass:MangoCareOverlayWindow.class]||[n.object isKindOfClass:MangoOverlayWindow.class]||MangoMemoPreviewWindowIsOwned(n.object)||([n.object isKindOfClass:UIWindow.class]&&MangoVideoControlOwns(n.object)))return;
    BOOL appLeaving=[n.name isEqualToString:UIApplicationWillResignActiveNotification]||[n.name isEqualToString:UIApplicationDidEnterBackgroundNotification];
    BOOL sceneLeaving=[n.name isEqualToString:UISceneWillDeactivateNotification]&&
     (n.object==mangoRunningSession.scene||n.object==mangoInterruptedSession.scene||n.object==mangoForegroundSession.scene);
    if(appLeaving&&!MangoDesktopProcess()&&mangoMemoPreviewOpen)MangoMemoEndPreview();
 if(appLeaving&&!MangoDesktopProcess()){if([n.name isEqual:UIApplicationDidEnterBackgroundNotification]){MangoReminderKeyboardSet(@"inactive",CGRectNull,@"进程进入后台");mangoReminderKeyboardHidePending=NO;MangoReturnInvalidateFocus();}if(!MangoMemoShared())MangoMemoDetachSession(YES);MangoCareClockSuspend();[[MangoCareStore shared] setObject:@{@"visible":@NO} forKey:[@"MangoGlobalKeyboard." stringByAppendingString:bid]];notify_post("com.mango.scroll.global.keyboard.v1");}
    // Preserve the existing local panel instance while its scene is inactive.
    if(!MangoDesktopProcess()&&(appLeaving||sceneLeaving)){
     MangoSuspendForeground();
     edge.applicationSuspended=YES;edge.keyboardReported=NO;edge.keyboardFrameKnown=NO;mangoHUDKeyboard=NO;mangoKeyboardEndKnown=NO;mangoKeyboardGraceUntil=0;MangoHUDHide();
     edge.eligible=NO;edge.desktopExpanded=NO;edge.collapseToken++;
     [edge hideOverlay];MangoRelinquishOwner();return;
    }
    if([n.name isEqualToString:UIApplicationDidBecomeActiveNotification]||
       ([n.name isEqualToString:UISceneDidActivateNotification]&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive)){
     edge.applicationSuspended=NO;
     if(!MangoDesktopProcess()){edge.eligible=NO;MangoGlobalReceive();}
     if(mangoForegroundSession)mangoForegroundSession.restoreDeadline=CACurrentMediaTime()+8;
    }
    dispatch_async(dispatch_get_main_queue(),^{[edge refresh];});
   }];
  }
  if(MangoGlobalReminderProcess()){
    int careTest=-1,memoTest=-1;
    notify_register_dispatch("com.mango.scroll.care.global.test.v1",&careTest,dispatch_get_main_queue(),^(int changed){mangoGlobalCareTestPending=YES;MangoCareClockPulse();});
    notify_register_dispatch("com.mango.scroll.memo.global.test.v1",&memoTest,dispatch_get_main_queue(),^(int changed){MangoMemoStartTest();MangoCareClockPulse();});
   }
   MangoCareClockPulse();[edge refresh];
 });
}

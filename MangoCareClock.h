// Independent care clock: SpringBoard is the only elapsed-time writer.
static NSString *MangoCareClockPath(void){return [MangoCareStoreRoot() stringByAppendingPathComponent:@"care-clock-v1.plist"];}
static NSDictionary *MangoCareClockState(void){
 MangoApplyStoreAccess();
 return [NSDictionary dictionaryWithContentsOfFile:MangoCareClockPath()];
}
static NSString *MangoCareFront(void){
 @try{
  Class cls=NSClassFromString(@"SBLockScreenManager");SEL shared=NSSelectorFromString(@"sharedInstance"),locked=NSSelectorFromString(@"isUILocked");
  id lock=[cls respondsToSelector:shared]?((id(*)(id,SEL))objc_msgSend)(cls,shared):nil;
  if(![lock respondsToSelector:locked])return @"unknown";
  if(((BOOL(*)(id,SEL))objc_msgSend)(lock,locked))return @"locked";
  Class backlight=NSClassFromString(@"SBBacklightController");id light=[backlight respondsToSelector:shared]?((id(*)(id,SEL))objc_msgSend)(backlight,shared):nil;
  SEL screenOn=NSSelectorFromString(@"screenIsOn");
  if([light respondsToSelector:screenOn]&&!((BOOL(*)(id,SEL))objc_msgSend)(light,screenOn))return @"locked";
  if(MangoDesktopVisible())return @"home";
  UIApplication *app=UIApplication.sharedApplication;SEL front=NSSelectorFromString(@"_accessibilityFrontMostApplication");
  id obj=[app respondsToSelector:front]?((id(*)(id,SEL))objc_msgSend)(app,front):nil;
  for(NSString *name in @[@"bundleIdentifier",@"displayIdentifier"]){
   SEL sel=NSSelectorFromString(name);id bid=[obj respondsToSelector:sel]?((id(*)(id,SEL))objc_msgSend)(obj,sel):nil;
   if([bid isKindOfClass:NSString.class]&&[bid length]&&![bid isEqual:@"com.apple.springboard"])return bid;
  }
 }@catch(NSException *e){}
 return @"unknown";
}
static BOOL MangoCareIsApp(NSString *front){return front.length&&![front isEqual:@"home"]&&![front isEqual:@"locked"]&&![front isEqual:@"unknown"];}
static int MangoCareClockLock(void){
 MangoApplyStoreAccess();NSString *root=MangoCareStoreRoot();
 [NSFileManager.defaultManager createDirectoryAtPath:root withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil];
 int fd=open([[root stringByAppendingPathComponent:@"care-clock-v1.lock"] fileSystemRepresentation],O_CREAT|O_RDWR|O_NOFOLLOW,0600);
 if(fd<0)return -1;if(flock(fd,LOCK_EX|LOCK_NB)!=0){close(fd);return -1;}return fd;
}
static BOOL MangoCareClockSave(NSDictionary *s){return [s writeToFile:MangoCareClockPath() atomically:YES];}
static NSDictionary *MangoCareClockSettings(void){
 NSString *path=[MangoCareStoreRoot() stringByAppendingPathComponent:@"settings.plist"];
 NSDictionary *d=[NSDictionary dictionaryWithContentsOfFile:path];
 if(!d&&[NSFileManager.defaultManager fileExistsAtPath:path])return nil;
 return d?:@{};
}
static id MangoCareValue(NSDictionary *d,NSString *key){id v=d[key];return [v isKindOfClass:NSDictionary.class]&&[v[@"MangoDeleted"] boolValue]?nil:v;}
static NSInteger MangoCareClockMinutes(NSDictionary *d){NSInteger n=[MangoCareValue(d,@"MangoCareMinutes") integerValue];return n>=1&&n<=120?n:20;}
static void MangoCareClockAdvance(void){
 static CFTimeInterval lastPulse=0;static NSString *writer;if(!writer)writer=NSUUID.UUID.UUIDString;CFTimeInterval now=CACurrentMediaTime();
 if(lastPulse>0&&now-lastPulse<.85)return;lastPulse=now;
 // Migrate old preference keys through the existing store once, without changing media or memo data.
 static BOOL migrated=NO;
 if(!migrated){migrated=YES;MangoCareStore *d=[MangoCareStore shared];for(NSString *k in @[@"MangoCareOff",@"MangoCareMinutes",@"MangoCareRepeatOff"])[d objectForKey:k];}
 NSString *front=MangoCareFront();int fd=MangoCareClockLock();if(fd<0)return;
 @try{
  NSDictionary *config=MangoCareClockSettings();if(!config)return;
  NSDictionary *old=[NSDictionary dictionaryWithContentsOfFile:MangoCareClockPath()];
  NSMutableDictionary *s=[old mutableCopy]?:[NSMutableDictionary dictionary];
  BOOL off=[MangoCareValue(config,@"MangoCareOff") boolValue],repeatOff=[MangoCareValue(config,@"MangoCareRepeatOff") boolValue];
  NSInteger minutes=MangoCareClockMinutes(config);NSString *revision=MangoCareValue(config,@"MangoCareClockRevision")?:@"";
  BOOL reset=!old||[old[@"off"] boolValue]!=off||[old[@"minutes"] integerValue]!=minutes||![old[@"revision"] isEqual:revision];
  CFTimeInterval prev=[old[@"stamp"] doubleValue],home=[old[@"homeSince"] doubleValue];
  NSString *prior=old[@"front"]?:@"unknown";BOOL sameBoot=prev>0&&now>=prev;BOOL sameWriter=[old[@"writer"] isEqual:writer];double dt=sameBoot&&sameWriter&&now-prev<=3?now-prev:0;if(sameBoot&&!sameWriter&&home>0&&[prior isEqual:@"home"]&&[front isEqual:@"home"])home+=now-prev;
  double elapsed=reset?0:MAX(0,[old[@"elapsed"] doubleValue]);BOOL sent=!reset&&[old[@"sent"] boolValue],pending=!reset&&[old[@"pending"] boolValue];
  if(!sameBoot||reset||![prior isEqual:@"home"])home=0;
  if(!reset&&!off&&!(sent&&repeatOff)&&!pending&&dt>0){
   if(MangoCareIsApp(prior)&&![front isEqual:@"locked"])elapsed+=dt;
   else if([prior isEqual:@"home"]&&home>0&&![front isEqual:@"locked"])elapsed+=MAX(0,MIN(dt,home+120-prev));
  }
  if([front isEqual:@"home"]){if(!home)home=now;}else home=0;
  NSInteger limit=sent?600:minutes*60;
  if(off){elapsed=0;sent=NO;pending=NO;}else if(sent&&repeatOff){pending=NO;elapsed=0;}
  else if(elapsed>=limit){elapsed=limit;pending=YES;}
  NSString *phase=off?@"off":sent&&repeatOff?@"done":pending?@"due":MangoCareIsApp(front)||([front isEqual:@"home"]&&now-home<120)?@"running":[front isEqual:@"locked"]?@"locked":[front isEqual:@"home"]?@"homePaused":@"unknown";
  [s addEntriesFromDictionary:@{@"writer":writer,@"stamp":@(now),@"front":front,@"homeSince":@(home),@"elapsed":@(elapsed),@"sent":@(sent),@"pending":@(pending),@"off":@(off),@"repeatOff":@(repeatOff),@"minutes":@(minutes),@"revision":revision,@"phase":phase,@"limit":@(limit)}];
  if(!MangoCareClockSave(s))MangoDiagEvent(@"关心提醒",@"共享计时保存失败");
 }@finally{flock(fd,LOCK_UN);close(fd);}
}
static void MangoCareClockDeliver(void){
 NSDictionary *snapshot=MangoCareClockState();
 if(![snapshot[@"pending"] boolValue]||[snapshot[@"off"] boolValue])return;
 CFTimeInterval now=CACurrentMediaTime();double stamp=[snapshot[@"stamp"] doubleValue];if(stamp<=0||now<stamp||now-stamp>4)return;
 BOOL desktop=MangoDesktopProcess();
 if(desktop){BOOL home=MangoDesktopVisible()&&[snapshot[@"front"] isEqual:@"home"];BOOL fallback=MangoCareIsApp(snapshot[@"front"])&&[mangoFallbackFront isEqual:snapshot[@"front"]]&&mangoFallbackWindow&&!mangoFallbackWindow.hidden;if(!home&&!fallback)return;}
 else if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||![snapshot[@"front"] isEqual:NSBundle.mainBundle.bundleIdentifier])return;
 UIWindow *w=desktop&&MangoCareIsApp(snapshot[@"front"])?mangoFallbackWindow:MangoContentWindow();if(!w||mangoReminderBanner.superview||mangoMemoPreviewOpen||mangoMemoFileShareOpen)return;
 int fd=MangoCareClockLock();if(fd<0)return;
 @try{
  NSMutableDictionary *s=[[NSDictionary dictionaryWithContentsOfFile:MangoCareClockPath()] mutableCopy];NSDictionary *cfg=MangoCareClockSettings();
  if(!s||!cfg||![s[@"pending"] boolValue]||[MangoCareValue(cfg,@"MangoCareOff") boolValue]||![s[@"front"] isEqual:snapshot[@"front"]]||[s[@"minutes"] integerValue]!=MangoCareClockMinutes(cfg)||![s[@"revision"] isEqual:(MangoCareValue(cfg,@"MangoCareClockRevision")?:@"")]||([s[@"sent"] boolValue]&&[MangoCareValue(cfg,@"MangoCareRepeatOff") boolValue]))return;
  if(desktop){if(![MangoCareFront() isEqual:snapshot[@"front"]]||w.hidden)return;}else if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
  mangoCareScheduledShow=YES;@try{MangoCareShow(w);}@finally{mangoCareScheduledShow=NO;}
  if([mangoReminderBanner isKindOfClass:MangoCareBanner.class]&&mangoReminderBanner.superview){
   [s addEntriesFromDictionary:@{@"elapsed":@0,@"sent":@YES,@"pending":@NO,@"limit":@600,@"lastDelivered":@(NSDate.date.timeIntervalSince1970),@"phase":[s[@"repeatOff"] boolValue]?@"done":@"running",@"stamp":@(CACurrentMediaTime())}];
   if(!MangoCareClockSave(s))MangoDiagEvent(@"关心提醒",@"已显示但共享确认失败");
   else MangoDiagEvent(@"关心提醒",@"全局周期已确认显示");
  }
 }@finally{flock(fd,LOCK_UN);close(fd);}
}
static void MangoCareClockPulse(void){if(MangoDesktopProcess())MangoCareClockAdvance();MangoCareClockDeliver();}
static NSString *MangoCareStatusText(void){
 if([[MangoCareStore shared] boolForKey:@"MangoCareOff"])return @"暖心提醒已关闭";
 NSDictionary *s=MangoCareClockState();CFTimeInterval now=CACurrentMediaTime();double stamp=[s[@"stamp"] doubleValue];
 if(!s||stamp<=0||now<stamp||now-stamp>4)return @"等待全局计时服务";
 if([s[@"pending"] boolValue])return @"已到提醒时间 · 等待卡片显示";
 if([s[@"phase"] isEqual:@"done"])return @"首次提醒已完成 · 重复提醒已关闭";
 NSInteger remain=(NSInteger)ceil(MAX(0,[s[@"limit"] doubleValue]-[s[@"elapsed"] doubleValue]));
 NSString *prefix=[s[@"phase"] isEqual:@"running"]?@"距离下次提醒还有":[s[@"phase"] isEqual:@"homePaused"]?@"桌面已暂停 · 剩余":[s[@"phase"] isEqual:@"locked"]?@"锁屏已暂停 · 剩余":@"等待前台 · 剩余";
 return [NSString stringWithFormat:@"%@ %ld分%02ld秒",prefix,(long)(remain/60),(long)(remain%60)];
}
static NSString *MangoCareDiagnostics(void){
 NSDictionary *s=MangoCareClockState();double home=[s[@"homeSince"] doubleValue];
 return [NSString stringWithFormat:@"\n关心提醒：%@\n全局状态=%@ · 前台=%@ · 累计 %.0fs / %.0fs · 桌面 %.0fs · 上次提醒 %.0f · 共享状态=%@",MangoCareStatusText(),s[@"phase"]?:@"无",s[@"front"]?:@"无",[s[@"elapsed"] doubleValue],[s[@"limit"] doubleValue],home>0?MAX(0,[s[@"stamp"] doubleValue]-home):0,[s[@"lastDelivered"] doubleValue],s?@"已读取":@"未读取"];
}
@interface MangoOrdinaryCapsule : UIButton
@property(nonatomic,strong) CAGradientLayer *mangoGradient;
- (void)refreshState;
@end
@implementation MangoOrdinaryCapsule
- (void)refreshState{
 BOOL on=MangoOrdinaryEnabled();self.layer.cornerRadius=16;self.clipsToBounds=YES;
 self.titleLabel.font=[UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];self.titleLabel.numberOfLines=2;self.titleLabel.textAlignment=NSTextAlignmentCenter;
 self.titleLabel.adjustsFontSizeToFitWidth=YES;self.titleLabel.minimumScaleFactor=.85;
 [self setTitle:on?@"看完 / 倒计时\n滑动已开启":@"看完 / 倒计时\n滑动已关闭" forState:UIControlStateNormal];
 [self setTitleColor:on?UIColor.whiteColor:[UIColor colorWithRed:.67 green:.24 blue:.44 alpha:1] forState:UIControlStateNormal];
 if(!self.mangoGradient){self.mangoGradient=[CAGradientLayer layer];self.mangoGradient.startPoint=CGPointMake(0,0);self.mangoGradient.endPoint=CGPointMake(1,1);[self.layer insertSublayer:self.mangoGradient atIndex:0];}
 self.mangoGradient.colors=on?@[(id)[UIColor colorWithRed:.96 green:.43 blue:.65 alpha:1].CGColor,(id)[UIColor colorWithRed:.84 green:.29 blue:.53 alpha:1].CGColor]:@[(id)[UIColor colorWithRed:1 green:.94 blue:.97 alpha:1].CGColor,(id)[UIColor colorWithRed:1 green:.87 blue:.93 alpha:1].CGColor];
 self.layer.borderWidth=on?0:1;self.layer.borderColor=[UIColor colorWithRed:.85 green:.48 blue:.65 alpha:1].CGColor;self.accessibilityValue=on?@"开启":@"关闭";[self setNeedsLayout];
}
- (void)layoutSubviews{[super layoutSubviews];self.mangoGradient.frame=self.bounds;}
@end
static UIView *MangoOrdinaryCapsuleRow(MangoOrdinaryCapsule *button){
 UIView *row=[UIView new];button.translatesAutoresizingMaskIntoConstraints=NO;[row addSubview:button];
 [NSLayoutConstraint activateConstraints:@[[row.heightAnchor constraintEqualToConstant:38],[button.centerXAnchor constraintEqualToAnchor:row.centerXAnchor],[button.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],[button.widthAnchor constraintLessThanOrEqualToAnchor:row.widthAnchor],[button.widthAnchor constraintEqualToConstant:112],[button.heightAnchor constraintEqualToConstant:36]]];return row;
}

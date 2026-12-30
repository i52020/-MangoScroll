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
static BOOL MangoCareClockSnooze(NSString *sessionID,NSInteger minutes){
 if(!MangoGlobalReminderProcess()||!sessionID.length||(minutes!=20&&minutes!=30))return NO;
 int fd=MangoCareClockLock();if(fd<0)return NO;BOOL saved=NO;
 @try{
  NSMutableDictionary *s=[MangoCareClockState() mutableCopy];NSDictionary *cfg=MangoCareClockSettings();
  if(s&&cfg&&![MangoCareValue(cfg,@"MangoCareOff") boolValue]&&[s[@"activeCard"][@"id"] isEqual:sessionID]){
   s[@"snoozeUntil"]=@(NSDate.date.timeIntervalSince1970+minutes*60);
   s[@"elapsed"]=@0;s[@"pending"]=@NO;s[@"phase"]=@"snoozed";
   [s removeObjectForKey:@"activeCard"];saved=MangoCareClockSave(s);
  }
 }@finally{flock(fd,LOCK_UN);close(fd);}
 return saved;
}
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
  if(reset||off)[s removeObjectForKey:@"snoozeUntil"];
  double snoozeUntil=[s[@"snoozeUntil"] doubleValue];
  if(!reset&&!off&&snoozeUntil<=0&&!(sent&&repeatOff)&&!pending&&dt>0){
   if(MangoCareIsApp(prior)&&![front isEqual:@"locked"])elapsed+=dt;
   else if([prior isEqual:@"home"]&&home>0&&![front isEqual:@"locked"])elapsed+=MAX(0,MIN(dt,home+120-prev));
  }
  if([front isEqual:@"home"]){if(!home)home=now;}else home=0;
  NSInteger limit=sent?600:minutes*60;
  if(off){elapsed=0;sent=NO;pending=NO;}else if(sent&&repeatOff){pending=NO;elapsed=0;}
  else if(elapsed>=limit){elapsed=limit;pending=YES;}
  if(!off&&snoozeUntil>0){elapsed=0;pending=NSDate.date.timeIntervalSince1970>=snoozeUntil;}
  NSString *phase=off?@"off":snoozeUntil>0?(pending?@"due":@"snoozed"):sent&&repeatOff?@"done":pending?@"due":MangoCareIsApp(front)||([front isEqual:@"home"]&&now-home<120)?@"running":[front isEqual:@"locked"]?@"locked":[front isEqual:@"home"]?@"homePaused":@"unknown";
  [s addEntriesFromDictionary:@{@"writer":writer,@"stamp":@(now),@"front":front,@"homeSince":@(home),@"elapsed":@(elapsed),@"sent":@(sent),@"pending":@(pending),@"off":@(off),@"repeatOff":@(repeatOff),@"minutes":@(minutes),@"revision":revision,@"phase":phase,@"limit":@(limit)}];
  if(reset||(off&&![s[@"activeCard"][@"manual"] boolValue]))[s removeObjectForKey:@"activeCard"];
  if(!MangoCareClockSave(s))MangoDiagEvent(@"关心提醒",@"共享计时保存失败");
 }@finally{flock(fd,LOCK_UN);close(fd);}
}
static NSString *MangoCareOwner(void){return [NSString stringWithFormat:@"%@:%d",NSBundle.mainBundle.bundleIdentifier?:@"unknown",getpid()];}
static MangoCareBanner *MangoCareLocal(void){return [mangoReminderBanner isKindOfClass:MangoCareBanner.class]?(MangoCareBanner *)mangoReminderBanner:nil;}
static void MangoCareClockSuspend(void){
 MangoCareBanner *b=MangoCareLocal();if(!b||!b.sessionID.length)return;
 int fd=MangoCareClockLock();if(fd<0)return;
 @try{NSMutableDictionary *s=[MangoCareClockState() mutableCopy];NSDictionary *a=s[@"activeCard"];if([a[@"id"] isEqual:b.sessionID]&&[a[@"owner"] isEqual:MangoCareOwner()]){if(b.closing)[s removeObjectForKey:@"activeCard"];else{NSMutableDictionary *p=[[b carePayload] mutableCopy];p[@"owner"]=MangoCareOwner();if([a[@"manual"] boolValue])p[@"manual"]=@YES;s[@"activeCard"]=p;}MangoCareClockSave(s);}}@finally{flock(fd,LOCK_UN);close(fd);}
 MangoCareDetachLocal();
}
static void MangoCareClockDeliver(void){
 NSDictionary *snapshot=MangoCareClockState();
 if([snapshot[@"off"] boolValue]&&![snapshot[@"activeCard"][@"manual"] boolValue]){if(MangoCareLocal().sessionID.length)MangoCareDetachLocal();return;}
 if(![snapshot[@"pending"] boolValue]&&!snapshot[@"activeCard"]){if(MangoCareLocal().sessionID.length)MangoCareDetachLocal();return;}
 CFTimeInterval now=CACurrentMediaTime();double stamp=[snapshot[@"stamp"] doubleValue];if(stamp<=0||now<stamp||now-stamp>4)return;
 if(!MangoGlobalReminderProcess()||[snapshot[@"front"] isEqual:@"locked"])return;
 UIWindow *w=MangoGlobalReminderHost();if(!w||w.hidden||mangoMemoPreviewOpen||mangoMemoFileShareOpen)return;
 int fd=MangoCareClockLock();if(fd<0)return;
 @try{
  NSMutableDictionary *s=[[NSDictionary dictionaryWithContentsOfFile:MangoCareClockPath()] mutableCopy];NSDictionary *cfg=MangoCareClockSettings();
  if(!s||!cfg||([MangoCareValue(cfg,@"MangoCareOff") boolValue]&&![s[@"activeCard"][@"manual"] boolValue])||![s[@"front"] isEqual:snapshot[@"front"]]||[s[@"minutes"] integerValue]!=MangoCareClockMinutes(cfg)||![s[@"revision"] isEqual:(MangoCareValue(cfg,@"MangoCareClockRevision")?:@"")])return;
  if(w.hidden||[MangoCareFront() isEqual:@"locked"])return;
  NSDictionary *a=s[@"activeCard"];MangoCareBanner *local=MangoCareLocal();NSString *owner=MangoCareOwner();
  if(a&&MangoGameQuiet(NO)&&(![a[@"gameUrgent"] boolValue]||[MangoCareValue(cfg,@"MangoCareGameUrgentOff") boolValue])){
   if(local)MangoCareDetachLocal();
   [s removeObjectForKey:@"activeCard"];MangoCareClockSave(s);return;
  }
  if(a){NSString *sid=a[@"id"];BOOL owns=[a[@"owner"] isEqual:owner];BOOL same=[local.sessionID isEqual:sid];
   if(owns&&[mangoCareClosedID isEqual:sid]){[s removeObjectForKey:@"activeCard"];MangoCareClockSave(s);return;}
   if(same&&owns&&!local.closing){NSMutableDictionary *p=[[local carePayload] mutableCopy];p[@"owner"]=owner;if([a[@"manual"] boolValue])p[@"manual"]=@YES;s[@"activeCard"]=p;MangoCareClockSave(s);return;}
   if(local.sessionID.length)MangoCareDetachLocal();
   double stamp=[a[@"stamp"] doubleValue],remaining=[a[@"remaining"] doubleValue];if(![a[@"hold"] boolValue])remaining-=MAX(0,now-stamp);
   if(remaining<=0||stamp>now||(![a[@"hold"] boolValue]&&now-stamp>120)){[s removeObjectForKey:@"activeCard"];MangoCareClockSave(s);return;}
   if(mangoReminderBanner.superview)return;
   NSMutableDictionary *payload=[a mutableCopy];payload[@"remaining"]=@(remaining);mangoCareResumePayload=payload;mangoCareScheduledShow=YES;
   @try{MangoCareShow(w);}@finally{mangoCareScheduledShow=NO;mangoCareResumePayload=nil;}
   local=MangoCareLocal();if([local.sessionID isEqual:sid]&&local.superview){NSMutableDictionary *p=[[local carePayload] mutableCopy];p[@"owner"]=owner;if([a[@"manual"] boolValue])p[@"manual"]=@YES;s[@"activeCard"]=p;MangoCareClockSave(s);MangoDiagEvent(@"关心提醒",@"全局会话接续 · 不重复入场");}return;
  }
  if(![s[@"pending"] boolValue]||mangoReminderBanner.superview||([s[@"sent"] boolValue]&&[MangoCareValue(cfg,@"MangoCareRepeatOff") boolValue]&&[s[@"snoozeUntil"] doubleValue]<=0))return;
  mangoCareNewSessionID=NSUUID.UUID.UUIDString;mangoCareScheduledShow=YES;@try{MangoCareShow(w);}@finally{mangoCareScheduledShow=NO;mangoCareNewSessionID=nil;}
  if([mangoReminderBanner isKindOfClass:MangoCareBanner.class]&&mangoReminderBanner.superview){
   [s addEntriesFromDictionary:@{@"elapsed":@0,@"sent":@YES,@"pending":@NO,@"limit":@600,@"lastDelivered":@(NSDate.date.timeIntervalSince1970),@"phase":[s[@"repeatOff"] boolValue]?@"done":@"running",@"stamp":@(CACurrentMediaTime())}];
   [s removeObjectForKey:@"snoozeUntil"];
   NSMutableDictionary *p=[[MangoCareLocal() carePayload] mutableCopy];p[@"owner"]=owner;s[@"activeCard"]=p;
   if(!MangoCareClockSave(s))MangoDiagEvent(@"关心提醒",@"已显示但共享确认失败");
   else MangoDiagEvent(@"关心提醒",@"全局周期已确认显示");
  }
 }@finally{flock(fd,LOCK_UN);close(fd);}
}
static void MangoCareClockPulse(void){
 if(!MangoGlobalReminderProcess()){
  if(!MangoMemoShared()){NSDictionary *s=MangoCareClockState();BOOL front=UIApplication.sharedApplication.applicationState==UIApplicationStateActive&&[s[@"front"] isEqual:NSBundle.mainBundle.bundleIdentifier];MangoMemoResumeGlobal(MangoContentWindow(),front);}
  return;
 }
 MangoCareClockAdvance();NSDictionary *state=MangoCareClockState();
 UIWindow *w=MangoGlobalReminderHost();if(!w)return;
 BOOL locked=[MangoCareFront() isEqual:@"locked"];if(w.hidden!=locked){w.hidden=locked;MangoDiagEvent(@"全局卡片",[NSString stringWithFormat:@"提醒窗口 %@ · %@",locked?@"锁屏隐藏":@"解锁恢复",MangoDiagWindow(w)]);}if(locked)return;
 MangoMemoResumeGlobal(w,YES);
 if(mangoGlobalCareTestPending&&!MangoGameQuiet(NO)&&!mangoReminderBanner.superview&&!mangoMemoPreviewOpen&&!mangoMemoFileShareOpen&&!MangoControlSettingsBlocks()){
  mangoCareScheduledShow=YES;@try{MangoCareShow(w);}@finally{mangoCareScheduledShow=NO;}
  if(MangoCareLocal())mangoGlobalCareTestPending=NO;
 }
 MangoCareBanner *local=MangoCareLocal();if(local&&!local.sessionID.length&&!local.closing){int fd=MangoCareClockLock();if(fd>=0){NSMutableDictionary *s=[MangoCareClockState() mutableCopy];if(s&&!s[@"activeCard"]){local.sessionID=NSUUID.UUID.UUIDString;NSMutableDictionary *p=[[local carePayload] mutableCopy];p[@"owner"]=MangoCareOwner();p[@"manual"]=@YES;s[@"activeCard"]=p;MangoCareClockSave(s);}flock(fd,LOCK_UN);close(fd);}}
 if(state)MangoCareClockDeliver();
 if(MangoMemoShared())MangoMemoTick(w);
}
static NSString *MangoCareStatusText(void){
 if([[MangoCareStore shared] boolForKey:@"MangoCareOff"])return @"暖心提醒已关闭";
 NSDictionary *s=MangoCareClockState();CFTimeInterval now=CACurrentMediaTime();double stamp=[s[@"stamp"] doubleValue];
 if(!s||stamp<=0||now<stamp||now-stamp>4)return @"等待全局计时服务";
 if([s[@"pending"] boolValue])return @"已到提醒时间 · 等待卡片显示";
 double snooze=[s[@"snoozeUntil"] doubleValue];if(snooze>0){NSInteger remain=(NSInteger)ceil(MAX(0,snooze-NSDate.date.timeIntervalSince1970));return [NSString stringWithFormat:@"稍后提醒 · 剩余 %ld分%02ld秒",(long)(remain/60),(long)(remain%60)];}
 if([s[@"phase"] isEqual:@"done"])return @"首次提醒已完成 · 重复提醒已关闭";
 NSInteger remain=(NSInteger)ceil(MAX(0,[s[@"limit"] doubleValue]-[s[@"elapsed"] doubleValue]));
 NSString *prefix=[s[@"phase"] isEqual:@"running"]?@"距离下次提醒还有":[s[@"phase"] isEqual:@"homePaused"]?@"桌面已暂停 · 剩余":[s[@"phase"] isEqual:@"locked"]?@"锁屏已暂停 · 剩余":@"等待前台 · 剩余";
 return [NSString stringWithFormat:@"%@ %ld分%02ld秒",prefix,(long)(remain/60),(long)(remain%60)];
}
static NSString *MangoCareDiagnostics(void){
 NSDictionary *s=MangoCareClockState();double home=[s[@"homeSince"] doubleValue];
 return [NSString stringWithFormat:@"\n关心提醒：%@\n全局状态=%@ · 前台=%@ · 累计 %.0fs / %.0fs · 桌面 %.0fs · 上次提醒 %.0f · 共享状态=%@",MangoCareStatusText(),s[@"phase"]?:@"无",s[@"front"]?:@"无",[s[@"elapsed"] doubleValue],[s[@"limit"] doubleValue],home>0?MAX(0,[s[@"stamp"] doubleValue]-home):0,[s[@"lastDelivered"] doubleValue],s?@"已读取":@"未读取"];
}
@interface MangoSlideMenuController : UIViewController
@property(nonatomic,strong) NSArray<MangoGlassToggle *> *toggles;
@end
@implementation MangoSlideMenuController
- (void)viewDidLoad{
 [super viewDidLoad];self.view.backgroundColor=[UIColor colorWithRed:1 green:.95 blue:.98 alpha:1];
 NSArray *names=@[@"连续滑动",@"看完再滑",@"图文倒计时",@"动图倒计时",@"定时滑动",@"小说自动翻页"];
 NSArray *keys=@[@"continuous",@"watch",@"photo",@"gif",@"timed",@"novel"];
 UIStackView *stack=[UIStackView new];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=2;stack.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:stack];
 UILabel *title=[UILabel new];title.text=@"滑动功能";title.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];title.textColor=[UIColor colorWithRed:.57 green:.22 blue:.40 alpha:1];[stack addArrangedSubview:title];
 NSMutableArray *controls=[NSMutableArray array];for(NSUInteger i=0;i<names.count;i++){
 UILabel *label=[UILabel new];label.text=names[i];label.font=[UIFont systemFontOfSize:13 weight:UIFontWeightMedium];label.textColor=[UIColor colorWithRed:.44 green:.24 blue:.36 alpha:1];
 MangoGlassToggle *sw=[MangoGlassToggle new];sw.on=MangoSlideFeatureEnabled(keys[i]);sw.enabled=MangoPluginEnabled()&&MangoOrdinaryEnabled();sw.accessibilityLabel=names[i];[sw setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];NSString *key=keys[i];
 [sw addAction:[UIAction actionWithHandler:^(UIAction *a){UISwitch *sender=(UISwitch *)a.sender;MangoSetSlideFeature(key,sender.on);sender.on=MangoSlideFeatureEnabled(key);}] forControlEvents:UIControlEventValueChanged];
 UIStackView *row=[[UIStackView alloc]initWithArrangedSubviews:@[label,sw]];row.alignment=UIStackViewAlignmentCenter;row.spacing=4;[row.heightAnchor constraintEqualToConstant:35].active=YES;[stack addArrangedSubview:row];[controls addObject:sw];
 }
 self.toggles=controls;[NSLayoutConstraint activateConstraints:@[[stack.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],[stack.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],[stack.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:10],[stack.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.bottomAnchor constant:-8]]];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshSlideChoices) name:@"MangoScroll.SlideStateChanged" object:nil];
}
- (void)refreshSlideChoices{NSArray *keys=@[@"continuous",@"watch",@"photo",@"gif",@"timed",@"novel"];for(NSUInteger i=0;i<self.toggles.count;i++){MangoGlassToggle *s=self.toggles[i];s.on=MangoSlideFeatureEnabled(keys[i]);s.enabled=MangoPluginEnabled()&&MangoOrdinaryEnabled();}}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
@end
@interface MangoOrdinaryCapsule : UIButton <UIPopoverPresentationControllerDelegate>
@property(nonatomic,strong) MangoGlassToggle *slideSwitch;
@property(nonatomic,strong) UIButton *disclosure;
@property(nonatomic,strong) UILabel *caption;
@property(nonatomic,weak) UIViewController *slideMenu;
- (void)refreshState;
@end
@implementation MangoOrdinaryCapsule
- (instancetype)initWithFrame:(CGRect)frame{
 if((self=[super initWithFrame:frame])){
 self.layer.cornerRadius=15;self.layer.cornerCurve=kCACornerCurveContinuous;self.layer.borderWidth=.7;self.layer.borderColor=[UIColor colorWithRed:.88 green:.60 blue:.73 alpha:.65].CGColor;self.backgroundColor=[UIColor colorWithRed:1 green:.94 blue:.97 alpha:.9];
 self.caption=[UILabel new];self.caption.text=@"滑动总控";self.caption.font=[UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];self.caption.textColor=[UIColor colorWithRed:.59 green:.25 blue:.42 alpha:1];self.caption.adjustsFontSizeToFitWidth=YES;self.caption.minimumScaleFactor=.8;[self addSubview:self.caption];
 self.slideSwitch=[MangoGlassToggle new];self.slideSwitch.accessibilityLabel=@"滑动总控";[self.slideSwitch addTarget:self action:@selector(slideChanged:) forControlEvents:UIControlEventValueChanged];[self addSubview:self.slideSwitch];
 self.disclosure=[UIButton buttonWithType:UIButtonTypeSystem];self.disclosure.tintColor=self.caption.textColor;MangoDisclosureButton(self.disclosure,NO,NO);[self.disclosure addTarget:self action:@selector(showSlideChoices) forControlEvents:UIControlEventTouchUpInside];[self addSubview:self.disclosure];
 [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:@"MangoScroll.SlideStateChanged" object:nil];[self refreshState];
 }return self;
}
- (void)dealloc{[[NSNotificationCenter defaultCenter] removeObserver:self];}
- (void)refreshState{self.slideSwitch.on=MangoOrdinaryEnabled();self.slideSwitch.enabled=MangoPluginEnabled();self.caption.alpha=MangoPluginEnabled()?1:.45;self.disclosure.enabled=MangoPluginEnabled();self.disclosure.alpha=self.disclosure.enabled?1:.45;}
- (void)slideChanged:(UISwitch *)sender{MangoSetOrdinaryEnabled(sender.on);[self refreshState];}
- (void)layoutSubviews{[super layoutSubviews];CGFloat w=self.bounds.size.width,h=self.bounds.size.height;self.caption.frame=CGRectMake(6,0,MAX(32,w-76),h);self.slideSwitch.center=CGPointMake(w-51,h*.5);self.disclosure.frame=CGRectMake(w-29,0,29,h);}
- (void)showSlideChoices{
 if(self.slideMenu.presentingViewController){[self.slideMenu dismissViewControllerAnimated:YES completion:nil];MangoDisclosureButton(self.disclosure,NO,NO);return;}
 UIResponder *r=self;while(r&&![r isKindOfClass:UIViewController.class])r=r.nextResponder;UIViewController *parent=(UIViewController *)r;if(!parent||parent.presentedViewController)return;
 MangoSlideMenuController *menu=[MangoSlideMenuController new];menu.modalPresentationStyle=UIModalPresentationPopover;menu.preferredContentSize=CGSizeMake(218,254);menu.popoverPresentationController.sourceView=self;menu.popoverPresentationController.sourceRect=self.bounds;menu.popoverPresentationController.permittedArrowDirections=UIPopoverArrowDirectionUp|UIPopoverArrowDirectionDown;menu.popoverPresentationController.delegate=self;menu.popoverPresentationController.backgroundColor=[UIColor colorWithRed:1 green:.95 blue:.98 alpha:1];self.slideMenu=menu;MangoDisclosureButton(self.disclosure,YES,NO);[parent presentViewController:menu animated:YES completion:nil];
}
- (UIModalPresentationStyle)adaptivePresentationStyleForPresentationController:(UIPresentationController *)controller{return UIModalPresentationNone;}
- (UIModalPresentationStyle)adaptivePresentationStyleForPresentationController:(UIPresentationController *)controller traitCollection:(UITraitCollection *)traits{return UIModalPresentationNone;}
- (void)popoverPresentationControllerDidDismissPopover:(UIPopoverPresentationController *)popoverPresentationController{MangoDisclosureButton(self.disclosure,NO,NO);}
- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController{MangoDisclosureButton(self.disclosure,NO,NO);}
@end
static UIView *MangoOrdinaryCapsuleRow(MangoOrdinaryCapsule *button){
 UIView *row=[UIView new];button.translatesAutoresizingMaskIntoConstraints=NO;[row addSubview:button];[NSLayoutConstraint activateConstraints:@[[row.heightAnchor constraintEqualToConstant:38],[button.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],[button.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],[button.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],[button.heightAnchor constraintEqualToConstant:36]]];return row;
}

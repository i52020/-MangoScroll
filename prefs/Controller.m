#import <UIKit/UIKit.h>
#import <Preferences/PSViewController.h>
#import <objc/message.h>
#import <math.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreImage/CoreImage.h>
#import "../MangoReturnRail.h"
#import "../MangoVersion.generated.h"
#define MangoGlassToggle MangoPrefsGlassToggle
#import "../MangoUIControls.h"
#import <notify.h>

static NSString *const MangoDomain=@"com.mango.scroll.settings";
static UIColor *MangoAccent(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        return traits.userInterfaceStyle == UIUserInterfaceStyleDark ?
            [UIColor colorWithRed:0.89 green:0.69 blue:1.0 alpha:1.0] :
            [UIColor colorWithRed:0.64 green:0.29 blue:0.62 alpha:1.0];
    }];
}

@interface MangoGradientCard : UIView
@end
@implementation MangoGradientCard
+ (Class)layerClass { return CAGradientLayer.class; }
- (void)layoutSubviews {
    [super layoutSubviews];
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    UIColor *a = dark ? [UIColor colorWithRed:0.32 green:0.18 blue:0.32 alpha:1] : [UIColor colorWithRed:1.0 green:0.89 blue:0.93 alpha:1];
    UIColor *b = dark ? [UIColor colorWithRed:0.24 green:0.20 blue:0.37 alpha:1] : [UIColor colorWithRed:0.90 green:0.86 blue:0.99 alpha:1];
    CAGradientLayer *gradient = (CAGradientLayer *)self.layer;
    gradient.colors = @[(__bridge id)a.CGColor, (__bridge id)b.CGColor];
    gradient.startPoint = CGPointMake(0, 0);
    gradient.endPoint = CGPointMake(1, 1);
    self.layer.cornerRadius = 24;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.masksToBounds = YES;
}
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self setNeedsLayout];
}
#pragma clang diagnostic pop
@end

static UILabel *MangoLabel(NSString *text, UIFont *font, UIColor *color) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.font = font;
    label.textColor = color;
    label.numberOfLines = 0;
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}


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

static BOOL MangoPersistSnapshot(NSDictionary *snapshot){
 CFStringRef app=(__bridge CFStringRef)MangoDomain;
 CFPreferencesSetValue(CFSTR("MangoSnapshot"),(__bridge CFPropertyListRef)snapshot,app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
 CFPreferencesSetValue(CFSTR("Apps"),(__bridge CFPropertyListRef)snapshot[@"Apps"],app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
 CFPreferencesSetValue(CFSTR("Enabled"),(__bridge CFPropertyListRef)snapshot[@"Enabled"],app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
 BOOL saved=CFPreferencesSynchronize(app,kCFPreferencesCurrentUser,kCFPreferencesAnyHost);
 CFPreferencesSetAppValue(CFSTR("MangoSnapshot"),(__bridge CFPropertyListRef)snapshot,app);
 CFPreferencesSetAppValue(CFSTR("Apps"),(__bridge CFPropertyListRef)snapshot[@"Apps"],app);
 CFPreferencesSetAppValue(CFSTR("Enabled"),(__bridge CFPropertyListRef)snapshot[@"Enabled"],app);
 BOOL legacySaved=CFPreferencesAppSynchronize(app);
 NSString *path=MangoMirrorPath();
 BOOL mirrored=NO;
 if(path){
  NSString *dir=[path stringByDeletingLastPathComponent];
  BOOL exists=NO;
  if([[NSFileManager defaultManager] fileExistsAtPath:dir isDirectory:&exists]&&exists)mirrored=[snapshot writeToFile:path atomically:YES];
 }
 BOOL ok=saved||legacySaved||mirrored;if(ok)notify_post("com.mango.scroll.slide.settings.v2");return ok;
}
static id MangoRead(NSString *key){return MangoSharedSnapshot(MangoDomain)[key];}
static BOOL MangoPrefsPluginOn(void){id value=MangoRead(@"Enabled");return !value||[value boolValue];}
static BOOL MangoWrite(NSString *key,id value){
 NSMutableDictionary *p=[MangoSharedSnapshot(MangoDomain) mutableCopy]?:[@{@"Enabled":@YES,@"Apps":@{}} mutableCopy];
 p[key]=value;p[@"Revision"]=@([[NSDate date] timeIntervalSince1970]);return MangoPersistSnapshot(p);
}
static NSDictionary *MangoStoredApps(void){id v=MangoRead(@"Apps");return [v isKindOfClass:NSDictionary.class]?v:@{};}
static BOOL MangoVideoApp(NSString *bid){
 return [@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif",@"com.kuaishou.nebula",@"com.smile.gifmaker",@"com.tencent.weishi"] containsObject:bid?:@""];
}
static NSDictionary *MangoSettings(NSString *bid){
 NSMutableDictionary *d=[@{@"enabled":@([MangoRead(@"AllApps") boolValue]),@"mode":@(MangoVideoApp(bid)?4:0),@"modeExplicit":@NO,@"speed":@65,@"interval":@10,@"sensitivity":@3.0} mutableCopy];
 id saved=bid.length?MangoStoredApps()[bid]:nil;
 if([saved isKindOfClass:NSDictionary.class]){
  if(!saved[@"enabled"])d[@"enabled"]=@YES;
  for(NSString *key in d.allKeys){id val=saved[key];if([val isKindOfClass:NSNumber.class]&&isfinite([val doubleValue]))d[key]=val;}
 }
 if(MangoVideoApp(bid)&&[d[@"mode"] integerValue]==1&&![d[@"modeExplicit"] boolValue])d[@"mode"]=@4;
 if([d[@"sensitivity"] doubleValue]==1.0||[d[@"sensitivity"] doubleValue]==1.8)d[@"sensitivity"]=@3.0;
 return d;
}
static id MangoPrefsAppOption(NSString *bid,NSString *key,NSNumber *value){
 NSMutableDictionary *r=[@{@"bid":bid,@"key":key} mutableCopy];if(value)r[@"value"]=value;
 [[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.AppOption" object:nil userInfo:@{@"request":r}];return r[@"result"];
}
static void MangoSave(NSString *bid,NSString *key,NSNumber *value){
 if(!bid.length||!key.length||!value)return;
 NSMutableDictionary *all=[MangoStoredApps() mutableCopy];
 NSMutableDictionary *d=[MangoSettings(bid) mutableCopy];d[key]=value;if([key isEqualToString:@"mode"])d[@"modeExplicit"]=@YES;all[bid]=d;MangoWrite(@"Apps",all);if([@[@"speed",@"interval"] containsObject:key])MangoPrefsAppOption(bid,key,value);
}


// Only visible, installed apps with a real icon belong in the bulk selection list.
static BOOL MangoAllowedSystemApp(NSString *bid){
 static NSSet *allowed;static dispatch_once_t once;
 dispatch_once(&once,^{allowed=[NSSet setWithArray:@[@"com.apple.Preferences",@"com.apple.mobilesafari",@"com.apple.MobileSMS",@"com.apple.mobilemail",@"com.apple.mobilenotes",@"com.apple.iBooks",@"com.apple.news",@"com.apple.podcasts",@"com.apple.Music",@"com.apple.TV",@"com.apple.AppStore",@"com.apple.mobileslideshow",@"com.apple.Maps",@"com.apple.mobilecal",@"com.apple.reminders",@"com.apple.mobilephone",@"com.apple.facetime",@"com.apple.calculator",@"com.apple.mobiletimer",@"com.apple.weather",@"com.apple.Health",@"com.apple.Home",@"com.apple.Passbook",@"com.apple.DocumentsApp",@"com.apple.shortcuts",@"com.apple.Translate",@"com.apple.VoiceMemos",@"com.apple.freeform",@"com.apple.findmy",@"com.apple.measure",@"com.apple.compass",@"com.apple.MobileStore",@"com.apple.Fitness",@"com.apple.MobileAddressBook",@"com.apple.camera",@"com.apple.tips",@"com.apple.Bridge"]];});
 return [allowed containsObject:bid];
}
static BOOL MangoBlankIcon(UIImage *image){
 CGImageRef cg=image.CGImage;if(!cg)return YES;
 unsigned char pixels[16*16*4]={0};
 CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();if(!cs)return YES;
 CGContextRef ctx=CGBitmapContextCreate(pixels,16,16,8,16*4,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);CGColorSpaceRelease(cs);
 if(!ctx)return YES;
 CGContextDrawImage(ctx,CGRectMake(0,0,16,16),cg);CGContextRelease(ctx);
 NSUInteger visible=0,white=0;
 for(NSUInteger y=2;y<14;y++)for(NSUInteger x=2;x<14;x++){
  unsigned char *p=&pixels[(y*16+x)*4];if(p[3]<32)continue;visible++;
  if(p[3]>245&&p[0]>246&&p[1]>246&&p[2]>246)white++;
 }
 return visible<8 || white*100>=visible*98;
}
@interface MangoAppSwitch : MangoGlassToggle
@property(nonatomic,copy) NSString *mangoBundleID;
@end
@implementation MangoAppSwitch
@end

@interface MangoCommunityReturnPage : UIViewController <UIScrollViewDelegate>
@property(nonatomic,strong) UIScrollView *contentScroll;
@property(nonatomic,strong) UIButton *sideReturn;
@end
@implementation MangoCommunityReturnPage
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];MangoUpdateSideReturn(self.sideReturn,self.contentScroll);}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView{MangoUpdateSideReturn(self.sideReturn,scrollView);}
- (void)goBack{if(self.navigationController.viewControllers.count>1)[self.navigationController popViewControllerAnimated:YES];else [self dismissViewControllerAnimated:YES completion:nil];}
@end
@interface MangoScrollPrefsController : PSViewController <UITableViewDataSource,UITableViewDelegate,UISearchBarDelegate>
@property(nonatomic,strong) UITableView *mangoTable;
@property(nonatomic,strong) UIButton *sideReturn;
@property(nonatomic,strong) NSLayoutConstraint *mangoTableTrailing;
@property(nonatomic,strong) NSArray<NSDictionary *> *mangoApps;
@property(nonatomic,strong) NSArray<NSDictionary *> *mangoResults;
@property(nonatomic) BOOL mangoAppsExpanded;
@property(nonatomic,copy) NSString *mangoBid;
@property(nonatomic,copy) NSString *mangoName;
@property(nonatomic,copy) NSString *mangoQuery;
@property(nonatomic,strong) UISearchBar *mangoSearch;
@property(nonatomic,strong) NSCache *mangoIcons;
- (UIImage *)mangoRealIcon:(NSString *)bid;
- (void)mangoSetAll:(BOOL)enabled;
- (NSUInteger)mangoEnabledCount;
- (void)mangoAppToggle:(MangoAppSwitch *)sender;
@end

@implementation MangoScrollPrefsController
- (void)loadView{
 UIView *root=[[UIView alloc]initWithFrame:CGRectZero];root.backgroundColor=UIColor.systemGroupedBackgroundColor;
 UITableView *table=[[UITableView alloc]initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
 table.translatesAutoresizingMaskIntoConstraints=NO;table.backgroundColor=UIColor.systemGroupedBackgroundColor;
 table.delegate=self;table.dataSource=self;table.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
 table.rowHeight=58;table.estimatedRowHeight=58;table.sectionHeaderTopPadding=16;
 [root addSubview:table];self.mangoTableTrailing=[table.trailingAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.trailingAnchor];
 [NSLayoutConstraint activateConstraints:@[
  [table.topAnchor constraintEqualToAnchor:root.topAnchor],[table.bottomAnchor constraintEqualToAnchor:root.keyboardLayoutGuide.topAnchor],
  [table.leadingAnchor constraintEqualToAnchor:root.safeAreaLayoutGuide.leadingAnchor],self.mangoTableTrailing]];
 self.sideReturn=MangoCreateSideReturn(self,@selector(mangoSideReturn));[root addSubview:self.sideReturn];self.sideReturn.hidden=YES;
 self.mangoTable=table;self.view=root;
}
- (void)viewDidLoad{
 [super viewDidLoad];self.title=@"芒果自动滑动";self.view.tintColor=MangoAccent();self.mangoTable.tintColor=MangoAccent();self.mangoQuery=@"";
 self.mangoIcons=[NSCache new];self.mangoIcons.countLimit=180;
 NSDictionary *existing=MangoSharedSnapshot(MangoDomain);if(!existing||[existing[@"Revision"] doubleValue]<=0){NSMutableDictionary *p=[existing mutableCopy]?:[@{@"Enabled":@YES,@"Apps":@{}} mutableCopy];p[@"Revision"]=@([[NSDate date] timeIntervalSince1970]);MangoPersistSnapshot(p);}
 [self mangoLoadApps];[self mangoApplyFilter];[self mangoRefreshHeader];[self.mangoTable reloadData];
}
- (void)mangoLoadApps{
 NSMutableDictionary *byID=[NSMutableDictionary dictionary];
 @try{
  Class cls=NSClassFromString(@"LSApplicationWorkspace");SEL ds=NSSelectorFromString(@"defaultWorkspace"),as=NSSelectorFromString(@"allApplications");
  id ws=[cls respondsToSelector:ds]?((id(*)(id,SEL))objc_msgSend)(cls,ds):nil;
  id list=[ws respondsToSelector:as]?((id(*)(id,SEL))objc_msgSend)(ws,as):nil;
  if([list isKindOfClass:NSArray.class])for(id app in list){
   @try{
    SEL bs=NSSelectorFromString(@"applicationIdentifier"),ns=NSSelectorFromString(@"localizedName");
    id b=[app respondsToSelector:bs]?((id(*)(id,SEL))objc_msgSend)(app,bs):nil;
    id n=[app respondsToSelector:ns]?((id(*)(id,SEL))objc_msgSend)(app,ns):nil;
    if(![b isKindOfClass:NSString.class]||![n isKindOfClass:NSString.class]||![b length])continue;
    NSString *name=[n stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!name.length||[name isEqual:b]||[b isEqual:@"com.apple.springboard"])continue;
    SEL type=NSSelectorFromString(@"applicationType");
    id kind=[app respondsToSelector:type]?((id(*)(id,SEL))objc_msgSend)(app,type):nil;
    SEL hidden=NSSelectorFromString(@"isHidden"),placeholder=NSSelectorFromString(@"isPlaceholder");
    if([app respondsToSelector:hidden]&&((BOOL(*)(id,SEL))objc_msgSend)(app,hidden))continue;
    if([app respondsToSelector:placeholder]&&((BOOL(*)(id,SEL))objc_msgSend)(app,placeholder))continue;
    SEL tagsSelector=NSSelectorFromString(@"appTags");
    id tags=[app respondsToSelector:tagsSelector]?((id(*)(id,SEL))objc_msgSend)(app,tagsSelector):nil;
    BOOL concealed=NO;
    if([tags isKindOfClass:NSArray.class]||[tags isKindOfClass:NSSet.class])for(id tag in tags){
     if(![tag isKindOfClass:NSString.class])continue;
     NSString *lower=[tag lowercaseString];if([lower containsString:@"hidden"]||[lower containsString:@"internal"]){concealed=YES;break;}
    }
    if(concealed)continue;
    if(![kind isEqual:@"User"]&&!MangoAllowedSystemApp(b))continue;
    UIImage *icon=[self mangoRealIcon:b];if(!icon||MangoBlankIcon(icon))continue;
    byID[b]=@{@"id":b,@"name":name};
   }@catch(NSException *e){NSLog(@"MangoScroll skipped unavailable app: %@",e.name);}
  }
 }@catch(NSException *e){NSLog(@"MangoScroll app enumeration: %@",e.name);}
 // Settings is a known visible system application, not an internal service.
 if(!byID[@"com.apple.Preferences"])byID[@"com.apple.Preferences"]=@{@"id":@"com.apple.Preferences",@"name":@"设置"};
 // Do not reintroduce filtered or uninstalled apps from saved settings.
 if(!byID[@"com.apple.mobileslideshow"])byID[@"com.apple.mobileslideshow"]=@{@"id":@"com.apple.mobileslideshow",@"name":@"照片 · 系统相册"};
  self.mangoApps=[[byID allValues] sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"name" ascending:YES selector:@selector(localizedStandardCompare:)]]];
}
- (NSUInteger)mangoEnabledCount{
 NSUInteger n=0;
 for(NSDictionary *entry in self.mangoApps)if([MangoSettings(entry[@"id"])[@"enabled"] boolValue])n++;
 return n;
}
- (void)mangoSetAll:(BOOL)enabled{
 NSMutableDictionary *snapshot=[MangoSharedSnapshot(MangoDomain) mutableCopy]?:[@{@"Enabled":@YES,@"Apps":@{}} mutableCopy];
 NSMutableDictionary *all=[MangoStoredApps() mutableCopy];
 // AllApps is the default for every foreground bundle, including unlisted/new apps.
 for(NSString *bid in [all.allKeys copy]){
  id stored=all[bid];if(![stored isKindOfClass:NSDictionary.class])continue;
  NSMutableDictionary *d=[stored mutableCopy];[d removeObjectForKey:@"enabled"];
  if(enabled)d[@"enabled"]=@YES;else d[@"enabled"]=@NO;all[bid]=d;
 }
 snapshot[@"Apps"]=all;snapshot[@"AllApps"]=@(enabled);
 snapshot[@"Revision"]=@([[NSDate date] timeIntervalSince1970]);
 MangoPersistSnapshot(snapshot);
 [self.mangoTable reloadData];
}
- (void)mangoAppToggle:(MangoAppSwitch *)sender{
 if(!sender.mangoBundleID.length||!MangoPrefsPluginOn())return;
 MangoSave(sender.mangoBundleID,@"enabled",@(sender.on));
 [self.mangoTable reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:1],[NSIndexPath indexPathForRow:0 inSection:2]] withRowAnimation:UITableViewRowAnimationNone];
}
- (void)mangoApplyFilter{
 NSString *q=self.mangoQuery?:@"";
 if(!q.length){self.mangoResults=self.mangoApps?:@[];return;}
 NSMutableArray *a=[NSMutableArray array];
 for(NSDictionary *entry in self.mangoApps)if([entry[@"name"] localizedCaseInsensitiveContainsString:q]||[entry[@"id"] localizedCaseInsensitiveContainsString:q])[a addObject:entry];
 self.mangoResults=a;
}
- (UIView *)mangoMakeHeader {
    UIView *header = [UIView new];
    header.backgroundColor = UIColor.clearColor;
    MangoGradientCard *card = [MangoGradientCard new];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:card];

    UILabel *brand = MangoLabel(@"🥭  M A N G O", [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold], MangoAccent());
    UILabel *title = MangoLabel(self.mangoBid.length ? (self.mangoName ?: self.mangoBid) : @"芒果自动滑动", [UIFont systemFontOfSize:25 weight:UIFontWeightBold], UIColor.labelColor);
    title.adjustsFontSizeToFitWidth = YES;
    title.minimumScaleFactor = 0.75;
    title.numberOfLines = 1;
    UILabel *tagline = MangoLabel(self.mangoBid.length ? @"独立应用配置 · 轻滑后生效" : @"Mango 为大家开发了芒果自动滑动的插件，支持 iOS16 及以上系统", [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline], UIColor.secondaryLabelColor);
    UILabel *version = MangoLabel(self.mangoBid.length ? self.mangoBid : @"iOS 16+  ·  " MANGO_VERSION, [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium], MangoAccent());
    NSString *iconPath=[[NSBundle bundleForClass:self.class] pathForResource:@"MangoScrollIcon" ofType:@"jpg"];
    UIImage *image = self.mangoBid.length ? [self mangoIcon:self.mangoBid] : [UIImage imageWithContentsOfFile:iconPath];
    UIImageView *icon = [[UIImageView alloc] initWithImage:image];
    icon.contentMode = UIViewContentModeScaleAspectFit;
    icon.layer.cornerRadius = 12;
    icon.layer.cornerCurve = kCACornerCurveContinuous;
    icon.clipsToBounds = YES;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [icon.widthAnchor constraintEqualToConstant:44],
        [icon.heightAnchor constraintEqualToConstant:44]
    ]];
    UIStackView *brandRow = [[UIStackView alloc] initWithArrangedSubviews:image ? @[icon, brand] : @[brand]];
    brandRow.axis = UILayoutConstraintAxisHorizontal;
    brandRow.alignment = UIStackViewAlignmentCenter;
    brandRow.spacing = 10;
    UILabel *developer=MangoLabel(@"开发者 · 果妹",[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold],MangoAccent());
    UILabel *tester=MangoLabel(@"首位参与测试人员《落秋》",[UIFont systemFontOfSize:9 weight:UIFontWeightRegular],UIColor.secondaryLabelColor);
    UIStackView *credits=[[UIStackView alloc]initWithArrangedSubviews:@[developer,tester]];credits.axis=UILayoutConstraintAxisVertical;credits.spacing=1;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[brandRow, title, tagline, version, credits]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentLeading;
    stack.spacing = 6;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [card.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],
        [card.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],
        [card.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],
        [card.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-10],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-20],
        [stack.centerYAnchor constraintEqualToAnchor:card.centerYAnchor]
    ]];
    return header;
}
- (void)mangoCopyGlobalDiagnostics{
 NSMutableDictionary *r=[NSMutableDictionary dictionary];[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.GlobalDiagnostics" object:self userInfo:@{@"request":r}];
 NSString *s=r[@"text"];if(!s.length){NSString *dir=[MangoMirrorPath() stringByDeletingLastPathComponent];NSString *path=[dir stringByAppendingPathComponent:@"com.mango.scroll.carememo/runtime-v2.log"];if(path)s=[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];}
 BOOL ok=s.length>0;if(ok)UIPasteboard.generalPasteboard.string=s;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"全局运行诊断" message:ok?@"已复制本机关键事件。":@"尚未读取到共享日志，请检查插件是否加载及共享权限。" preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)mangoRefreshHeader{
 CGFloat width=CGRectGetWidth(self.mangoTable.bounds);
 if(width<=0)width=UIScreen.mainScreen.bounds.size.width;
 BOOL detail=self.mangoBid.length>0;
 UIView *header=[[UIView alloc]initWithFrame:CGRectMake(0,0,width,detail?210:286)];
 UIView *brand=[self mangoMakeHeader];
 brand.frame=CGRectMake(0,0,width,detail?210:232);
 brand.autoresizingMask=UIViewAutoresizingFlexibleWidth;
 [header addSubview:brand];
 if(!detail){
  UISearchBar *search=[[UISearchBar alloc]initWithFrame:CGRectMake(8,234,width-16,50)];
  search.autoresizingMask=UIViewAutoresizingFlexibleWidth;
  search.searchBarStyle=UISearchBarStyleMinimal;search.placeholder=@"搜索应用名称或 Bundle ID";
  search.delegate=self;search.text=self.mangoQuery;[header addSubview:search];self.mangoSearch=search;
  // Backup diagnostics live under About.
 }else self.mangoSearch=nil;
 self.mangoTable.tableHeaderView=header;
}
- (void)viewDidLayoutSubviews{
 [super viewDidLayoutSubviews];
 UITableView *table=self.mangoTable;UIView *header=table.tableHeaderView;
 CGFloat width=CGRectGetWidth(table.bounds);
 if(header&&width>0&&fabs(CGRectGetWidth(header.frame)-width)>1){
  CGRect frame=header.frame;frame.size.width=width;header.frame=frame;table.tableHeaderView=header;
 }
 MangoUpdateSideReturn(self.sideReturn,table);
}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView{if(scrollView==self.mangoTable)MangoUpdateSideReturn(self.sideReturn,scrollView);}
- (void)mangoSideReturn{
 [self.view endEditing:YES];if(self.mangoBid.length){[self mangoBack];return;}
 if(self.navigationController.topViewController==self&&self.navigationController.viewControllers.count>1)[self.navigationController popViewControllerAnimated:YES];
 else if(self.presentingViewController)[self dismissViewControllerAnimated:YES completion:nil];
}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text{
 self.mangoQuery=text?:@"";if(self.mangoQuery.length)self.mangoAppsExpanded=YES;[self mangoApplyFilter];[self.mangoTable reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar{[searchBar resignFirstResponder];}
- (UIImage *)mangoRealIcon:(NSString *)bid{
 UIImage *icon=[self.mangoIcons objectForKey:bid];if(icon)return icon;
 @try{SEL selector=NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
  if([UIImage respondsToSelector:selector]){id result=((id(*)(id,SEL,id,NSInteger,CGFloat))objc_msgSend)(UIImage.class,selector,bid,2,UIScreen.mainScreen.scale);if([result isKindOfClass:UIImage.class])icon=result;}
 }@catch(NSException *e){NSLog(@"MangoScroll icon: %@",e.name);}
 if(icon)[self.mangoIcons setObject:icon forKey:bid];return icon;
}
- (UIImage *)mangoIcon:(NSString *)bid{UIImage *icon=[self mangoRealIcon:bid];if([bid isEqual:@"com.apple.Preferences"]&&(!icon||MangoBlankIcon(icon)))return [UIImage systemImageNamed:@"gearshape.fill"];return icon?:[UIImage systemImageNamed:@"app.fill"];}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table{return self.mangoBid.length?2:4;}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section{
 if(self.mangoBid.length)return section==0?1:5;
 return section==0?5:section==1?4:section==2?1+(self.mangoAppsExpanded?self.mangoResults.count:0):4;
}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section{
 if(self.mangoBid.length)return section==1?@"滚动参数":nil;
 return section==0?@"全局控制":section==1?@"应用管理":section==2?@"应用列表":@"关于插件";
}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section{
 if(self.mangoBid.length&&section==1)return @"轻滑或使用侧边按钮启动，触摸停止。看完再滑仅在识别到播放结束时翻页；无法识别时保持等待，不提前跳过。";
 if(!self.mangoBid.length&&section==0)return @"关闭插件后停止滑动等功能；小芒关心你、小芒备忘录及必要入口仍可使用，原有设置保留。";
 if(!self.mangoBid.length&&section==1)return @"全选启用全部前台 App，包括未列出和新安装的应用；应用列表仅用于单独管理。保留各应用的滚动参数。";
 if(!self.mangoBid.length&&section==3)return @"独立运行 · 无需联网授权。智能视频模式仍需实机验证。";
 return nil;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)p{
 UITableViewCell *c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
 c.textLabel.font=[UIFont systemFontOfSize:16 weight:UIFontWeightMedium];c.detailTextLabel.font=[UIFont systemFontOfSize:12];c.detailTextLabel.textColor=UIColor.secondaryLabelColor;
 c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;c.imageView.tintColor=MangoAccent();
 if(!self.mangoBid.length){
  if(p.section==0&&p.row==4){c.textLabel.text=@"小芒返回";c.detailTextLabel.text=@"合并至芒果悬浮 · 独立点击";c.imageView.image=[UIImage systemImageNamed:@"arrow.left.circle.fill"];c.imageView.tintColor=[UIColor colorWithRed:.78 green:.27 blue:.51 alpha:1];c.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;UISwitch *sw=[MangoGlassToggle new];NSMutableDictionary *request=[NSMutableDictionary new];[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.BackSetting" object:self userInfo:@{@"request":request}];sw.on=request[@"enabled"]?[request[@"enabled"] boolValue]:YES;[sw addTarget:self action:@selector(mangoGlobalBackToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.section==0&&p.row==3){c.textLabel.text=@"芒果悬浮功能";c.detailTextLabel.text=@"自动滑动 · 小芒关心与备忘录";c.imageView.image=[UIImage systemImageNamed:@"slider.horizontal.3"];}
  else if(p.section==0&&p.row==1){c.textLabel.text=@"桌面芒果小悬浮";c.detailTextLabel.text=@"在桌面快捷使用小芒关心与备忘录";c.imageView.image=[UIImage systemImageNamed:@"note.text"];UISwitch *sw=[MangoGlassToggle new];sw.on=[MangoRead(@"DesktopMemoFloat") boolValue];[sw addTarget:self action:@selector(mangoDesktopMemoToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.section==0&&p.row==2){c.textLabel.text=@"小芒备忘录本机共享";c.detailTextLabel.text=@"开启共用，关闭独立保存";c.imageView.image=[UIImage systemImageNamed:@"square.stack"];UISwitch *sw=[MangoGlassToggle new];id v=MangoRead(@"MemoShared");sw.on=!v||[v boolValue];[sw addTarget:self action:@selector(mangoMemoShareToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.section==0){c.textLabel.text=@"启用插件";c.detailTextLabel.text=@"关闭滑动等功能，保留关心与备忘录";c.imageView.image=[UIImage systemImageNamed:@"power"];UISwitch *sw=[MangoGlassToggle new];id enabled=MangoRead(@"Enabled");sw.on=[enabled isKindOfClass:NSNumber.class]?[enabled boolValue]:YES;[sw addTarget:self action:@selector(mangoToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.section==1){
   NSUInteger total=self.mangoApps.count,selected=[self mangoEnabledCount];BOOL all=[MangoRead(@"AllApps") boolValue];
   c.textLabel.text=@[all?@"取消全选":@"全选应用",@"加入 QQ 群 · 推荐",@"添加 Mango 微信",@"手动添加应用"][p.row];
   c.detailTextLabel.text=@[[NSString stringWithFormat:@"已启用 %lu/%lu 个 · %@",(unsigned long)selected,(unsigned long)total,all?@"全局启用 · 含未列出应用":@"点击启用全部前台 App"],@"获取更新 · 交流与反馈",@"查看微信二维码",@"输入 Bundle ID"][p.row];
   c.imageView.image=[UIImage systemImageNamed:@[all?@"minus.circle.fill":@"checkmark.circle.fill",@"person.2.fill",@"qrcode",@"plus.circle.fill"][p.row]];
  }
  else if(p.section==3&&p.row==3){c.textLabel.text=@"运行诊断";c.detailTextLabel.text=@"备用入口 · 复制本机关键事件";c.imageView.image=[UIImage systemImageNamed:@"stethoscope"];}
   else if(p.section==3){c.textLabel.text=@[@"开发者：果妹",@"当前版本：" MANGO_VERSION,@"最低目标系统：iOS 16.0"][p.row];c.imageView.image=[UIImage systemImageNamed:@[@"person.crop.circle",@"shippingbox",@"iphone"][p.row]];c.accessoryType=UITableViewCellAccessoryNone;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.section==2&&p.row==0){NSUInteger enabled=[self mangoEnabledCount];c.textLabel.text=self.mangoAppsExpanded?@"收起应用列表":@"展开应用列表";c.detailTextLabel.text=[NSString stringWithFormat:@"共 %lu 个 · 已启用 %lu 个",(unsigned long)self.mangoApps.count,(unsigned long)enabled];c.imageView.image=MangoDisclosureImage(self.mangoAppsExpanded);c.accessoryType=UITableViewCellAccessoryNone;}
  else if(p.section==2&&p.row>0&&p.row-1<(NSInteger)self.mangoResults.count){
   NSDictionary *app=self.mangoResults[p.row-1];NSString *bid=app[@"id"];c.textLabel.text=app[@"name"];c.detailTextLabel.text=bid;
   MangoAppSwitch *sw=[MangoAppSwitch new];sw.enabled=MangoPrefsPluginOn();sw.mangoBundleID=bid;sw.on=[MangoSettings(bid)[@"enabled"] boolValue];[sw addTarget:self action:@selector(mangoAppToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;
   UIImage *icon=[self mangoIcon:bid];if(icon){UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(36,36)];c.imageView.image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,36,36) cornerRadius:8] addClip];[icon drawInRect:CGRectMake(0,0,36,36)];}];}
  }
  if(!MangoPrefsPluginOn()&&((p.section==1&&(p.row==0||p.row==3))||p.section==2)){c.contentView.alpha=.45;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  return c;
 }
 if(p.section==0){c.textLabel.text=@"返回应用列表";c.imageView.image=[UIImage systemImageNamed:@"chevron.backward.circle.fill"];c.accessoryType=UITableViewCellAccessoryNone;return c;}
 NSMutableDictionary *d=[MangoSettings(self.mangoBid) mutableCopy];for(NSString *key in @[@"speed",@"interval"]){id v=MangoPrefsAppOption(self.mangoBid,key,nil);if(v)d[key]=v;}NSArray *titles=@[@"启用当前应用",@"滚动模式",@"滚动速度",@"定时与倒计时",@"手势灵敏度"];
 NSArray *symbols=@[@"power",@"rectangle.stack",@"speedometer",@"timer",@"hand.draw"];
 c.textLabel.text=titles[p.row];c.imageView.image=[UIImage systemImageNamed:symbols[p.row]];
 if(p.row==0){UISwitch *sw=[MangoGlassToggle new];sw.enabled=MangoPrefsPluginOn();sw.on=[d[@"enabled"] boolValue];[sw addTarget:self action:@selector(mangoToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
 else if(p.row==1&&[self.mangoBid isEqualToString:@"com.apple.mobileslideshow"]){c.textLabel.text=@"相册智能翻页";id value=MangoPrefsAppOption(self.mangoBid,@"photoSmart",nil);c.detailTextLabel.text=(!value||[value boolValue])?@"已开启":@"已关闭";}
 else if(p.row==1&&[self.mangoBid isEqualToString:@"com.ss.iphone.ugc.Aweme"]&&[d[@"mode"] integerValue]!=3)c.detailTextLabel.text=@"智能切换（消息 / 视频）";
 else if(p.row==1)c.detailTextLabel.text=@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"看完再滑"][MAX(0,MIN(4,[d[@"mode"] integerValue]))];
 else if(p.row==2)c.detailTextLabel.text=[NSString stringWithFormat:@"%@ pt/s",d[@"speed"]];
 else if(p.row==3){id value=[self.mangoBid isEqual:@"com.apple.mobileslideshow"]?(MangoPrefsAppOption(self.mangoBid,@"photoInterval",nil)?:@5):d[@"interval"];c.detailTextLabel.text=[NSString stringWithFormat:@"%@ 秒",value];if([self.mangoBid isEqual:@"com.apple.mobileslideshow"])c.textLabel.text=@"照片停留时间";}
 else c.detailTextLabel.text=[d[@"sensitivity"] description];
 if(!MangoPrefsPluginOn()){c.contentView.alpha=.45;c.selectionStyle=UITableViewCellSelectionStyleNone;}
 return c;
}
- (void)mangoGlobalBackToggle:(UISwitch *)sender{NSMutableDictionary *request=[@{@"enabled":@(sender.on)} mutableCopy];[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.BackSetting" object:self userInfo:@{@"request":request}];if(![request[@"ok"] boolValue]){sender.on=!sender.on;UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"小芒返回" message:@"设置暂未保存，请确认插件已加载后重试。" preferredStyle:UIAlertControllerStyleAlert];[alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:alert animated:YES completion:nil];}else sender.on=[request[@"enabled"] boolValue];}
- (void)mangoMemoShareToggle:(UISwitch *)sender{MangoWrite(@"MemoShared",@(sender.on));}
- (void)mangoDesktopMemoToggle:(UISwitch *)sender{MangoWrite(@"DesktopMemoFloat",@(sender.on));}
- (void)mangoToggle:(UISwitch *)sender{if(self.mangoBid.length){if(MangoPrefsPluginOn())MangoSave(self.mangoBid,@"enabled",@(sender.on));}else{MangoWrite(@"Enabled",@(sender.on));[self.mangoTable reloadData];}}
- (void)mangoOpen:(NSString *)bid name:(NSString *)name{
 if(![bid isKindOfClass:NSString.class]||!bid.length)return;
 [self.view endEditing:YES];self.mangoBid=[bid copy];self.mangoName=name.length?[name copy]:[bid copy];self.title=self.mangoName;self.sideReturn.hidden=NO;self.mangoTableTrailing.constant=-MangoReturnRailWidth;[self.view layoutIfNeeded];
 [self mangoRefreshHeader];[self.mangoTable reloadData];[self.mangoTable setContentOffset:CGPointMake(0,-self.mangoTable.adjustedContentInset.top) animated:NO];
}
- (void)mangoBack{
 self.mangoBid=nil;self.mangoName=nil;self.title=@"芒果自动滑动";self.sideReturn.hidden=YES;self.mangoTableTrailing.constant=0;[self.view layoutIfNeeded];
 [self mangoLoadApps];[self mangoApplyFilter];[self mangoRefreshHeader];[self.mangoTable reloadData];[self.mangoTable setContentOffset:CGPointMake(0,-self.mangoTable.adjustedContentInset.top) animated:NO];
}
- (NSDictionary *)community {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:@"Community" ofType:@"plist"];
    return path ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
}
- (void)joinQQ {
    NSDictionary *info = [self community];
    NSString *link = info[@"QQInviteURL"];
    NSURL *url = link.length ? [NSURL URLWithString:link] : nil;
    if (!url) return;
    __weak typeof(self) weakSelf = self;
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:^(BOOL success) {
        if (success) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"加入 QQ 群（推荐）" message:[NSString stringWithFormat:@"无法打开邀请链接，请在 QQ 搜索群号 %@，或复制链接后打开。", info[@"QQGroupNumber"]] preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"复制群号" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) { UIPasteboard.generalPasteboard.string = info[@"QQGroupNumber"]; }]];
            [alert addAction:[UIAlertAction actionWithTitle:@"复制链接" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) { UIPasteboard.generalPasteboard.string = link; }]];
            [alert addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
            [strongSelf presentViewController:alert animated:YES completion:nil];
        });
    }];
}
- (void)showWeChat {
    NSString *payload = [self community][@"WeChatQRPayload"];
    if (!payload.length) return;
    CIFilter *filter = [CIFilter filterWithName:@"CIQRCodeGenerator"];
    [filter setValue:[payload dataUsingEncoding:NSUTF8StringEncoding] forKey:@"inputMessage"];
    [filter setValue:@"M" forKey:@"inputCorrectionLevel"];
    CIImage *qr = filter.outputImage;
    if (!qr) return;
    CIImage *scaled = [qr imageByApplyingTransform:CGAffineTransformMakeScale(12, 12)];
    CGImageRef rendered = [[CIContext contextWithOptions:nil] createCGImage:scaled fromRect:scaled.extent];
    if (!rendered) return;
    UIImage *image = [UIImage imageWithCGImage:rendered];
    CGImageRelease(rendered);

    MangoCommunityReturnPage *page = [MangoCommunityReturnPage new];
    page.title = @"添加 Mango 微信";
    page.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    page.view.tintColor = MangoAccent();
    UILabel *name = [UILabel new];
    name.text = @"🥭 Mango";
    name.textColor = MangoAccent();
    name.font = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle1];
    name.textAlignment = NSTextAlignmentCenter;
    UIImageView *code = [[UIImageView alloc] initWithImage:image];
    code.contentMode = UIViewContentModeScaleAspectFit;
    code.layer.magnificationFilter = @"nearest";
    UIView *whiteCard = [UIView new];
    whiteCard.backgroundColor = UIColor.whiteColor;
    whiteCard.layer.cornerRadius = 24;
    whiteCard.layer.cornerCurve = kCACornerCurveContinuous;
    whiteCard.layer.masksToBounds = YES;
    code.translatesAutoresizingMaskIntoConstraints = NO;
    [whiteCard addSubview:code];
    [NSLayoutConstraint activateConstraints:@[
        
        [whiteCard.heightAnchor constraintEqualToAnchor:whiteCard.widthAnchor],
        [code.topAnchor constraintEqualToAnchor:whiteCard.topAnchor constant:22],
        [code.bottomAnchor constraintEqualToAnchor:whiteCard.bottomAnchor constant:-22],
        [code.leadingAnchor constraintEqualToAnchor:whiteCard.leadingAnchor constant:22],
        [code.trailingAnchor constraintEqualToAnchor:whiteCard.trailingAnchor constant:-22]
    ]];
    UILabel *note = [UILabel new];
    note.text = @"请截图后在微信扫一扫中识别二维码，或用另一台设备扫码添加好友。\n推荐优先加入 QQ 群获取更新及反馈问题。";
    note.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    note.textColor = UIColor.secondaryLabelColor;
    note.numberOfLines = 0;
    note.textAlignment = NSTextAlignmentCenter;
    UILabel *developer=MangoLabel(@"开发者 · 果妹",[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold],MangoAccent());
    UILabel *tester=MangoLabel(@"首位参与测试人员《落秋》",[UIFont systemFontOfSize:9],UIColor.secondaryLabelColor);
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[name, whiteCard, note, developer, tester]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 18;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    UIScrollView *scroll=[UIScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.delegate=page;page.contentScroll=scroll;
    [page.view addSubview:scroll];[scroll addSubview:stack];page.sideReturn=MangoCreateSideReturn(page,@selector(goBack));[page.view addSubview:page.sideReturn];
    UILayoutGuide *safe=page.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-MangoReturnRailWidth],
        [stack.centerXAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.centerXAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:24],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-20],
        [note.widthAnchor constraintLessThanOrEqualToAnchor:stack.widthAnchor],
        [whiteCard.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-40]
    ]];
    if(self.navigationController)[self.navigationController pushViewController:page animated:YES];
    else{
        page.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(mangoCloseCommunity)];
        UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:page];
        [self presentViewController:nav animated:YES completion:nil];
    }
}
- (void)mangoCloseCommunity{[self dismissViewControllerAnimated:YES completion:nil];}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)p{
 [table deselectRowAtIndexPath:p animated:YES];
 if(!MangoPrefsPluginOn()&&((self.mangoBid.length&&p.section!=0)||(!self.mangoBid.length&&((p.section==1&&(p.row==0||p.row==3))||p.section==2))))return;
 if(!self.mangoBid.length){
  if(p.section==0&&p.row==3){[self.view endEditing:YES];NSMutableDictionary *request=[@{@"apps":self.mangoApps?:@[]} mutableCopy];[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.OpenSettings" object:self userInfo:@{@"request":request}];if(![request[@"handled"] boolValue]){UIAlertController *a=[UIAlertController alertControllerWithTitle:@"芒果悬浮功能" message:@"悬浮设置组件尚未加载，请确认插件已安装并重新打开设置。" preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];}return;}
  if(p.section==3&&p.row==3){[self mangoCopyGlobalDiagnostics];return;}if(p.section==0||p.section==3)return;
  if(p.section==2){if(p.row==0){self.mangoAppsExpanded=!self.mangoAppsExpanded;[table reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationAutomatic];return;}if(p.row-1<(NSInteger)self.mangoResults.count){NSDictionary *app=self.mangoResults[p.row-1];[self mangoOpen:app[@"id"] name:app[@"name"]];}return;}
  if(p.section==1){
   if(p.row==0){[self mangoSetAll:![MangoRead(@"AllApps") boolValue]];return;}
   if(p.row==1){[self joinQQ];return;}
   if(p.row==2){[self showWeChat];return;}
   if(p.row!=3)return;
  }
  [self.view endEditing:YES];UIAlertController *a=[UIAlertController alertControllerWithTitle:@"添加应用" message:@"输入应用的 Bundle ID" preferredStyle:UIAlertControllerStyleAlert];
  [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"com.example.app";f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.autocorrectionType=UITextAutocorrectionTypeNo;}];
  __weak UIAlertController *weak=a;__weak typeof(self) weakSelf=self;
  [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
  [a addAction:[UIAlertAction actionWithTitle:@"打开" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *bid=[weak.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(bid.length)[weakSelf mangoOpen:bid name:bid];}]];
  [self presentViewController:a animated:YES completion:nil];return;
 }
 if(p.section==0){[self mangoBack];return;}if(p.row==0)return;
 NSString *bid=[self.mangoBid copy];__weak typeof(self) weakSelf=self;
 if([bid isEqual:@"com.apple.mobileslideshow"]&&(p.row==1||p.row==3)){NSMutableDictionary *request=[@{@"apps":self.mangoApps?:@[],@"photoDirect":@YES} mutableCopy];[[NSNotificationCenter defaultCenter] postNotificationName:@"MangoScroll.OpenSettings" object:self userInfo:@{@"request":request}];if([request[@"handled"] boolValue])return;}
 if(p.row==1){
  UIAlertController *a=[UIAlertController alertControllerWithTitle:@"滚动模式" message:nil preferredStyle:UIAlertControllerStyleAlert];
  if([bid isEqualToString:@"com.ss.iphone.ugc.Aweme"]){
   [a addAction:[UIAlertAction actionWithTitle:@"智能切换（消息连续滑动 / 视频看完再滑）" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){MangoSave(bid,@"mode",@4);[weakSelf.mangoTable reloadData];}]];
   [a addAction:[UIAlertAction actionWithTitle:@"原生模式" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){MangoSave(bid,@"mode",@3);[weakSelf.mangoTable reloadData];}]];
   [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
   [self presentViewController:a animated:YES completion:nil];return;
  }
  NSArray *names=@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"看完再滑"];
  for(NSInteger j=0;j<5;j++)if(j!=1)[a addAction:[UIAlertAction actionWithTitle:names[j] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){MangoSave(bid,@"mode",@(j));[weakSelf.mangoTable reloadData];}]];
  [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];return;
 }
 NSString *key=@[@"speed",@"interval",@"sensitivity"][p.row-2];double lo=p.row==2?10:p.row==3?2:.5,hi=p.row==2?400:p.row==3?4000:5;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@[@"滚动速度",@"定时与倒计时",@"手势灵敏度"][p.row-2] message:[NSString stringWithFormat:@"允许范围：%g – %g",lo,hi] preferredStyle:UIAlertControllerStyleAlert];
 if(p.row==3&&![bid isEqualToString:@"com.ss.iphone.ugc.Aweme"]){id timed=MangoPrefsAppOption(bid,@"timed",nil);BOOL on=timed?[timed boolValue]:[MangoSettings(bid)[@"mode"] integerValue]==1;[a addAction:[UIAlertAction actionWithTitle:on?@"关闭定时翻页":@"开启定时翻页" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){if(!on)MangoPrefsAppOption(bid,@"baseMode",@([MangoSettings(bid)[@"mode"] integerValue]==4?4:0));MangoPrefsAppOption(bid,@"timed",@(!on));[weakSelf.mangoTable reloadData];}]];}
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeDecimalPad;f.text=[(MangoPrefsAppOption(bid,key,nil)?:MangoSettings(bid)[key]) description];}];
 __weak UIAlertController *weak=a;
 [a addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *input=weak.textFields.firstObject.text?:@"";NSScanner *scanner=[NSScanner scannerWithString:input];double v=0;if(![scanner scanDouble:&v]||!scanner.isAtEnd||!isfinite(v))return;MangoSave(bid,key,@(MAX(lo,MIN(hi,v))));[weakSelf.mangoTable reloadData];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
@end

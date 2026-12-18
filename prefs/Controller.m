#import <UIKit/UIKit.h>
#import <Preferences/PSViewController.h>
#import <objc/message.h>
#import <math.h>
#import <QuartzCore/QuartzCore.h>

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
 return saved||legacySaved||mirrored;
}
static id MangoRead(NSString *key){return MangoSharedSnapshot(MangoDomain)[key];}
static BOOL MangoWrite(NSString *key,id value){
 NSMutableDictionary *p=[MangoSharedSnapshot(MangoDomain) mutableCopy]?:[@{@"Enabled":@YES,@"Apps":@{}} mutableCopy];
 p[key]=value;p[@"Revision"]=@([[NSDate date] timeIntervalSince1970]);return MangoPersistSnapshot(p);
}
static NSDictionary *MangoStoredApps(void){id v=MangoRead(@"Apps");return [v isKindOfClass:NSDictionary.class]?v:@{};}
static BOOL MangoVideoApp(NSString *bid){
 return [@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif",@"com.kuaishou.nebula",@"com.smile.gifmaker",@"com.tencent.weishi"] containsObject:bid?:@""];
}
static NSDictionary *MangoSettings(NSString *bid){
 NSMutableDictionary *d=[@{@"enabled":@NO,@"mode":@(MangoVideoApp(bid)?4:0),@"modeExplicit":@NO,@"speed":@65,@"interval":@10,@"sensitivity":@3.0} mutableCopy];
 id saved=bid.length?MangoStoredApps()[bid]:nil;
 if([saved isKindOfClass:NSDictionary.class]){
  if(!saved[@"enabled"])d[@"enabled"]=@YES;
  for(NSString *key in d.allKeys){id val=saved[key];if([val isKindOfClass:NSNumber.class]&&isfinite([val doubleValue]))d[key]=val;}
 }
 if(MangoVideoApp(bid)&&[d[@"mode"] integerValue]==1&&![d[@"modeExplicit"] boolValue])d[@"mode"]=@4;
 if([d[@"sensitivity"] doubleValue]==1.0||[d[@"sensitivity"] doubleValue]==1.8)d[@"sensitivity"]=@3.0;
 return d;
}
static void MangoSave(NSString *bid,NSString *key,NSNumber *value){
 if(!bid.length||!key.length||!value)return;
 NSMutableDictionary *all=[MangoStoredApps() mutableCopy];
 NSMutableDictionary *d=[MangoSettings(bid) mutableCopy];d[key]=value;if([key isEqualToString:@"mode"])d[@"modeExplicit"]=@YES;all[bid]=d;MangoWrite(@"Apps",all);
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
@interface MangoAppSwitch : UISwitch
@property(nonatomic,copy) NSString *mangoBundleID;
@end
@implementation MangoAppSwitch
@end

@interface MangoScrollPrefsController : PSViewController <UITableViewDataSource,UITableViewDelegate,UISearchBarDelegate>
@property(nonatomic,strong) UITableView *mangoTable;
@property(nonatomic,strong) NSArray<NSDictionary *> *mangoApps;
@property(nonatomic,strong) NSArray<NSDictionary *> *mangoResults;
@property(nonatomic,copy) NSString *mangoBid;
@property(nonatomic,copy) NSString *mangoName;
@property(nonatomic,copy) NSString *mangoQuery;
@property(nonatomic,strong) UISearchBar *mangoSearch;
@property(nonatomic,strong) NSCache *mangoIcons;
- (UIImage *)mangoRealIcon:(NSString *)bid;
- (void)mangoSetAll:(BOOL)enabled;
- (void)mangoAppToggle:(MangoAppSwitch *)sender;
@end

@implementation MangoScrollPrefsController
- (void)loadView{
 UIView *root=[[UIView alloc]initWithFrame:CGRectZero];root.backgroundColor=UIColor.systemGroupedBackgroundColor;
 UITableView *table=[[UITableView alloc]initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
 table.translatesAutoresizingMaskIntoConstraints=NO;table.backgroundColor=UIColor.systemGroupedBackgroundColor;
 table.delegate=self;table.dataSource=self;table.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
 table.rowHeight=58;table.estimatedRowHeight=58;table.sectionHeaderTopPadding=16;
 [root addSubview:table];[NSLayoutConstraint activateConstraints:@[
  [table.topAnchor constraintEqualToAnchor:root.topAnchor],[table.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
  [table.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],[table.trailingAnchor constraintEqualToAnchor:root.trailingAnchor]]];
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
 self.mangoApps=[[byID allValues] sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"name" ascending:YES selector:@selector(localizedStandardCompare:)]]];
}
- (void)mangoSetAll:(BOOL)enabled{
 if(!self.mangoApps.count)return;
 NSMutableDictionary *all=[MangoStoredApps() mutableCopy];
 for(NSDictionary *entry in self.mangoApps){
  NSString *bid=entry[@"id"];if(!bid.length)continue;
  id stored=all[bid];NSMutableDictionary *d=[stored isKindOfClass:NSDictionary.class]?[stored mutableCopy]:[NSMutableDictionary dictionary];
  d[@"enabled"]=@(enabled);all[bid]=d;
 }
 MangoWrite(@"Apps",all);
 [self.mangoTable reloadData];
}
- (void)mangoAppToggle:(MangoAppSwitch *)sender{
 if(!sender.mangoBundleID.length)return;
 MangoSave(sender.mangoBundleID,@"enabled",@(sender.on));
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
    UILabel *version = MangoLabel(self.mangoBid.length ? self.mangoBid : @"iOS 16+  ·  1.1beta7.8", [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium], MangoAccent());
    static NSString *const imageData = @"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";
    NSData *data = [[NSData alloc] initWithBase64EncodedString:imageData options:0];
    UIImage *image = self.mangoBid.length ? [self mangoIcon:self.mangoBid] : [UIImage imageWithData:data];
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
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[brandRow, title, tagline, version]];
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
- (void)mangoRefreshHeader{
 CGFloat width=CGRectGetWidth(self.mangoTable.bounds);
 if(width<=0)width=UIScreen.mainScreen.bounds.size.width;
 BOOL detail=self.mangoBid.length>0;
 UIView *header=[[UIView alloc]initWithFrame:CGRectMake(0,0,width,detail?182:260)];
 UIView *brand=[self mangoMakeHeader];
 brand.frame=CGRectMake(0,0,width,detail?182:204);
 brand.autoresizingMask=UIViewAutoresizingFlexibleWidth;
 [header addSubview:brand];
 if(!detail){
  UISearchBar *search=[[UISearchBar alloc]initWithFrame:CGRectMake(8,206,width-16,50)];
  search.autoresizingMask=UIViewAutoresizingFlexibleWidth;
  search.searchBarStyle=UISearchBarStyleMinimal;search.placeholder=@"搜索应用名称或 Bundle ID";
  search.delegate=self;search.text=self.mangoQuery;[header addSubview:search];self.mangoSearch=search;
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
}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text{
 self.mangoQuery=text?:@"";[self mangoApplyFilter];[self.mangoTable reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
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
 return section==0?1:section==1?3:section==2?self.mangoResults.count:3;
}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section{
 if(self.mangoBid.length)return section==1?@"滚动参数":nil;
 return section==0?@"全局控制":section==1?@"应用管理":section==2?[NSString stringWithFormat:@"应用列表 · %lu",(unsigned long)self.mangoResults.count]:@"关于插件";
}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section{
 if(self.mangoBid.length&&section==1)return @"轻滑或使用侧边按钮启动，触摸停止。看完再滑仅在识别到播放结束时翻页；无法识别时保持等待，不提前跳过。";
 if(!self.mangoBid.length&&section==0)return @"关闭总开关后，不再启动自动滚动（以应用成功读取配置为准）。若已勾选却未生效，请打开应用侧边按钮复制诊断信息。";
 if(!self.mangoBid.length&&section==1)return @"全选或取消全选作用于全部已显示的合规应用（不受搜索条件限制），保留各应用的滚动参数。隐藏系统应用和白色占位图标不进入列表；手机设置为正常系统应用。";
 if(!self.mangoBid.length&&section==3)return @"独立运行 · 无需联网授权。智能视频模式仍需实机验证。";
 return nil;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)p{
 UITableViewCell *c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
 c.textLabel.font=[UIFont systemFontOfSize:16 weight:UIFontWeightMedium];c.detailTextLabel.font=[UIFont systemFontOfSize:12];c.detailTextLabel.textColor=UIColor.secondaryLabelColor;
 c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;c.imageView.tintColor=MangoAccent();
 if(!self.mangoBid.length){
  if(p.section==0){c.textLabel.text=@"启用自动滚动";c.detailTextLabel.text=@"全局开关";c.imageView.image=[UIImage systemImageNamed:@"power"];UISwitch *sw=[UISwitch new];sw.onTintColor=MangoAccent();id enabled=MangoRead(@"Enabled");sw.on=[enabled isKindOfClass:NSNumber.class]?[enabled boolValue]:YES;[sw addTarget:self action:@selector(mangoToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.section==1){c.textLabel.text=@[@"全选应用",@"取消全选",@"手动添加应用"][p.row];c.detailTextLabel.text=p.row==2?@"输入 Bundle ID":p.row==0?@"启用全部合规应用":@"关闭全部合规应用";c.imageView.image=[UIImage systemImageNamed:@[@"checkmark.circle.fill",@"minus.circle",@"plus.circle.fill"][p.row]];}
  else if(p.section==3){c.textLabel.text=@[@"开发作者：Mango",@"当前版本：1.1beta7.8",@"最低目标系统：iOS 16.0"][p.row];c.imageView.image=[UIImage systemImageNamed:@[@"person.crop.circle",@"shippingbox",@"iphone"][p.row]];c.accessoryType=UITableViewCellAccessoryNone;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.row<(NSInteger)self.mangoResults.count){
   NSDictionary *app=self.mangoResults[p.row];NSString *bid=app[@"id"];c.textLabel.text=app[@"name"];c.detailTextLabel.text=bid;
   MangoAppSwitch *sw=[MangoAppSwitch new];sw.mangoBundleID=bid;sw.onTintColor=MangoAccent();sw.on=[MangoSettings(bid)[@"enabled"] boolValue];[sw addTarget:self action:@selector(mangoAppToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;
   UIImage *icon=[self mangoIcon:bid];if(icon){UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(36,36)];c.imageView.image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,36,36) cornerRadius:8] addClip];[icon drawInRect:CGRectMake(0,0,36,36)];}];}
  }
  return c;
 }
 if(p.section==0){c.textLabel.text=@"返回应用列表";c.imageView.image=[UIImage systemImageNamed:@"chevron.backward.circle.fill"];c.accessoryType=UITableViewCellAccessoryNone;return c;}
 NSDictionary *d=MangoSettings(self.mangoBid);NSArray *titles=@[@"启用当前应用",@"滚动模式",@"滚动速度",@"翻页间隔",@"手势灵敏度"];
 NSArray *symbols=@[@"power",@"rectangle.stack",@"speedometer",@"timer",@"hand.draw"];
 c.textLabel.text=titles[p.row];c.imageView.image=[UIImage systemImageNamed:symbols[p.row]];
 if(p.row==0){UISwitch *sw=[UISwitch new];sw.onTintColor=MangoAccent();sw.on=[d[@"enabled"] boolValue];[sw addTarget:self action:@selector(mangoToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
 else if(p.row==1)c.detailTextLabel.text=@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"看完再滑"][MAX(0,MIN(4,[d[@"mode"] integerValue]))];
 else if(p.row==2)c.detailTextLabel.text=[NSString stringWithFormat:@"%@ pt/s",d[@"speed"]];
 else if(p.row==3)c.detailTextLabel.text=[NSString stringWithFormat:@"%@ 秒",d[@"interval"]];
 else c.detailTextLabel.text=[d[@"sensitivity"] description];
 return c;
}
- (void)mangoToggle:(UISwitch *)sender{if(self.mangoBid.length)MangoSave(self.mangoBid,@"enabled",@(sender.on));else MangoWrite(@"Enabled",@(sender.on));}
- (void)mangoOpen:(NSString *)bid name:(NSString *)name{
 if(![bid isKindOfClass:NSString.class]||!bid.length)return;
 [self.view endEditing:YES];self.mangoBid=[bid copy];self.mangoName=name.length?[name copy]:[bid copy];self.title=self.mangoName;
 [self mangoRefreshHeader];[self.mangoTable reloadData];[self.mangoTable setContentOffset:CGPointMake(0,-self.mangoTable.adjustedContentInset.top) animated:NO];
}
- (void)mangoBack{
 self.mangoBid=nil;self.mangoName=nil;self.title=@"芒果自动滑动";
 [self mangoLoadApps];[self mangoApplyFilter];[self mangoRefreshHeader];[self.mangoTable reloadData];[self.mangoTable setContentOffset:CGPointMake(0,-self.mangoTable.adjustedContentInset.top) animated:NO];
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)p{
 [table deselectRowAtIndexPath:p animated:YES];
 if(!self.mangoBid.length){
  if(p.section==0||p.section==3)return;
  if(p.section==2){if(p.row<(NSInteger)self.mangoResults.count){NSDictionary *app=self.mangoResults[p.row];[self mangoOpen:app[@"id"] name:app[@"name"]];}return;}
  if(p.section==1&&p.row<2){[self mangoSetAll:p.row==0];return;}
  [self.view endEditing:YES];UIAlertController *a=[UIAlertController alertControllerWithTitle:@"添加应用" message:@"输入应用的 Bundle ID" preferredStyle:UIAlertControllerStyleAlert];
  [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.placeholder=@"com.example.app";f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.autocorrectionType=UITextAutocorrectionTypeNo;}];
  __weak UIAlertController *weak=a;__weak typeof(self) weakSelf=self;
  [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
  [a addAction:[UIAlertAction actionWithTitle:@"打开" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *bid=[weak.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(bid.length)[weakSelf mangoOpen:bid name:bid];}]];
  [self presentViewController:a animated:YES completion:nil];return;
 }
 if(p.section==0){[self mangoBack];return;}if(p.row==0)return;
 NSString *bid=[self.mangoBid copy];__weak typeof(self) weakSelf=self;
 if(p.row==1){
  UIAlertController *a=[UIAlertController alertControllerWithTitle:@"滚动模式" message:nil preferredStyle:UIAlertControllerStyleAlert];
  NSArray *names=@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"看完再滑"];
  for(NSInteger j=0;j<5;j++)[a addAction:[UIAlertAction actionWithTitle:names[j] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){MangoSave(bid,@"mode",@(j));[weakSelf.mangoTable reloadData];}]];
  [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];return;
 }
 NSString *key=@[@"speed",@"interval",@"sensitivity"][p.row-2];double lo=p.row==2?10:p.row==3?2:.5,hi=p.row==2?400:p.row==3?4000:5;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@[@"滚动速度",@"翻页间隔",@"手势灵敏度"][p.row-2] message:[NSString stringWithFormat:@"允许范围：%g – %g",lo,hi] preferredStyle:UIAlertControllerStyleAlert];
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeDecimalPad;f.text=[MangoSettings(bid)[key] description];}];
 __weak UIAlertController *weak=a;
 [a addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *input=weak.textFields.firstObject.text?:@"";NSScanner *scanner=[NSScanner scannerWithString:input];double v=0;if(![scanner scanDouble:&v]||!scanner.isAtEnd||!isfinite(v))return;MangoSave(bid,key,@(MAX(lo,MIN(hi,v))));[weakSelf.mangoTable reloadData];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
@end

#import <UIKit/UIKit.h>
#import <Preferences/PSViewController.h>
#import <objc/message.h>
#import <math.h>

static NSString *const MangoDomain=@"com.mango.scroll.settings";
static UIColor *MangoAccent(void){return [UIColor colorWithRed:0.94 green:0.55 blue:0.16 alpha:1];}
static id MangoRead(NSString *key){
 CFPreferencesAppSynchronize((__bridge CFStringRef)MangoDomain);
 return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,(__bridge CFStringRef)MangoDomain));
}
static void MangoWrite(NSString *key,id value){
 CFPreferencesSetAppValue((__bridge CFStringRef)key,(__bridge CFPropertyListRef)value,(__bridge CFStringRef)MangoDomain);
 CFPreferencesAppSynchronize((__bridge CFStringRef)MangoDomain);
}
static NSDictionary *MangoStoredApps(void){id v=MangoRead(@"Apps");return [v isKindOfClass:NSDictionary.class]?v:@{};}
static BOOL MangoVideoApp(NSString *bid){
 return [@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif"] containsObject:bid?:@""];
}
static NSDictionary *MangoSettings(NSString *bid){
 NSMutableDictionary *d=[@{@"enabled":@YES,@"mode":@(MangoVideoApp(bid)?1:0),@"speed":@65,@"interval":@10,@"sensitivity":@1} mutableCopy];
 id saved=bid.length?MangoStoredApps()[bid]:nil;
 if([saved isKindOfClass:NSDictionary.class]){
  for(NSString *key in d.allKeys){id val=saved[key];if([val isKindOfClass:NSNumber.class]&&isfinite([val doubleValue]))d[key]=val;}
 }
 return d;
}
static void MangoSave(NSString *bid,NSString *key,NSNumber *value){
 if(!bid.length||!key.length||!value)return;
 NSMutableDictionary *all=[MangoStoredApps() mutableCopy];
 NSMutableDictionary *d=[MangoSettings(bid) mutableCopy];d[key]=value;all[bid]=d;MangoWrite(@"Apps",all);
}

@interface MangoScrollPrefsController : PSViewController <UITableViewDataSource,UITableViewDelegate,UISearchBarDelegate>
@property(nonatomic,strong) UITableView *mangoTable;
@property(nonatomic,strong) NSArray<NSDictionary *> *mangoApps;
@property(nonatomic,strong) NSArray<NSDictionary *> *mangoResults;
@property(nonatomic,copy) NSString *mangoBid;
@property(nonatomic,copy) NSString *mangoName;
@property(nonatomic,copy) NSString *mangoQuery;
@property(nonatomic,strong) UISearchBar *mangoSearch;
@property(nonatomic,strong) NSCache *mangoIcons;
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
 [super viewDidLoad];self.title=@"芒果自动滚动";self.mangoQuery=@"";
 self.mangoIcons=[NSCache new];self.mangoIcons.countLimit=80;
 [self mangoLoadApps];[self mangoApplyFilter];[self mangoRefreshHeader];[self.mangoTable reloadData];
}
- (void)mangoLoadApps{
 NSMutableDictionary *byID=[NSMutableDictionary dictionary];
 @try{
  Class cls=NSClassFromString(@"LSApplicationWorkspace");SEL ds=NSSelectorFromString(@"defaultWorkspace"),as=NSSelectorFromString(@"allApplications");
  id ws=[cls respondsToSelector:ds]?((id(*)(id,SEL))objc_msgSend)(cls,ds):nil;
  id list=[ws respondsToSelector:as]?((id(*)(id,SEL))objc_msgSend)(ws,as):nil;
  if([list isKindOfClass:NSArray.class])for(id app in list){
   SEL bs=NSSelectorFromString(@"applicationIdentifier"),ns=NSSelectorFromString(@"localizedName");
   id b=[app respondsToSelector:bs]?((id(*)(id,SEL))objc_msgSend)(app,bs):nil;
   id n=[app respondsToSelector:ns]?((id(*)(id,SEL))objc_msgSend)(app,ns):nil;
   if(![b isKindOfClass:NSString.class]||![n isKindOfClass:NSString.class]||![b length])continue;
   NSString *name=[n stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
   if(!name.length||[b isEqual:@"com.apple.Preferences"]||[b isEqual:@"com.apple.springboard"])continue;
   SEL type=NSSelectorFromString(@"applicationType");
   id kind=[app respondsToSelector:type]?((id(*)(id,SEL))objc_msgSend)(app,type):nil;
   SEL hidden=NSSelectorFromString(@"isHidden");
   if([app respondsToSelector:hidden]&&((BOOL(*)(id,SEL))objc_msgSend)(app,hidden))continue;
   NSString *identifier=b;
   if([kind isKindOfClass:NSString.class]&&![kind isEqual:@"User"]&&![identifier hasPrefix:@"com.apple."])continue;
   byID[b]=@{@"id":b,@"name":name};
  }
 }@catch(NSException *e){NSLog(@"MangoScroll app enumeration: %@",e.name);}
 for(NSDictionary *entry in @[@{@"id":@"com.ss.iphone.ugc.Aweme",@"name":@"抖音"},@{@"id":@"com.xingin.discover",@"name":@"小红书"},@{@"id":@"com.apple.mobilesafari",@"name":@"Safari"}]){
  if(!byID[entry[@"id"]])byID[entry[@"id"]]=entry;
 }
 for(id bid in MangoStoredApps())if([bid isKindOfClass:NSString.class]&&[bid length]&&!byID[bid])byID[bid]=@{@"id":bid,@"name":bid};
 self.mangoApps=[[byID allValues] sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"name" ascending:YES selector:@selector(localizedStandardCompare:)]]];
}
- (void)mangoApplyFilter{
 NSString *q=self.mangoQuery?:@"";
 if(!q.length){self.mangoResults=self.mangoApps?:@[];return;}
 NSMutableArray *a=[NSMutableArray array];
 for(NSDictionary *entry in self.mangoApps)if([entry[@"name"] localizedCaseInsensitiveContainsString:q]||[entry[@"id"] localizedCaseInsensitiveContainsString:q])[a addObject:entry];
 self.mangoResults=a;
}
- (void)mangoRefreshHeader{
 CGFloat width=MAX(320,self.view.bounds.size.width?:UIScreen.mainScreen.bounds.size.width);
 BOOL detail=self.mangoBid.length>0;
 UIView *header=[[UIView alloc]initWithFrame:CGRectMake(0,0,width,detail?108:176)];
 UIView *card=[[UIView alloc]initWithFrame:CGRectMake(16,8,width-32,96)];card.autoresizingMask=UIViewAutoresizingFlexibleWidth;
 card.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;card.layer.cornerRadius=18;[header addSubview:card];
 UIImageView *symbol=[[UIImageView alloc]initWithFrame:CGRectMake(14,22,50,50)];
 symbol.image=[UIImage systemImageNamed:detail?@"slider.horizontal.3":@"arrow.up.arrow.down.circle.fill"];
 symbol.tintColor=MangoAccent();symbol.contentMode=UIViewContentModeScaleAspectFit;[card addSubview:symbol];
 UILabel *title=[[UILabel alloc]initWithFrame:CGRectMake(76,18,card.bounds.size.width-90,30)];
 title.autoresizingMask=UIViewAutoresizingFlexibleWidth;title.font=[UIFont systemFontOfSize:21 weight:UIFontWeightBold];title.textColor=UIColor.labelColor;title.text=detail?self.mangoName:@"芒果自动滚动";title.adjustsFontSizeToFitWidth=YES;[card addSubview:title];
 UILabel *sub=[[UILabel alloc]initWithFrame:CGRectMake(76,48,card.bounds.size.width-90,34)];
 sub.autoresizingMask=UIViewAutoresizingFlexibleWidth;sub.font=[UIFont systemFontOfSize:13 weight:UIFontWeightMedium];sub.textColor=UIColor.secondaryLabelColor;sub.numberOfLines=2;sub.text=detail?@"独立应用设置 · 轻滑后生效":@"Beta4.2  ·  智能滚动与自动翻页";[card addSubview:sub];
 if(!detail){
  UISearchBar *search=[[UISearchBar alloc]initWithFrame:CGRectMake(8,114,width-16,50)];search.autoresizingMask=UIViewAutoresizingFlexibleWidth;
  search.searchBarStyle=UISearchBarStyleMinimal;search.placeholder=@"搜索应用名称或 Bundle ID";search.delegate=self;search.text=self.mangoQuery;[header addSubview:search];self.mangoSearch=search;
 }else self.mangoSearch=nil;
 self.mangoTable.tableHeaderView=header;
}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text{
 self.mangoQuery=text?:@"";[self mangoApplyFilter];[self.mangoTable reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar{[searchBar resignFirstResponder];}
- (UIImage *)mangoIcon:(NSString *)bid{
 UIImage *icon=[self.mangoIcons objectForKey:bid];if(icon)return icon;
 @try{SEL selector=NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
  if([UIImage respondsToSelector:selector]){id result=((id(*)(id,SEL,id,NSInteger,CGFloat))objc_msgSend)(UIImage.class,selector,bid,2,UIScreen.mainScreen.scale);if([result isKindOfClass:UIImage.class])icon=result;}
 }@catch(NSException *e){NSLog(@"MangoScroll icon: %@",e.name);}
 if(!icon)icon=[UIImage systemImageNamed:@"app.fill"];
 if(icon)[self.mangoIcons setObject:icon forKey:bid];return icon;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table{return self.mangoBid.length?2:3;}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section{
 if(self.mangoBid.length)return section==0?1:5;
 return section<2?1:self.mangoResults.count;
}
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section{
 if(self.mangoBid.length)return section==1?@"滚动参数":nil;
 return section==0?@"全局控制":section==1?@"应用管理":[NSString stringWithFormat:@"应用列表 · %lu",(unsigned long)self.mangoResults.count];
}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section{
 if(self.mangoBid.length&&section==1)return @"轻滑启动，触摸停止。智能视频识别仅支持可识别的播放器；未识别时按设定间隔翻页。";
 if(!self.mangoBid.length&&section==0)return @"关闭总开关后，不再启动自动滚动。";
 return nil;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)p{
 UITableViewCell *c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
 c.textLabel.font=[UIFont systemFontOfSize:16 weight:UIFontWeightMedium];c.detailTextLabel.font=[UIFont systemFontOfSize:12];c.detailTextLabel.textColor=UIColor.secondaryLabelColor;
 c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;c.imageView.tintColor=MangoAccent();
 if(!self.mangoBid.length){
  if(p.section==0){c.textLabel.text=@"启用自动滚动";c.detailTextLabel.text=@"全局开关";c.imageView.image=[UIImage systemImageNamed:@"power"];UISwitch *sw=[UISwitch new];id enabled=MangoRead(@"Enabled");sw.on=[enabled isKindOfClass:NSNumber.class]?[enabled boolValue]:YES;[sw addTarget:self action:@selector(mangoToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
  else if(p.section==1){c.textLabel.text=@"手动添加应用";c.detailTextLabel.text=@"输入 Bundle ID";c.imageView.image=[UIImage systemImageNamed:@"plus.circle.fill"];}
  else if(p.row<(NSInteger)self.mangoResults.count){
   NSDictionary *app=self.mangoResults[p.row];NSString *bid=app[@"id"];c.textLabel.text=app[@"name"];c.detailTextLabel.text=bid;
   UIImage *icon=[self mangoIcon:bid];if(icon){UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(36,36)];c.imageView.image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,36,36) cornerRadius:8] addClip];[icon drawInRect:CGRectMake(0,0,36,36)];}];}
  }
  return c;
 }
 if(p.section==0){c.textLabel.text=@"返回应用列表";c.imageView.image=[UIImage systemImageNamed:@"chevron.backward.circle.fill"];c.accessoryType=UITableViewCellAccessoryNone;return c;}
 NSDictionary *d=MangoSettings(self.mangoBid);NSArray *titles=@[@"启用当前应用",@"滚动模式",@"滚动速度",@"翻页间隔",@"手势灵敏度"];
 NSArray *symbols=@[@"power",@"rectangle.stack",@"speedometer",@"timer",@"hand.draw"];
 c.textLabel.text=titles[p.row];c.imageView.image=[UIImage systemImageNamed:symbols[p.row]];
 if(p.row==0){UISwitch *sw=[UISwitch new];sw.on=[d[@"enabled"] boolValue];[sw addTarget:self action:@selector(mangoToggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;c.selectionStyle=UITableViewCellSelectionStyleNone;}
 else if(p.row==1)c.detailTextLabel.text=@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"智能视频识别"][MAX(0,MIN(4,[d[@"mode"] integerValue]))];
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
 self.mangoBid=nil;self.mangoName=nil;self.title=@"芒果自动滚动";
 [self mangoLoadApps];[self mangoApplyFilter];[self mangoRefreshHeader];[self.mangoTable reloadData];[self.mangoTable setContentOffset:CGPointMake(0,-self.mangoTable.adjustedContentInset.top) animated:NO];
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)p{
 [table deselectRowAtIndexPath:p animated:YES];
 if(!self.mangoBid.length){
  if(p.section==0)return;
  if(p.section==2){if(p.row<(NSInteger)self.mangoResults.count){NSDictionary *app=self.mangoResults[p.row];[self mangoOpen:app[@"id"] name:app[@"name"]];}return;}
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
  NSArray *names=@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"智能视频识别"];
  for(NSInteger j=0;j<5;j++)[a addAction:[UIAlertAction actionWithTitle:names[j] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){MangoSave(bid,@"mode",@(j));[weakSelf.mangoTable reloadData];}]];
  [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];return;
 }
 NSString *key=@[@"speed",@"interval",@"sensitivity"][p.row-2];double lo=p.row==2?10:p.row==3?2:.5,hi=p.row==2?400:p.row==3?4000:2;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@[@"滚动速度",@"翻页间隔",@"手势灵敏度"][p.row-2] message:[NSString stringWithFormat:@"允许范围：%g – %g",lo,hi] preferredStyle:UIAlertControllerStyleAlert];
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeDecimalPad;f.text=[MangoSettings(bid)[key] description];}];
 __weak UIAlertController *weak=a;
 [a addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){NSString *input=weak.textFields.firstObject.text?:@"";NSScanner *scanner=[NSScanner scannerWithString:input];double v=0;if(![scanner scanDouble:&v]||!scanner.isAtEnd||!isfinite(v))return;MangoSave(bid,key,@(MAX(lo,MIN(hi,v))));[weakSelf.mangoTable reloadData];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
@end

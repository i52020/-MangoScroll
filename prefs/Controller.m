#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <Preferences/PSViewController.h>
#import <math.h>
static NSString *const Domain=@"com.mango.scroll.settings";
static id get(NSString *key){return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,(__bridge CFStringRef)Domain));}
static void put(NSString *key,id value){CFPreferencesSetAppValue((__bridge CFStringRef)key,(__bridge CFPropertyListRef)value,(__bridge CFStringRef)Domain);CFPreferencesAppSynchronize((__bridge CFStringRef)Domain);}
@interface MangoScrollPrefsController : PSViewController <UITableViewDelegate, UITableViewDataSource>
@property(nonatomic,strong) NSArray<NSDictionary *> *apps;
@property(nonatomic,copy) NSString *bid;
@end
@implementation MangoScrollPrefsController
- (void)loadView {
 UITableView *table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
 table.delegate=self; table.dataSource=self;
 self.view=table;
}
- (void)viewDidLoad{
 [super viewDidLoad]; self.title=self.bid?self.bid:@"芒果自动滚动 Beta4.1";
 self.view.tintColor=[UIColor colorWithRed:.78 green:.32 blue:.65 alpha:1];
 if(!self.bid){
 NSMutableArray *a=[NSMutableArray array];
 @try {
 Class cls=NSClassFromString(@"LSApplicationWorkspace");
 SEL ds=NSSelectorFromString(@"defaultWorkspace"), as=NSSelectorFromString(@"allApplications");
 id w=[cls respondsToSelector:ds]?((id(*)(id,SEL))objc_msgSend)(cls,ds):nil;
 NSArray *list=[w respondsToSelector:as]?((id(*)(id,SEL))objc_msgSend)(w,as):nil;
 if([list isKindOfClass:NSArray.class]) for(id app in list){SEL bs=NSSelectorFromString(@"applicationIdentifier"),ns=NSSelectorFromString(@"localizedName");
 NSString *b=[app respondsToSelector:bs]?((id(*)(id,SEL))objc_msgSend)(app,bs):nil;
 NSString *n=[app respondsToSelector:ns]?((id(*)(id,SEL))objc_msgSend)(app,ns):nil;
 if([b isKindOfClass:NSString.class] && b.length)[a addObject:@{@"id":b,@"name":[n isKindOfClass:NSString.class] && n.length?n:b}];}
 } @catch(NSException *exception) { NSLog(@"MangoScroll: app list unavailable: %@",exception.name); }
 // Preserve access to common apps even when LaunchServices enumeration is unavailable.
 for(NSDictionary *entry in @[@{@"id":@"com.ss.iphone.ugc.Aweme",@"name":@"抖音"},@{@"id":@"com.xingin.discover",@"name":@"小红书"},@{@"id":@"com.apple.mobilesafari",@"name":@"Safari"}]){
  BOOL exists=NO; for(NSDictionary *app in a) if([app[@"id"] isEqual:entry[@"id"]]){exists=YES;break;}
  if(!exists)[a addObject:entry];
 }
 self.apps=[a sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"name" ascending:YES selector:@selector(localizedStandardCompare:)]]];
 }
}
- (NSDictionary *)settings{
 BOOL video=[@[@"com.ss.iphone.ugc.Aweme",@"com.xingin.discover",@"com.zhiliaoapp.musically",@"com.jiangjia.gif"] containsObject:self.bid?:@""];
 NSMutableDictionary *d=[@{@"enabled":@YES,@"mode":@(video?1:0),@"speed":@65,@"interval":@10,@"sensitivity":@1} mutableCopy];
 NSDictionary *all=get(@"Apps");if([all isKindOfClass:NSDictionary.class] && [all[self.bid] isKindOfClass:NSDictionary.class])[d addEntriesFromDictionary:all[self.bid]];return d;
}
- (void)setValue:(id)value key:(NSString *)key{
 if(!self.bid.length)return;
 id stored=get(@"Apps");
 NSMutableDictionary *all=[stored isKindOfClass:NSDictionary.class]?[stored mutableCopy]:[NSMutableDictionary dictionary];
 NSMutableDictionary *d=[[self settings] mutableCopy];d[key]=value;all[self.bid]=d;put(@"Apps",all);
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t{return self.bid?1:2;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s{return self.bid?5:(s==0?1:self.apps.count+1);}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p{
 UITableViewCell *c=[[UITableViewCell alloc]initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
 if(!self.bid){if(p.section==0){c.textLabel.text=@"总开关";UISwitch *sw=[UISwitch new];sw.on=get(@"Enabled")?[get(@"Enabled") boolValue]:YES;[sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;}else{c.textLabel.text=p.row==0?@"手动添加应用标识":self.apps[(NSUInteger)p.row-1][@"name"];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}return c;}
 NSDictionary *d=[self settings]; NSArray *titles=@[@"启用",@"滚动模式",@"速度 (pt/s)",@"翻页间隔 (秒)",@"灵敏度"];
 c.textLabel.text=titles[p.row];if(p.row==0){UISwitch *sw=[UISwitch new];sw.on=[d[@"enabled"] boolValue];[sw addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=sw;}else if(p.row==1){NSInteger m=[d[@"mode"] integerValue];c.detailTextLabel.text=@[@"连续",@"定时翻页",@"智能",@"原生",@"智能视频"][MAX(0,MIN(4,m))];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}else{c.detailTextLabel.text=[d[@[@"speed",@"interval",@"sensitivity"][p.row-2]] description];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}return c;
}
- (void)toggle:(UISwitch *)sw{if(self.bid)[self setValue:@(sw.on) key:@"enabled"];else put(@"Enabled",@(sw.on));}
- (void)open:(NSString *)bid{if(!bid.length)return;MangoScrollPrefsController *c=[[MangoScrollPrefsController alloc] initForContentSize:self.view.bounds.size]; c.bid=bid; c.rootController=self.rootController; c.parentController=self; [self pushController:c animate:YES];}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p{
 [t deselectRowAtIndexPath:p animated:YES];if(!self.bid){if(p.section==0)return;if(p.row>0){if((NSUInteger)p.row>self.apps.count)return;[self open:self.apps[(NSUInteger)p.row-1][@"id"]];return;}
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"应用 Bundle ID" message:nil preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.autocapitalizationType=UITextAutocapitalizationTypeNone;}];[a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"打开" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self open:a.textFields.firstObject.text];}]];[self presentViewController:a animated:YES completion:nil];return;}
 if(p.row==0)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"修改设置" message:nil preferredStyle:UIAlertControllerStyleAlert];
 if(p.row==1){NSArray *names=@[@"连续滚动",@"定时翻页",@"智能滚动",@"原生模式",@"智能视频识别"];for(NSInteger j=0;j<5;j++)[a addAction:[UIAlertAction actionWithTitle:names[j] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[self setValue:@(j) key:@"mode"];[t reloadData];}]];}
 else{NSString *key=@[@"speed",@"interval",@"sensitivity"][p.row-2];double lo=p.row==2?10:p.row==3?2:.5,hi=p.row==2?400:p.row==3?4000:2;[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeDecimalPad;f.text=[[self settings][key] description];}];[a addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){double v=a.textFields.firstObject.text.doubleValue;if(!isfinite(v))return;[self setValue:@(MAX(lo,MIN(hi,v))) key:key];[t reloadData];}]];}
 [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
@end

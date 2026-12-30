#import <Vision/Vision.h>
// Local-only memo attachments and non-interactive reminder presentation.
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import "MangoMemoPhotos.generated.h"

static void MangoReadableLabel(UILabel *l){
 if(!l)return;l.textColor=[UIColor colorWithRed:.22 green:.09 blue:.19 alpha:1];l.backgroundColor=[UIColor colorWithWhite:1 alpha:l.font.pointSize>=15?.10:.13];l.layer.cornerRadius=7;l.clipsToBounds=NO;l.font=[UIFont systemFontOfSize:l.font.pointSize weight:UIFontWeightSemibold];l.layer.shadowColor=UIColor.whiteColor.CGColor;l.layer.shadowOffset=CGSizeZero;l.layer.shadowRadius=1.5;l.layer.shadowOpacity=.58;
}

static void MangoReadableImage(UILabel *l,UIImage *image){
 if(!l||!image.CGImage)return;unsigned char rgba[4]={0};CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();CGContextRef ctx=CGBitmapContextCreate(rgba,1,1,8,4,cs,kCGImageAlphaPremultipliedLast);CGColorSpaceRelease(cs);if(!ctx)return;CGContextDrawImage(ctx,CGRectMake(0,0,1,1),image.CGImage);CGContextRelease(ctx);
 double luminance=(.2126*rgba[0]+.7152*rgba[1]+.0722*rgba[2])/255.;BOOL dark=luminance<.40;l.textColor=dark?[UIColor colorWithWhite:.99 alpha:1]:[UIColor colorWithRed:.22 green:.09 blue:.19 alpha:1];l.backgroundColor=[UIColor colorWithWhite:dark?0:1 alpha:l.font.pointSize>=15?.10:.13];l.layer.shadowColor=(dark?UIColor.blackColor:UIColor.whiteColor).CGColor;l.layer.shadowOpacity=.65;
}
static const NSUInteger MangoMemoPhotoCount=43;
static NSArray<NSString *> *MangoMemoPhotoNames(void){return @[@"粉色晚霞",@"海边日落",@"樱花",@"雪山",@"花海",@"星空",@"森林",@"山间云海",@"山湖暮色",@"冰川晚霞",@"梦湖倒影",@"爱德华山日落",@"杰克逊山暮色",@"静谧隐湖",@"森林湖泊",@"山间白花",@"群峰落日",@"极光湖畔",@"樱花少女",@"海边舞影",@"花冠女孩",@"窗边时光",@"星灯少女",@"和服花语",@"花间微笑",@"荷花清影",@"花环时光",@"金色晨光",@"山湖清镜",@"冰川碧湖",@"春日暮光",@"冬日山影",@"优胜美地",@"威尔伯山湖",@"双药湖",@"幽静石英湖",@"雪崩湖",@"优胜美地瀑布",@"乡舍夕阳",@"花间小院",@"田野暮光",@"山村晨雾",@"春日牧野"];}
static NSInteger MangoMemoPhotoCategory(NSUInteger i){static const NSInteger categories[]={2,0,0,0,0,2,0,2,0,2,0,2,0,0,0,0,2,2,1,1,1,1,1,1,1,1,1,1,0,0,2,2,0,0,0,0,0,0,3,3,3,3,3};return i<sizeof(categories)/sizeof(categories[0])?categories[i]:-1;}
static __weak UIView *mangoReminderBanner;
static NSMutableArray<NSString *> *mangoMemoTestQueue;
static BOOL mangoMemoPreviewOpen=NO,mangoMemoSettingsOpen=NO,mangoMemoFileShareOpen=NO;
static CFTimeInterval mangoMemoNextCheck=0;
// Dedicated, non-key preview host. Only outrank Mango's own content,
// never the system status bar, keyboard, alerts or unrelated high-level windows.
@interface MangoMemoPreviewWindow : UIWindow
@end
@implementation MangoMemoPreviewWindow
- (BOOL)canBecomeKeyWindow{return NO;}
@end
static MangoMemoPreviewWindow *mangoMemoPreviewWindow;
static __weak UIWindow *mangoMemoPreviewSource;
static __weak UIViewController *mangoMemoPreviewModal;
static void MangoMemoPreviewCountdown(void);
static void MangoMemoEndPreview(void){
 if(!mangoMemoPreviewWindow&&!mangoMemoPreviewOpen&&!mangoMemoFileShareOpen&&!mangoMemoPreviewModal)return;
 MangoMemoPreviewWindow *host=mangoMemoPreviewWindow;mangoMemoPreviewWindow=nil;
 mangoMemoPreviewOpen=NO;mangoMemoFileShareOpen=NO;
 UIViewController *modal=mangoMemoPreviewModal;mangoMemoPreviewModal=nil;if(modal.presentingViewController&&!modal.isBeingDismissed)[modal dismissViewControllerAnimated:YES completion:nil];
 host.hidden=YES;host.rootViewController=nil;mangoMemoPreviewSource=nil;
 MangoMemoPreviewCountdown();
 MangoDiagEvent(@"备忘录预览",@"预览关闭 · 恢复原卡片及剩余倒计时");
}
static BOOL MangoMemoHostPreview(UIWindow *source,UIViewController *root,BOOL file){
 if(!source.windowScene||!root||mangoMemoPreviewWindow||mangoMemoPreviewOpen||mangoMemoFileShareOpen)return NO;
 if(mangoDisplayLink)stop();
 MangoMemoPreviewWindow *host=[[MangoMemoPreviewWindow alloc]initWithWindowScene:source.windowScene];
 CGFloat level=MAX(source.windowLevel,UIWindowLevelNormal);
 for(UIWindow *w in source.windowScene.windows)if([NSStringFromClass(w.class) isEqualToString:@"MangoOverlayWindow"]&&!w.hidden)level=MAX(level,w.windowLevel);
 host.windowLevel=MIN(UIWindowLevelAlert-1,level+1);
 host.frame=source.windowScene.coordinateSpace.bounds;
 host.backgroundColor=UIColor.clearColor;host.rootViewController=root;
 mangoMemoPreviewWindow=host;mangoMemoPreviewSource=source;
 mangoMemoPreviewOpen=!file;mangoMemoFileShareOpen=file;
 MangoMemoPreviewCountdown();MangoUIWindowSync(host);host.hidden=NO;
 MangoDiagEvent(@"备忘录预览",[NSString stringWithFormat:@"独立预览 · %@ · 来源 %@",MangoDiagWindow(host),MangoDiagWindow(source)]);
 return YES;
}
static BOOL MangoMemoPreviewWindowIsOwned(UIWindow *w){return w&&w==mangoMemoPreviewWindow;}
static NSString *MangoMemoRoot(void){
 NSString *p=[MangoMemoStorageRoot() stringByAppendingPathComponent:@"Memos"];
 return p;
}
static NSArray *MangoMemoItems(void){
 id a=[[MangoCareStore shared] objectForKey:@"MangoMemoItems"];
 if(![a isKindOfClass:NSArray.class])return @[];
 NSMutableArray *out=[NSMutableArray array];
 for(id item in a)if([item isKindOfClass:NSDictionary.class]&&[item[@"id"] isKindOfClass:NSString.class]&&out.count<150)[out addObject:item];
 return out;
}
static NSArray *MangoMemoAttachments(NSDictionary *m){id a=m[@"attachments"];return [a isKindOfClass:NSArray.class]?a:@[];}
static NSURL *MangoMemoURL(NSDictionary *a){
 NSString *ident=a[@"id"],*name=a[@"name"];
 if(![ident isKindOfClass:NSString.class]||![[NSUUID alloc]initWithUUIDString:ident]||![name isKindOfClass:NSString.class]||!name.length||![name isEqualToString:name.lastPathComponent]||[name isEqualToString:@"."]||[name isEqualToString:@".."])return nil;
 return [NSURL fileURLWithPath:[[MangoMemoRoot() stringByAppendingPathComponent:ident] stringByAppendingPathComponent:name]];
}
static void MangoMemoRemoveAttachment(NSDictionary *a){
 NSURL *u=MangoMemoURL(a);if(u)[NSFileManager.defaultManager removeItemAtURL:[u URLByDeletingLastPathComponent] error:nil];
}
static NSDictionary *MangoMemoImport(NSURL *url,NSString *suggested,NSError **err){
 if(!url.isFileURL)return nil;
 BOOL scoped=[url startAccessingSecurityScopedResource];
 NSFileManager *fm=NSFileManager.defaultManager;
 NSNumber *regular=nil;[url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:err];
 if(!regular.boolValue){if(scoped)[url stopAccessingSecurityScopedResource];return nil;}
 NSString *name=(suggested.length?suggested:url.lastPathComponent).lastPathComponent;
 if(!name.length||[name isEqualToString:@"."]||[name isEqualToString:@".."])name=@"附件";
 if(!name.pathExtension.length&&url.pathExtension.length)name=[name stringByAppendingPathExtension:url.pathExtension];
 NSString *ident=NSUUID.UUID.UUIDString,*dir=[MangoMemoRoot() stringByAppendingPathComponent:ident],*dest=[dir stringByAppendingPathComponent:name];
 BOOL ok=[fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:err]&&[fm copyItemAtURL:url toURL:[NSURL fileURLWithPath:dest] error:err];
 if(scoped)[url stopAccessingSecurityScopedResource];
 if(!ok){[fm removeItemAtPath:dir error:nil];return nil;}
 NSDictionary *attrs=[fm attributesOfItemAtPath:dest error:nil];
 return @{@"id":ident,@"name":name,@"size":attrs[NSFileSize]?:@0};
}
static BOOL MangoMemoIsVideo(NSDictionary *a){
 if(![a isKindOfClass:NSDictionary.class])return NO;
 UTType *type=[UTType typeWithFilenameExtension:[a[@"name"] pathExtension]];
 return [a[@"video"] boolValue]||[type conformsToType:UTTypeMovie];
}
// Store sound choice by imported attachment UUID, separately from card layout.
static NSString *MangoVideoSoundKey(NSDictionary *a){NSString *ident=a[@"id"];return [ident isKindOfClass:NSString.class]&&[[NSUUID alloc]initWithUUIDString:ident]?[@"MangoVideoSound." stringByAppendingString:ident]:nil;}
static BOOL MangoVideoSound(NSDictionary *a){NSString *key=MangoVideoSoundKey(a);return key&&[[MangoCareStore shared] boolForKey:key];}
static void MangoSetVideoSound(NSDictionary *a,BOOL on){NSString *key=MangoVideoSoundKey(a);if(key)[[MangoCareStore shared] setBool:on forKey:key];}
// Owned media only. No hooks or audio-session mutations.
@interface MangoLocalVideoView : UIView
@property(nonatomic,strong) AVQueuePlayer *player;
@property(nonatomic,strong) AVPlayerLooper *looper;
@property(nonatomic,strong) NSURL *url;
@property(nonatomic) BOOL active;
@property(nonatomic) BOOL fitVideo;
@property(nonatomic,copy) NSDictionary *media;
- (void)stopVideo;
@end
static __weak MangoLocalVideoView *mangoLocalVideo;
static __weak MangoLocalVideoView *mangoLocalVideoBeforePreview;
@implementation MangoLocalVideoView
+ (Class)layerClass{return AVPlayerLayer.class;}
- (void)didMoveToWindow{
 [super didMoveToWindow];
 if(!self.window){[self stopVideo];return;}
 if(self.active||!self.url)return;
 if(mangoMemoPreviewOpen||mangoMemoFileShareOpen||(mangoLocalVideo&&mangoLocalVideo!=self))return;
 mangoLocalVideo=self;self.active=YES;
 if(self.player){self.player.muted=!MangoVideoSound(self.media);((AVPlayerLayer *)self.layer).player=self.player;[self.player play];MangoDiagEvent(@"本地媒体",@"视频背景恢复原播放会话");return;}
 self.player=[AVQueuePlayer queuePlayerWithItems:@[]];self.player.muted=!MangoVideoSound(self.media);self.player.volume=1;
 self.looper=[AVPlayerLooper playerLooperWithPlayer:self.player templateItem:[AVPlayerItem playerItemWithURL:self.url]];
 ((AVPlayerLayer *)self.layer).player=self.player;((AVPlayerLayer *)self.layer).videoGravity=self.fitVideo?AVLayerVideoGravityResizeAspect:AVLayerVideoGravityResizeAspectFill;
 [self.player play];MangoDiagEvent(@"本地媒体",@"视频背景开始");
}
- (void)stopVideo{
 if(!self.active)return;self.active=NO;[self.player pause];if(mangoLocalVideo==self)mangoLocalVideo=nil;MangoDiagEvent(@"本地媒体",@"视频背景暂停 · 保留播放会话");
}
- (void)dealloc{[self.player pause];[self.looper disableLooping];}
@end
static void MangoPrimaryVideo(UIView *card){
 if(mangoMemoPreviewOpen||mangoMemoFileShareOpen)return;MangoLocalVideoView *prior=mangoLocalVideo;
 if(prior&&(!card||![prior isDescendantOfView:card]))[prior stopVideo];if(!card||card.hidden)return;
 NSMutableArray *q=[NSMutableArray arrayWithObject:card];NSUInteger scanned=0;while(q.count&&scanned++<220){UIView *v=q.lastObject;[q removeLastObject];if([v isKindOfClass:MangoLocalVideoView.class]){MangoLocalVideoView *media=(MangoLocalVideoView *)v;if(!media.active&&media.window)[media didMoveToWindow];break;}[q addObjectsFromArray:v.subviews];}
}
static void MangoMemoVideoIn(UIView *host,NSDictionary *a){
 if(!MangoMemoIsVideo(a)||!host)return;NSURL *u=MangoMemoURL(a);if(!u||![NSFileManager.defaultManager fileExistsAtPath:u.path])return;
 MangoLocalVideoView *v=[[MangoLocalVideoView alloc]initWithFrame:host.bounds];v.url=u;v.media=a;v.fitVideo=host.layer.cornerRadius>0;v.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;v.userInteractionEnabled=NO;[host addSubview:v];
}
@interface MangoLocalVideoPreview : MangoUIHostController
@property(nonatomic,strong) AVPlayer *player;
@property(nonatomic,strong) UIView *screen;
@property(nonatomic,strong) AVPlayerLayer *videoLayer;
@property(nonatomic,strong) UISlider *slider;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic,strong) UIButton *playButton;
@property(nonatomic,strong) UIButton *closeButton;
@property(nonatomic,strong) UIButton *soundButton;
@property(nonatomic,strong) UILabel *timeLabel;
@property(nonatomic,copy) NSDictionary *media;
@property(nonatomic) BOOL failureReported;
@end
@implementation MangoLocalVideoPreview
- (void)viewDidLoad{
 [super viewDidLoad];self.view.backgroundColor=[UIColor colorWithRed:1 green:.94 blue:.97 alpha:1];self.screen=[UIView new];self.screen.backgroundColor=[UIColor colorWithRed:.12 green:.06 blue:.11 alpha:1];self.screen.layer.cornerRadius=24;self.screen.layer.cornerCurve=kCACornerCurveContinuous;self.screen.clipsToBounds=YES;self.screen.layer.borderWidth=1;self.screen.layer.borderColor=UIColor.whiteColor.CGColor;[self.view addSubview:self.screen];self.videoLayer=[AVPlayerLayer playerLayerWithPlayer:self.player];self.videoLayer.videoGravity=AVLayerVideoGravityResizeAspect;[self.screen.layer addSublayer:self.videoLayer];
 self.slider=[UISlider new];self.slider.tintColor=[UIColor colorWithRed:.85 green:.36 blue:.55 alpha:1];[self.slider addTarget:self action:@selector(seek:) forControlEvents:UIControlEventValueChanged];[self.view addSubview:self.slider];
 self.playButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.playButton setTitle:@"播放 / 暂停" forState:UIControlStateNormal];[self.playButton addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.playButton];
 self.closeButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.closeButton setTitle:@"关闭" forState:UIControlStateNormal];[self.closeButton addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:self.closeButton];
 self.soundButton=[UIButton buttonWithType:UIButtonTypeSystem];[self.soundButton addTarget:self action:@selector(toggleSound) forControlEvents:UIControlEventTouchUpInside];self.soundButton.accessibilityLabel=@"视频声音";[self.view addSubview:self.soundButton];for(UIButton *b in @[self.playButton,self.closeButton,self.soundButton]){b.backgroundColor=[UIColor colorWithRed:1 green:.82 blue:.91 alpha:.95];b.layer.cornerRadius=18;b.layer.borderWidth=.8;b.layer.borderColor=UIColor.whiteColor.CGColor;b.tintColor=[UIColor colorWithRed:.55 green:.16 blue:.35 alpha:1];b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];}self.timeLabel=[UILabel new];self.timeLabel.textAlignment=NSTextAlignmentCenter;self.timeLabel.font=[UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightMedium];self.timeLabel.textColor=self.soundButton.tintColor;[self.view addSubview:self.timeLabel];[self refreshSound];self.timer=[NSTimer scheduledTimerWithTimeInterval:.25 target:self selector:@selector(update) userInfo:nil repeats:YES];[self.player play];MangoDiagEvent(@"本地媒体",@"打开视频预览");
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];CGRect r=MangoUIViewport(self.view,NO);self.screen.frame=CGRectMake(r.origin.x+12,r.origin.y+12,MAX(1,r.size.width-24),MAX(1,r.size.height-128));self.videoLayer.frame=self.screen.bounds;CGFloat bottom=CGRectGetMaxY(self.screen.frame);self.slider.frame=CGRectMake(r.origin.x+20,bottom+4,r.size.width-40,30);self.timeLabel.frame=CGRectMake(r.origin.x+20,bottom+31,r.size.width-40,17);CGFloat y=bottom+52;self.playButton.frame=CGRectMake(r.origin.x+16,y,108,40);self.soundButton.frame=CGRectMake(CGRectGetMidX(r)-22,y,44,40);self.closeButton.frame=CGRectMake(CGRectGetMaxX(r)-86,y,70,40);}
- (void)refreshSound{BOOL on=MangoVideoSound(self.media);self.player.muted=!on;self.player.volume=1;[self.soundButton setImage:[UIImage systemImageNamed:on?@"speaker.wave.2.fill":@"speaker.slash.fill"] forState:UIControlStateNormal];self.soundButton.accessibilityValue=on?@"原声":@"静音";}
- (void)toggleSound{MangoSetVideoSound(self.media,!MangoVideoSound(self.media));[self refreshSound];}
- (void)update{if(self.player.currentItem.status==AVPlayerItemStatusFailed||self.player.status==AVPlayerStatusFailed){if(!self.failureReported){self.failureReported=YES;NSError *e=self.player.currentItem.error?:self.player.error;MangoDiagEvent(@"视频预览",[NSString stringWithFormat:@"播放器失败 domain=%@ code=%ld",e.domain?:@"未知",(long)e.code]);self.timeLabel.text=@"视频播放失败，请关闭后重试";[self.player pause];}return;}double d=CMTimeGetSeconds(self.player.currentItem.duration),t=CMTimeGetSeconds(self.player.currentTime);if(isfinite(d)&&d>0&&isfinite(t)){if(!self.slider.tracking)self.slider.value=MAX(0,MIN(1,t/d));self.timeLabel.text=[NSString stringWithFormat:@"%02ld:%02ld / %02ld:%02ld",(long)t/60,(long)t%60,(long)d/60,(long)d%60];}}
- (void)seek:(UISlider *)s{double d=CMTimeGetSeconds(self.player.currentItem.duration);if(isfinite(d)&&d>0)[self.player seekToTime:CMTimeMakeWithSeconds(d*s.value,600)];}
- (void)toggle{if(self.player.rate>0)[self.player pause];else{if(self.slider.value>=.999)[self.player seekToTime:kCMTimeZero];[self.player play];}}
- (void)close{[self.player pause];[self.timer invalidate];self.timer=nil;self.videoLayer.player=nil;MangoMemoEndPreview();}
- (void)viewDidDisappear:(BOOL)animated{[super viewDidDisappear:animated];if(!self.isBeingDismissed&&self.presentingViewController)return;[self.timer invalidate];self.timer=nil;[self.player pause];self.videoLayer.player=nil;if(mangoMemoPreviewModal==self)MangoMemoEndPreview();MangoDiagEvent(@"视频预览",@"播放器界面释放");}
- (void)dealloc{[self.timer invalidate];[self.player pause];}
@end
static BOOL MangoMemoOpenVideo(UIWindow *w,NSDictionary *a){
 MangoDiagEvent(@"视频预览",@"收到视频预览请求");
 if(!w||mangoMemoPreviewOpen||mangoMemoFileShareOpen||!MangoMemoIsVideo(a)){MangoDiagEvent(@"视频预览",@"拒绝：窗口不可用、已有预览或附件类型不符");return NO;}
 NSURL *u=MangoMemoURL(a);if(!u||![NSFileManager.defaultManager isReadableFileAtPath:u.path]){MangoDiagEvent(@"视频预览",@"失败：本机视频文件不可读取");return NO;}
 @try{
 MangoLocalVideoPreview *p=[MangoLocalVideoPreview new];p.media=a;p.player=[AVPlayer playerWithURL:u];p.player.muted=!MangoVideoSound(a);p.player.volume=1;
 UIViewController *presenter=w.rootViewController;while(presenter.presentedViewController&&!presenter.presentedViewController.isBeingDismissed)presenter=presenter.presentedViewController;
 if([NSStringFromClass(presenter.class) isEqualToString:@"MangoCareMemoPanel"]&&presenter.viewIfLoaded.window&&!presenter.isBeingDismissed&&!presenter.isBeingPresented){
  [presenter.view endEditing:YES];mangoLocalVideoBeforePreview=mangoLocalVideo;[mangoLocalVideo stopVideo];mangoMemoPreviewModal=p;mangoMemoPreviewSource=w;mangoMemoPreviewOpen=YES;MangoMemoPreviewCountdown();p.modalPresentationStyle=UIModalPresentationOverFullScreen;
  [presenter presentViewController:p animated:YES completion:^{MangoDiagEvent(@"视频预览",@"任务详情内预览已显示");}];return YES;
 }
 mangoLocalVideoBeforePreview=mangoLocalVideo;[mangoLocalVideo stopVideo];BOOL ok=MangoMemoHostPreview(w,p,NO);if(!ok){MangoDiagEvent(@"视频预览",@"失败：独立预览窗口未建立");MangoMemoPreviewCountdown();}return ok;
 }@catch(NSException *e){MangoDiagEvent(@"视频预览",[NSString stringWithFormat:@"初始化异常 %@",e.name]);MangoMemoEndPreview();return NO;}
}
static UIImage *MangoMemoThumbnail(NSDictionary *a,NSUInteger maxPixel){
 NSURL *u=MangoMemoURL(a);if(!u||MangoMemoIsVideo(a))return nil;
 CGImageSourceRef s=CGImageSourceCreateWithURL((__bridge CFURLRef)u,(__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceShouldCache:@NO});
 if(!s)return nil;
 CFStringRef sourceType=CGImageSourceGetType(s);
 UTType *type=sourceType?[UTType typeWithIdentifier:(__bridge NSString *)sourceType]:nil;
 if(!type||![type conformsToType:UTTypeImage]){CFRelease(s);return nil;}
 CGImageRef img=CGImageSourceCreateThumbnailAtIndex(s,0,(__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@(maxPixel)});
 UIImage *result=img?[UIImage imageWithCGImage:img]:nil;if(img)CGImageRelease(img);CFRelease(s);return result;
}
static NSString *MangoMemoFileText(NSDictionary *a){
 return [NSString stringWithFormat:@"%@  ·  %@",a[@"name"]?:@"附件",[NSByteCountFormatter stringFromByteCount:[a[@"size"] longLongValue] countStyle:NSByteCountFormatterCountStyleFile]];
}
// Render a local decorative image for non-image attachments. Never decode or
// execute the underlying document, archive, or package to generate the card.
static NSString *MangoMemoFileCaption(NSDictionary *m){
 id raw=m[@"filePreviewText"];return [raw isKindOfClass:NSString.class]?raw:@"";
}
static NSString *MangoMemoFileKind(NSDictionary *a){
 if(MangoMemoIsVideo(a))return @"视频";
 NSString *ext=[a[@"name"] pathExtension].lowercaseString;
 if([@[@"deb",@"ipa",@"tipa",@"pkg",@"apk"] containsObject:ext])return @"安装包";
 if([@[@"zip",@"rar",@"7z",@"tar",@"gz",@"xz",@"bz2"] containsObject:ext])return @"压缩文件";
 if([@[@"pdf",@"txt",@"doc",@"docx",@"xls",@"xlsx",@"ppt",@"pptx",@"rtf",@"md"] containsObject:ext])return @"文档";
 return @"文件附件";
}
static NSString *MangoMemoFileSymbol(NSDictionary *a){
 NSString *kind=MangoMemoFileKind(a);
 if([kind isEqualToString:@"视频"])return @"play.rectangle.fill";
 if([kind isEqualToString:@"安装包"])return @"shippingbox.fill";
 if([kind isEqualToString:@"压缩文件"])return @"archivebox.fill";
 if([kind isEqualToString:@"文档"])return @"doc.text.fill";
 return @"doc.fill";
}
static void MangoMemoDrawCardText(NSString *s,CGRect rect,CGFloat size,UIFontWeight weight,UIColor *color,NSLineBreakMode mode,BOOL verticalCenter){
 if(!s.length||rect.size.width<=0||rect.size.height<=0)return;
 NSMutableParagraphStyle *p=[NSMutableParagraphStyle new];p.alignment=NSTextAlignmentCenter;p.lineBreakMode=mode;
 NSDictionary *attrs=@{NSFontAttributeName:[UIFont systemFontOfSize:size weight:weight],NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:p};
 NSStringDrawingOptions options=NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingUsesFontLeading|NSStringDrawingTruncatesLastVisibleLine;
 if(verticalCenter){CGRect measured=[s boundingRectWithSize:CGSizeMake(rect.size.width,CGFLOAT_MAX) options:options attributes:attrs context:nil];CGFloat height=MIN(rect.size.height,ceil(measured.size.height));rect.origin.y+=MAX(0,(rect.size.height-height)/2);rect.size.height=height;}
 [s drawWithRect:rect options:options attributes:attrs context:nil];
}
static UIImage *MangoMemoFileCard(NSDictionary *a,NSDictionary *m){
 NSString *caption=MangoMemoFileCaption(m),*kind=MangoMemoFileKind(a);
 if(![caption stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)caption=kind;
 NSString *name=[a[@"name"] isKindOfClass:NSString.class]?a[@"name"]:@"附件";
 NSString *ext=name.pathExtension.uppercaseString;if(!ext.length)ext=@"FILE";
 NSString *meta=[NSString stringWithFormat:@"%@  ·  %@",ext,[NSByteCountFormatter stringFromByteCount:[a[@"size"] longLongValue] countStyle:NSByteCountFormatterCountStyleFile]];
 const CGSize size=CGSizeMake(288,174);
 UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.opaque=NO;format.scale=2;
 UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:size format:format];
 return [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){
  CGContextRef c=ctx.CGContext;CGRect bounds=(CGRect){CGPointZero,size};
  UIBezierPath *shape=[UIBezierPath bezierPathWithRoundedRect:CGRectInset(bounds,.5,.5) cornerRadius:18];
  CGContextSaveGState(c);[shape addClip];
  UIColor *top=[UIColor colorWithRed:1 green:.97 blue:.99 alpha:1],*bottom=[UIColor colorWithRed:1 green:.81 blue:.89 alpha:1];
  CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();NSArray *colors=@[(__bridge id)top.CGColor,(__bridge id)bottom.CGColor];CGFloat stops[]={0,1};
  CGGradientRef gradient=CGGradientCreateWithColors(space,(__bridge CFArrayRef)colors,stops);
  CGContextDrawLinearGradient(c,gradient,CGPointMake(16,0),CGPointMake(size.width,size.height),kCGGradientDrawsBeforeStartLocation|kCGGradientDrawsAfterEndLocation);CGGradientRelease(gradient);CGColorSpaceRelease(space);CGContextRestoreGState(c);
  [[UIColor colorWithWhite:1 alpha:.88] setStroke];shape.lineWidth=1;[shape stroke];
  UIColor *ink=[UIColor colorWithRed:.40 green:.17 blue:.30 alpha:1],*accent=[UIColor colorWithRed:.76 green:.29 blue:.48 alpha:1];
  CGRect badge=CGRectMake((size.width-36)/2,9,36,36);[[UIColor colorWithWhite:1 alpha:.70] setFill];[[UIBezierPath bezierPathWithRoundedRect:badge cornerRadius:12] fill];
  UIImage *icon=[[UIImage systemImageNamed:MangoMemoFileSymbol(a) withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightSemibold]] imageWithTintColor:accent renderingMode:UIImageRenderingModeAlwaysOriginal];if(icon)[icon drawInRect:CGRectInset(badge,8,8)];
  MangoMemoDrawCardText(caption,CGRectMake(13,50,size.width-26,72),16,UIFontWeightSemibold,ink,NSLineBreakByTruncatingTail,YES);
  [[UIColor colorWithWhite:1 alpha:.8] setStroke];UIBezierPath *divider=[UIBezierPath bezierPath];[divider moveToPoint:CGPointMake(16,126)];[divider addLineToPoint:CGPointMake(size.width-16,126)];divider.lineWidth=.8;[divider stroke];
  MangoMemoDrawCardText(name,CGRectMake(13,131,size.width-26,17),11,UIFontWeightSemibold,ink,NSLineBreakByTruncatingMiddle,NO);
  MangoMemoDrawCardText(meta,CGRectMake(13,150,size.width-26,16),10,UIFontWeightMedium,accent,NSLineBreakByTruncatingMiddle,NO);
 }];
}
static BOOL MangoMemoOpenFile(UIWindow *w,NSDictionary *a,UIView *anchor){
 if(!w||mangoMemoFileShareOpen||mangoMemoPreviewOpen)return NO;
 NSURL *u=MangoMemoURL(a);if(!u||![NSFileManager.defaultManager fileExistsAtPath:u.path])return NO;
 UIViewController *vc=[UIViewController new];vc.view.backgroundColor=[UIColor colorWithRed:1 green:.94 blue:.97 alpha:1];
 UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];close.translatesAutoresizingMaskIntoConstraints=NO;[close setTitle:@"关闭附件" forState:UIControlStateNormal];[close addAction:[UIAction actionWithHandler:^(UIAction *x){MangoMemoEndPreview();}] forControlEvents:UIControlEventTouchUpInside];[vc.view addSubview:close];[NSLayoutConstraint activateConstraints:@[[close.topAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.topAnchor constant:12],[close.trailingAnchor constraintEqualToAnchor:vc.view.safeAreaLayoutGuide.trailingAnchor constant:-16],[close.heightAnchor constraintEqualToConstant:44]]];
 UIActivityViewController *activity=[[UIActivityViewController alloc]initWithActivityItems:@[u] applicationActivities:nil];
 if(!MangoMemoHostPreview(w,vc,YES))return NO;
 activity.popoverPresentationController.sourceView=vc.view;
 activity.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(vc.view.bounds),CGRectGetMidY(vc.view.bounds),1,1);
 __weak MangoMemoPreviewWindow *expected=mangoMemoPreviewWindow;
 activity.completionWithItemsHandler=^(UIActivityType type,BOOL completed,NSArray *returnedItems,NSError *error){if(expected&&expected==mangoMemoPreviewWindow)MangoMemoEndPreview();};
 dispatch_async(dispatch_get_main_queue(),^{if(mangoMemoPreviewWindow.rootViewController==vc)[vc presentViewController:activity animated:YES completion:nil];});return YES;
}
static UIImage *MangoMemoBuiltinPhoto(NSUInteger idx){
 // Cache decoded runtime images only; never modify the embedded originals.
 static NSCache<NSNumber *,UIImage *> *cache;static dispatch_once_t once;
 dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=10;cache.totalCostLimit=32*1024*1024;});
 NSNumber *key=@(idx);UIImage *cached=[cache objectForKey:key];if(cached)return cached;
 NSString *encoded=MangoMemoPhotoBase64(idx);if(!encoded.length)return nil;
 NSData *data=[[NSData alloc]initWithBase64EncodedString:encoded options:0];if(!data.length)return nil;
 CGImageSourceRef src=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);if(!src)return nil;
 CGImageRef cg=CGImageSourceCreateImageAtIndex(src,0,(__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceShouldCacheImmediately:@YES});
 UIImage *photo=cg?[UIImage imageWithCGImage:cg]:nil;
 if(cg){size_t cost=CGImageGetBytesPerRow(cg)*CGImageGetHeight(cg);if(photo&&cost<=32*1024*1024)[cache setObject:photo forKey:key cost:cost];CGImageRelease(cg);}CFRelease(src);return photo;
}
static BOOL MangoMemoOn(void){id v=[[MangoCareStore shared] objectForKey:@"MangoMemoOn"];return !v||[v boolValue];}
static NSInteger MangoMemoSeconds(void){NSInteger n=[[MangoCareStore shared] integerForKey:@"MangoMemoSeconds"];return n>=1&&n<=60?n:5;}
static NSArray *MangoMemoEnabled(void){NSMutableArray *a=[NSMutableArray array];for(NSDictionary *m in MangoMemoItems())if(![m[@"off"] boolValue])[a addObject:m];return a;}
static UILabel *MangoMemoLabel(NSString *text,CGFloat size,BOOL bold){
 UILabel *l=[UILabel new];l.text=text;l.numberOfLines=0;l.textAlignment=NSTextAlignmentCenter;l.font=[UIFont systemFontOfSize:size weight:bold?UIFontWeightSemibold:UIFontWeightMedium];l.textColor=[UIColor colorWithRed:.40 green:.19 blue:.31 alpha:1];l.lineBreakMode=NSLineBreakByTruncatingTail;return l;
}
static NSTimeInterval MangoMemoGlobalDate(void){return [[MangoCareStore shared] doubleForKey:@"MangoMemoGlobalDate"];}
static NSString *MangoMemoGlobalDateText(void){NSTimeInterval t=MangoMemoGlobalDate();if(t<=0)return @"未设置提醒时间";NSDateFormatter *f=[NSDateFormatter new];f.dateFormat=@"yyyy-MM-dd HH:mm";return [f stringFromDate:[NSDate dateWithTimeIntervalSince1970:t]];}
static void MangoMemoSetSelected(NSString *ident,BOOL on,BOOL all){
 NSMutableArray *items=[MangoMemoItems() mutableCopy];for(NSUInteger i=0;i<items.count;i++){
  NSDictionary *m=items[i];if(!all&&![m[@"id"] isEqual:ident])continue;
  NSMutableDictionary *a=[m mutableCopy];a[@"off"]=@(!on);items[i]=a;
 }
 [[MangoCareStore shared] setObject:items forKey:@"MangoMemoItems"];
}
// Delete exactly the confirmed IDs under the shared memo store lock.
static BOOL MangoMemoDeleteIDs(NSSet<NSString *> *ids,NSString *expectedRoot){
 if(!ids.count||![MangoMemoStorageRoot() isEqualToString:expectedRoot])return NO;
 if(MangoMemoShared())MangoApplyStoreAccess();
 int fd=open([[expectedRoot stringByAppendingPathComponent:@"store.lock"] fileSystemRepresentation],O_CREAT|O_RDWR|O_NOFOLLOW,0600);
 if(fd<0)return NO;if(flock(fd,LOCK_EX|LOCK_NB)!=0){close(fd);return NO;}
 NSString *path=[expectedRoot stringByAppendingPathComponent:@"settings.plist"];
 NSMutableDictionary *data=[[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy];
 NSArray *items=[data[@"MangoMemoItems"] isKindOfClass:NSArray.class]?data[@"MangoMemoItems"]:nil;
 if(!data||!items){flock(fd,LOCK_UN);close(fd);return NO;}
 NSMutableArray *keep=[NSMutableArray array],*removed=[NSMutableArray array];
 NSMutableSet *keepAttachments=[NSMutableSet set];
 for(id raw in items){
  if([raw isKindOfClass:NSDictionary.class]&&[ids containsObject:raw[@"id"]]){[removed addObject:raw];[data removeObjectForKey:[@"MangoMemoDelivered." stringByAppendingString:raw[@"id"]]];[data removeObjectForKey:[@"MangoMemoRandom." stringByAppendingString:raw[@"id"]]];}
  else{[keep addObject:raw];if([raw isKindOfClass:NSDictionary.class])for(NSDictionary *a in MangoMemoAttachments(raw))if([a[@"id"] isKindOfClass:NSString.class])[keepAttachments addObject:a[@"id"]];}
 }
 data[@"MangoMemoItems"]=keep;
 BOOL ok=removed.count>0&&[data writeToFile:path atomically:YES];
 // Keep the lock while removing only attachments no remaining memo references.
 if(ok){for(NSDictionary *memo in removed)for(NSDictionary *a in MangoMemoAttachments(memo))if(![keepAttachments containsObject:a[@"id"]?:@""])MangoMemoRemoveAttachment(a);}
 flock(fd,LOCK_UN);close(fd);if(ok)mangoStoreCacheGeneration++;
 return ok;
}
static BOOL MangoMemoGlobalDue(void){NSTimeInterval t=MangoMemoGlobalDate();return t>0&&t<=NSDate.date.timeIntervalSince1970&&t!=[[MangoCareStore shared] doubleForKey:@"MangoMemoGlobalDelivered"];}
static NSString *MangoMemoDiagnostics(void){
 NSUInteger independent=0,due=0;NSTimeInterval now=NSDate.date.timeIntervalSince1970;
 for(NSDictionary *item in MangoMemoEnabled()){NSTimeInterval t=[item[@"remindAt"] doubleValue];if(t>0){independent++;if(t<=now&&[[MangoCareStore shared] doubleForKey:[@"MangoMemoDelivered." stringByAppendingString:item[@"id"]]]!=t)due++;}}
 return [NSString stringWithFormat:@"\n备忘录：%lu/150 · 勾选 %lu · %@\n统一提醒：%@ · %@\n独立提醒：%lu 条 · 待提醒 %lu 条 · 卡片 %lds",(unsigned long)MangoMemoItems().count,(unsigned long)MangoMemoEnabled().count,MangoMemoOn()?@"开启":@"关闭",MangoMemoGlobalDateText(),MangoMemoGlobalDue()?@"待提醒":@"未到期或已提醒",(unsigned long)independent,(unsigned long)due,(long)MangoMemoSeconds()];
}
@interface MangoMemoImagePreview : MangoUIHostController <UIScrollViewDelegate>
@property(nonatomic,strong) UIImage *image;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIImageView *picture;
@property(nonatomic,strong) UIButton *sideReturn;
@property(nonatomic) CGSize lastSize;
@end
@implementation MangoMemoImagePreview
- (void)viewDidLoad{
 [super viewDidLoad];self.view.backgroundColor=[UIColor colorWithWhite:.045 alpha:1];
 self.scroll=[UIScrollView new];self.scroll.delegate=self;self.scroll.minimumZoomScale=1;self.scroll.maximumZoomScale=5;self.scroll.showsHorizontalScrollIndicator=NO;self.scroll.showsVerticalScrollIndicator=NO;self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[self.view addSubview:self.scroll];
 self.sideReturn=MangoCreateSideReturn(self,@selector(close));self.sideReturn.accessibilityHint=@"关闭图片预览";[self.view addSubview:self.sideReturn];
 self.picture=[[UIImageView alloc]initWithImage:self.image];self.picture.contentMode=UIViewContentModeScaleAspectFit;[self.scroll addSubview:self.picture];
 UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(doubleTap:)];tap.numberOfTapsRequired=2;[self.scroll addGestureRecognizer:tap];
 UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];close.translatesAutoresizingMaskIntoConstraints=NO;[close setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];close.tintColor=[UIColor colorWithRed:1 green:.81 blue:.90 alpha:1];close.accessibilityLabel=@"关闭图片预览";[close addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:close];
 [NSLayoutConstraint activateConstraints:@[[close.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],[close.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-12],[close.widthAnchor constraintEqualToConstant:48],[close.heightAnchor constraintEqualToConstant:48]]];
}
- (void)viewDidLayoutSubviews{
 [super viewDidLayoutSubviews];CGRect safe=MangoUIViewport(self.view,NO);if(!MangoUIRectOK(safe))return;self.scroll.frame=safe;
 self.sideReturn.frame=CGRectMake(CGRectGetMaxX(safe)-42,CGRectGetMidY(safe)-22,34,44);[self.view bringSubviewToFront:self.sideReturn];
 if(CGSizeEqualToSize(self.lastSize,safe.size))return;
 CGFloat zoom=self.scroll.zoomScale;
 CGPoint focal=CGPointMake(.5,.5);CGSize old=self.picture.bounds.size;
 if(self.lastSize.width>0&&old.width>0&&old.height>0){
  CGPoint p=[self.scroll convertPoint:CGPointMake(CGRectGetMidX(self.scroll.bounds),CGRectGetMidY(self.scroll.bounds)) toView:self.picture];
  focal=CGPointMake(MAX(0,MIN(1,p.x/old.width)),MAX(0,MIN(1,p.y/old.height)));
 }
 self.lastSize=safe.size;[self.scroll setZoomScale:1 animated:NO];
 CGFloat scale=MIN(safe.size.width/MAX(1,self.image.size.width),safe.size.height/MAX(1,self.image.size.height));CGSize size=CGSizeMake(self.image.size.width*scale,self.image.size.height*scale);
 self.picture.frame=(CGRect){CGPointZero,size};self.scroll.contentSize=size;[self.scroll setZoomScale:MAX(1,MIN(self.scroll.maximumZoomScale,zoom)) animated:NO];[self scrollViewDidZoom:self.scroll];
 if(zoom>1.01){
  CGPoint p=[self.picture convertPoint:CGPointMake(size.width*focal.x,size.height*focal.y) toView:self.scroll];UIEdgeInsets inset=self.scroll.contentInset;
  CGFloat x=MAX(-inset.left,MIN(MAX(-inset.left,self.scroll.contentSize.width-self.scroll.bounds.size.width+inset.right),p.x-self.scroll.bounds.size.width/2));
  CGFloat y=MAX(-inset.top,MIN(MAX(-inset.top,self.scroll.contentSize.height-self.scroll.bounds.size.height+inset.bottom),p.y-self.scroll.bounds.size.height/2));
  [self.scroll setContentOffset:CGPointMake(x,y) animated:NO];
 }
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView{return self.picture;}
- (void)scrollViewDidZoom:(UIScrollView *)scrollView{CGSize b=scrollView.bounds.size,c=scrollView.contentSize;CGFloat x=MAX(0,(b.width-c.width)/2),y=MAX(0,(b.height-c.height)/2);scrollView.contentInset=UIEdgeInsetsMake(y,x,y,x);if(scrollView.zoomScale<=1.01)[scrollView setContentOffset:CGPointMake(-x,-y) animated:NO];}

- (void)doubleTap:(UITapGestureRecognizer *)g{
 if(self.scroll.zoomScale>1.01){[self.scroll setZoomScale:1 animated:YES];return;}
 CGPoint p=[g locationInView:self.picture];CGFloat z=3;CGSize b=self.scroll.bounds.size;[self.scroll zoomToRect:CGRectMake(p.x-b.width/(2*z),p.y-b.height/(2*z),b.width/z,b.height/z) animated:YES];
}
- (void)close{MangoMemoEndPreview();}
- (void)viewDidDisappear:(BOOL)animated{[super viewDidDisappear:animated];}
@end
static BOOL MangoMemoOpenPicture(UIWindow *w,UIImage *image){
 if(!w||!image)return NO;MangoMemoImagePreview *p=[MangoMemoImagePreview new];p.image=image;return MangoMemoHostPreview(w,p,NO);
}
static BOOL MangoMemoOpenImage(UIWindow *w,NSDictionary *a){
 return MangoMemoOpenPicture(w,MangoMemoThumbnail(a,4096));
}

static UIImage *MangoMemoSquare(UIImage *image){
 if(!image.CGImage)return image;
 CGFloat w=CGImageGetWidth(image.CGImage),h=CGImageGetHeight(image.CGImage),side=MIN(w,h);if(side<1)return image;
 CGFloat cx=w/2,cy=h/2;
 VNGenerateAttentionBasedSaliencyImageRequest *req=[VNGenerateAttentionBasedSaliencyImageRequest new];
 VNImageRequestHandler *handler=[[VNImageRequestHandler alloc]initWithCGImage:image.CGImage options:@{}];
 if([handler performRequests:@[req] error:NULL]){
 VNSaliencyImageObservation *obs=(VNSaliencyImageObservation *)req.results.firstObject;
 VNRectangleObservation *best=obs.salientObjects.firstObject;
 if(best){CGRect b=best.boundingBox;cx=CGRectGetMidX(b)*w;cy=(1-CGRectGetMidY(b))*h;}
 }
 CGRect crop=CGRectMake(MAX(0,MIN(w-side,cx-side/2)),MAX(0,MIN(h-side,cy-side/2)),side,side);
 CGImageRef cg=CGImageCreateWithImageInRect(image.CGImage,crop);if(!cg)return image;UIImage *out=[UIImage imageWithCGImage:cg];CGImageRelease(cg);return out;
}
static NSInteger MangoMemoImageMode(NSDictionary *m){
 id value=m[@"imageMode"];if([value isKindOfClass:NSNumber.class])return MAX(0,MIN(2,[value integerValue]));
 if([m[@"contentPhotoOn"] boolValue])return 2;
 if(m[@"backgroundOn"])return [m[@"backgroundOn"] boolValue]?1:0;
 id choice=m[@"previewPhoto"];if(m[@"previewAttachmentID"])return 1;
 if(choice)return [choice integerValue]>=0?1:0;
 return !MangoMemoAttachments(m).count&&![[MangoCareStore shared] boolForKey:@"MangoMemoBackgroundOff"]?1:0;
}

static NSArray *MangoMagicColors(NSInteger style,BOOL care){
 NSArray *sets=care?@[@[@0xffd5e9,@0xe5cbff,@0xfff4f9],@[@0xd3edff,@0xe9d4ff,@0xffdcf4],@[@0xdce8ff,@0xc1c9ff,@0xf3f0ff],@[@0xffd9e5,@0xd3f5df,@0xffedc6],@[@0xd2f8f5,@0xe2d3ff,@0xffd5ec]]:@[@[@0xe5d5ff,@0xd4e3fc,@0xffedce],@[@0xd4e6ff,@0xe7d7ff,@0xf4f7ff],@[@0xcbf1ff,@0xfff6fc,@0xe9dcff],@[@0xd2dfff,@0xe6d3ff,@0xffecc9],@[@0xd0f4e5,@0xffe9c5,@0xd9edff]];
 NSMutableArray *out=[NSMutableArray array];for(NSNumber *n in sets[MAX(0,MIN(4,style-5))]){NSUInteger x=n.unsignedIntegerValue;[out addObject:(id)[UIColor colorWithRed:((x>>16)&255)/255. green:((x>>8)&255)/255. blue:(x&255)/255. alpha:1].CGColor];}return out;
}
static NSArray *MangoMagicNames(BOOL care){return care?@[@"绯月魔法",@"星蝶幻灵",@"月神祈愿",@"花灵秘术",@"仙境之门"]:@[@"奥术之书",@"时空秘典",@"水晶幻域",@"星辰契约",@"元素圣境"];}
static void MangoMagicGradient(CAGradientLayer *g,NSArray *colors,BOOL animate){
 g.colors=colors;g.startPoint=CGPointMake(0,.1);g.endPoint=CGPointMake(1,.9);g.locations=@[@0,@.47,@1];
 if(!animate||UIAccessibilityIsReduceMotionEnabled())return;
 CAKeyframeAnimation *a=[CAKeyframeAnimation animationWithKeyPath:@"colors"];a.values=@[colors,@[colors[1],colors[2],colors[0]],@[colors[2],colors[0],colors[1]],colors];a.duration=10;a.repeatCount=HUGE_VALF;[g addAnimation:a forKey:@"MangoMagicFlow"];
 CABasicAnimation *b=[CABasicAnimation animationWithKeyPath:@"startPoint"];b.fromValue=[NSValue valueWithCGPoint:CGPointMake(0,.05)];b.toValue=[NSValue valueWithCGPoint:CGPointMake(.7,.35)];b.duration=5;b.autoreverses=YES;b.repeatCount=HUGE_VALF;[g addAnimation:b forKey:@"MangoMagicDirection"];
}
static NSInteger MangoMagicTheme(NSInteger style,BOOL care){return MAX(0,MIN(4,style-5))+(care?0:5);}
static UIColor *MangoMagicInk(NSInteger i){NSArray *v=@[@0xbd457c,@0x7162bd,@0x637eb7,@0x408d68,@0x7471b9,@0x9b713e,@0x4978b0,@0x3998b6,@0x654eac,@0x328878];NSUInteger x=[v[MAX(0,MIN(9,i))] unsignedIntegerValue];return [UIColor colorWithRed:((x>>16)&255)/255. green:((x>>8)&255)/255. blue:(x&255)/255. alpha:1];}
static void MangoMagicMotion(CALayer *l,NSString *key,NSString *path,id from,id to,double duration,double phase){
 CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:path];a.fromValue=from;a.toValue=to;a.duration=duration;a.autoreverses=YES;a.repeatCount=HUGE_VALF;a.timeOffset=phase;a.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];[l addAnimation:a forKey:key];
}
static UIBezierPath *MangoMagicSigil(NSInteger k){
 UIBezierPath *p=[UIBezierPath bezierPath];CGFloat c=12;
 switch(k){
 case 0:[p addArcWithCenter:CGPointMake(12,12) radius:9 startAngle:-1.2 endAngle:4.1 clockwise:YES];[p addQuadCurveToPoint:CGPointMake(15.3,3.6) controlPoint:CGPointMake(20,16)];break;
 case 1:[p moveToPoint:CGPointMake(c,20)];[p addQuadCurveToPoint:CGPointMake(2,4) controlPoint:CGPointMake(-4,13)];[p addQuadCurveToPoint:CGPointMake(c,12) controlPoint:CGPointMake(8,0)];[p addQuadCurveToPoint:CGPointMake(22,4) controlPoint:CGPointMake(16,0)];[p addQuadCurveToPoint:CGPointMake(c,20) controlPoint:CGPointMake(28,13)];[p closePath];break;
 case 2:[p moveToPoint:CGPointMake(3,17)];[p addLineToPoint:CGPointMake(2,7)];[p addLineToPoint:CGPointMake(8,12)];[p addLineToPoint:CGPointMake(12,2)];[p addLineToPoint:CGPointMake(16,12)];[p addLineToPoint:CGPointMake(22,7)];[p addLineToPoint:CGPointMake(21,17)];[p closePath];break;
 case 3:case 9:{NSInteger petals=k==3?5:4;for(NSInteger j=0;j<petals;j++){CGFloat a=j*2*M_PI/petals;CGPoint e=CGPointMake(c+cos(a)*10,c+sin(a)*10);[p moveToPoint:CGPointMake(c,c)];[p addQuadCurveToPoint:e controlPoint:CGPointMake(c+cos(a-.65)*9,c+sin(a-.65)*9)];[p addQuadCurveToPoint:CGPointMake(c,c) controlPoint:CGPointMake(c+cos(a+.65)*9,c+sin(a+.65)*9)];}break;}
 case 4:[p moveToPoint:CGPointMake(3,22)];[p addLineToPoint:CGPointMake(3,11)];[p addQuadCurveToPoint:CGPointMake(12,2) controlPoint:CGPointMake(3,5)];[p addQuadCurveToPoint:CGPointMake(21,11) controlPoint:CGPointMake(21,5)];[p addLineToPoint:CGPointMake(21,22)];[p closePath];[p moveToPoint:CGPointMake(12,3)];[p addLineToPoint:CGPointMake(12,22)];break;
 case 5:[p moveToPoint:CGPointMake(12,6)];[p addQuadCurveToPoint:CGPointMake(2,4) controlPoint:CGPointMake(8,2)];[p addLineToPoint:CGPointMake(2,19)];[p addQuadCurveToPoint:CGPointMake(12,21) controlPoint:CGPointMake(9,17)];[p addQuadCurveToPoint:CGPointMake(22,19) controlPoint:CGPointMake(15,17)];[p addLineToPoint:CGPointMake(22,4)];[p addQuadCurveToPoint:CGPointMake(12,6) controlPoint:CGPointMake(16,2)];[p addLineToPoint:CGPointMake(12,21)];break;
 case 6:[p appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(3,3,18,18)]];[p moveToPoint:CGPointMake(12,5)];[p addLineToPoint:CGPointMake(12,12)];[p addLineToPoint:CGPointMake(17,15)];for(NSInteger j=0;j<8;j++){CGFloat a=j*M_PI/4;[p moveToPoint:CGPointMake(c+cos(a)*10,c+sin(a)*10)];[p addLineToPoint:CGPointMake(c+cos(a)*12,c+sin(a)*12)];}break;
 case 7:[p moveToPoint:CGPointMake(12,1)];[p addLineToPoint:CGPointMake(22,9)];[p addLineToPoint:CGPointMake(12,23)];[p addLineToPoint:CGPointMake(2,9)];[p closePath];[p moveToPoint:CGPointMake(2,9)];[p addLineToPoint:CGPointMake(22,9)];[p moveToPoint:CGPointMake(12,1)];[p addLineToPoint:CGPointMake(12,23)];break;
 default:for(NSInteger j=0;j<5;j++){CGFloat a=-M_PI_2+j*4*M_PI/5;CGPoint q=CGPointMake(c+cos(a)*10,c+sin(a)*10);if(!j)[p moveToPoint:q];else [p addLineToPoint:q];}[p closePath];break;
 }return p;
}
// Keep the effect host's original coordinate system and running child animations.
static void MangoMagicResizeHost(CALayer *host,CGRect target){
 CGFloat w=host.bounds.size.width,h=host.bounds.size.height;if(w<=0||h<=0||target.size.width<=0||target.size.height<=0)return;
 [CATransaction begin];[CATransaction setDisableActions:YES];host.position=CGPointMake(CGRectGetMidX(target),CGRectGetMidY(target));[host setAffineTransform:CGAffineTransformMakeScale(target.size.width/w,target.size.height/h)];[CATransaction commit];
}
static void MangoMagicAtmosphere(UIView *card,CALayer *foreground,NSInteger style,BOOL care,BOOL animate){
 if(style<5||style>9)return;
 for(CALayer *l in card.layer.sublayers.copy)if([l.name isEqualToString:@"MangoMagicAtmosphere"]){MangoMagicResizeHost(l,card.bounds);if(foreground&&foreground.superlayer==card.layer){NSArray *layers=card.layer.sublayers;NSUInteger at=[layers indexOfObjectIdenticalTo:l],before=[layers indexOfObjectIdenticalTo:foreground];if(at!=NSNotFound&&before!=NSNotFound&&at+1!=before)[card.layer insertSublayer:l below:foreground];}return;}
 CGFloat w=card.bounds.size.width,h=card.bounds.size.height;if(w<1||h<1)return;NSInteger k=MangoMagicTheme(style,care);UIColor *ink=MangoMagicInk(k);BOOL motion=animate&&!UIAccessibilityIsReduceMotionEnabled();
 CALayer *host=[CALayer layer];host.name=@"MangoMagicAtmosphere";host.frame=card.bounds;host.cornerRadius=card.layer.cornerRadius;host.masksToBounds=YES;if(foreground&&foreground.superlayer==card.layer)[card.layer insertSublayer:host below:foreground];else [card.layer addSublayer:host];double phase=arc4random_uniform(1000)/1000.0*8;
 for(NSInteger j=0;j<3;j++){
  CAShapeLayer *wave=[CAShapeLayer layer];wave.frame=CGRectMake(-w*.24,-h*.24,w*1.48,h*1.48);CGFloat W=wave.bounds.size.width,H=wave.bounds.size.height,y=H*(.18+j*.24),a=H*(.09+.015*(k%3));
  UIBezierPath *p=[UIBezierPath bezierPath];[p moveToPoint:CGPointMake(0,y)];[p addCurveToPoint:CGPointMake(W*.5,y) controlPoint1:CGPointMake(W*.15,y-a) controlPoint2:CGPointMake(W*.35,y+a)];[p addCurveToPoint:CGPointMake(W,y) controlPoint1:CGPointMake(W*.65,y-a) controlPoint2:CGPointMake(W*.85,y+a)];[p addLineToPoint:CGPointMake(W,H)];[p addLineToPoint:CGPointMake(0,H)];[p closePath];wave.path=p.CGPath;
  wave.fillColor=(j%2?[UIColor colorWithWhite:1 alpha:.10]:[ink colorWithAlphaComponent:.09]).CGColor;wave.strokeColor=[UIColor colorWithWhite:1 alpha:.80].CGColor;wave.lineWidth=2.15;[host addSublayer:wave];
  if(motion){MangoMagicMotion(wave,@"TideX",@"transform.translation.x",@(-w*.08),@(w*.08),5.5+j+k*.15,phase+j*.9);MangoMagicMotion(wave,@"TideY",@"transform.translation.y",@(-h*.14),@(h*.14),6.5+j,phase+j);}
 }
 for(NSInteger j=0;j<3;j++){
  CAGradientLayer *fog=[CAGradientLayer layer];fog.type=kCAGradientLayerRadial;fog.frame=CGRectMake(-w*.35+j*w*.35,-h*.28+(j%2)*h*.44,w*1.2,h*1.12);fog.startPoint=CGPointMake(.47,.50);fog.endPoint=CGPointMake(1,1);fog.colors=@[(id)[UIColor colorWithWhite:1 alpha:.53].CGColor,(id)[ink colorWithAlphaComponent:.13].CGColor,(id)UIColor.clearColor.CGColor];fog.locations=@[@0,@.47,@1];fog.opacity=.68;[host addSublayer:fog];
  if(motion){MangoMagicMotion(fog,@"Mist",@"opacity",@.14,@.84,4.7+j+k*.17,phase+j*.7);MangoMagicMotion(fog,@"DriftX",@"transform.translation.x",@(-w*.17),@(w*.15),7+j,phase+j);MangoMagicMotion(fog,@"DriftY",@"transform.translation.y",@(h*.10),@(-h*.12),8+j,phase+j);}
 }
 CAShapeLayer *seal=[CAShapeLayer layer];seal.bounds=CGRectMake(0,0,24,24);seal.position=CGPointMake(w*(k%2?.28:.72),h*.58);seal.path=MangoMagicSigil(k).CGPath;seal.fillColor=[ink colorWithAlphaComponent:.06].CGColor;seal.strokeColor=[ink colorWithAlphaComponent:.22].CGColor;seal.lineWidth=.7;seal.transform=CATransform3DMakeScale(MIN(w,h)/55,MIN(w,h)/55,1);[host addSublayer:seal];
 if(motion)MangoMagicMotion(seal,@"HiddenSeal",@"opacity",@.12,@.72,5+k*.19,phase);
}
static void MangoMagicHalo(UIView *card,NSInteger style,BOOL care,BOOL animate){
 if(style<5||style>9)return;for(CALayer *l in card.layer.sublayers.copy)if([l.name isEqualToString:@"MangoMagicHalo"]){MangoMagicResizeHost(l,card.bounds);return;}
 CGFloat w=card.bounds.size.width,h=card.bounds.size.height;if(w<1||h<1)return;NSInteger k=MangoMagicTheme(style,care);UIColor *ink=MangoMagicInk(k);BOOL motion=animate&&!UIAccessibilityIsReduceMotionEnabled();CALayer *host=[CALayer layer];host.name=@"MangoMagicHalo";host.frame=card.bounds;host.masksToBounds=NO;[card.layer addSublayer:host];
 for(NSInteger j=0;j<2;j++){CGFloat spread=10+j*12;CAShapeLayer *orbit=[CAShapeLayer layer];orbit.frame=host.bounds;CGRect rect=CGRectInset(host.bounds,-spread,-spread);UIBezierPath *path=(k==1||k==4||k==6||k==8)?[UIBezierPath bezierPathWithOvalInRect:rect]:[UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:card.layer.cornerRadius+spread];orbit.path=path.CGPath;orbit.fillColor=UIColor.clearColor.CGColor;orbit.strokeColor=[ink colorWithAlphaComponent:j?.36:.65].CGColor;orbit.lineWidth=j?1.6:2.7;orbit.lineCap=kCALineCapRound;orbit.lineDashPattern=k%2?@[@16,@10,@3,@12]:@[@34,@14];[host addSublayer:orbit];if(motion){CABasicAnimation *flow=[CABasicAnimation animationWithKeyPath:@"lineDashPhase"];flow.fromValue=@0;flow.toValue=@(k%2?41:48);flow.duration=2.8+j*.7;flow.repeatCount=HUGE_VALF;[orbit addAnimation:flow forKey:@"MangoOrbitFlow"];MangoMagicMotion(orbit,@"OrbitBreath",@"opacity",@.35,@.95,3.5+j*.6,j*.4);}}
 CGFloat radius=MAX(4,card.layer.cornerRadius-1);CAShapeLayer *edge=[CAShapeLayer layer];edge.frame=host.bounds;edge.path=[UIBezierPath bezierPathWithRoundedRect:CGRectInset(host.bounds,1.5,1.5) cornerRadius:radius].CGPath;edge.fillColor=UIColor.clearColor.CGColor;edge.strokeColor=[ink colorWithAlphaComponent:.8].CGColor;edge.lineWidth=k==5?2.3:k==7?1.8:1.2;
 NSArray *dash=@[@[@16,@3,@2,@3],@[@2,@5],@[@23,@4],@[@7,@3,@1,@3],@[@28,@4,@3,@4],@[@24,@2],@[@1,@4],@[@10,@2,@10,@2],@[@2,@6,@12,@4],@[@5,@2,@5,@5]];edge.lineDashPattern=dash[k];edge.shadowColor=ink.CGColor;edge.shadowOpacity=.24;edge.shadowRadius=3;edge.shadowOffset=CGSizeZero;[host addSublayer:edge];
 CAShapeLayer *inner=[CAShapeLayer layer];inner.frame=host.bounds;inner.path=[UIBezierPath bezierPathWithRoundedRect:CGRectInset(host.bounds,5,5) cornerRadius:MAX(3,radius-4)].CGPath;inner.strokeColor=[UIColor colorWithWhite:1 alpha:.8].CGColor;inner.fillColor=UIColor.clearColor.CGColor;inner.lineWidth=.7;[host addSublayer:inner];
 for(NSInteger j=0;j<4;j++){CAShapeLayer *orn=[CAShapeLayer layer];orn.bounds=CGRectMake(0,0,24,24);orn.path=MangoMagicSigil(k).CGPath;orn.position=CGPointMake(j%2?w-9:9,j<2?9:h-9);orn.strokeColor=ink.CGColor;orn.fillColor=[UIColor colorWithWhite:1 alpha:.78].CGColor;orn.lineWidth=1.05;CGFloat s=MIN(1.0,MIN(w,h)/110);orn.transform=CATransform3DMakeScale(s,s,1);orn.shadowColor=ink.CGColor;orn.shadowOpacity=.25;orn.shadowRadius=2;orn.shadowOffset=CGSizeZero;[host addSublayer:orn];if(motion)MangoMagicMotion(orn,@"LivingOrnament",@"opacity",@.43,@1,3.2+k*.22,j*.65);}
 for(NSInteger j=0;j<6;j++){CGFloat x=(j+1)*w/7,y=j%2?4:h-4;CALayer *gem=[CALayer layer];gem.bounds=CGRectMake(0,0,j%3==0?4:2,j%3==0?4:2);gem.position=CGPointMake(x,y);gem.backgroundColor=[ink colorWithAlphaComponent:.75].CGColor;gem.transform=CATransform3DMakeRotation(M_PI_4,0,0,1);gem.shadowColor=ink.CGColor;gem.shadowOpacity=.35;gem.shadowRadius=3;[host addSublayer:gem];if(motion)MangoMagicMotion(gem,@"Gem",@"opacity",@.22,@.95,2.8+j*.18,j*.4);}
}
static void MangoMagicBurst(UIView *card,CGPoint point){
 if(UIAccessibilityIsReduceMotionEnabled())return;CAShapeLayer *r=[CAShapeLayer layer];CGFloat span=MAX(70,MIN(card.bounds.size.width,card.bounds.size.height)*.65);r.bounds=CGRectMake(0,0,span,span);r.position=point;r.path=[UIBezierPath bezierPathWithOvalInRect:CGRectInset(r.bounds,2,2)].CGPath;r.fillColor=UIColor.clearColor.CGColor;r.strokeColor=[UIColor colorWithRed:.92 green:.67 blue:1 alpha:.9].CGColor;r.lineWidth=3;r.opacity=0;[card.layer addSublayer:r];CAAnimationGroup *group=[CAAnimationGroup animation];CABasicAnimation *s=[CABasicAnimation animationWithKeyPath:@"transform.scale"];s.fromValue=@.45;s.toValue=@3.0;CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:@"opacity"];a.fromValue=@.9;a.toValue=@0;group.animations=@[s,a];group.duration=.72;[r addAnimation:group forKey:@"MangoMagicBurst"];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.74*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[r removeFromSuperlayer];});
}


static void MangoMagicDepthTransition(UIView *card,NSInteger style,BOOL care,BOOL opening){
 if(!card||card.hidden||style<5||UIAccessibilityIsReduceMotionEnabled())return;NSInteger k=MangoMagicTheme(style,care);UIColor *ink=MangoMagicInk(k);
 CAKeyframeAnimation *depth=[CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];depth.additive=YES;depth.values=opening?@[@(-.14),@.075,@(-.025),@0]:@[@.055,@(-.055),@.012,@0];depth.keyTimes=@[@0,@.43,@.74,@1];depth.duration=.46;depth.timingFunctions=@[[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut],[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut],[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut]];[card.layer addAnimation:depth forKey:@"MangoDepthSpring"];
 CGFloat span=MAX(55,MIN(card.bounds.size.width,card.bounds.size.height)*.62);
 for(NSInteger j=0;j<2;j++){
  CAShapeLayer *ring=[CAShapeLayer layer];ring.bounds=CGRectMake(0,0,span,span);ring.position=CGPointMake(CGRectGetMidX(card.bounds),CGRectGetMidY(card.bounds));ring.path=[UIBezierPath bezierPathWithOvalInRect:CGRectInset(ring.bounds,2,2)].CGPath;ring.fillColor=UIColor.clearColor.CGColor;ring.strokeColor=(j?UIColor.whiteColor:ink).CGColor;ring.lineWidth=j?1.8:3.3;ring.opacity=0;ring.shadowColor=ink.CGColor;ring.shadowOpacity=.45;ring.shadowRadius=5;[card.layer addSublayer:ring];
  CABasicAnimation *s=[CABasicAnimation animationWithKeyPath:@"transform.scale"];s.fromValue=opening?@.55:@2.3;s.toValue=opening?@(2.8+(k%3)*.2):@.48;
  CAKeyframeAnimation *a=[CAKeyframeAnimation animationWithKeyPath:@"opacity"];a.values=@[@0,@.90,@.35,@0];a.keyTimes=@[@0,@.16,@.56,@1];CAAnimationGroup *g=[CAAnimationGroup animation];g.animations=@[s,a];g.duration=.76;g.beginTime=CACurrentMediaTime()+j*.10;[ring addAnimation:g forKey:@"MangoThemedAirWave"];dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)((.85+j*.10)*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[ring removeFromSuperlayer];});
 }
}

static NSInteger MangoMemoTheme(void){return MAX(0,MIN(9,[[MangoCareStore shared] integerForKey:@"MangoMemoTheme"]));}
static NSArray *MangoMemoThemeColors(NSInteger theme){
 if(theme>=5)return MangoMagicColors(theme,NO);
 if(theme==3)return @[(id)[UIColor colorWithRed:.75 green:.82 blue:1 alpha:1].CGColor,(id)[UIColor colorWithRed:.88 green:.77 blue:.99 alpha:1].CGColor,(id)[UIColor colorWithRed:.96 green:.94 blue:1 alpha:1].CGColor];
 if(theme==4)return @[(id)[UIColor colorWithRed:.80 green:.97 blue:.94 alpha:1].CGColor,(id)[UIColor colorWithRed:.99 green:.90 blue:.96 alpha:1].CGColor,(id)[UIColor colorWithRed:.87 green:.94 blue:1 alpha:1].CGColor];
 if(theme==1)return @[(id)[UIColor colorWithRed:1 green:.98 blue:.92 alpha:1].CGColor,(id)[UIColor colorWithRed:1 green:.88 blue:.82 alpha:1].CGColor];
 if(theme==2)return @[(id)[UIColor colorWithRed:.98 green:.91 blue:1 alpha:1].CGColor,(id)[UIColor colorWithRed:.85 green:.79 blue:.99 alpha:1].CGColor];
 return @[(id)[UIColor colorWithRed:1 green:.97 blue:.99 alpha:.90].CGColor,(id)[UIColor colorWithRed:1 green:.80 blue:.88 alpha:.78].CGColor];
}
static void MangoMemoAnimateTheme(CAGradientLayer *g,NSInteger theme){
 if(theme>=5){MangoMagicGradient(g,MangoMagicColors(theme,NO),YES);return;}
 if(theme<3||UIAccessibilityIsReduceMotionEnabled())return;
 NSArray *colors=MangoMemoThemeColors(theme);CABasicAnimation *color=[CABasicAnimation animationWithKeyPath:@"colors"];color.fromValue=colors;color.toValue=@[colors[2],colors[0],colors[1]];color.duration=5.5;color.autoreverses=YES;color.repeatCount=HUGE_VALF;color.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];[g addAnimation:color forKey:@"MangoMemoColorFlow"];
 CABasicAnimation *flow=[CABasicAnimation animationWithKeyPath:@"startPoint"];flow.fromValue=[NSValue valueWithCGPoint:CGPointMake(0,.15)];flow.toValue=[NSValue valueWithCGPoint:CGPointMake(.65,0)];flow.duration=7;flow.autoreverses=YES;flow.repeatCount=HUGE_VALF;[g addAnimation:flow forKey:@"MangoMemoLightFlow"];
}
static void MangoMemoThemeOrnaments(UIView *host,NSInteger theme,CGRect frame){
 if(theme<3)return;if(theme>=5){MangoMagicAtmosphere(host,nil,theme,NO,YES);MangoMagicHalo(host,theme,NO,YES);return;}CAShapeLayer *art=[CAShapeLayer layer];art.frame=frame;art.fillColor=[UIColor colorWithWhite:1 alpha:.62].CGColor;art.strokeColor=[UIColor colorWithWhite:1 alpha:.50].CGColor;art.lineWidth=.8;
 UIBezierPath *p=[UIBezierPath bezierPath];CGFloat w=frame.size.width,h=frame.size.height;
 if(theme==3){for(NSInteger j=0;j<9;j++){CGFloat x=w*(.12+((j*37)%76)/100.),y=h*(.16+((j*23)%65)/100.),q=j%3==0?3.8:1.5;[p moveToPoint:CGPointMake(x,y-q)];[p addLineToPoint:CGPointMake(x+q*.30,y-q*.30)];[p addLineToPoint:CGPointMake(x+q,y)];[p addLineToPoint:CGPointMake(x+q*.30,y+q*.30)];[p addLineToPoint:CGPointMake(x,y+q)];[p addLineToPoint:CGPointMake(x-q*.30,y+q*.30)];[p addLineToPoint:CGPointMake(x-q,y)];[p addLineToPoint:CGPointMake(x-q*.30,y-q*.30)];[p closePath];}}
 else{for(NSInteger j=0;j<3;j++){UIBezierPath *ring=[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w*(.03+j*.22),h*(.08+j*.21),w*.64,h*.30)];[p appendPath:ring];}art.fillColor=UIColor.clearColor.CGColor;art.lineWidth=1.4;}
 art.path=p.CGPath;[host.layer insertSublayer:art atIndex:1];if(!UIAccessibilityIsReduceMotionEnabled()){CABasicAnimation *a=[CABasicAnimation animationWithKeyPath:@"opacity"];a.fromValue=@.28;a.toValue=@.9;a.duration=theme==3?2.7:4.2;a.autoreverses=YES;a.repeatCount=HUGE_VALF;[art addAnimation:a forKey:@"MangoMemoAtmosphere"];}
}
static NSDictionary *MangoMemoSelectedMedia(NSDictionary *m){
 NSInteger im=MangoMemoImageMode(m);if(!im)return nil;id ident=m[im==1?@"previewAttachmentID":@"contentAttachmentID"];for(NSDictionary *a in MangoMemoAttachments(m))if(ident&&[a[@"id"] isEqual:ident])return a;return nil;
}
static NSInteger MangoRandomPick(NSInteger previous){
 NSInteger n=(NSInteger)MangoMemoPhotoCount;if(n<=1)return 1;
 if(previous>=1&&previous<=n){NSInteger p=1+(NSInteger)arc4random_uniform((uint32_t)(n-1));return p>=previous?p+1:p;}
 return 1+(NSInteger)arc4random_uniform((uint32_t)n);
}
static BOOL MangoValidPhoto(NSInteger p){return p>=1&&p<=(NSInteger)MangoMemoPhotoCount;}
static BOOL MangoMemoRandomMode(NSDictionary *m){NSInteger im=MangoMemoImageMode(m);return im&&!MangoMemoSelectedMedia(m)&&[m[im==1?@"previewPhoto":@"contentPhoto"] integerValue]<=0;}
static NSInteger MangoMemoRandomPhoto(NSDictionary *m,BOOL show){
 NSInteger resolved=[m[@"MangoResolvedPhoto"] integerValue];if(MangoValidPhoto(resolved))return resolved;
 NSString *ident=m[@"id"];if(!ident.length)return -1;
 NSString *key=[@"MangoMemoRandom." stringByAppendingString:ident],*token=m[@"randomToken"]?:@"legacy";
 MangoCareStore *d=[MangoCareStore shared];id raw=[d objectForKey:key];NSDictionary *record=[raw isKindOfClass:NSDictionary.class]&&[raw[@"token"] isEqual:token]?raw:nil;
 NSInteger photo=[record[@"photo"] integerValue];BOOL shown=[record[@"shown"] boolValue];
 if(!MangoValidPhoto(photo)){photo=[m[@"randomPick"] integerValue];if(!MangoValidPhoto(photo))photo=MangoRandomPick(0);shown=NO;}
 if(show&&shown)photo=MangoRandomPick(photo);
 // Draft selections carry a token and a pick; rendering a draft never replaces an existing saved selection.
 if(show||(!record&&!m[@"randomPick"]))[d setObject:@{@"token":token,@"photo":@(photo),@"shown":@(show||shown)} forKey:key];
 return photo;
}
static NSInteger MangoMemoSelectedPhoto(NSDictionary *m){
 NSInteger im=MangoMemoImageMode(m);if(!im||MangoMemoSelectedMedia(m))return -1;
 NSInteger p=[m[im==1?@"previewPhoto":@"contentPhoto"] integerValue];return MangoValidPhoto(p)?p:MangoMemoRandomPhoto(m,NO);
}
static BOOL MangoCareRandomMode(void){MangoCareStore *d=[MangoCareStore shared];id p=[d objectForKey:@"MangoCarePhoto"];return p&&[p integerValue]==0&&![d objectForKey:@"MangoCareMedia"];}
static NSInteger MangoCareResolvedPhoto(BOOL show){
 MangoCareStore *d=[MangoCareStore shared];if(!MangoCareRandomMode())return [d integerForKey:@"MangoCarePhoto"];
 NSInteger p=[d integerForKey:@"MangoCareRandomPick"];BOOL shown=[d boolForKey:@"MangoCareRandomShown"];
 if(!MangoValidPhoto(p)){p=MangoRandomPick(0);shown=NO;}
 else if(show&&shown)p=MangoRandomPick(p);
 if(show||!MangoValidPhoto([d integerForKey:@"MangoCareRandomPick"])){[d setInteger:p forKey:@"MangoCareRandomPick"];[d setBool:show||shown forKey:@"MangoCareRandomShown"];}
 return p;
}
static UIImage *MangoMemoMediaThumb(NSDictionary *a,NSInteger photo){
 if(MangoMemoIsVideo(a)){NSURL *u=MangoMemoURL(a);if(!u)return nil;AVURLAsset *asset=[AVURLAsset URLAssetWithURL:u options:nil];AVAssetImageGenerator *gen=[AVAssetImageGenerator assetImageGeneratorWithAsset:asset];gen.appliesPreferredTrackTransform=YES;gen.maximumSize=CGSizeMake(200,200);CGImageRef cg=[gen copyCGImageAtTime:kCMTimeZero actualTime:NULL error:nil];UIImage *im=cg?[UIImage imageWithCGImage:cg]:nil;if(cg)CGImageRelease(cg);return im;}
 if(a)return MangoMemoThumbnail(a,200);return photo>0&&photo<=(NSInteger)MangoMemoPhotoCount?MangoMemoBuiltinPhoto((NSUInteger)photo-1):nil;
}
@class MangoMemoBanner;
static void MangoMemoPopulateCard(MangoMemoBanner *banner, NSUInteger i, UIWindow *w);
static NSDictionary *mangoMemoResumeSession;
static NSString *MangoMemoSessionOwner(void){return [NSString stringWithFormat:@"%@:%d",NSBundle.mainBundle.bundleIdentifier?:@"unknown",getpid()];}
static NSString *MangoMemoSessionPath(void){return [MangoMemoStorageRoot() stringByAppendingPathComponent:@"active-memo-v2.plist"];}
static int MangoMemoSessionLock(void){if(MangoMemoShared())MangoApplyStoreAccess();NSString *root=MangoMemoStorageRoot();[NSFileManager.defaultManager createDirectoryAtPath:root withIntermediateDirectories:YES attributes:nil error:nil];int fd=open([[root stringByAppendingPathComponent:@"active-memo-v2.lock"] fileSystemRepresentation],O_CREAT|O_RDWR|O_NOFOLLOW,0600);if(fd<0)return -1;if(flock(fd,LOCK_EX)!=0){close(fd);return -1;}return fd;}
static void MangoMemoSessionUnlock(int fd){flock(fd,LOCK_UN);close(fd);}
static BOOL MangoMemoSessionSave(NSDictionary *s){return [s writeToFile:MangoMemoSessionPath() atomically:YES];}
// Shared bounded, deterministic scatter seed. Explicit transitions alone change it.
static uint32_t MangoDeckNextSeed(uint32_t previous){uint32_t seed=arc4random();return seed&&seed!=previous?seed:(previous^0x9e3779b9U)?:1U;}
static CGFloat MangoDeckJitter(uint32_t seed,NSUInteger index,uint32_t salt){uint32_t v=seed^(uint32_t)(index*0x9e3779b9U)^salt*0x85ebca6bU;v^=v>>16;v*=0x7feb352dU;v^=v>>15;v*=0x846ca68bU;v^=v>>16;return (CGFloat)(v&0xffffU)/32767.5-1.0;}
@interface MangoMemoBanner : UIView <UIGestureRecognizerDelegate>
@property(nonatomic) NSInteger layoutColumns;
@property(nonatomic) CGFloat layoutRowPitch;
@property(nonatomic) CGRect expandedVisibilitySample;
@property(nonatomic) BOOL expandedVisibilityValid;
@property(nonatomic,strong) NSArray *items;
@property(nonatomic,strong) NSMutableArray<UIView *> *cards;
@property(nonatomic,strong) NSMutableArray<UILabel *> *clocks;
@property(nonatomic,strong) NSMutableArray<NSNumber *> *times;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic) double remaining;
@property(nonatomic) CFTimeInterval last;
@property(nonatomic) NSInteger index;
@property(nonatomic) CGFloat width,height,gap;
@property(nonatomic) NSInteger theme;
@property(nonatomic) uint32_t layoutSeed;
@property(nonatomic) BOOL moving,wasPreview,contentScrolling,expanded,closing;
@property(nonatomic) BOOL diagRunningKnown,diagRunning;
@property(nonatomic,copy) NSString *diagCloseReason;
@property(nonatomic,strong) UIScrollView *expandedScroll;
@property(nonatomic) CGRect lastSafe;
@property(nonatomic) CGPoint dragOrigin;
@property(nonatomic) CGAffineTransform dragTransform;
@property(nonatomic,copy) NSString *sessionID;
@property(nonatomic) CFTimeInterval sessionWrite;
- (void)tileDrag:(UIPanGestureRecognizer *)g;
- (NSDictionary *)memoPayload;
- (void)publishMemoSession;
- (void)clearMemoSession;
- (void)layoutDeck:(CGFloat)dx;
- (void)reflow;
@property(nonatomic,strong) UIButton *closeAllButton;
@property(nonatomic,strong) UIButton *expandButton;
- (void)updateExpandedCards;
- (void)loadCard:(NSUInteger)i visible:(BOOL)visible;
@property(nonatomic,strong) NSHashTable<UITouch *> *heldTouches;
@end
@implementation MangoMemoBanner
- (NSDictionary *)memoPayload{return @{@"id":self.sessionID?:@"",@"owner":MangoMemoSessionOwner(),@"items":self.items?:@[],@"theme":@(self.theme),@"layoutSeed":@(self.layoutSeed),@"remaining":@(MAX(0,self.remaining)),@"index":@(self.index),@"expanded":@(self.expanded),@"hold":@(self.hidden||self.expanded||self.heldTouches.count>0||mangoMemoPreviewOpen||mangoMemoFileShareOpen),@"offset":@(self.expandedScroll.contentOffset.y),@"stamp":@(CACurrentMediaTime())};}
- (void)publishMemoSession{if(!self.sessionID.length||self.closing)return;int fd=MangoMemoSessionLock();if(fd<0)return;NSDictionary *s=[NSDictionary dictionaryWithContentsOfFile:MangoMemoSessionPath()];if([s[@"id"] isEqual:self.sessionID]&&[s[@"owner"] isEqual:MangoMemoSessionOwner()])MangoMemoSessionSave([self memoPayload]);MangoMemoSessionUnlock(fd);self.sessionWrite=CACurrentMediaTime();}
- (void)clearMemoSession{if(!self.sessionID.length)return;int fd=MangoMemoSessionLock();if(fd<0)return;NSDictionary *s=[NSDictionary dictionaryWithContentsOfFile:MangoMemoSessionPath()];if([s[@"id"] isEqual:self.sessionID]&&[s[@"owner"] isEqual:MangoMemoSessionOwner()])[NSFileManager.defaultManager removeItemAtPath:MangoMemoSessionPath() error:nil];MangoMemoSessionUnlock(fd);}
- (void)close{
 if(self.closing)return;[self clearMemoSession];self.closing=YES;[self.timer invalidate];self.timer=nil;
 MangoDiagEvent(@"备忘录提醒",[NSString stringWithFormat:@"卡片#%@ 关闭 reason=%@ count=%lu expanded=%d remaining=%.1f · %@",MangoDiagID(self),self.diagCloseReason?:@"外部关闭",(unsigned long)self.cards.count,self.expanded,self.remaining,MangoDiagWindow(self.window)]);
 [self removeFromSuperview];if(mangoReminderBanner==self)mangoReminderBanner=nil;
}
- (void)closeAll:(UIButton *)sender{
 (void)sender;
 if(self.closing)return;
 self.diagCloseReason=@"全部关闭";
 if(![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]){[self close];return;}
 // Keep the banner attached during SpringBoard's current touch dispatch.
 // Remove only our own view on the next main-loop turn, without a modal,
 // key-window change or status-bar manipulation.
 [self clearMemoSession];self.closing=YES;[self.timer invalidate];self.timer=nil;
 UIWindow *host=self.window;
 MangoDiagEvent(@"备忘录提醒",[NSString stringWithFormat:@"卡片#%@ 全部关闭开始 count=%lu expanded=%d remaining=%.1f · %@",MangoDiagID(self),(unsigned long)self.cards.count,self.expanded,self.remaining,MangoDiagWindow(host)]);
 dispatch_async(dispatch_get_main_queue(),^{
  [UIView performWithoutAnimation:^{[self removeFromSuperview];}];
  MangoDiagEvent(@"状态栏观察",[NSString stringWithFormat:@"全部关闭完成 · %@",MangoDiagWindow(host)]);
  if(mangoReminderBanner==self)mangoReminderBanner=nil;
 });
}
- (void)resetCountdown{
 self.remaining=MangoMemoSeconds();self.last=CACurrentMediaTime();
 for(NSUInteger i=0;i<self.times.count;i++){self.times[i]=@(self.remaining);self.clocks[i].text=[NSString stringWithFormat:@"%lds",(long)ceil(self.remaining)];}
}

- (void)closeCard:(UIButton *)sender{
 if(self.closing)return;NSUInteger i=sender?(NSUInteger)sender.tag:(NSUInteger)self.index;
 if(i>=self.cards.count)return;
 UIView *card=self.cards[i];[card removeFromSuperview];[self.cards removeObjectAtIndex:i];[self.clocks removeObjectAtIndex:i];[self.times removeObjectAtIndex:i];
 NSMutableArray *items=[self.items mutableCopy];[items removeObjectAtIndex:i];self.items=items;
 MangoDiagEvent(@"备忘录提醒",[NSString stringWithFormat:@"单张关闭 index=%lu 剩余=%lu",(unsigned long)i+1,(unsigned long)self.cards.count]);
 if(!self.cards.count){self.diagCloseReason=@"最后一张关闭";[self close];return;}
 // Preserve the visible item if a different expanded card is removed.
 NSInteger previous=self.index;
 self.index=previous==(NSInteger)i?(NSInteger)i%(NSInteger)self.cards.count:MAX(0,previous-(previous>(NSInteger)i?1:0));
 [self resetCountdown];
 for(NSUInteger j=0;j<self.cards.count;j++){UIVisualEffectView *c=(UIVisualEffectView *)self.cards[j];for(UIView *v in c.contentView.subviews)if([v isKindOfClass:UIButton.class]&&v.accessibilityIdentifier&&[v.accessibilityIdentifier isEqual:@"MangoMemoClose"])v.tag=j;}
 [UIView animateWithDuration:.18 animations:^{[self reflow];}];[self publishMemoSession];
}
- (void)didMoveToSuperview{[super didMoveToSuperview];if(!self.superview){[self.timer invalidate];self.timer=nil;}}
- (void)toggleExpanded:(UIButton *)sender{
 if(self.closing||self.cards.count<2)return;self.expanded=!self.expanded;self.moving=NO;self.layoutSeed=MangoDeckNextSeed(self.layoutSeed);[self resetCountdown];
 NSMutableArray *items=[self.items mutableCopy],*pool=[NSMutableArray array];for(NSInteger k=1;k<=(NSInteger)MangoMemoPhotoCount;k++)[pool addObject:@(k)];for(NSUInteger i=0;i<items.count;i++){NSDictionary *m=items[i];if(!MangoMemoRandomMode(m))continue;NSInteger old=MangoMemoSelectedPhoto(m);NSMutableArray *choices=[pool mutableCopy];[choices removeObject:@(old)];if(!choices.count){for(NSInteger k=1;k<=(NSInteger)MangoMemoPhotoCount;k++)if(k!=old)[choices addObject:@(k)];}if(!choices.count)continue;NSInteger pick=[choices[arc4random_uniform((uint32_t)choices.count)] integerValue];[pool removeObject:@(pick)];NSMutableDictionary *copy=[m mutableCopy];copy[@"MangoResolvedPhoto"]=@(pick);items[i]=copy;NSMutableArray *q=[NSMutableArray arrayWithObject:self.cards[i]];while(q.count){UIView *v=q.lastObject;[q removeLastObject];if([v isKindOfClass:UIImageView.class]&&[v.accessibilityIdentifier isEqual:@"MangoMemoRandomPhoto"]){UIImageView *iv=(UIImageView *)v;iv.tag=pick;__weak UIImageView *weak=iv;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *photo=MangoMemoBuiltinPhoto((NSUInteger)pick-1);dispatch_async(dispatch_get_main_queue(),^{UIImageView *image=weak;if(image.tag==pick){image.image=photo;for(UIView *child in image.superview.subviews)if([child isKindOfClass:UILabel.class]&&child.layer.shadowOpacity>.5)MangoReadableImage((UILabel *)child,photo);}});});}[q addObjectsFromArray:v.subviews];}}self.items=items;MangoDiagEvent(@"魔法布局",@"备忘录主动展开/收纳 · 随机布局及背景");
 MangoDiagEvent(@"备忘录提醒",[NSString stringWithFormat:@"%@ count=%lu remaining=%.1f",self.expanded?@"展开卡片":@"收纳卡片",(unsigned long)self.cards.count,self.remaining]);
 [UIView animateWithDuration:.32 delay:0 usingSpringWithDamping:.82 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{[self reflow];} completion:nil];if(self.theme>=5)for(UIView *tile in self.cards)if(!tile.hidden&&tile.window&&CGRectIntersectsRect([tile convertRect:tile.bounds toView:tile.window],tile.window.bounds))MangoMagicDepthTransition(tile,self.theme,NO,self.expanded);[self publishMemoSession];
}
- (void)loadCard:(NSUInteger)i visible:(BOOL)visible{
 if(i>=self.cards.count)return;
 UIVisualEffectView *card=(UIVisualEffectView *)self.cards[i];
 BOOL loaded=[card.accessibilityIdentifier isEqualToString:@"MangoMemoLoaded"];
 if(visible&&!loaded&&self.window){card.accessibilityIdentifier=@"MangoMemoLoaded";MangoMemoPopulateCard(self,i,self.window);}
 if(!visible&&loaded&&self.cards.count<=12){if(mangoLocalVideo&&[mangoLocalVideo isDescendantOfView:card])[mangoLocalVideo stopVideo];return;}
 if(!visible&&loaded){
  for(UIView *v in card.contentView.subviews.copy)[v removeFromSuperview];
  for(CALayer *layer in card.contentView.layer.sublayers.copy)if([layer isKindOfClass:CAGradientLayer.class]||[layer isKindOfClass:CAShapeLayer.class]||([layer.name isEqualToString:@"MangoMagicHalo"]||[layer.name isEqualToString:@"MangoMagicAtmosphere"]))[layer removeFromSuperlayer];
  for(CALayer *layer in card.layer.sublayers.copy)if([layer.name isEqualToString:@"MangoMagicHalo"])[layer removeFromSuperlayer];
  card.accessibilityIdentifier=nil;
 }
}
- (void)updateExpandedCards{
 if(!self.expanded||!self.expandedScroll)return;
 CGRect sample=self.expandedScroll.bounds;
 if(self.expandedVisibilityValid&&CGRectEqualToRect(sample,self.expandedVisibilitySample))return;
 self.expandedVisibilityValid=YES;self.expandedVisibilitySample=sample;
 CGRect visible=CGRectInset(sample,0,-self.height*.40);
 NSInteger n=self.cards.count;
 for(NSInteger j=0;j<n;j++){
  NSInteger i=(self.index+j)%n;UIView *v=self.cards[i];
  BOOL show=CGRectIntersectsRect(visible,v.frame);[self loadCard:i visible:show];
  if(show)for(UIView *child in ((UIVisualEffectView *)v).contentView.subviews)if([child.accessibilityIdentifier isEqualToString:@"MangoMemoCounter"]&&[child isKindOfClass:UILabel.class])((UILabel *)child).text=[NSString stringWithFormat:@"%ld/%ld",(long)i+1,(long)n];
 }
}
- (void)reflow{
 UIView *parent=self.superview;if(!parent)return;CGRect safe=MangoUIReminderViewport(parent);if(safe.size.width<100||safe.size.height<100){self.hidden=YES;return;}self.hidden=NO;self.lastSafe=safe;
 NSInteger n=self.cards.count;for(UILabel *clock in self.clocks)clock.hidden=self.expanded&&n>1;CGFloat extra=n>1?40:0;CGFloat total=self.width+self.gap*MIN(3,MAX(0,n-1));
 if(self.expanded&&n>1){
  self.expandedVisibilityValid=NO;
  self.transform=CGAffineTransformIdentity;CGFloat width=MAX(1,safe.size.width-16),gap=12;
  BOOL wide=safe.size.width>safe.size.height*1.3;
  NSInteger columns=MAX(1,MIN(n,width>=650?4:width>=460?3:width>=250?2:1));
  if(wide&&n<=8)columns=MIN(columns,n<=4?n:(n+1)/2);
  NSInteger rows=(n+columns-1)/columns;
  CGFloat available=MAX(1,safe.size.height-16-extra);
  // Reserve room for the footer, rotated corners and magic outlines.
  CGFloat margin=wide?16:8;
  CGFloat scale=MIN(1.02,MAX(.1,(width-2*margin-(columns-1)*gap)/(columns*self.width)));
  if(wide){NSInteger fitRows=MIN(rows,2);CGFloat maxHeight=(available-2*margin-(fitRows-1)*gap)/MAX(1,fitRows);
   scale=MIN(scale,MAX(.1,maxHeight/MAX(1,self.height*1.14))); 
  }
  CGFloat cw=self.width*scale,ch=self.height*scale;
  CGFloat cellW=cw*(wide?1.16:1.04),cellH=ch*(wide?1.14:1.04);
  if(wide&&columns*cellW+(columns-1)*gap+2*margin>width){
   CGFloat factor=MAX(.1,(width-2*margin-(columns-1)*gap)/MAX(1,columns*cellW));scale*=factor;cw*=factor;ch*=factor;cellW*=factor;cellH*=factor;
  }
  NSInteger anchor=0;CGFloat fraction=0;
  if(self.layoutColumns>0&&self.layoutRowPitch>0&&self.expandedScroll){CGFloat row=MAX(0,self.expandedScroll.contentOffset.y)/self.layoutRowPitch;anchor=(NSInteger)floor(row)*self.layoutColumns;fraction=row-floor(row);}
  self.layoutColumns=columns;self.layoutRowPitch=cellH+gap;
  CGFloat contentHeight=2*margin+rows*cellH+(rows-1)*gap;
  CGFloat listHeight=MIN(available,contentHeight);
  self.bounds=CGRectMake(0,0,width,listHeight+extra);self.center=CGPointMake(CGRectGetMidX(safe),CGRectGetMidY(safe));
  if(!self.expandedScroll){self.expandedScroll=[UIScrollView new];self.expandedScroll.showsVerticalScrollIndicator=YES;[self addSubview:self.expandedScroll];}
  self.clipsToBounds=NO;self.expandedScroll.clipsToBounds=YES;self.expandedScroll.hidden=NO;self.expandedScroll.frame=CGRectMake(0,0,width,listHeight);self.expandedScroll.contentSize=CGSizeMake(width,contentHeight);
  // Each explicit expansion has a new seed. Keep it stable during ticks,
  // keyboard changes and geometry reflow. Slots are loose bounds, not a grid.
  BOOL reduce=UIAccessibilityIsReduceMotionEnabled();
  for(NSInteger j=0;j<n;j++){
   NSInteger i=(self.index+j)%n;UIView *v=self.cards[i];if(v.superview!=self.expandedScroll)[self.expandedScroll addSubview:v];
   v.transform=CGAffineTransformIdentity;v.hidden=NO;v.userInteractionEnabled=YES;v.bounds=CGRectMake(0,0,self.width,self.height);
   NSInteger row=j/columns,rowItems=MIN(columns,n-row*columns);
   NSInteger slot=(j%columns+(NSInteger)(self.layoutSeed%(uint32_t)rowItems))%rowItems;
   if(row%2&&rowItems>1)slot=rowItems-1-slot;
   CGFloat rowOrigin=(width-rowItems*cellW-(rowItems-1)*gap)/2;
   CGFloat x=rowOrigin+slot*(cellW+gap)+cellW/2;
   CGFloat dx=MangoDeckJitter(self.layoutSeed,i,1)*(wide?MIN(11,cellW*.08):6),dy=MangoDeckJitter(self.layoutSeed,i,2)*(wide?MIN(8,cellH*.075):6);
   CGFloat a=reduce?0:MangoDeckJitter(self.layoutSeed,i,3)*(wide?.13:.085),ss=scale*(.92+.07*MangoDeckJitter(self.layoutSeed,i,4));
   v.transform=CGAffineTransformScale(CGAffineTransformMakeRotation(a),ss,ss);
   CGFloat hw=MIN(width/2,v.frame.size.width/2+margin*.55),hh=MIN(contentHeight/2,v.frame.size.height/2+margin*.55);
   CGFloat y=margin+row*(cellH+gap)+cellH/2+dy;
   v.center=CGPointMake(MAX(hw,MIN(width-hw,x+dx)),MAX(hh,MIN(contentHeight-hh,y)));
  }
  CGFloat offset=(floor((double)MAX(0,MIN(anchor,n-1))/columns)+fraction)*(cellH+gap);self.expandedScroll.contentOffset=CGPointMake(0,MAX(0,MIN(offset,contentHeight-listHeight)));
  CGFloat buttonWidth=MIN(104,MAX(1,(width-24)/2));self.expandButton.frame=CGRectMake(width/2-6-buttonWidth,listHeight+5,buttonWidth,30);self.expandButton.hidden=NO;MangoDisclosureButton(self.expandButton,YES,YES);
  self.closeAllButton.frame=CGRectMake(width/2+6,listHeight+5,buttonWidth,30);self.closeAllButton.hidden=NO;[self bringSubviewToFront:self.expandButton];[self bringSubviewToFront:self.closeAllButton];[self updateExpandedCards];return;
 }
 self.expanded=NO;self.expandedVisibilityValid=NO;self.layoutColumns=0;self.layoutRowPitch=0;for(UIView *v in self.cards)if(v.superview!=self)[self addSubview:v];self.expandedScroll.hidden=YES;
 CGFloat factor=MIN(1,MIN((safe.size.width-16)/MAX(1,total),(safe.size.height-16)/MAX(1,self.height+extra)));factor=MAX(.1,factor);
 self.transform=CGAffineTransformIdentity;self.bounds=CGRectMake(0,0,total,self.height+extra);self.center=CGPointMake(CGRectGetMaxX(safe)-8-total*factor/2,MAX(CGRectGetMinY(safe)+(self.height+extra)*factor/2+8,MIN(CGRectGetMaxY(safe)-(self.height+extra)*factor/2-8,CGRectGetMidY(safe))));
 self.transform=CGAffineTransformMakeScale(factor,factor);self.expandButton.frame=CGRectMake(MAX(0,(total-190)/2),self.height+10,82,30);self.expandButton.hidden=n<=1;MangoDisclosureButton(self.expandButton,NO,YES);self.closeAllButton.frame=CGRectMake(MAX(0,(total-190)/2)+88,self.height+10,102,30);[self layoutDeck:0];
}
- (void)tick:(NSTimer *)timer{
 BOOL wasHidden=self.hidden;
 if(!self.moving&&self.superview){
  CGRect safe=MangoUIReminderViewport(self.superview);
  if(self.hidden||!CGRectEqualToRect(self.lastSafe,safe)){
   CGRect previous=self.lastSafe;BOOL animate=!self.hidden&&!self.expanded&&!UIAccessibilityIsReduceMotionEnabled()&&safe.size.width>=100&&safe.size.height>=100&&MangoReminderVerticalReflow(previous,safe);
   if(animate)[UIView animateWithDuration:.22 delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{[self reflow];} completion:nil];else [self reflow];
   if(!CGRectEqualToRect(previous,self.lastSafe))MangoDiagEvent(@"提醒卡片定位",[NSString stringWithFormat:@"备忘录#%@ · %@ → %@",MangoDiagID(self),NSStringFromCGRect(previous),NSStringFromCGRect(self.lastSafe)]);
  }
 }
 if(!MangoMemoOn()){self.diagCloseReason=@"总开关关闭";[self close];return;}
 if(self.expanded&&!self.moving)[self updateExpandedCards];
 CFTimeInterval now=CACurrentMediaTime();double elapsed=MAX(0,now-self.last);double dt=MangoGlobalReminderProcess()?elapsed:MIN(.3,elapsed);self.last=now;if(wasHidden)dt=0;
 BOOL preview=mangoMemoPreviewOpen||mangoMemoFileShareOpen;if(preview||self.wasPreview){dt=0;}self.wasPreview=preview;
 BOOL scrolling=NO;
 NSMutableArray<UIView *> *queue=[NSMutableArray array];
 if(self.index>=0&&self.index<(NSInteger)self.cards.count)[queue addObject:self.cards[self.index]];
 NSUInteger count=0;while(queue.count&&count++<180){UIView *v=queue.lastObject;[queue removeLastObject];if([v isKindOfClass:UIScrollView.class]){UIScrollView *sv=(UIScrollView *)v;if(sv.tracking||sv.dragging||sv.decelerating)scrolling=YES;}[queue addObjectsFromArray:v.subviews];}
 if(scrolling||self.contentScrolling||self.moving||self.heldTouches.count){[self resetCountdown];dt=0;}
 self.contentScrolling=scrolling;
 BOOL hostActive=MangoGlobalReminderProcess()?(self.window!=nil&&!self.window.hidden):UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
 BOOL running=!self.hidden&&!self.expanded&&!self.moving&&!self.heldTouches.count&&!scrolling&&!preview&&hostActive;
 if(!self.cards.count||self.index<0||self.index>=(NSInteger)self.cards.count)return;
 if(!self.diagRunningKnown||self.diagRunning!=running){self.diagRunningKnown=YES;self.diagRunning=running;MangoDiagEvent(@"备忘录倒计时",[NSString stringWithFormat:@"%@ count=%lu remaining=%.1f expanded=%d touch=%lu scroll=%d preview=%d",running?@"运行":@"暂停",(unsigned long)self.cards.count,self.remaining,self.expanded,(unsigned long)self.heldTouches.count,scrolling,preview]);}
 if(running)self.remaining=MAX(0,self.remaining-dt);
 NSString *clockText=[NSString stringWithFormat:@"%lds",(long)ceil(self.remaining)];
 for(NSUInteger i=0;i<self.times.count;i++){self.times[i]=@(self.remaining);UILabel *clock=self.clocks[i];if(!clock.hidden&&![clock.text isEqual:clockText])clock.text=clockText;}
 if(self.remaining<=0){self.diagCloseReason=@"倒计时结束";[self close];}else if(now-self.sessionWrite>.5)[self publishMemoSession];
}
- (void)layoutDeck:(CGFloat)dx{
 NSInteger n=self.cards.count;CGFloat progress=MIN(1,fabs(dx)/MAX(1,self.width*.65));
 for(NSInteger j=n-1;j>=0;j--){NSInteger i=(self.index+j)%n;UIView *v=self.cards[i];CGFloat depth=MIN(j,3);v.hidden=j>3;v.userInteractionEnabled=j==0;[self loadCard:i visible:j<=3];[self bringSubviewToFront:v];
 CGFloat x=depth*self.gap+MangoDeckJitter(self.layoutSeed,i,4)*2*depth,y=depth*4+MangoDeckJitter(self.layoutSeed,i,5)*2*depth,scale=1-depth*.045,angle=UIAccessibilityIsReduceMotionEnabled()?0:depth*MangoDeckJitter(self.layoutSeed,i,3)*.055;
 if(j==0){x+=dx;angle+=dx/self.width*.22;}
 else{x+=dx*.12;scale+=progress*.025;angle+=progress*.025;}
 v.center=CGPointMake(self.width/2+x,self.height/2+y);v.transform=CGAffineTransformScale(CGAffineTransformMakeRotation(angle),scale,scale);
 UIVisualEffectView *card=(UIVisualEffectView *)v;
 for(UIView *child in card.contentView.subviews)if([child.accessibilityIdentifier isEqualToString:@"MangoMemoCounter"]&&[child isKindOfClass:UILabel.class])((UILabel *)child).text=[NSString stringWithFormat:@"%ld/%ld",(long)i+1,(long)n];
 }
 if(n>0)MangoPrimaryVideo(self.cards[self.index]);self.expandButton.hidden=n<=1;self.closeAllButton.hidden=n<=1;if(self.expandButton)[self bringSubviewToFront:self.expandButton];if(self.closeAllButton)[self bringSubviewToFront:self.closeAllButton];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch{
 if(g.view==self)return YES;
 for(UIView *v=touch.view;v&&v!=g.view;v=v.superview)if([v isKindOfClass:UIControl.class]||[v isKindOfClass:UIScrollView.class])return NO;return self.expanded&&!self.moving;
}
- (void)tileDrag:(UIPanGestureRecognizer *)g{
 if(!self.expanded||self.closing)return;UIView *tile=g.view;UIView *host=tile.superview;if(!host)return;
 if(g.state==UIGestureRecognizerStateBegan){self.moving=YES;self.dragOrigin=tile.center;self.dragTransform=tile.transform;[host bringSubviewToFront:tile];self.expandedScroll.scrollEnabled=NO;[[[UIImpactFeedbackGenerator alloc]initWithStyle:UIImpactFeedbackStyleSoft] impactOccurred];if(self.theme>=5)MangoMagicBurst(tile,[g locationInView:tile]);}
 if(g.state==UIGestureRecognizerStateBegan||g.state==UIGestureRecognizerStateChanged){CGPoint d=[g translationInView:host];CGRect a=tile.window?[host convertRect:tile.window.bounds fromView:tile.window]:host.bounds;CGFloat edge=24,hw=MAX(0,tile.frame.size.width/2-edge),hh=MAX(0,tile.frame.size.height/2-edge);tile.center=CGPointMake(MAX(CGRectGetMinX(a)-hw,MIN(CGRectGetMaxX(a)+hw,self.dragOrigin.x+d.x)),MAX(CGRectGetMinY(a)-hh,MIN(CGRectGetMaxY(a)+hh,self.dragOrigin.y+d.y)));return;}
 [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:.4 delay:0 usingSpringWithDamping:.73 initialSpringVelocity:.2 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{tile.center=self.dragOrigin;tile.transform=self.dragTransform;} completion:^(BOOL done){self.moving=NO;self.expandedScroll.scrollEnabled=YES;self.last=CACurrentMediaTime();if(self.theme>=5)MangoMagicBurst(tile,CGPointMake(CGRectGetMidX(tile.bounds),CGRectGetMidY(tile.bounds)));}];
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g{if(g.view!=self)return self.expanded&&!self.moving;CGPoint v=[(UIPanGestureRecognizer *)g velocityInView:self];return !self.expanded&&self.items.count>1&&fabs(v.x)>fabs(v.y);}
- (void)pan:(UIPanGestureRecognizer *)g{
 CGFloat dx=[g translationInView:self].x;
 if(g.state==UIGestureRecognizerStateBegan||g.state==UIGestureRecognizerStateChanged){self.moving=YES;[self layoutDeck:dx];return;}
 if(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){
 BOOL change=g.state==UIGestureRecognizerStateEnded&&(fabs(dx)>self.width*.23||fabs([g velocityInView:self].x)>550);
 if(change&&self.cards.count){NSInteger n=self.cards.count;self.index=(self.index+(dx<0?1:n-1))%n;[self resetCountdown];}
 [UIView animateWithDuration:.34 delay:0 usingSpringWithDamping:.78 initialSpringVelocity:.4 options:UIViewAnimationOptionBeginFromCurrentState animations:^{[self layoutDeck:0];} completion:^(BOOL done){self.moving=NO;self.last=CACurrentMediaTime();}];
 }
}
@end
static void MangoMemoPreviewCountdown(void){
 UIView *view=mangoReminderBanner;
 if([view isKindOfClass:MangoMemoBanner.class]){
  MangoMemoBanner *b=(MangoMemoBanner *)view;
  [b.heldTouches removeAllObjects];b.last=CACurrentMediaTime();b.wasPreview=mangoMemoPreviewOpen||mangoMemoFileShareOpen;
  b.userInteractionEnabled=!b.wasPreview;
 if(!b.wasPreview){__weak MangoMemoBanner *weakBanner=b;dispatch_async(dispatch_get_main_queue(),^{MangoMemoBanner *live=weakBanner;if(!live||live.closing||!live.window||mangoReminderBanner!=live||mangoMemoPreviewOpen)return;
 MangoLocalVideoView *prior=mangoLocalVideoBeforePreview;mangoLocalVideoBeforePreview=nil;
 if(prior&&prior.window&&[prior isDescendantOfView:live]){[prior didMoveToWindow];MangoDiagEvent(@"本地媒体",@"预览关闭 · 重新绑定原卡片视频");}
 else if(live.index>=0&&live.index<(NSInteger)live.cards.count){NSMutableArray *q=[NSMutableArray arrayWithObject:live.cards[live.index]];while(q.count){UIView *v=q.lastObject;[q removeLastObject];if([v isKindOfClass:MangoLocalVideoView.class]){[(MangoLocalVideoView *)v didMoveToWindow];break;}[q addObjectsFromArray:v.subviews];}}
 });}
 }
}
static BOOL MangoMemoInteractionActive(void){
 MangoMemoBanner *b=(MangoMemoBanner *)mangoReminderBanner;
 return [b isKindOfClass:MangoMemoBanner.class]&&b.superview&&(b.expanded||b.moving||b.heldTouches.count>0);
}
static BOOL MangoMemoTouchEvent(UIEvent *event){
 UIView *view=mangoReminderBanner;
 if(![view isKindOfClass:MangoMemoBanner.class]||!view.superview||!view.window||event.type!=UIEventTypeTouches||mangoMemoPreviewOpen||mangoMemoFileShareOpen)return NO;
 MangoMemoBanner *b=(MangoMemoBanner *)view;if(b.closing)return YES;BOOL handled=NO;
 for(UITouch *touch in event.allTouches){
  BOOL tracked=[b.heldTouches containsObject:touch];
  UIView *hit=touch.view;BOOL inside=hit&&(hit==b||[hit isDescendantOfView:b]);
  if(touch.phase==UITouchPhaseBegan&&touch.window){
   BOOL sameScene=touch.window==b.window||(touch.window.windowScene&&touch.window.windowScene==b.window.windowScene);
   CGPoint point=[touch locationInView:b];
   if(sameScene&&inside&&CGRectContainsPoint(b.bounds,point)){[b.heldTouches addObject:touch];tracked=YES;[b resetCountdown];}
  }
  if(tracked){[b resetCountdown];if(inside)handled=YES;if(touch.phase==UITouchPhaseEnded||touch.phase==UITouchPhaseCancelled)[b.heldTouches removeObject:touch];}
 }
 return handled;
}
static void MangoMemoPopulateCard(MangoMemoBanner *banner, NSUInteger i, UIWindow *w){
 NSArray *items=banner.items;CGFloat width=banner.width,height=banner.height;
 if(i>=items.count||i>=banner.cards.count||!w)return;
 NSDictionary *m=items[i];UIVisualEffectView *card=(UIVisualEffectView *)banner.cards[i];
 CAGradientLayer *g=[CAGradientLayer layer];g.frame=card.bounds;g.colors=MangoMemoThemeColors(banner.theme);g.startPoint=CGPointMake(0,0);g.endPoint=CGPointMake(1,1);[card.contentView.layer insertSublayer:g atIndex:0];MangoMemoAnimateTheme(g,banner.theme);if(banner.theme>=5){card.clipsToBounds=NO;card.contentView.clipsToBounds=YES;card.contentView.layer.cornerRadius=card.layer.cornerRadius;g.cornerRadius=card.layer.cornerRadius;MangoMagicHalo(card,banner.theme,NO,YES);}else MangoMemoThemeOrnaments(card.contentView,banner.theme,card.bounds);
 UILabel *tag=MangoMemoLabel(banner.theme==1?@"୨୧ 小芒手账":banner.theme==2?@"✧ 小芒画廊":banner.theme==3?@"✦ 幻梦星海":banner.theme==4?@"◈ 浮光秘境":banner.theme>=5?MangoMagicNames(NO)[banner.theme-5]:@"♡ 小芒备忘录",11,YES);tag.frame=CGRectMake(10,7,MAX(1,width-84),22);tag.adjustsFontSizeToFitWidth=YES;tag.minimumScaleFactor=.7;tag.textAlignment=NSTextAlignmentLeft;[card.contentView addSubview:tag];
 UILabel *clock=banner.clocks[i];clock.hidden=banner.expanded;clock.frame=CGRectMake(width-70,7,34,22);clock.text=[NSString stringWithFormat:@"%lds",(long)ceil(banner.remaining)];[card.contentView addSubview:clock];
 UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];close.frame=CGRectMake(width-35,3,32,30);[close setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];close.tintColor=[UIColor colorWithRed:.65 green:.29 blue:.43 alpha:1];close.tag=i;close.accessibilityIdentifier=@"MangoMemoClose";[close addTarget:banner action:@selector(closeCard:) forControlEvents:UIControlEventTouchUpInside];[card.contentView addSubview:close];
 CGFloat y=banner.theme==1?44:banner.theme>=5?34+(banner.theme-5)%3*2:31,inner=width-20;
 if(banner.theme>=5){tag.textColor=MangoMagicInk(MangoMagicTheme(banner.theme,NO));tag.font=[UIFont systemFontOfSize:11 weight:UIFontWeightBold];tag.textAlignment=banner.theme==6||banner.theme==8?NSTextAlignmentCenter:NSTextAlignmentLeft;tag.frame=CGRectMake(14,8,MAX(1,width-88),22);}
 NSArray *allAttachments=MangoMemoAttachments(m);
 
 NSDictionary *album=nil,*contentAlbum=nil;NSMutableArray *visibleAttachments=[NSMutableArray array];
 for(NSDictionary *att in allAttachments){if([att[@"id"] isEqual:m[@"previewAttachmentID"]])album=att;if([att[@"id"] isEqual:m[@"contentAttachmentID"]])contentAlbum=att;if(![att[@"imageOnly"] boolValue]) [visibleAttachments addObject:att];}
 NSInteger imageMode=MangoMemoImageMode(m);BOOL contentOn=imageMode==2;
 if(contentOn&&contentAlbum)[visibleAttachments removeObject:contentAlbum];
 NSArray *attachments=visibleAttachments;
 BOOL backgroundOn=imageMode==1;
 if(backgroundOn){
 NSUInteger pick=(NSUInteger)MAX(0,MangoMemoSelectedPhoto(m)-1);
 UIImageView *bg=[[UIImageView alloc]initWithFrame:card.bounds];bg.contentMode=UIViewContentModeScaleAspectFill;bg.clipsToBounds=YES;bg.alpha=banner.theme>=5||banner.theme==2?1:.86;bg.userInteractionEnabled=NO;
 [card.contentView insertSubview:bg belowSubview:tag];[card.contentView.layer insertSublayer:g below:bg.layer];if(!album&&MangoMemoRandomMode(m)){bg.accessibilityIdentifier=@"MangoMemoRandomPhoto";bg.tag=(NSInteger)pick+1;}
 __weak UIImageView *weakBG=bg;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *photo=album?(MangoMemoIsVideo(album)?MangoMemoMediaThumb(album,0):MangoMemoThumbnail(album,800)):MangoMemoBuiltinPhoto(pick);dispatch_async(dispatch_get_main_queue(),^{UIImageView *imageView=weakBG;if(!imageView||([imageView.accessibilityIdentifier isEqual:@"MangoMemoRandomPhoto"]&&imageView.tag!=(NSInteger)pick+1))return;imageView.image=photo;for(UIView *v in imageView.superview.subviews)if([v isKindOfClass:UILabel.class]&&v.layer.shadowOpacity>.5)MangoReadableImage((UILabel *)v,photo);});});
 if(MangoMemoIsVideo(album))MangoMemoVideoIn(bg,album);
 UIView *veil=[[UIView alloc]initWithFrame:card.bounds];veil.backgroundColor=[UIColor colorWithWhite:1 alpha:banner.theme>=5?.16:banner.theme==2?.26:.30];veil.userInteractionEnabled=NO;[card.contentView insertSubview:veil aboveSubview:bg];
 }
 if(banner.theme>=5)MangoMagicAtmosphere(card.contentView,tag.layer,banner.theme,NO,YES);
 if(!attachments.count&&!contentOn){
  NSString *heading=[m[@"title"] isKindOfClass:NSString.class]?m[@"title"]:@"";
  NSString *body=[m[@"body"] isKindOfClass:NSString.class]?m[@"body"]:@"";
  UILabel *title=MangoMemoLabel(heading,15,YES),*detail=MangoMemoLabel(body,12,NO);
  CGFloat top=banner.theme==1?54:banner.theme==2?height*.38:banner.theme>=5?39+(banner.theme-5)*2:37,bottom=height-25,area=MAX(0,bottom-top),spacing=heading.length&&body.length?7:0;
  if(banner.theme>=5){title.textColor=MangoMagicInk(MangoMagicTheme(banner.theme,NO));title.font=[UIFont systemFontOfSize:banner.theme==5||banner.theme==8?16:15 weight:UIFontWeightSemibold];title.textAlignment=detail.textAlignment=banner.theme==5||banner.theme==7?NSTextAlignmentLeft:NSTextAlignmentCenter;}
  CGFloat titleH=heading.length?MIN(ceil([title sizeThatFits:CGSizeMake(inner,CGFLOAT_MAX)].height),body.length?MIN(42,area*.4):area):0;
  CGFloat detailH=body.length?MIN(ceil([detail sizeThatFits:CGSizeMake(inner,CGFLOAT_MAX)].height),MAX(0,area-titleH-spacing)):0;
  CGFloat start=top+MAX(0,(area-titleH-spacing-detailH)/2);
  if(banner.theme==1){title.textAlignment=NSTextAlignmentLeft;detail.textAlignment=NSTextAlignmentLeft;}if(banner.theme==2){UIView *glass=[[UIView alloc]initWithFrame:CGRectMake(6,top-5,width-12,MAX(0,bottom-top+10))];glass.backgroundColor=[UIColor colorWithWhite:1 alpha:.11];glass.layer.cornerRadius=16;glass.userInteractionEnabled=NO;[card.contentView addSubview:glass];}if(titleH>0){title.frame=CGRectMake(10,start,inner,titleH);if(backgroundOn||banner.theme>=5)MangoReadableLabel(title);[card.contentView addSubview:title];}
  if(detailH>0){detail.frame=CGRectMake(10,start+titleH+spacing,inner,detailH);if(backgroundOn||banner.theme>=5)MangoReadableLabel(detail);[card.contentView addSubview:detail];}
 }else{
 for(NSNumber *k in @[@0,@1]){NSString *t=k.boolValue?m[@"body"]:m[@"title"];if(!t.length)continue;UILabel *l=MangoMemoLabel(t,k.boolValue?12:15,!k.boolValue);l.numberOfLines=k.boolValue?2:1;CGFloat h=k.boolValue?30:19;l.frame=CGRectMake(10,y,inner,h);if(backgroundOn||banner.theme>=5)MangoReadableLabel(l);[card.contentView addSubview:l];y+=h;}
 CGFloat avail=MAX(25,height-y-23);UIScrollView *files=[[UIScrollView alloc]initWithFrame:CGRectMake(10,y,inner,avail)];files.clipsToBounds=YES;files.showsVerticalScrollIndicator=NO;[card.contentView addSubview:files];CGFloat fy=0;
 if(contentOn){
  CGFloat h=MIN(banner.theme==2?150:120,avail),iw=(MangoMemoIsVideo(contentAlbum)||banner.theme==2)?inner:MIN(inner,h);
  UIImageView *iv=[[UIImageView alloc]initWithFrame:CGRectMake((inner-iw)/2,0,iw,h)];iv.contentMode=UIViewContentModeScaleAspectFill;iv.clipsToBounds=YES;iv.layer.cornerRadius=banner.theme==1?4:12;if(banner.theme==1){iv.layer.borderColor=UIColor.whiteColor.CGColor;iv.layer.borderWidth=4;}[files addSubview:iv];
  NSUInteger pick=(NSUInteger)MAX(0,MangoMemoSelectedPhoto(m)-1);
  if(!contentAlbum&&MangoMemoRandomMode(m)){iv.accessibilityIdentifier=@"MangoMemoRandomPhoto";iv.tag=(NSInteger)pick+1;}__weak UIImageView *weakIV=iv;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *im=contentAlbum?(MangoMemoIsVideo(contentAlbum)?MangoMemoMediaThumb(contentAlbum,0):MangoMemoThumbnail(contentAlbum,800)):MangoMemoBuiltinPhoto(pick);dispatch_async(dispatch_get_main_queue(),^{UIImageView *image=weakIV;if(!image||([image.accessibilityIdentifier isEqual:@"MangoMemoRandomPhoto"]&&image.tag!=(NSInteger)pick+1))return;image.image=im;});});
  if(MangoMemoIsVideo(contentAlbum)){iv.contentMode=UIViewContentModeScaleAspectFit;iv.backgroundColor=[UIColor colorWithWhite:1 alpha:.20];MangoMemoVideoIn(iv,contentAlbum);UIButton *video=[UIButton buttonWithType:UIButtonTypeSystem];video.frame=iv.frame;[video setImage:[UIImage systemImageNamed:@"play.circle.fill"] forState:UIControlStateNormal];video.tintColor=UIColor.whiteColor;__weak UIWindow *vw=w;[video addAction:[UIAction actionWithHandler:^(UIAction *a){MangoMemoOpenVideo(vw,contentAlbum);}] forControlEvents:UIControlEventTouchUpInside];[files addSubview:video];}
  if(!MangoMemoIsVideo(contentAlbum)){
   UIButton *photoHit=[UIButton buttonWithType:UIButtonTypeCustom];photoHit.frame=iv.frame;photoHit.accessibilityLabel=@"打开照片预览";__weak UIWindow *ww=w;
   [photoHit addAction:[UIAction actionWithHandler:^(UIAction *x){if(contentAlbum)MangoMemoOpenImage(ww,contentAlbum);else MangoMemoOpenPicture(ww,weakIV.image?:MangoMemoBuiltinPhoto(pick));}] forControlEvents:UIControlEventTouchUpInside];[files addSubview:photoHit];
  }
  fy=h+4;
 }
 for(NSDictionary *att in attachments){UIImage *im=MangoMemoThumbnail(att,700);BOOL photo=im!=nil;if(!im)im=MangoMemoFileCard(att,m);CGFloat h=photo?MIN(108,MAX(54,avail-8)):MAX(1,MIN(MAX(54,avail-8),(inner-10)*174.0/288.0)),iw=photo?h:MAX(1,MIN(inner-10,h*288.0/174.0));UIButton *hit=[UIButton buttonWithType:UIButtonTypeCustom];hit.frame=CGRectMake((inner-iw)/2,fy+3,iw,h);hit.clipsToBounds=YES;hit.layer.cornerRadius=photo?10:0;UIImageView *iv=[[UIImageView alloc]initWithImage:im];iv.frame=photo?CGRectInset(hit.bounds,1,1):hit.bounds;iv.contentMode=photo?UIViewContentModeScaleAspectFill:UIViewContentModeScaleAspectFit;iv.clipsToBounds=YES;iv.layer.cornerRadius=photo?9:0;iv.userInteractionEnabled=NO;[hit addSubview:iv];
 if(photo){__weak UIImageView *weakIV=iv;dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{UIImage *square=MangoMemoSquare(im);dispatch_async(dispatch_get_main_queue(),^{weakIV.image=square;});});}
 __weak UIWindow *ww=w;[hit addAction:[UIAction actionWithHandler:^(UIAction *action){if(MangoMemoIsVideo(att))MangoMemoOpenVideo(ww,att);else if(photo)MangoMemoOpenImage(ww,att);else MangoMemoOpenFile(ww,att,nil);}] forControlEvents:UIControlEventTouchUpInside];[files addSubview:hit];fy+=h+7;}
 files.contentSize=CGSizeMake(inner,fy);
 }
 if(banner.theme==1){UIView *tape=[[UIView alloc]initWithFrame:CGRectMake((width-58)/2,2,58,13)];tape.backgroundColor=[UIColor colorWithRed:1 green:.72 blue:.68 alpha:.64];tape.layer.cornerRadius=4;tape.userInteractionEnabled=NO;tape.transform=CGAffineTransformMakeRotation(-.10);[card.contentView addSubview:tape];UIView *rule=[[UIView alloc]initWithFrame:CGRectMake(12,35,width-24,1)];rule.backgroundColor=[UIColor colorWithRed:.87 green:.60 blue:.58 alpha:.35];rule.userInteractionEnabled=NO;[card.contentView addSubview:rule];}
 if(backgroundOn){
  BOOL video=MangoMemoIsVideo(album);UIButton *open=[UIButton buttonWithType:UIButtonTypeCustom];
  CGFloat hit=MIN(72,MIN(width,height)*.40);open.frame=CGRectMake((width-hit)/2,(height-hit)/2,hit,hit);
  if(video){[open setImage:[UIImage systemImageNamed:@"play.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:25 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];open.tintColor=UIColor.whiteColor;}
  open.accessibilityLabel=video?@"播放卡片背景视频":@"点击照片中央预览";__weak UIWindow *ww=w;NSUInteger idx=(NSUInteger)MAX(0,MangoMemoSelectedPhoto(m)-1);
  [open addAction:[UIAction actionWithHandler:^(UIAction *x){if(MangoMemoIsVideo(album))MangoMemoOpenVideo(ww,album);else if(album)MangoMemoOpenImage(ww,album);else{UIView *owner=((UIButton *)x.sender).superview;UIImage *photo=nil;for(UIView *v in owner.subviews)if([v isKindOfClass:UIImageView.class]&&[v.accessibilityIdentifier isEqual:@"MangoMemoRandomPhoto"]){photo=((UIImageView *)v).image;break;}MangoMemoOpenPicture(ww,photo?:MangoMemoBuiltinPhoto(idx));}}] forControlEvents:UIControlEventTouchUpInside];
  // Do not steal touches from attachment scroll views or close controls.
  UIView *above=nil;for(UIView *v in card.contentView.subviews)if([v isKindOfClass:UIScrollView.class]){above=v;break;}
  if(above&&[above isKindOfClass:UIScrollView.class])[card.contentView insertSubview:open belowSubview:above];else [card.contentView addSubview:open];
  [card.contentView bringSubviewToFront:close];
 }
 UILabel *counter=MangoMemoLabel([NSString stringWithFormat:@"%lu/%lu",(unsigned long)i+1,(unsigned long)items.count],10,YES);counter.accessibilityIdentifier=@"MangoMemoCounter";counter.frame=CGRectMake(0,height-21,width,17);[card.contentView addSubview:counter];
}
static BOOL MangoGameMemoAllowed(NSArray *items){
 if(!MangoGameQuiet(YES))return YES;
 if([[MangoCareStore shared] boolForKey:@"MangoMemoGameUrgentOff"])return NO;
 for(NSDictionary *item in items)if(![item[@"urgent"] boolValue])return NO;
 return items.count>0;
}
static BOOL MangoMemoShow(UIWindow *w,NSArray *items){
 if(!MangoGameMemoAllowed(items))return NO;
 if(MangoMemoShared()){if(!MangoGlobalReminderProcess())return NO;w=MangoGlobalReminderHost();}
 if(!w||w.hidden||!items.count||mangoReminderBanner.superview||mangoMemoPreviewOpen||mangoMemoFileShareOpen||MangoControlSettingsBlocks()||(!MangoGlobalReminderProcess()&&UIApplication.sharedApplication.applicationState!=UIApplicationStateActive))return NO;
 CGRect safe=MangoUIReminderViewport(w);CGFloat extra=items.count>1?40:0;NSInteger theme=mangoMemoResumeSession?MAX(0,MIN(9,[mangoMemoResumeSession[@"theme"] integerValue])):MangoMemoTheme();CGFloat width=MIN(theme==1?244:theme==2?232:218,safe.size.width-85),height=MIN(theme==1?190:theme==2?258:220,safe.size.height-35-extra);if(width<130||height<130)return NO;
 NSMutableArray *resolved=[NSMutableArray arrayWithCapacity:items.count];NSMutableArray<NSNumber *> *pool=[NSMutableArray array];for(NSInteger p=1;p<=(NSInteger)MangoMemoPhotoCount;p++)[pool addObject:@(p)];for(NSDictionary *m in items){NSMutableDictionary *copy=[m mutableCopy];if(!mangoMemoResumeSession&&MangoMemoRandomMode(m)){NSInteger p=MangoMemoRandomPhoto(m,YES);if(pool.count&&![pool containsObject:@(p)])p=[pool[arc4random_uniform((uint32_t)pool.count)] integerValue];[pool removeObject:@(p)];copy[@"MangoResolvedPhoto"]=@(p);}[resolved addObject:copy];}items=resolved;
 CGFloat gap=items.count<=1?0:items.count==2?22:items.count==3?15:8,peek=gap*MIN(3,items.count-1),total=width+peek;
 MangoMemoBanner *banner=[MangoMemoBanner new];banner.sessionID=mangoMemoResumeSession[@"id"]?:NSUUID.UUID.UUIDString;banner.heldTouches=[NSHashTable weakObjectsHashTable];banner.items=items;banner.cards=[NSMutableArray array];banner.clocks=[NSMutableArray array];banner.times=[NSMutableArray array];banner.width=width;banner.height=height;banner.gap=gap;banner.theme=theme;banner.layoutSeed=[mangoMemoResumeSession[@"layoutSeed"] unsignedIntValue]?:MangoDeckNextSeed(0);
 CGFloat right=10;banner.frame=CGRectMake(MAX(CGRectGetMinX(safe)+8,CGRectGetMaxX(safe)-right-total),MAX(CGRectGetMinY(safe)+8,MIN(CGRectGetMaxY(safe)-height-extra-8,CGRectGetMinY(safe)+safe.size.height*.43-height/2)),total,height+extra);
 for(NSUInteger i=0;i<items.count;i++){
 UIVisualEffectView *card=[[UIVisualEffectView alloc]initWithEffect:nil];card.frame=CGRectMake(peek,0,width,height);card.layer.cornerRadius=theme==1?12:theme==2?30:22;card.clipsToBounds=YES;card.layer.borderWidth=theme==1?2:1;card.layer.borderColor=UIColor.whiteColor.CGColor;[banner addSubview:card];[banner.cards addObject:card];UIPanGestureRecognizer *drag=[[UIPanGestureRecognizer alloc]initWithTarget:banner action:@selector(tileDrag:)];drag.delegate=banner;drag.maximumNumberOfTouches=1;[card addGestureRecognizer:drag];[banner.clocks addObject:MangoMemoLabel(@"",11,YES)];[banner.times addObject:@(MangoMemoSeconds())];
 }
 if(items.count>1){
 UIButton *all=[UIButton buttonWithType:UIButtonTypeSystem];all.frame=CGRectMake((total-104)/2,height+10,104,30);all.backgroundColor=[UIColor colorWithRed:1 green:.91 blue:.96 alpha:.95];all.layer.cornerRadius=15;all.layer.borderWidth=.7;all.layer.borderColor=UIColor.whiteColor.CGColor;all.tintColor=[UIColor colorWithRed:.59 green:.22 blue:.39 alpha:1];[all setTitle:@"×  全部关闭" forState:UIControlStateNormal];[all setTitleColor:all.tintColor forState:UIControlStateNormal];all.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];all.accessibilityLabel=@"关闭全部备忘录提醒";[all addTarget:banner action:@selector(closeAll:) forControlEvents:UIControlEventTouchUpInside];[banner addSubview:all];banner.closeAllButton=all;
 UIButton *exp=[UIButton buttonWithType:UIButtonTypeSystem];exp.backgroundColor=all.backgroundColor;exp.layer.cornerRadius=15;exp.layer.borderWidth=.7;exp.layer.borderColor=UIColor.whiteColor.CGColor;exp.tintColor=all.tintColor;exp.titleLabel.font=all.titleLabel.font;MangoDisclosureButton(exp,NO,YES);[exp addTarget:banner action:@selector(toggleExpanded:) forControlEvents:UIControlEventTouchUpInside];[banner addSubview:exp];banner.expandButton=exp;
 }
 UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc]initWithTarget:banner action:@selector(pan:)];pan.delegate=banner;[banner addGestureRecognizer:pan];
 banner.remaining=mangoMemoResumeSession?MAX(.1,[mangoMemoResumeSession[@"remaining"] doubleValue]):MangoMemoSeconds();banner.expanded=[mangoMemoResumeSession[@"expanded"] boolValue];banner.index=MAX(0,MIN((NSInteger)items.count-1,[mangoMemoResumeSession[@"index"] integerValue]));
 if(!mangoMemoResumeSession){int fd=MangoMemoSessionLock();if(fd<0)return NO;NSDictionary *old=[NSDictionary dictionaryWithContentsOfFile:MangoMemoSessionPath()];BOOL ok=!old&&MangoMemoSessionSave([banner memoPayload]);MangoMemoSessionUnlock(fd);if(!ok)return NO;}
 if(MangoGameQuiet(YES)){
  banner.userInteractionEnabled=NO;
  for(UIView *card in banner.cards){card.layer.borderColor=UIColor.systemRedColor.CGColor;card.layer.borderWidth=2;}
 }
 [w addSubview:banner];[banner reflow];if(banner.expanded&&mangoMemoResumeSession){CGFloat y=MAX(0,MIN([mangoMemoResumeSession[@"offset"] doubleValue],banner.expandedScroll.contentSize.height-banner.expandedScroll.bounds.size.height));banner.expandedScroll.contentOffset=CGPointMake(0,y);[banner updateExpandedCards];}mangoReminderBanner=banner;MangoDiagEvent(@"备忘录提醒",[NSString stringWithFormat:@"卡片#%@ 显示 count=%lu duration=%ld · %@",MangoDiagID(banner),(unsigned long)items.count,(long)MangoMemoSeconds(),MangoDiagWindow(w)]);MangoDiagEvent(@"横竖屏提醒",[NSString stringWithFormat:@"备忘录 · orientation=%ld · bounds=%@ · safe=%@",(long)MangoUIWindowOrientation(w),NSStringFromCGRect(w.bounds),NSStringFromCGRect(safe)]);banner.last=CACurrentMediaTime();for(UILabel *l in banner.clocks)l.text=[NSString stringWithFormat:@"%lds",(long)ceil(banner.remaining)];banner.timer=[NSTimer timerWithTimeInterval:.1 target:banner selector:@selector(tick:) userInfo:nil repeats:YES];[NSRunLoop.mainRunLoop addTimer:banner.timer forMode:NSRunLoopCommonModes];return YES;
}
static void MangoMemoDetachSession(BOOL save){
 if(![mangoReminderBanner isKindOfClass:MangoMemoBanner.class])return;MangoMemoBanner *b=(MangoMemoBanner *)mangoReminderBanner;if(save)[b publishMemoSession];[b.timer invalidate];b.timer=nil;[b removeFromSuperview];if(mangoReminderBanner==b)mangoReminderBanner=nil;[mangoLocalVideo stopVideo];MangoDiagEvent(@"备忘录提醒",@"本地卡片交接 · 保留全局会话");
}
static void MangoMemoResumeGlobal(UIWindow *w,BOOL front){
 MangoMemoBanner *local=[mangoReminderBanner isKindOfClass:MangoMemoBanner.class]?(MangoMemoBanner *)mangoReminderBanner:nil;
 if(!front){if(local)MangoMemoDetachSession(YES);return;}
 if(!w||w.hidden)return;int fd=MangoMemoSessionLock();if(fd<0)return;NSDictionary *s=[NSDictionary dictionaryWithContentsOfFile:MangoMemoSessionPath()];
 if(!MangoMemoOn()||!s||[s[@"remaining"] doubleValue]<=0){if(s)[NSFileManager.defaultManager removeItemAtPath:MangoMemoSessionPath() error:nil];MangoMemoSessionUnlock(fd);if(local)MangoMemoDetachSession(NO);return;}
 if(!MangoGameMemoAllowed(s[@"items"])){
  [NSFileManager.defaultManager removeItemAtPath:MangoMemoSessionPath() error:nil];
  MangoMemoSessionUnlock(fd);if(local)MangoMemoDetachSession(NO);return;
 }
 if(local&&[s[@"id"] isEqual:local.sessionID]&&[s[@"owner"] isEqual:MangoMemoSessionOwner()]&&local.window&&!local.window.hidden&&local.window.windowScene==w.windowScene){MangoMemoSessionUnlock(fd);return;}
 if(local)MangoMemoDetachSession(NO);
 if(mangoReminderBanner.superview||mangoMemoPreviewOpen||mangoMemoFileShareOpen||MangoControlSettingsBlocks()){MangoMemoSessionUnlock(fd);return;}
 NSMutableDictionary *p=[s mutableCopy];CFTimeInterval now=CACurrentMediaTime(),stamp=[s[@"stamp"] doubleValue];double remaining=[s[@"remaining"] doubleValue];if(![s[@"hold"] boolValue]&&![s[@"expanded"] boolValue]&&stamp>0&&now>=stamp)remaining-=now-stamp;if(remaining<=0){[NSFileManager.defaultManager removeItemAtPath:MangoMemoSessionPath() error:nil];MangoMemoSessionUnlock(fd);return;}p[@"remaining"]=@(remaining);p[@"owner"]=MangoMemoSessionOwner();p[@"stamp"]=@(now);mangoMemoResumeSession=p;BOOL shown=MangoMemoShow(w,p[@"items"]);mangoMemoResumeSession=nil;if(shown){MangoMemoSessionSave(p);MangoDiagEvent(@"备忘录提醒",@"全局会话接续 · 不重新触发提醒");}MangoMemoSessionUnlock(fd);
}
static void MangoMemoStartTest(void){if(MangoMemoShared()&&!MangoGlobalReminderProcess()){notify_post("com.mango.scroll.memo.global.test.v1");return;}mangoMemoTestQueue=[NSMutableArray arrayWithObject:@"all"];mangoMemoNextCheck=0;}
// Atomically claim due reminders in the same shared store lock used by CRUD.
// This avoids two injected processes delivering the same scheduled occurrence.
static NSArray *MangoMemoClaimDue(NSMutableDictionary *claimed,NSString *root){
 BOOL quiet=MangoGameQuiet(YES);
 if(MangoMemoShared())MangoApplyStoreAccess();
 int fd=open([[root stringByAppendingPathComponent:@"store.lock"] fileSystemRepresentation],O_CREAT|O_RDWR|O_NOFOLLOW,0600);
 if(fd<0)return @[];
 if(flock(fd,LOCK_EX|LOCK_NB)!=0){close(fd);return @[];}
 NSString *path=[root stringByAppendingPathComponent:@"settings.plist"];NSMutableDictionary *p=[[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy];NSMutableArray *due=[NSMutableArray array];
 if(p&&(![p[@"MangoMemoOn"] isKindOfClass:NSNumber.class]||[p[@"MangoMemoOn"] boolValue])&&[p[@"MangoMemoItems"] isKindOfClass:NSArray.class]){
 NSTimeInterval now=NSDate.date.timeIntervalSince1970;
 id globalValue=p[@"MangoMemoGlobalDate"],delivered=p[@"MangoMemoGlobalDelivered"];
 NSTimeInterval global=[globalValue isKindOfClass:NSNumber.class]?[globalValue doubleValue]:0;
 BOOL globalDue=global>0&&global<=now&&(![delivered isKindOfClass:NSNumber.class]||[delivered doubleValue]!=global);
 BOOL usedGlobal=NO,deferred=NO;
 NSDictionary *partial=[p[@"MangoMemoPartial"] isKindOfClass:NSDictionary.class]?p[@"MangoMemoPartial"]:nil;
 NSMutableArray *sent=[NSMutableArray array];
 if([partial[@"date"] doubleValue]==global&&[partial[@"ids"] isKindOfClass:NSArray.class])[sent addObjectsFromArray:partial[@"ids"]];
 for(id raw in p[@"MangoMemoItems"]){
 if(![raw isKindOfClass:NSDictionary.class])continue;NSDictionary *item=raw;
 if(![item[@"id"] isKindOfClass:NSString.class]||[item[@"off"] boolValue])continue;
 BOOL allow=!quiet||(![p[@"MangoMemoGameUrgentOff"] boolValue]&&[item[@"urgent"] boolValue]&&!due.count);
 NSTimeInterval t=[item[@"remindAt"] doubleValue];if(t>0){
 if(!allow)continue;
 NSString *key=[@"MangoMemoDelivered." stringByAppendingString:item[@"id"]];id prior=p[key];
 if(t<=now&&(![prior isKindOfClass:NSNumber.class]||[prior doubleValue]!=t)){[due addObject:item];claimed[key]=@[@(t),prior?:NSNull.null];p[key]=@(t);}
 }else if(globalDue){
  if([sent containsObject:item[@"id"]]){usedGlobal=YES;continue;}
  if(!allow){deferred=YES;continue;}
  [due addObject:item];[sent addObject:item[@"id"]];usedGlobal=YES;
 }
 }
 if(usedGlobal&&deferred&&due.count){
  NSDictionary *next=@{@"date":@(global),@"ids":sent};
  claimed[@"MangoMemoPartial"]=@[next,p[@"MangoMemoPartial"]?:NSNull.null];p[@"MangoMemoPartial"]=next;
 }
 if(usedGlobal&&!deferred){claimed[@"MangoMemoGlobalDelivered"]=@[@(global),delivered?:NSNull.null];p[@"MangoMemoGlobalDelivered"]=@(global);}
 if(claimed.count&&![p writeToFile:path atomically:YES]){[claimed removeAllObjects];[due removeAllObjects];}
 }
 flock(fd,LOCK_UN);close(fd);return due;
}
static void MangoMemoRollbackClaim(NSDictionary *claimed,NSString *root){
 if(!claimed.count)return;
 int fd=open([[root stringByAppendingPathComponent:@"store.lock"] fileSystemRepresentation],O_RDWR|O_NOFOLLOW);if(fd<0)return;
 if(flock(fd,LOCK_EX|LOCK_NB)!=0){close(fd);return;}
 NSString *path=[root stringByAppendingPathComponent:@"settings.plist"];NSMutableDictionary *p=[[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy];
 if(p){for(NSString *key in claimed){NSArray *pair=claimed[key];if([p[key] isEqual:pair[0]]){if(pair[1]==NSNull.null)[p removeObjectForKey:key];else p[key]=pair[1];}}[p writeToFile:path atomically:YES];}
 flock(fd,LOCK_UN);close(fd);
}
static void MangoMemoTick(UIWindow *w){
 if(MangoMemoShared()){if(!MangoGlobalReminderProcess())return;w=MangoGlobalReminderHost();}
 if(!w||w.hidden||MangoControlSettingsBlocks()||mangoMemoPreviewOpen||mangoMemoFileShareOpen||mangoReminderBanner.superview||(!MangoGlobalReminderProcess()&&(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||(w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)))||MangoKeyboardVisibleIn(w))return;
 CFTimeInterval now=CACurrentMediaTime();if(now<mangoMemoNextCheck)return;mangoMemoNextCheck=now+.5;
 if(!MangoMemoOn()){[mangoMemoTestQueue removeAllObjects];return;}
 NSArray *items=MangoMemoEnabled();if(!items.count){[mangoMemoTestQueue removeAllObjects];return;}
 if(mangoMemoTestQueue.count&&!MangoGameQuiet(YES)){if(MangoMemoShow(w,items))[mangoMemoTestQueue removeAllObjects];return;}
 BOOL pending=MangoMemoGlobalDue();NSTimeInterval nowDate=NSDate.date.timeIntervalSince1970;
 for(NSDictionary *item in items){NSTimeInterval t=[item[@"remindAt"] doubleValue];if(t>0&&t<=nowDate&&[[MangoCareStore shared] doubleForKey:[@"MangoMemoDelivered." stringByAppendingString:item[@"id"]]]!=t){pending=YES;break;}}
 if(!pending)return;
 CGRect safe=MangoUIReminderViewport(w);if(safe.size.width<215||safe.size.height<165)return;
 NSMutableDictionary *claimed=[NSMutableDictionary dictionary];NSString *root=MangoMemoStorageRoot();
 NSArray *due=MangoMemoClaimDue(claimed,root);if(due.count&&!MangoMemoShow(w,due))MangoMemoRollbackClaim(claimed,root);
}

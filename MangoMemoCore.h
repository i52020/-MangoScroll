// Local-only memo attachments and non-interactive reminder presentation.
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
static __weak UIView *mangoReminderBanner;
static NSMutableArray<NSString *> *mangoMemoTestQueue;
static BOOL mangoMemoPreviewOpen=NO,mangoMemoSettingsOpen=NO,mangoMemoFileShareOpen=NO;
static CFTimeInterval mangoMemoNextCheck=0;
static NSString *MangoMemoRoot(void){
 NSString *p=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/MangoScroll/Memos"];
 return p;
}
static NSArray *MangoMemoItems(void){
 id a=[NSUserDefaults.standardUserDefaults objectForKey:@"MangoMemoItems"];
 if(![a isKindOfClass:NSArray.class])return @[];
 NSMutableArray *out=[NSMutableArray array];
 for(id item in a)if([item isKindOfClass:NSDictionary.class]&&[item[@"id"] isKindOfClass:NSString.class]&&out.count<10)[out addObject:item];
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
static UIImage *MangoMemoThumbnail(NSDictionary *a,NSUInteger maxPixel){
 NSURL *u=MangoMemoURL(a);if(!u)return nil;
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
 NSString *ext=[a[@"name"] pathExtension].lowercaseString;
 if([@[@"deb",@"ipa",@"tipa",@"pkg",@"apk"] containsObject:ext])return @"安装包";
 if([@[@"zip",@"rar",@"7z",@"tar",@"gz",@"xz",@"bz2"] containsObject:ext])return @"压缩文件";
 if([@[@"pdf",@"txt",@"doc",@"docx",@"xls",@"xlsx",@"ppt",@"pptx",@"rtf",@"md"] containsObject:ext])return @"文档";
 return @"文件附件";
}
static NSString *MangoMemoFileSymbol(NSDictionary *a){
 NSString *kind=MangoMemoFileKind(a);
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
  CGContextDrawLinearGradient(c,gradient,CGPointMake(16,0),CGPointMake(size.width,size.height),0);CGGradientRelease(gradient);CGColorSpaceRelease(space);CGContextRestoreGState(c);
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
 UIViewController *vc=w.rootViewController;while(vc.presentedViewController&&!vc.presentedViewController.isBeingDismissed)vc=vc.presentedViewController;
 if(!vc||vc.isBeingDismissed||vc.presentedViewController)return NO;
 if(mangoDisplayLink)stop();
 UIActivityViewController *activity=[[UIActivityViewController alloc]initWithActivityItems:@[u] applicationActivities:nil];
 activity.popoverPresentationController.sourceView=anchor.window?anchor:vc.view;
 activity.popoverPresentationController.sourceRect=activity.popoverPresentationController.sourceView.bounds;
 mangoMemoFileShareOpen=YES;
 activity.completionWithItemsHandler=^(UIActivityType type,BOOL completed,NSArray *returnedItems,NSError *error){mangoMemoFileShareOpen=NO;};
 [vc presentViewController:activity animated:YES completion:nil];return YES;
}
static NSInteger MangoMemoSeconds(void){NSInteger n=[NSUserDefaults.standardUserDefaults integerForKey:@"MangoMemoSeconds"];return n>=1&&n<=60?n:5;}
static NSArray *MangoMemoEnabled(void){NSMutableArray *a=[NSMutableArray array];for(NSDictionary *m in MangoMemoItems())if(![m[@"off"] boolValue])[a addObject:m];return a;}
static UILabel *MangoMemoLabel(NSString *text,CGFloat size,BOOL bold){
 UILabel *l=[UILabel new];l.text=text;l.numberOfLines=0;l.textAlignment=NSTextAlignmentCenter;l.font=[UIFont systemFontOfSize:size weight:bold?UIFontWeightSemibold:UIFontWeightMedium];l.textColor=[UIColor colorWithRed:.40 green:.19 blue:.31 alpha:1];l.lineBreakMode=NSLineBreakByTruncatingTail;return l;
}
static NSTimeInterval MangoMemoDate(NSDictionary *m){return [m[@"remindAt"] doubleValue];}
static BOOL MangoMemoDelivered(NSDictionary *m){return MangoMemoDate(m)>0&&[m[@"deliveredAt"] doubleValue]==MangoMemoDate(m);}
static NSString *MangoMemoDateText(NSDictionary *m){
 NSTimeInterval t=MangoMemoDate(m);if(t<=0)return @"未设置提醒时间";
 NSDateFormatter *f=[NSDateFormatter new];f.locale=[NSLocale localeWithLocaleIdentifier:@"zh_CN"];f.dateFormat=@"yyyy-MM-dd HH:mm";
 NSString *s=[f stringFromDate:[NSDate dateWithTimeIntervalSince1970:t]];return MangoMemoDelivered(m)?[s stringByAppendingString:@" · 已提醒"]:s;
}
static void MangoMemoSetSelected(NSString *ident,BOOL on,BOOL all){
 NSMutableArray *items=[MangoMemoItems() mutableCopy];for(NSUInteger i=0;i<items.count;i++){
  NSDictionary *m=items[i];if(!all&&![m[@"id"] isEqual:ident])continue;
  NSMutableDictionary *a=[m mutableCopy];a[@"off"]=@(!on);items[i]=a;
 }
 [NSUserDefaults.standardUserDefaults setObject:items forKey:@"MangoMemoItems"];
}
static NSArray *MangoMemoDue(void){
 NSMutableArray *a=[NSMutableArray array];NSTimeInterval now=NSDate.date.timeIntervalSince1970;
 for(NSDictionary *m in MangoMemoEnabled())if(MangoMemoDate(m)>0&&MangoMemoDate(m)<=now&&!MangoMemoDelivered(m))[a addObject:m];
 [a sortUsingComparator:^NSComparisonResult(NSDictionary *x,NSDictionary *y){return [@(MangoMemoDate(x)) compare:@(MangoMemoDate(y))];}];return a;
}
static void MangoMemoMarkDelivered(NSDictionary *memo){
 NSMutableArray *items=[MangoMemoItems() mutableCopy];
 for(NSUInteger i=0;i<items.count;i++){NSDictionary *m=items[i];if(![m[@"id"] isEqual:memo[@"id"]]||MangoMemoDate(m)!=MangoMemoDate(memo))continue;NSMutableDictionary *a=[m mutableCopy];a[@"deliveredAt"]=@(MangoMemoDate(m));items[i]=a;break;}
 [NSUserDefaults.standardUserDefaults setObject:items forKey:@"MangoMemoItems"];
}
static NSString *MangoMemoDiagnostics(void){
 NSArray *items=MangoMemoItems(),*enabled=MangoMemoEnabled();NSDictionary *next=nil;NSUInteger missing=0;
 for(NSDictionary *m in enabled)if(MangoMemoDate(m)>0&&!MangoMemoDelivered(m)&&(!next||MangoMemoDate(m)<MangoMemoDate(next)))next=m;
 for(NSDictionary *m in items)for(NSDictionary *a in MangoMemoAttachments(m)){NSURL *u=MangoMemoURL(a);if(!u||![NSFileManager.defaultManager fileExistsAtPath:u.path])missing++;}
 return [NSString stringWithFormat:@"\n备忘录：%@ · %lu/10 · 勾选 %lu\n下次提醒：%@\n待提醒：%lu · 测试队列：%lu\n附件：%@ · 图片预览：%@",[NSUserDefaults.standardUserDefaults boolForKey:@"MangoMemoOn"]?@"已启用":@"已关闭",(unsigned long)items.count,(unsigned long)enabled.count,next?MangoMemoDateText(next):@"无",(unsigned long)MangoMemoDue().count,(unsigned long)mangoMemoTestQueue.count,missing?[NSString stringWithFormat:@"%lu 个缺失",(unsigned long)missing]:@"正常",mangoMemoPreviewOpen?@"打开":@"未打开"];
}
@interface MangoMemoImagePreview : UIViewController <UIScrollViewDelegate>
@property(nonatomic,strong) UIImage *image;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIImageView *picture;
@property(nonatomic) CGSize lastSize;
@end
@implementation MangoMemoImagePreview
- (void)viewDidLoad{
 [super viewDidLoad];self.view.backgroundColor=[UIColor colorWithWhite:.045 alpha:1];
 self.scroll=[UIScrollView new];self.scroll.delegate=self;self.scroll.minimumZoomScale=1;self.scroll.maximumZoomScale=5;self.scroll.showsHorizontalScrollIndicator=NO;self.scroll.showsVerticalScrollIndicator=NO;self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[self.view addSubview:self.scroll];
 self.picture=[[UIImageView alloc]initWithImage:self.image];self.picture.contentMode=UIViewContentModeScaleAspectFit;[self.scroll addSubview:self.picture];
 UITapGestureRecognizer *tap=[[UITapGestureRecognizer alloc]initWithTarget:self action:@selector(doubleTap:)];tap.numberOfTapsRequired=2;[self.scroll addGestureRecognizer:tap];
 UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];close.translatesAutoresizingMaskIntoConstraints=NO;[close setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];close.tintColor=[UIColor colorWithRed:1 green:.81 blue:.90 alpha:1];close.accessibilityLabel=@"关闭图片预览";[close addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:close];
 [NSLayoutConstraint activateConstraints:@[[close.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],[close.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-12],[close.widthAnchor constraintEqualToConstant:48],[close.heightAnchor constraintEqualToConstant:48]]];
}
- (void)viewDidLayoutSubviews{
 [super viewDidLayoutSubviews];CGRect safe=UIEdgeInsetsInsetRect(self.view.bounds,self.view.safeAreaInsets);self.scroll.frame=safe;
 if(CGSizeEqualToSize(self.lastSize,safe.size))return;self.lastSize=safe.size;[self.scroll setZoomScale:1 animated:NO];
 CGFloat scale=MIN(safe.size.width/MAX(1,self.image.size.width),safe.size.height/MAX(1,self.image.size.height));CGSize size=CGSizeMake(self.image.size.width*scale,self.image.size.height*scale);
 self.picture.frame=(CGRect){CGPointZero,size};self.scroll.contentSize=size;[self scrollViewDidZoom:self.scroll];
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView{return self.picture;}
- (void)scrollViewDidZoom:(UIScrollView *)scrollView{CGSize b=scrollView.bounds.size,c=scrollView.contentSize;CGFloat x=MAX(0,(b.width-c.width)/2),y=MAX(0,(b.height-c.height)/2);scrollView.contentInset=UIEdgeInsetsMake(y,x,y,x);}
- (void)doubleTap:(UITapGestureRecognizer *)g{
 if(self.scroll.zoomScale>1.01){[self.scroll setZoomScale:1 animated:YES];return;}
 CGPoint p=[g locationInView:self.picture];CGFloat z=3;CGSize b=self.scroll.bounds.size;[self.scroll zoomToRect:CGRectMake(p.x-b.width/(2*z),p.y-b.height/(2*z),b.width/z,b.height/z) animated:YES];
}
- (void)close{[self dismissViewControllerAnimated:YES completion:^{mangoMemoPreviewOpen=NO;}];}
- (void)viewDidDisappear:(BOOL)animated{[super viewDidDisappear:animated];if(self.isBeingDismissed||!self.presentingViewController)mangoMemoPreviewOpen=NO;}
@end
static BOOL MangoMemoOpenImage(UIWindow *w,NSDictionary *a){
 if(!w||mangoMemoPreviewOpen)return NO;UIImage *image=MangoMemoThumbnail(a,4096);if(!image)return NO;
 UIViewController *vc=w.rootViewController;while(vc.presentedViewController&&!vc.presentedViewController.isBeingDismissed)vc=vc.presentedViewController;
 if(!vc||vc.isBeingDismissed||vc.presentedViewController)return NO;
 if(mangoDisplayLink)stop();
 MangoMemoImagePreview *p=[MangoMemoImagePreview new];p.image=image;p.modalPresentationStyle=UIModalPresentationFullScreen;mangoMemoPreviewOpen=YES;[vc presentViewController:p animated:YES completion:nil];return YES;
}
@interface MangoMemoBanner : UIVisualEffectView
@end
@implementation MangoMemoBanner
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event{
 UIView *v=[super hitTest:point withEvent:event];for(UIView *p=v;p&&p!=self;p=p.superview)if([p isKindOfClass:UIControl.class])return p;return nil;
}
@end
static BOOL MangoMemoShow(UIWindow *w,NSDictionary *m){
 if(!w||!m||mangoReminderBanner.superview||mangoMemoPreviewOpen||mangoMemoFileShareOpen||mangoMemoSettingsOpen||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
 CGRect safe=UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets);CGFloat width=MIN(320,safe.size.width-32),cap=MIN(620,safe.size.height-24);if(width<100||cap<100)return NO;
 UIVisualEffectView *card=[[MangoMemoBanner alloc]initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialLight]];
 card.layer.cornerRadius=26;card.layer.cornerCurve=kCACornerCurveContinuous;card.clipsToBounds=YES;card.userInteractionEnabled=YES;card.layer.borderWidth=1;card.layer.borderColor=[UIColor colorWithWhite:1 alpha:.85].CGColor;
 CAGradientLayer *g=[CAGradientLayer layer];g.colors=@[(id)[UIColor colorWithRed:1 green:.97 blue:.98 alpha:.78].CGColor,(id)[UIColor colorWithRed:1 green:.77 blue:.87 alpha:.60].CGColor];g.startPoint=CGPointMake(0,0);g.endPoint=CGPointMake(1,1);[card.contentView.layer insertSublayer:g atIndex:0];
 CGFloat y=14,inner=width-32;
 UILabel *tag=MangoMemoLabel(@"♡  小芒备忘录",12,YES);tag.frame=CGRectMake(16,y,inner,19);[card.contentView addSubview:tag];y+=25;
 for(NSNumber *kind in @[@0,@1]){
  NSString *t=kind.boolValue?m[@"body"]:m[@"title"];if(![t isKindOfClass:NSString.class]||!t.length)continue;
  UILabel *l=MangoMemoLabel(t,kind.boolValue?15:18,!kind.boolValue);CGFloat h=MIN(ceil([l sizeThatFits:CGSizeMake(inner,CGFLOAT_MAX)].height),MIN(cap*.27,cap-y-26));if(h<18)break;l.frame=CGRectMake(16,y,inner,h);[card.contentView addSubview:l];y+=h+8;
 }
 NSArray *attachments=MangoMemoAttachments(m);NSUInteger shown=0;
 for(NSDictionary *a in attachments){
  if(cap-y<60||shown>=4)break;
  UIImage *image=MangoMemoThumbnail(a,1000);
  if(image&&image.size.width>0){
   CGFloat h=MIN(MIN(inner*image.size.height/image.size.width,attachments.count==1?380:200),cap-y-38);if(h<35)break;
   UIButton *hit=[UIButton buttonWithType:UIButtonTypeCustom];hit.frame=CGRectMake(16,y,inner,h);hit.accessibilityLabel=@"放大查看图片";
   UIImageView *iv=[[UIImageView alloc]initWithImage:image];iv.frame=hit.bounds;iv.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;iv.contentMode=UIViewContentModeScaleAspectFit;iv.userInteractionEnabled=NO;iv.layer.cornerRadius=12;iv.clipsToBounds=YES;[hit addSubview:iv];
   __weak UIWindow *ww=w;__weak UIView *wc=card;[hit addAction:[UIAction actionWithHandler:^(UIAction *action){if(MangoMemoOpenImage(ww,a))[wc removeFromSuperview];}] forControlEvents:UIControlEventTouchUpInside];[card.contentView addSubview:hit];y+=h+6;
  }
  else{
   CGFloat h=MIN(inner*174.0/288.0,cap-y-38);if(h<105)break;
   UIButton *hit=[UIButton buttonWithType:UIButtonTypeCustom];hit.frame=CGRectMake(16,y,inner,h);hit.accessibilityLabel=[NSString stringWithFormat:@"打开或分享 %@",a[@"name"]?:@"文件"];
   UIImageView *iv=[[UIImageView alloc]initWithImage:MangoMemoFileCard(a,m)];iv.frame=hit.bounds;iv.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;iv.contentMode=UIViewContentModeScaleAspectFit;iv.userInteractionEnabled=NO;[hit addSubview:iv];
   __weak UIWindow *ww=w;__weak UIView *wc=card;
   [hit addAction:[UIAction actionWithHandler:^(UIAction *action){
    // Anchor popovers to the stable app view, not the transient reminder.
    if(MangoMemoOpenFile(ww,a,nil))[wc removeFromSuperview];
   }] forControlEvents:UIControlEventTouchUpInside];
   [card.contentView addSubview:hit];y+=h+7;
  }
  shown++;
 }
 if(shown<attachments.count){UILabel *l=MangoMemoLabel([NSString stringWithFormat:@"另有 %lu 个附件 · 在备忘录中查看",(unsigned long)(attachments.count-shown)],11,NO);l.frame=CGRectMake(16,y,inner,18);[card.contentView addSubview:l];y+=22;}
 CGFloat h=MIN(cap,MAX(90,y+10));card.frame=CGRectMake(CGRectGetMidX(safe)-width/2,CGRectGetMidY(safe)-h/2,width,h);g.frame=card.bounds;
 [w addSubview:card];mangoReminderBanner=card;card.alpha=0;card.transform=UIAccessibilityIsReduceMotionEnabled()?CGAffineTransformIdentity:CGAffineTransformMakeScale(.94,.94);
 [UIView animateWithDuration:.30 animations:^{card.alpha=1;card.transform=CGAffineTransformIdentity;}];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)MangoMemoSeconds()*NSEC_PER_SEC),dispatch_get_main_queue(),^{[UIView animateWithDuration:.25 animations:^{card.alpha=0;} completion:^(BOOL done){[card removeFromSuperview];}];});return YES;
}
static void MangoMemoStartTest(void){
 mangoMemoTestQueue=[NSMutableArray array];for(NSDictionary *m in MangoMemoEnabled())[mangoMemoTestQueue addObject:m[@"id"]];
 mangoMemoNextCheck=0;
}
static void MangoMemoTick(UIWindow *w){
 if(!w||w.hidden||mangoMemoSettingsOpen||mangoMemoPreviewOpen||mangoMemoFileShareOpen||mangoReminderBanner.superview||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive||(w.windowScene&&w.windowScene.activationState!=UISceneActivationStateForegroundActive)||MangoKeyboardVisibleIn(w))return;
 CFTimeInterval now=CACurrentMediaTime();if(now<mangoMemoNextCheck)return;mangoMemoNextCheck=now+.5;
 if(mangoMemoTestQueue.count){
  while(mangoMemoTestQueue.count){
   NSString *ident=mangoMemoTestQueue.firstObject;NSDictionary *item=nil;for(NSDictionary *m in MangoMemoEnabled())if([m[@"id"] isEqual:ident]){item=m;break;}
   if(!item){[mangoMemoTestQueue removeObjectAtIndex:0];continue;}
   if(MangoMemoShow(w,item))[mangoMemoTestQueue removeObjectAtIndex:0];return;
  }
 }
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"MangoMemoOn"])return;
 NSDictionary *due=MangoMemoDue().firstObject;if(due&&MangoMemoShow(w,due))MangoMemoMarkDelivered(due);
}

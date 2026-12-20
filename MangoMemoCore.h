// Local-only memo attachments and non-interactive reminder presentation.
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
static __weak UIView *mangoReminderBanner;
static CFTimeInterval mangoMemoElapsed=0;
static NSUInteger mangoMemoCursor=0;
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
 CGImageRef img=CGImageSourceCreateThumbnailAtIndex(s,0,(__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,(__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@(maxPixel)});
 UIImage *result=img?[UIImage imageWithCGImage:img]:nil;if(img)CGImageRelease(img);CFRelease(s);return result;
}
static NSString *MangoMemoFileText(NSDictionary *a){
 return [NSString stringWithFormat:@"%@  ·  %@",a[@"name"]?:@"附件",[NSByteCountFormatter stringFromByteCount:[a[@"size"] longLongValue] countStyle:NSByteCountFormatterCountStyleFile]];
}
static NSInteger MangoMemoMinutes(void){NSInteger n=[NSUserDefaults.standardUserDefaults integerForKey:@"MangoMemoMinutes"];return n>=1&&n<=120?n:10;}
static NSInteger MangoMemoSeconds(void){NSInteger n=[NSUserDefaults.standardUserDefaults integerForKey:@"MangoMemoSeconds"];return n>=1&&n<=60?n:5;}
static NSArray *MangoMemoEnabled(void){NSMutableArray *a=[NSMutableArray array];for(NSDictionary *m in MangoMemoItems())if(![m[@"off"] boolValue])[a addObject:m];return a;}
static UILabel *MangoMemoLabel(NSString *text,CGFloat size,BOOL bold){
 UILabel *l=[UILabel new];l.text=text;l.numberOfLines=0;l.textAlignment=NSTextAlignmentCenter;l.font=[UIFont systemFontOfSize:size weight:bold?UIFontWeightSemibold:UIFontWeightMedium];l.textColor=[UIColor colorWithRed:.40 green:.19 blue:.31 alpha:1];l.lineBreakMode=NSLineBreakByTruncatingTail;return l;
}
static BOOL MangoMemoShow(UIWindow *w,NSDictionary *m){
 if(!w||!m||mangoReminderBanner.superview||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
 CGRect safe=UIEdgeInsetsInsetRect(w.bounds,w.safeAreaInsets);CGFloat width=MIN(300,safe.size.width-32),cap=MIN(500,safe.size.height-24);if(width<100||cap<100)return NO;
 UIVisualEffectView *card=[[UIVisualEffectView alloc]initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialLight]];
 card.layer.cornerRadius=26;card.layer.cornerCurve=kCACornerCurveContinuous;card.clipsToBounds=YES;card.userInteractionEnabled=NO;card.layer.borderWidth=1;card.layer.borderColor=[UIColor colorWithWhite:1 alpha:.85].CGColor;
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
  UIImage *image=MangoMemoThumbnail(a,600);
  if(image&&image.size.width>0){CGFloat h=MIN(MIN(inner*image.size.height/image.size.width,150),cap-y-38);if(h<35)break;UIImageView *iv=[[UIImageView alloc]initWithImage:image];iv.frame=CGRectMake(16,y,inner,h);iv.contentMode=UIViewContentModeScaleAspectFit;iv.layer.cornerRadius=12;iv.clipsToBounds=YES;[card.contentView addSubview:iv];y+=h+6;}
  else{UILabel *l=MangoMemoLabel([@"▤  " stringByAppendingString:MangoMemoFileText(a)],12,NO);l.numberOfLines=2;l.frame=CGRectMake(16,y,inner,34);[card.contentView addSubview:l];y+=38;}
  shown++;
 }
 if(shown<attachments.count){UILabel *l=MangoMemoLabel([NSString stringWithFormat:@"另有 %lu 个附件 · 在备忘录中查看",(unsigned long)(attachments.count-shown)],11,NO);l.frame=CGRectMake(16,y,inner,18);[card.contentView addSubview:l];y+=22;}
 CGFloat h=MIN(cap,MAX(90,y+10));card.frame=CGRectMake(CGRectGetMidX(safe)-width/2,CGRectGetMidY(safe)-h/2,width,h);g.frame=card.bounds;
 [w addSubview:card];mangoReminderBanner=card;card.alpha=0;card.transform=UIAccessibilityIsReduceMotionEnabled()?CGAffineTransformIdentity:CGAffineTransformMakeScale(.94,.94);
 [UIView animateWithDuration:.30 animations:^{card.alpha=1;card.transform=CGAffineTransformIdentity;}];
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)MangoMemoSeconds()*NSEC_PER_SEC),dispatch_get_main_queue(),^{[UIView animateWithDuration:.25 animations:^{card.alpha=0;} completion:^(BOOL done){[card removeFromSuperview];}];});return YES;
}
static void MangoMemoTick(CFTimeInterval dt,UIWindow *w){
 if(![NSUserDefaults.standardUserDefaults boolForKey:@"MangoMemoOn"])return;
 NSArray *items=MangoMemoEnabled();if(!items.count)return;
 mangoMemoElapsed+=dt;if(mangoMemoElapsed<MangoMemoMinutes()*60||mangoReminderBanner.superview)return;
 NSUInteger i=[NSUserDefaults.standardUserDefaults boolForKey:@"MangoMemoRandom"]?arc4random_uniform((uint32_t)items.count):mangoMemoCursor%items.count;
 if(MangoMemoShow(w,items[i])){mangoMemoElapsed=0;mangoMemoCursor++;}
}

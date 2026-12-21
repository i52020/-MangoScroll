#pragma once
#import <UIKit/UIKit.h>
@interface MangoGlassToggle : UISwitch
@end
@implementation MangoGlassToggle
- (instancetype)initWithFrame:(CGRect)frame{
 if((self=[super initWithFrame:frame])){
 self.onTintColor=[UIColor colorWithRed:.91 green:.42 blue:.63 alpha:1];
 self.thumbTintColor=UIColor.whiteColor;self.tintColor=[UIColor colorWithRed:.86 green:.80 blue:.84 alpha:1];self.transform=CGAffineTransformMakeScale(.82,.82);
 }return self;
}
- (void)setEnabled:(BOOL)enabled{[super setEnabled:enabled];self.alpha=enabled?1:.45;}
@end
static inline UIImage *MangoDisclosureImage(BOOL expanded){
 return [UIImage systemImageNamed:expanded?@"chevron.up":@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold]];
}
static inline void MangoDisclosureButton(UIButton *button,BOOL expanded,BOOL showText){
 [button setImage:MangoDisclosureImage(expanded) forState:UIControlStateNormal];
 [button setTitle:showText?(expanded?@" 收纳":@" 展开"):nil forState:UIControlStateNormal];button.accessibilityLabel=expanded?@"收纳":@"展开";
}

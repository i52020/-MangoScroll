#pragma once
#import <UIKit/UIKit.h>
#import <math.h>

// Right-side gutter is excluded from the scrollable content. The button is a
// sibling of the scroll view, not an overlay or a row in its scrolling stack.
static const CGFloat MangoReturnRailWidth=42.0;
static inline UIButton *MangoCreateSideReturn(id target,SEL action){
 UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
 b.backgroundColor=[UIColor colorWithRed:1 green:.89 blue:.94 alpha:.96];
 b.layer.cornerRadius=16;b.layer.cornerCurve=kCACornerCurveContinuous;
 b.layer.borderWidth=.8;b.layer.borderColor=[UIColor colorWithWhite:1 alpha:.96].CGColor;
 b.layer.shadowColor=[UIColor colorWithRed:.67 green:.27 blue:.46 alpha:1].CGColor;
 b.layer.shadowOpacity=.14;b.layer.shadowRadius=3;b.layer.shadowOffset=CGSizeMake(0,1);
 b.tintColor=[UIColor colorWithRed:.62 green:.23 blue:.41 alpha:1];
 [b setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
 b.accessibilityLabel=@"返回上一级";b.accessibilityHint=@"随页面滚动位置移动";
 [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];return b;
}
static inline void MangoUpdateSideReturnForViewport(UIButton *button,UIScrollView *viewport,UIScrollView *scroll){
 UIView *host=button.superview;if(!host||!viewport.superview||!scroll.superview||button.hidden)return;
 CGRect frame=[viewport.superview convertRect:viewport.frame toView:host];
 CGRect visible=CGRectIntersection(frame,UIEdgeInsetsInsetRect(host.bounds,host.safeAreaInsets));
 if(CGRectIsNull(visible)||CGRectIsEmpty(visible))return;
 UIEdgeInsets inset=scroll.adjustedContentInset;
 CGFloat minimum=-inset.top;
 CGFloat range=scroll.contentSize.height+inset.top+inset.bottom-scroll.bounds.size.height;
 // No scroll range (or disabled vertical scrolling): center for the entire page.
 // Otherwise the normalized actual offset controls the vertical position,
 // including deceleration, programmatic paging and bounce clamping.
 CGFloat progress=0;
 if(scroll.scrollEnabled&&range>1&&isfinite(range)&&isfinite(scroll.contentOffset.y))
  progress=MAX(0,MIN(1,(scroll.contentOffset.y-minimum)/range));
 CGFloat h=MIN(44,MAX(1,visible.size.height-4)),w=MIN(34,MangoReturnRailWidth-4);
 CGFloat travel=MAX(0,MIN(CGRectGetMaxY(visible)-h*.5-12,CGRectGetMaxY(host.bounds)-72)-CGRectGetMidY(visible));
 CGFloat x=CGRectGetMaxX(frame)+(MangoReturnRailWidth-w)*.5;
 // The first scroll position is centered; scrolling can only move downward.
 CGFloat y=CGRectGetMidY(visible)-h*.5+travel*progress;
 CGRect target=CGRectMake(x,y,w,h);
 if(!CGRectEqualToRect(button.frame,target))[UIView performWithoutAnimation:^{button.frame=target;}];
}

static inline void MangoUpdateSideReturn(UIButton *button,UIScrollView *scroll){MangoUpdateSideReturnForViewport(button,scroll,scroll);}

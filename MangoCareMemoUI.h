// The memo list owns its scroll gesture and explicit content extent.
// It is not a descendant of the settings scroll view in normal layouts.
@interface MangoMemoRowsScroll : UIScrollView
@property(nonatomic,strong) UIStackView *memoRows;
@property(nonatomic) CGFloat rowsHeight;
@property(nonatomic,weak) UIButton *memoRail;
@property(nonatomic,weak) UIScrollView *railViewport;
@property(nonatomic,copy) NSString *diagGeometry;
@property(nonatomic) NSInteger diagGestureState;
@property(nonatomic) BOOL diagHasGesture;
@end
@implementation MangoMemoRowsScroll
- (instancetype)initWithFrame:(CGRect)frame{
 if((self=[super initWithFrame:frame]))[self.panGestureRecognizer addTarget:self action:@selector(mangoRecordPan:)];
 return self;
}
- (void)mangoRecordPan:(UIPanGestureRecognizer *)pan{
 UIGestureRecognizerState state=pan.state;
 if(state==UIGestureRecognizerStateChanged)return;
 if(self.diagHasGesture&&self.diagGestureState==state)return;
 self.diagHasGesture=YES;self.diagGestureState=state;
 MangoDiagEvent(@"列表手势",[NSString stringWithFormat:@"列表#%@ state=%ld offset=%.1f content=%.1f viewport=%.1f enabled=%d",MangoDiagID(self),(long)state,self.contentOffset.y,self.contentSize.height,self.bounds.size.height,self.scrollEnabled]);
}
- (BOOL)touchesShouldCancelInContentView:(UIView *)view{
 if(view==self.memoRows||[view isDescendantOfView:self.memoRows])return YES;
 return [super touchesShouldCancelInContentView:view];
}
- (void)layoutSubviews{
 [super layoutSubviews];
 CGFloat width=MAX(1,CGRectGetWidth(self.bounds));
 CGRect frame=CGRectMake(0,0,width,self.rowsHeight);
 if(self.memoRows&&!CGRectEqualToRect(self.memoRows.frame,frame)){self.memoRows.frame=frame;[self.memoRows setNeedsLayout];}
 CGSize size=CGSizeMake(width,self.rowsHeight);
 if(!CGSizeEqualToSize(self.contentSize,size))self.contentSize=size;
 if(self.memoRail&&self.railViewport)MangoUpdateSideReturnForViewport(self.memoRail,self.railViewport,self);
 NSString *geometry=[NSString stringWithFormat:@"content=%.0f viewport=%.0f width=%.0f enabled=%d outer=%d",self.contentSize.height,self.bounds.size.height,width,self.scrollEnabled,[self.superview.superview isKindOfClass:UIScrollView.class]];
 if(![self.diagGeometry isEqualToString:geometry]&&self.bounds.size.height>1){self.diagGeometry=geometry;MangoDiagEvent(@"列表布局",[NSString stringWithFormat:@"列表#%@ %@ offset=%.1f",MangoDiagID(self),geometry,self.contentOffset.y]);}
}
@end

// One manager per injected process; UIKit presentation operations run on main.
@class MangoCareMemoPanel;
static __weak MangoCareMemoPanel *mangoManagerActive;
static NSInteger mangoManagerPhase=0; // 0 idle, 1 opening, 2 visible, 3 closing
static NSUInteger mangoManagerSerial=0,mangoManagerRequests=0,mangoManagerCreated=0,mangoManagerBlocked=0,mangoManagerClosed=0;
static NSString *MangoManagerPhaseText(void){return @[@"空闲",@"打开中",@"显示中",@"关闭中"][MAX(0,MIN(3,mangoManagerPhase))];}
static NSString *MangoMemoManagerSummary(void){
 return [NSString stringWithFormat:@"\n备忘录窗口：%@ · 活动实例=%d · 当前#%@ · 请求=%lu 创建=%lu 拦截=%lu 关闭=%lu",MangoManagerPhaseText(),mangoManagerActive!=nil,MangoDiagID(mangoManagerActive),(unsigned long)mangoManagerRequests,(unsigned long)mangoManagerCreated,(unsigned long)mangoManagerBlocked,(unsigned long)mangoManagerClosed];
}
// Settings navigation is shared by the compact list and the separate memo manager.
@interface MangoCareMemoPanel : MangoGlassSheet <UIDocumentPickerDelegate,PHPickerViewControllerDelegate>
@property(nonatomic) NSInteger page;
@property(nonatomic,copy) void (^independentClose)(void);
@property(nonatomic) BOOL settingsEntry;
@property(nonatomic,copy) NSArray<NSDictionary *> *settingsApps;
@property(nonatomic,copy) NSString *settingsBid;
@property(nonatomic,copy) NSString *settingsName;
@property(nonatomic) BOOL selectingBackground;
@property(nonatomic,strong) UIStackView *memoFooter;
@property(nonatomic,strong) NSLayoutConstraint *memoScrollBottom;
@property(nonatomic,weak) UIScrollView *contentScroll;
@property(nonatomic,strong) UILabel *navTitle;
@property(nonatomic,strong) UIButton *navBack;
@property(nonatomic,copy) NSString *diagnosticText;
@property(nonatomic,copy) NSString *(^diagnosticProvider)(void);
- (void)render;
@property(nonatomic) BOOL diagnosticCopied;
@property(nonatomic,copy) void (^diagnosticActionClose)(void);
@property(nonatomic) NSUInteger copyGeneration;
@property(nonatomic) BOOL editBuiltins,closeManagerAndParent;
@property(nonatomic) BOOL careBuiltinsExpanded,careCustomExpanded;
@property(nonatomic,strong) UIView *careEditorHost;
@property(nonatomic,strong) NSLayoutConstraint *careEditorWidth,*careEditorHeight;
- (void)resizeCareEditor;
- (void)careEditorChanged:(NSNotification *)note;
@property(nonatomic,strong) UIStackView *careRows;
@property(nonatomic,strong) UITextField *careTitleField;
@property(nonatomic,strong) UIButton *careSaveButton,*careCancelButton;
@property(nonatomic,strong) UILabel *careEditorCaption;
@property(nonatomic) BOOL memoManager,presentingMemoManager;
@property(nonatomic) NSUInteger managerSerial;
@property(nonatomic) BOOL managerFinished;
@property(nonatomic,copy) NSString *managerDiagnosticID;
@property(nonatomic,copy) NSString *memoLayoutDiagnostic;
@property(nonatomic,weak) MangoCareMemoPanel *managerParent;
@property(nonatomic,strong) UIStackView *memoOuterStack;
@property(nonatomic,strong) UIStackView *memoFixedStack;
@property(nonatomic,strong) NSArray<NSLayoutConstraint *> *memoFixedRules;
@property(nonatomic,strong) UIStackView *reminderPinned;
@property(nonatomic,strong) NSLayoutConstraint *reminderScrollTop;
@property(nonatomic,strong) NSArray<NSLayoutConstraint *> *reminderPinnedRules;
@property(nonatomic,weak) MangoMemoRowsScroll *memoListScroll;
@property(nonatomic,strong) NSLayoutConstraint *memoListHeight;
@property(nonatomic) NSUInteger memoListCount;
@property(nonatomic) CGFloat memoListOffset;
@property(nonatomic) NSInteger photoCategory;
@property(nonatomic,strong) UIStackView *settingsAppList;
@property(nonatomic,copy) NSString *settingsSearch;
@property(nonatomic) NSInteger editIndex;
@property(nonatomic,strong) NSMutableDictionary *draft;
@property(nonatomic,copy) NSArray *originalAttachments;
@property(nonatomic) NSUInteger imports;
@property(nonatomic,strong) UITextView *input;
@property(nonatomic,strong) UITextField *memoTitle;
@property(nonatomic,strong) UITextView *memoBody;
@property(nonatomic,strong) UITextView *filePreviewInput;
@property(nonatomic,weak) UIWindow *targetWindow;
@property(nonatomic,weak) UIView *parentCard;
@property(nonatomic,strong) UIDatePicker *memoDatePicker;
@end
static char MangoMemoMediaPreviewKey;
@implementation MangoCareMemoPanel
- (UIColor *)ink{return [UIColor colorWithRed:.38 green:.16 blue:.30 alpha:1];}
- (UIColor *)pink{return [UIColor colorWithRed:1 green:.87 blue:.93 alpha:.94];}
- (UILabel *)caption:(NSString *)s{
 UILabel *l=[UILabel new];l.text=s;l.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];l.textColor=[self ink];l.numberOfLines=0;return l;
}
- (UIButton *)button:(NSString *)s selected:(BOOL)selected block:(void (^)(void))block{
 UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.backgroundColor=selected?[UIColor colorWithRed:.98 green:.76 blue:.86 alpha:.85]:[self pink];b.layer.cornerRadius=13;b.layer.cornerCurve=kCACornerCurveContinuous;b.layer.borderWidth=.6;b.layer.borderColor=[UIColor colorWithWhite:1 alpha:.68].CGColor;
 [b setTitle:s forState:UIControlStateNormal];[b setTitleColor:[self ink] forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];b.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.72;
 [b.heightAnchor constraintEqualToConstant:(self.page==6||self.page==3||self.page==4)?46:(self.page==5?34:self.page==1?32:38)].active=YES;
 __block UIColor *normal=nil;UIColor *pressed=[UIColor colorWithRed:.88 green:.46 blue:.64 alpha:1];[b addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *v=(UIButton *)a.sender;if([v.accessibilityIdentifier isEqual:@"MangoTestButton"])return;normal=v.backgroundColor;v.backgroundColor=pressed;if(!UIAccessibilityIsReduceMotionEnabled())v.transform=CGAffineTransformMakeScale(.97,.97);}] forControlEvents:UIControlEventTouchDown|UIControlEventTouchDragEnter];[b addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *v=(UIButton *)a.sender;if([v.accessibilityIdentifier isEqual:@"MangoTestButton"]||!normal)return;[UIView animateWithDuration:.20 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{v.backgroundColor=normal;v.transform=CGAffineTransformIdentity;} completion:nil];}] forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchCancel|UIControlEventTouchUpOutside|UIControlEventTouchDragExit];[b addAction:[UIAction actionWithHandler:^(UIAction *a){if(block)block();}] forControlEvents:UIControlEventTouchUpInside];return b;
}
- (UIButton *)miniatureStyle:(NSInteger)style name:(NSString *)name care:(BOOL)care selected:(BOOL)selected{
 UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.backgroundColor=[UIColor colorWithWhite:1 alpha:.76];b.layer.cornerRadius=12;b.layer.borderWidth=selected?1.6:.6;b.layer.borderColor=(selected?[UIColor colorWithRed:.86 green:.39 blue:.59 alpha:1]:UIColor.whiteColor).CGColor;b.accessibilityLabel=name;b.tag=style;[b.heightAnchor constraintEqualToConstant:76].active=YES;
 UIView *sample=[[UIView alloc]initWithFrame:CGRectMake(0,0,46,44)];sample.translatesAutoresizingMaskIntoConstraints=NO;sample.userInteractionEnabled=NO;sample.clipsToBounds=YES;sample.layer.cornerRadius=8;sample.layer.borderWidth=.6;sample.layer.borderColor=UIColor.whiteColor.CGColor;
 if(care){sample.backgroundColor=MangoCarePalette(style,NO);if(style>=3)MangoCareLuxuryLayer(sample,style,selected&&!UIAccessibilityIsReduceMotionEnabled());}
 else{CAGradientLayer *gradient=[CAGradientLayer layer];gradient.frame=sample.bounds;gradient.colors=MangoMemoThemeColors(style);gradient.startPoint=CGPointMake(0,0);gradient.endPoint=CGPointMake(1,1);[sample.layer addSublayer:gradient];if(selected)MangoMemoAnimateTheme(gradient,style);if(style>=3)MangoMemoThemeOrnaments(sample,style,sample.bounds);}
 NSArray *careGlyph=@[@"heart.fill",@"flower.fill",@"heart.circle",@"sparkles",@"heart.circle.fill",@"moon.stars.fill",@"sparkle",@"moon.fill",@"leaf.fill",@"sparkles"];
 NSArray *memoGlyph=@[@"note.text",@"book.closed.fill",@"photo.on.rectangle",@"sparkles",@"diamond.fill",@"book.fill",@"clock.fill",@"diamond.fill",@"star.fill",@"sparkles"];
 UIImageView *glyph=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:(care?careGlyph:memoGlyph)[style]]];glyph.frame=CGRectMake(15,3,16,15);glyph.contentMode=UIViewContentModeScaleAspectFit;glyph.tintColor=care&&style==3?UIColor.whiteColor:[UIColor colorWithRed:.66 green:.25 blue:.46 alpha:1];[sample addSubview:glyph];
 UILabel *title=[[UILabel alloc]initWithFrame:CGRectMake(2,19,42,10)];title.font=[UIFont systemFontOfSize:8 weight:UIFontWeightSemibold];title.text=care?@"关心你":@"备忘录";title.textAlignment=NSTextAlignmentCenter;title.textColor=care&&style==3?UIColor.whiteColor:[self ink];[sample addSubview:title];
 UILabel *body=[[UILabel alloc]initWithFrame:CGRectMake(2,30,42,10)];body.font=[UIFont systemFontOfSize:7];body.text=@"记得休息";body.textColor=title.textColor;body.textAlignment=NSTextAlignmentCenter;[sample addSubview:body];
 UILabel *label=[self caption:name];label.font=[UIFont systemFontOfSize:9 weight:UIFontWeightSemibold];label.textAlignment=NSTextAlignmentCenter;label.adjustsFontSizeToFitWidth=YES;label.minimumScaleFactor=.72;label.numberOfLines=2;label.translatesAutoresizingMaskIntoConstraints=NO;label.userInteractionEnabled=NO;[b addSubview:sample];[b addSubview:label];
 [NSLayoutConstraint activateConstraints:@[[sample.centerXAnchor constraintEqualToAnchor:b.centerXAnchor],[sample.topAnchor constraintEqualToAnchor:b.topAnchor constant:5],[sample.widthAnchor constraintEqualToConstant:46],[sample.heightAnchor constraintEqualToConstant:self.page==0?36:44],[label.topAnchor constraintEqualToAnchor:sample.bottomAnchor constant:3],[label.leadingAnchor constraintEqualToAnchor:b.leadingAnchor constant:2],[label.trailingAnchor constraintEqualToAnchor:b.trailingAnchor constant:-2],[label.bottomAnchor constraintLessThanOrEqualToAnchor:b.bottomAnchor constant:-2]]];
 if(selected){UIImageView *check=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];check.tintColor=[UIColor colorWithRed:.82 green:.30 blue:.52 alpha:1];check.backgroundColor=UIColor.whiteColor;check.layer.cornerRadius=6;check.translatesAutoresizingMaskIntoConstraints=NO;check.userInteractionEnabled=NO;[b addSubview:check];[NSLayoutConstraint activateConstraints:@[[check.trailingAnchor constraintEqualToAnchor:b.trailingAnchor constant:-2],[check.topAnchor constraintEqualToAnchor:b.topAnchor constant:2],[check.widthAnchor constraintEqualToConstant:12],[check.heightAnchor constraintEqualToConstant:12]]];}return b;
}
- (UIButton *)careStyleTile:(NSInteger)style name:(NSString *)name selected:(BOOL)selected block:(void (^)(void))block{
 UIButton *b=[self miniatureStyle:style name:name care:YES selected:selected];
 [b addAction:[UIAction actionWithHandler:^(UIAction *x){if(block)block();}] forControlEvents:UIControlEventTouchUpInside];[b addGestureRecognizer:[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(previewCareStyle:)]];return b;
}
- (void)previewCareStyle:(UILongPressGestureRecognizer *)g{
 if(g.state!=UIGestureRecognizerStateBegan)return;NSInteger style=MAX(0,MIN(9,g.view.tag));UIViewController *p=[UIViewController new];p.modalPresentationStyle=UIModalPresentationOverFullScreen;p.view.backgroundColor=[UIColor colorWithWhite:0 alpha:.18];UIView *sample=MangoCareVisualSample(style,NO);sample.translatesAutoresizingMaskIntoConstraints=NO;[p.view addSubview:sample];UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];[close setTitle:@"关闭预览" forState:UIControlStateNormal];close.backgroundColor=[UIColor colorWithRed:1 green:.88 blue:.94 alpha:1];close.layer.cornerRadius=18;close.translatesAutoresizingMaskIntoConstraints=NO;[p.view addSubview:close];__weak UIViewController *wp=p;[close addAction:[UIAction actionWithHandler:^(UIAction *a){[wp dismissViewControllerAnimated:YES completion:nil];}] forControlEvents:UIControlEventTouchUpInside];
 CGFloat width=style==1?220:style==2?320:270,height=style==1?230:style==2?126:176;NSLayoutConstraint *w=[sample.widthAnchor constraintEqualToConstant:width];w.priority=750;[NSLayoutConstraint activateConstraints:@[w,[sample.widthAnchor constraintLessThanOrEqualToAnchor:p.view.safeAreaLayoutGuide.widthAnchor constant:-30],[sample.heightAnchor constraintEqualToConstant:height],[sample.centerXAnchor constraintEqualToAnchor:p.view.centerXAnchor],[sample.centerYAnchor constraintEqualToAnchor:p.view.centerYAnchor constant:-22],[close.centerXAnchor constraintEqualToAnchor:p.view.centerXAnchor],[close.topAnchor constraintEqualToAnchor:sample.bottomAnchor constant:16],[close.widthAnchor constraintEqualToConstant:130],[close.heightAnchor constraintEqualToConstant:44]]];[self presentViewController:p animated:YES completion:nil];
}
- (void)row:(NSArray<UIView *> *)views{
 UIStackView *row=[[UIStackView alloc]initWithArrangedSubviews:views];row.axis=UILayoutConstraintAxisHorizontal;row.spacing=7;row.distribution=UIStackViewDistributionFillEqually;[self.stack addArrangedSubview:row];
}
- (UIButton *)settingLine:(NSString *)title value:(NSString *)value symbol:(NSString *)symbol block:(void (^)(void))block{
 UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.backgroundColor=[UIColor colorWithWhite:1 alpha:.70];b.layer.cornerRadius=12;b.layer.cornerCurve=kCACornerCurveContinuous;b.accessibilityLabel=[NSString stringWithFormat:@"%@，%@",title,value];[b.heightAnchor constraintEqualToConstant:44].active=YES;
 UILabel *l=[self caption:title];l.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];l.numberOfLines=1;[l setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
 UILabel *r=[self caption:value];r.font=[UIFont systemFontOfSize:12];r.textAlignment=NSTextAlignmentRight;r.textColor=[UIColor colorWithRed:.63 green:.29 blue:.45 alpha:1];r.numberOfLines=1;r.lineBreakMode=NSLineBreakByTruncatingTail;
 UIImageView *i=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol?:@"chevron.right"]];i.tintColor=[self ink];i.contentMode=UIViewContentModeScaleAspectFit;[i.widthAnchor constraintEqualToConstant:12].active=YES;
 UIStackView *row=[[UIStackView alloc]initWithArrangedSubviews:@[l,r,i]];row.axis=UILayoutConstraintAxisHorizontal;row.alignment=UIStackViewAlignmentCenter;row.spacing=8;row.translatesAutoresizingMaskIntoConstraints=NO;row.userInteractionEnabled=NO;[b addSubview:row];[NSLayoutConstraint activateConstraints:@[[row.leadingAnchor constraintEqualToAnchor:b.leadingAnchor constant:12],[row.trailingAnchor constraintEqualToAnchor:b.trailingAnchor constant:-10],[row.centerYAnchor constraintEqualToAnchor:b.centerYAnchor]]];[b addAction:[UIAction actionWithHandler:^(UIAction *a){if(block)block();}] forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)addButton:(NSString *)s block:(void (^)(void))block{[self.stack addArrangedSubview:[self button:s selected:NO block:block]];}
- (void)switchRow:(NSString *)s on:(BOOL)on block:(void (^)(BOOL))block{
 UILabel *l=[self caption:s];l.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];UISwitch *sw=[MangoGlassToggle new];sw.on=on;[sw setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
 [sw addAction:[UIAction actionWithHandler:^(UIAction *a){UISwitch *v=(UISwitch *)a.sender;if(block)block(v.on);}] forControlEvents:UIControlEventValueChanged];
 UIStackView *r=[[UIStackView alloc]initWithArrangedSubviews:@[l,sw]];r.axis=UILayoutConstraintAxisHorizontal;r.alignment=UIStackViewAlignmentCenter;r.spacing=8;[r.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;[self.stack addArrangedSubview:r];
}
- (UITextView *)editor:(NSString *)s height:(CGFloat)h{
 UITextView *v=[UITextView new];v.text=s?:@"";v.font=[UIFont systemFontOfSize:15];v.textColor=[self ink];v.tintColor=[self ink];v.backgroundColor=[UIColor colorWithWhite:1 alpha:.85];v.layer.cornerRadius=13;v.textContainerInset=UIEdgeInsetsMake(10,10,10,10);[v.heightAnchor constraintEqualToConstant:h].active=YES;[self.stack addArrangedSubview:v];return v;
}
- (UITextField *)field:(NSString *)s placeholder:(NSString *)placeholder{
 UITextField *f=[UITextField new];f.text=s?:@"";f.placeholder=placeholder;f.font=[UIFont systemFontOfSize:15];f.textColor=[self ink];f.tintColor=[self ink];f.backgroundColor=[UIColor colorWithWhite:1 alpha:.85];f.layer.cornerRadius=12;f.leftView=[[UIView alloc]initWithFrame:CGRectMake(0,0,12,1)];f.leftViewMode=UITextFieldViewModeAlways;[f.heightAnchor constraintEqualToConstant:42].active=YES;[self.stack addArrangedSubview:f];return f;
}
- (void)viewDidLoad{[super viewDidLoad];self.overrideUserInterfaceStyle=UIUserInterfaceStyleLight;self.targetWindow=self.targetWindow?:self.view.window?:self.presentingViewController.view.window?:mangoVideoControlSource;self.view.backgroundColor=UIColor.clearColor;mangoMemoSettingsOpen=YES;self.memoOuterStack=self.stack;[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(careEditorChanged:) name:UITextViewTextDidChangeNotification object:nil];[self installNavigation];[self render];}
- (void)resizeCareEditor{
 if(self.page!=1||!self.input||!self.careEditorHost.superview)return;
 CGFloat available=self.careEditorHost.bounds.size.width;if(available<=1)available=self.stack.bounds.size.width;if(available<=1)available=MAX(1,self.widthRule.constant-36-self.returnRailWidth);
 UIFont *font=self.input.font?:[UIFont systemFontOfSize:15];NSString *value=self.input.text?:@"";
 CGFloat widest=0;for(NSString *line in [value componentsSeparatedByString:@"\n"])widest=MAX(widest,[line sizeWithAttributes:@{NSFontAttributeName:font}].width);
 CGFloat width=MIN(available,MAX(available*.78,ceil(widest)+28));
 CGFloat measured=ceil([[value stringByAppendingString:@" "] boundingRectWithSize:CGSizeMake(MAX(1,width-26),CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin|NSStringDrawingUsesFontLeading attributes:@{NSFontAttributeName:font} context:nil].size.height)+16;
 CGFloat height=MAX(36,MIN(140,measured));BOOL changed=NO;
 if(fabs(self.careEditorWidth.constant-width)>.5){self.careEditorWidth.constant=width;changed=YES;}
 if(fabs(self.careEditorHeight.constant-height)>.5){self.careEditorHeight.constant=height;changed=YES;}
 BOOL scroll=measured>140;if(self.input.scrollEnabled!=scroll){self.input.scrollEnabled=scroll;changed=YES;}
 if(changed)[self.view setNeedsLayout];
}
- (void)careEditorChanged:(NSNotification *)note{if(note.object==self.input&&self.page==1)[self resizeCareEditor];}
- (void)clearCareEditor{
 self.input.text=@"";self.editIndex=-1;self.editBuiltins=NO;self.careEditorCaption.text=@"我的暖心文案";[self.careSaveButton setTitle:@"＋ 添加文案" forState:UIControlStateNormal];self.careCancelButton.hidden=NO;[self resizeCareEditor];
}
- (void)refreshCareRows{
 UIStackView *rows=self.careRows;if(!rows)return;for(UIView *v in rows.arrangedSubviews.copy){[rows removeArrangedSubview:v];[v removeFromSuperview];}
 __weak typeof(self) ws=self;MangoCareStore *d=[MangoCareStore shared];NSArray *custom=MangoCareMessages(),*builtin=MangoCareBuiltins();
 NSInteger source=MAX(0,MIN(2,[d integerForKey:@"MangoCareSource"]));
 for(NSInteger group=0;group<2;group++){
  if((group==0&&source==0)||(group==1&&source==1))continue;
  if(group==0){[rows addArrangedSubview:[self button:[NSString stringWithFormat:@"我的文案 · %lu 条  %@",(unsigned long)custom.count,self.careCustomExpanded?@"⌃":@"⌄"] selected:NO block:^{ws.careCustomExpanded=!ws.careCustomExpanded;[ws refreshCareRows];}]];if(!self.careCustomExpanded)continue;}
  if(group==1){[rows addArrangedSubview:[self button:[NSString stringWithFormat:@"内置文案 · %lu 条  %@",(unsigned long)builtin.count,self.careBuiltinsExpanded?@"⌃":@"⌄"] selected:NO block:^{ws.careBuiltinsExpanded=!ws.careBuiltinsExpanded;[ws refreshCareRows];}]];if(!self.careBuiltinsExpanded)continue;}
  NSArray *items=group?builtin:custom;BOOL built=group==1;
  NSArray *customRows=MangoCareRows();
  for(NSUInteger i=0;i<items.count;i++){NSString *text=items[i];NSString *shortText=[text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
   UIButton *edit=[self button:shortText selected:NO block:^{if(ws.input.text.length&&(ws.editIndex!=(NSInteger)i||ws.editBuiltins!=built)){[ws error:@"请先保存或取消当前文案。"];return;}ws.editBuiltins=built;ws.editIndex=(NSInteger)i;ws.input.text=text;[ws resizeCareEditor];ws.careEditorCaption.text=built?@"编辑内置文案":@"编辑我的文案";[ws.careSaveButton setTitle:@"保存修改" forState:UIControlStateNormal];ws.careCancelButton.hidden=NO;[ws.contentScroll scrollRectToVisible:[ws.input convertRect:ws.input.bounds toView:ws.contentScroll] animated:YES];}];edit.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;if(edit.configuration){UIButtonConfiguration *cfg=edit.configuration;cfg.contentInsets=NSDirectionalEdgeInsetsMake(0,10,0,5);edit.configuration=cfg;}
   UIButton *del=[self button:@"删除" selected:NO block:^{NSArray *latest=built?MangoCareBuiltins():MangoCareMessages();if(i>=latest.count||![latest[i] isEqual:text]){[ws refreshCareRows];return;}NSMutableArray *a=[(built?latest:MangoCareRows()) mutableCopy];if(i>=a.count)return;[a removeObjectAtIndex:i];NSString *key=built?@"MangoCareBuiltinsV2":@"MangoCareMessages";id saved=[d access:key value:a write:YES];if(![saved isEqual:a]){[ws error:@"保存失败，请重试。"];return;}if(ws.editBuiltins==built&&ws.editIndex==(NSInteger)i)[ws clearCareEditor];else if(ws.editBuiltins==built&&ws.editIndex>(NSInteger)i)ws.editIndex--;[ws refreshCareRows];}];[del.widthAnchor constraintEqualToConstant:48].active=YES;
   UIStackView *line=[[UIStackView alloc]initWithArrangedSubviews:@[edit,del]];line.axis=UILayoutConstraintAxisHorizontal;line.spacing=5;
   if(!built&&i<customRows.count){
    BOOL marked=MangoCareUrgent(customRows[i]);
    UIButton *flag=[self button:marked?@"● 紧急":@"紧急" selected:marked block:^{
     NSMutableArray *updated=[MangoCareRows() mutableCopy];
     if(i>=updated.count||![updated isEqual:customRows]){[ws refreshCareRows];return;}
     updated[i]=marked?(id)text:@{@"text":text,@"urgent":@YES};
     if(![[d access:@"MangoCareMessages" value:updated write:YES] isEqual:updated])[ws error:@"紧急标记保存失败"];
     [ws refreshCareRows];
    }];
    flag.accessibilityLabel=marked?@"取消紧急标记":@"标记为紧急";
    if(marked)flag.tintColor=UIColor.systemRedColor;
    [flag.widthAnchor constraintEqualToConstant:60].active=YES;[line insertArrangedSubview:flag atIndex:1];
   }
   [rows addArrangedSubview:line];
  }
 }
}
- (void)go:(NSInteger)p{MangoDiagEvent(@"页面跳转",[NSString stringWithFormat:@"页面 %ld → %ld",(long)self.page,(long)p]);if(self.page==5&&self.memoListScroll)self.memoListOffset=self.memoListScroll.contentOffset.y;[self.view endEditing:YES];if(MangoVideoControlOwns(self.view.window))[(MangoVideoControlWindow *)self.view.window restoreInputKey];if(p!=6){self.memoTitle=nil;self.memoBody=nil;self.filePreviewInput=nil;}self.page=p;[self render];[self.contentScroll setContentOffset:CGPointMake(0,-self.contentScroll.adjustedContentInset.top) animated:NO];[self.contentScroll setNeedsLayout];}
- (void)finishMemoManager:(NSString *)reason{
 if(!self.memoManager||self.managerFinished)return;
 self.managerFinished=YES;
 MangoCareMemoPanel *parent=self.managerParent;
 if(mangoManagerActive==self&&self.managerSerial==mangoManagerSerial){
  mangoManagerActive=nil;mangoManagerPhase=0;mangoManagerClosed++;
 }
 MangoDiagEvent(@"窗口生命周期",[NSString stringWithFormat:@"管理器#%@ 关闭完成 %@ · %@",self.managerDiagnosticID?:@"—",reason,MangoDiagWindow(parent.viewIfLoaded.window)]);
 parent.card.hidden=NO;parent.presentingMemoManager=NO;
 mangoMemoSettingsOpen=parent!=nil&&parent.viewIfLoaded.window!=nil;
 if(self.closeManagerAndParent&&parent){MangoDiagEvent(@"窗口生命周期",@"管理器与设置窗口一起关闭");[parent closePanel];return;}
 if(parent&&parent.page==5&&!parent.closing)[parent render];
}
- (void)viewDidAppear:(BOOL)animated{
 [super viewDidAppear:animated];MangoDiagEvent(@"页面跳转",[NSString stringWithFormat:@"页面 %ld 已显示 · %@",(long)self.page,MangoDiagWindow(self.view.window)]);
 if(self.memoManager&&mangoManagerActive==self&&mangoManagerPhase==1){
  mangoManagerPhase=2;MangoDiagEvent(@"窗口生命周期",[NSString stringWithFormat:@"管理器#%@ 已显示 · %@",self.managerDiagnosticID,MangoDiagWindow(self.view.window)]);
 }
}
- (void)viewDidDisappear:(BOOL)animated{
 [super viewDidDisappear:animated];
 if(self.memoManager&&!self.managerFinished){
  // A picker/editor may temporarily cover this controller. Only release
  // the slot when UIKit has actually detached the presented controller.
  if(self.isBeingDismissed||!self.presentingViewController){
   if(mangoManagerActive==self)mangoManagerPhase=3;
   __weak typeof(self) ws=self;
   dispatch_async(dispatch_get_main_queue(),^{MangoCareMemoPanel *p=ws;if(p&&!p.presentingViewController)[p finishMemoManager:@"外部关闭"];});
  }
 }
}
- (void)dealloc{
 if(self.memoManager)MangoDiagEvent(@"窗口生命周期",[NSString stringWithFormat:@"管理器#%@ 销毁",self.managerDiagnosticID?:@"—"]);
}
- (void)dismissViewControllerAnimated:(BOOL)animated completion:(void (^)(void))completion{if(self.independentClose&&!self.presentedViewController&&!self.presentingViewController){self.independentClose();if(completion)completion();return;}[super dismissViewControllerAnimated:animated completion:completion];}
- (void)finishDiagnosticAction{if(self.diagnosticActionClose){self.diagnosticActionClose();return;}[self closePanel];}
- (void)closePanel{
 if(self.closing){if(self.memoManager)MangoDiagEvent(@"防重入",@"拦截重复关闭");return;}
 if(!self.memoManager&&mangoManagerActive&&mangoManagerActive.managerParent==self){MangoDiagEvent(@"防重入",@"管理窗口活动时拦截父窗口关闭");return;}
 self.closing=YES;[self.view endEditing:YES];if(self.independentClose&&!self.memoManager){self.independentClose();return;}
 if(self.memoManager){
  if(mangoManagerActive==self)mangoManagerPhase=3;
  MangoDiagEvent(@"窗口生命周期",[NSString stringWithFormat:@"管理器#%@ 开始关闭 · %@",self.managerDiagnosticID,MangoDiagWindow(self.view.window)]);
  [self dismissViewControllerAnimated:NO completion:^{[self finishMemoManager:@"用户关闭"];}];return;
 }
 UIView *parent=self.parentCard;[self dismissViewControllerAnimated:YES completion:^{parent.hidden=NO;mangoMemoSettingsOpen=NO;}];
}
- (void)openMemoManager{
 if(!NSThread.isMainThread){__weak typeof(self) ws=self;dispatch_async(dispatch_get_main_queue(),^{[ws openMemoManager];});return;}
 mangoManagerRequests++;
 if(!mangoManagerActive&&mangoManagerPhase!=0){mangoManagerPhase=0;MangoDiagEvent(@"窗口生命周期",@"清理已释放的管理器状态");}
 if(mangoManagerActive||mangoManagerPhase!=0||self.memoManager||self.page!=5||self.closing||self.presentingMemoManager||self.presentedViewController||self.isBeingPresented||self.isBeingDismissed||!self.view.window||self.card.hidden){
  mangoManagerBlocked++;MangoDiagEvent(@"防重入",[NSString stringWithFormat:@"拦截展开 parent#%@ active#%@ phase=%@ local=%d presented=%d hidden=%d",MangoDiagID(self),MangoDiagID(mangoManagerActive),MangoManagerPhaseText(),self.presentingMemoManager,self.presentedViewController!=nil,self.card.hidden]);return;
 }
 self.presentingMemoManager=YES;
 MangoCareMemoPanel *manager=[MangoCareMemoPanel alertControllerWithTitle:@"" message:nil preferredStyle:UIAlertControllerStyleAlert];
 manager.memoManager=YES;manager.managerParent=self;manager.page=5;manager.targetWindow=self.view.window?:self.targetWindow;
 manager.managerSerial=++mangoManagerSerial;manager.managerDiagnosticID=MangoDiagID(manager);
 mangoManagerActive=manager;mangoManagerPhase=1;mangoManagerCreated++;
 MangoDiagEvent(@"窗口生命周期",[NSString stringWithFormat:@"管理器#%@ 创建 parent#%@ · %@",manager.managerDiagnosticID,MangoDiagID(self),MangoDiagWindow(self.view.window)]);
 manager.modalPresentationStyle=UIModalPresentationOverFullScreen;manager.modalTransitionStyle=UIModalTransitionStyleCrossDissolve;
 // Avoid cross-dissolve flash in SpringBoard; do not create a UIWindow or change key status.
 [self presentViewController:manager animated:NO completion:^{
  if(manager.viewIfLoaded.window)self.card.hidden=YES;
  if(mangoManagerActive==manager&&mangoManagerPhase==1&&manager.viewIfLoaded.window){mangoManagerPhase=2;MangoDiagEvent(@"窗口生命周期",[NSString stringWithFormat:@"管理器#%@ 展开完成",manager.managerDiagnosticID]);}
 }];
 // Recover only a presentation which never attached, not a slow close or a child picker.
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(1*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
  if(mangoManagerActive==manager&&mangoManagerPhase==1&&!manager.viewIfLoaded.window){
   MangoDiagEvent(@"异常事件",@"管理器未挂载，恢复父窗口");[manager finishMemoManager:@"打开失败"];
  }
 });
}
- (void)closeAllMemoSettings:(UILongPressGestureRecognizer *)g{if(g.state==UIGestureRecognizerStateBegan&&self.memoManager&&!self.imports){self.closeManagerAndParent=YES;[self closePanel];}}
- (void)navClose{
 if(self.imports){[self error:@"附件正在导入，请稍后关闭。"];return;}
 if(self.draft){UIAlertController *a=[UIAlertController alertControllerWithTitle:@"放弃编辑？" message:@"未保存的更改将被取消。" preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self) ws=self;
  [a addAction:[UIAlertAction actionWithTitle:@"继续编辑" style:UIAlertActionStyleCancel handler:nil]];
  [a addAction:[UIAlertAction actionWithTitle:@"放弃并关闭" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){[ws cancelMemo];if(ws.memoManager)ws.closeManagerAndParent=YES;[ws closePanel];}]];[self presentViewController:a animated:YES completion:nil];return;}
 if(self.memoManager)self.closeManagerAndParent=YES;[self closePanel];
}
- (void)navReturn{
 if(self.imports){[self error:@"附件正在导入，请稍后返回。"];return;}
 switch(self.page){
  case 0:case 5:if(self.memoManager||self.parentCard){[self closePanel];break;}if(self.settingsEntry)[self go:20];else if([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"])[self go:9];else [self closePanel];break;
  case 1:[self go:0];break;case 2:case 3:case 4:[self go:1];break;
  case 6:[self cancelMemo];break;case 7:[self go:5];break;case 8:case 11:case 12:[self go:6];break;
  case 13:[self go:0];break;case 10:if(self.diagnosticText.length)[self closePanel];else [self go:self.settingsEntry?20:9];break;case 21:[self go:20];break;case 22:[self go:21];break;
  default:[self navClose];break;
 }
}
- (void)installNavigation{
 UIView *host=self.card.contentView;UIScrollView *scroll=nil;
 for(UIView *v in host.subviews)if([v isKindOfClass:UIScrollView.class]){scroll=(UIScrollView *)v;break;}
 if(!scroll)return;self.contentScroll=scroll;scroll.showsVerticalScrollIndicator=YES;
 for(NSLayoutConstraint *c in host.constraints)if(c.firstItem==scroll&&c.firstAttribute==NSLayoutAttributeTop&&c.secondItem==host){c.constant=50;break;}
 self.fixedHeaderHeight=50;
 UIView *nav=[UIView new];nav.translatesAutoresizingMaskIntoConstraints=NO;nav.backgroundColor=[UIColor colorWithRed:1 green:.94 blue:.98 alpha:1];[host addSubview:nav];
 UIButton *back=[self installSideReturn:@selector(navReturn)];self.navBack=back;
 UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];[close setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];close.tintColor=[UIColor colorWithRed:.72 green:.29 blue:.48 alpha:1];close.accessibilityLabel=@"关闭芒果设置";close.translatesAutoresizingMaskIntoConstraints=NO;[close addTarget:self action:@selector(navClose) forControlEvents:UIControlEventTouchUpInside];[nav addSubview:close];
 __weak typeof(self) countdownOwner=self;UIButton *countdown=MangoPanelCountdown(self,^BOOL{return countdownOwner&&countdownOwner.page==9&&!countdownOwner.settingsEntry;},^{[countdownOwner closePanel];});[nav addSubview:countdown];[NSLayoutConstraint activateConstraints:@[[countdown.trailingAnchor constraintEqualToAnchor:close.leadingAnchor constant:-2],[countdown.centerYAnchor constraintEqualToAnchor:nav.centerYAnchor]]];
 UILabel *title=[self caption:@"芒果设置"];title.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];title.numberOfLines=1;title.adjustsFontSizeToFitWidth=YES;title.minimumScaleFactor=.7;title.textAlignment=NSTextAlignmentCenter;title.translatesAutoresizingMaskIntoConstraints=NO;[nav addSubview:title];self.navTitle=title;
 UIView *divider=[UIView new];divider.backgroundColor=[UIColor colorWithRed:.88 green:.55 blue:.69 alpha:.22];divider.translatesAutoresizingMaskIntoConstraints=NO;[nav addSubview:divider];
 [NSLayoutConstraint activateConstraints:@[[nav.leadingAnchor constraintEqualToAnchor:host.leadingAnchor],[nav.trailingAnchor constraintEqualToAnchor:host.trailingAnchor],[nav.topAnchor constraintEqualToAnchor:host.topAnchor],[nav.heightAnchor constraintEqualToConstant:50],
 [close.trailingAnchor constraintEqualToAnchor:nav.trailingAnchor constant:-6],[close.centerYAnchor constraintEqualToAnchor:nav.centerYAnchor],[close.widthAnchor constraintEqualToConstant:44],[close.heightAnchor constraintEqualToConstant:44],
 [title.leadingAnchor constraintEqualToAnchor:nav.leadingAnchor constant:50],[title.trailingAnchor constraintEqualToAnchor:countdown.leadingAnchor constant:-2],[title.centerYAnchor constraintEqualToAnchor:nav.centerYAnchor],
 [divider.leadingAnchor constraintEqualToAnchor:nav.leadingAnchor constant:14],[divider.trailingAnchor constraintEqualToAnchor:nav.trailingAnchor constant:-14],[divider.bottomAnchor constraintEqualToAnchor:nav.bottomAnchor],[divider.heightAnchor constraintEqualToConstant:.5]]];
}
- (void)attachMemoThumbnail:(UIButton *)b media:(NSDictionary *)a photo:(NSInteger)photo{
 if(!a&&photo<=0)return;for(NSLayoutConstraint *c in b.constraints)if([c.firstItem isKindOfClass:UIStackView.class]&&c.firstAttribute==NSLayoutAttributeTrailing){c.constant=-52;break;}
 UIImageView *iv=[UIImageView new];iv.translatesAutoresizingMaskIntoConstraints=NO;iv.contentMode=UIViewContentModeScaleAspectFill;iv.clipsToBounds=YES;iv.layer.cornerRadius=7;iv.userInteractionEnabled=NO;iv.backgroundColor=[UIColor colorWithWhite:1 alpha:.55];[b addSubview:iv];[NSLayoutConstraint activateConstraints:@[[iv.trailingAnchor constraintEqualToAnchor:b.trailingAnchor constant:-27],[iv.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],[iv.widthAnchor constraintEqualToConstant:38],[iv.heightAnchor constraintEqualToConstant:34]]];
 BOOL video=MangoMemoIsVideo(a);if(video){UIImageView *play=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"play.circle.fill"]];play.tintColor=UIColor.whiteColor;play.backgroundColor=[UIColor colorWithWhite:0 alpha:.32];play.layer.cornerRadius=8;play.translatesAutoresizingMaskIntoConstraints=NO;play.userInteractionEnabled=NO;[iv addSubview:play];[NSLayoutConstraint activateConstraints:@[[play.centerXAnchor constraintEqualToAnchor:iv.centerXAnchor],[play.centerYAnchor constraintEqualToAnchor:iv.centerYAnchor],[play.widthAnchor constraintEqualToConstant:16],[play.heightAnchor constraintEqualToConstant:16]]];}
 __weak UIImageView *wi=iv;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *image=MangoMemoMediaThumb(a,photo);dispatch_async(dispatch_get_main_queue(),^{wi.image=image?:[UIImage systemImageNamed:video?@"play.rectangle":@"photo"];});});
}
- (UIButton *)memoThemeTile:(NSInteger)theme{
    NSArray *names=[@[@"经典",@"手账",@"画廊",@"星海",@"秘境"] arrayByAddingObjectsFromArray:MangoMagicNames(NO)];

    UIButton *b=[self miniatureStyle:theme
                               name:names[theme]
                               care:NO
                           selected:MangoMemoTheme()==theme];

    __weak typeof(self) ws=self;

    [b addAction:[UIAction actionWithHandler:^(UIAction *x){
        if(!ws)return;

        NSInteger oldTheme=MangoMemoTheme();
        if(oldTheme==theme)return;

        [[MangoCareStore shared] setInteger:theme
                                   forKey:@"MangoMemoTheme"];

        [UIView performWithoutAnimation:^{
            for(UIView *row in [ws.stack.arrangedSubviews copy]){
                if(![row isKindOfClass:UIStackView.class])continue;

                UIStackView *styleRow=(UIStackView *)row;

                if(styleRow.arrangedSubviews.count!=5)continue;

                for(UIView *item in [styleRow.arrangedSubviews copy]){
                    if(![item isKindOfClass:UIButton.class])continue;

                    NSInteger index=item.tag;

                    if(index<0 || index>=(NSInteger)names.count)continue;
                    if(index!=oldTheme && index!=theme)continue;
                    if(![item.accessibilityLabel isEqualToString:names[index]])continue;

                    NSUInteger position=[styleRow.arrangedSubviews indexOfObject:item];

                    if(position==NSNotFound)continue;

                    UIButton *replacement=[ws memoThemeTile:index];

                    [styleRow removeArrangedSubview:item];
                    [item removeFromSuperview];
                    [styleRow insertArrangedSubview:replacement atIndex:position];
                }
            }
        }];
    }] forControlEvents:UIControlEventTouchUpInside];

    [b addGestureRecognizer:[[UILongPressGestureRecognizer alloc]
        initWithTarget:self
        action:@selector(previewMemoTheme:)]];

    return b;
}
- (void)previewMemoTheme:(UILongPressGestureRecognizer *)g{
 if(g.state!=UIGestureRecognizerStateBegan)return;NSInteger theme=MAX(0,MIN(9,g.view.tag));UIViewController *p=[UIViewController new];p.modalPresentationStyle=UIModalPresentationOverFullScreen;p.view.backgroundColor=[UIColor colorWithWhite:0 alpha:.22];UIView *v=[UIView new];v.translatesAutoresizingMaskIntoConstraints=NO;v.backgroundColor=[UIColor colorWithCGColor:(__bridge CGColorRef)MangoMemoThemeColors(theme)[0]];v.layer.cornerRadius=theme==1?12:theme==2?30:22;[p.view addSubview:v];if(theme>=3){CAGradientLayer *g=[CAGradientLayer layer];g.frame=CGRectMake(0,0,218,220);g.colors=MangoMemoThemeColors(theme);g.cornerRadius=22;[v.layer insertSublayer:g atIndex:0];MangoMemoAnimateTheme(g,theme);MangoMemoThemeOrnaments(v,theme,g.frame);}
 UILabel *t=[self caption:([@[@"经典玻璃 · 普通卡片",@"奶油手账 · 普通卡片",@"梦幻画廊 · 普通卡片",@"幻梦星海 · 动态卡片",@"浮光秘境 · 动态卡片"] arrayByAddingObjectsFromArray:MangoMagicNames(NO)])[theme]];t.textAlignment=NSTextAlignmentCenter;t.font=[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];UILabel *body=[self caption:@"记得好好照顾自己。\n展开后可浏览全部提醒。"];body.textAlignment=NSTextAlignmentCenter;UIStackView *stack=[[UIStackView alloc]initWithArrangedSubviews:@[t,body]];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=18;stack.translatesAutoresizingMaskIntoConstraints=NO;[v addSubview:stack];UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];[close setTitle:@"关闭预览" forState:UIControlStateNormal];close.translatesAutoresizingMaskIntoConstraints=NO;[p.view addSubview:close];__weak UIViewController *wp=p;[close addAction:[UIAction actionWithHandler:^(UIAction *a){[wp dismissViewControllerAnimated:YES completion:nil];}] forControlEvents:UIControlEventTouchUpInside];[NSLayoutConstraint activateConstraints:@[[v.widthAnchor constraintEqualToConstant:theme==1?244:theme==2?232:218],[v.heightAnchor constraintEqualToConstant:theme==1?190:theme==2?258:220],[v.centerXAnchor constraintEqualToAnchor:p.view.centerXAnchor],[v.centerYAnchor constraintEqualToAnchor:p.view.centerYAnchor],[stack.centerYAnchor constraintEqualToAnchor:v.centerYAnchor],[stack.leadingAnchor constraintEqualToAnchor:v.leadingAnchor constant:14],[stack.trailingAnchor constraintEqualToAnchor:v.trailingAnchor constant:-14],[close.centerXAnchor constraintEqualToAnchor:v.centerXAnchor],[close.topAnchor constraintEqualToAnchor:v.bottomAnchor constant:12],[close.heightAnchor constraintEqualToConstant:44]]];[self presentViewController:p animated:YES completion:nil];
}
- (UIButton *)memoTile:(NSString *)title subtitle:(NSString *)subtitle symbol:(NSString *)symbol block:(void (^)(void))block{
 UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.backgroundColor=[self pink];b.layer.cornerRadius=12;b.layer.cornerCurve=kCACornerCurveContinuous;b.accessibilityLabel=[NSString stringWithFormat:@"%@，%@",title?:@"",subtitle?:@""];[b.heightAnchor constraintEqualToConstant:self.page==0?39:46].active=YES;
 UILabel *h=[self caption:title];h.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];h.numberOfLines=1;h.lineBreakMode=NSLineBreakByTruncatingTail;
 UILabel *s=[self caption:subtitle];s.font=[UIFont systemFontOfSize:10 weight:UIFontWeightRegular];s.textColor=[UIColor colorWithRed:.57 green:.32 blue:.46 alpha:1];s.numberOfLines=1;s.lineBreakMode=NSLineBreakByTruncatingTail;
 UIStackView *text=[[UIStackView alloc]initWithArrangedSubviews:@[h,s]];text.axis=UILayoutConstraintAxisVertical;text.spacing=1;text.translatesAutoresizingMaskIntoConstraints=NO;text.userInteractionEnabled=NO;[b addSubview:text];
 UIImageView *chevron=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIImageSymbolWeightSemibold]]];chevron.tintColor=[self ink];chevron.translatesAutoresizingMaskIntoConstraints=NO;chevron.userInteractionEnabled=NO;[b addSubview:chevron];
 CGFloat left=10;if(symbol.length){UIImageView *icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbol]];icon.tintColor=[UIColor colorWithRed:.75 green:.30 blue:.49 alpha:1];icon.contentMode=UIViewContentModeScaleAspectFit;icon.translatesAutoresizingMaskIntoConstraints=NO;icon.userInteractionEnabled=NO;[b addSubview:icon];[NSLayoutConstraint activateConstraints:@[[icon.leadingAnchor constraintEqualToAnchor:b.leadingAnchor constant:9],[icon.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],[icon.widthAnchor constraintEqualToConstant:17],[icon.heightAnchor constraintEqualToConstant:17]]];left=32;}
 [NSLayoutConstraint activateConstraints:@[[text.leadingAnchor constraintEqualToAnchor:b.leadingAnchor constant:left],[text.trailingAnchor constraintEqualToAnchor:chevron.leadingAnchor constant:-6],[text.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],[chevron.trailingAnchor constraintEqualToAnchor:b.trailingAnchor constant:-9],[chevron.centerYAnchor constraintEqualToAnchor:b.centerYAnchor],[chevron.widthAnchor constraintEqualToConstant:10]]];
 [b addAction:[UIAction actionWithHandler:^(UIAction *a){if(block)block();}] forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)confirmDeleteSelected{
 NSArray *selected=MangoMemoEnabled();if(!selected.count)return;
 NSMutableSet *ids=[NSMutableSet set];for(NSDictionary *memo in selected)if([memo[@"id"] isKindOfClass:NSString.class])[ids addObject:memo[@"id"]];
 if(!ids.count)return;NSString *root=[MangoMemoStorageRoot() copy];__weak typeof(self) ws=self;
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"删除已勾选备忘录？" message:[NSString stringWithFormat:@"将永久删除 %lu 条备忘录及其独立提醒和专属附件，无法撤销。",(unsigned long)ids.count] preferredStyle:UIAlertControllerStyleAlert];
 [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 [a addAction:[UIAlertAction actionWithTitle:@"确认删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){if(!MangoMemoDeleteIDs(ids,root)){[ws error:@"删除失败或存储模式已改变，请重试。"];return;}if([mangoReminderBanner isKindOfClass:MangoMemoBanner.class])[(MangoMemoBanner *)mangoReminderBanner close];[ws render];}]];
 [self presentViewController:a animated:YES completion:nil];
}
- (void)refreshSettingsApps{
 UIStackView *list=self.settingsAppList;if(!list)return;
 for(UIView *v in list.arrangedSubviews.copy){[list removeArrangedSubview:v];[v removeFromSuperview];}
 NSString *q=self.settingsSearch?:@"";__weak typeof(self) ws=self;NSUInteger count=0;
 for(NSDictionary *app in self.settingsApps){NSString *bid=app[@"id"],*name=app[@"name"]?:bid;if(!bid.length)continue;if(q.length&&[name localizedCaseInsensitiveContainsString:q]==NO&&[bid localizedCaseInsensitiveContainsString:q]==NO)continue;
  UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.backgroundColor=[self pink];b.layer.cornerRadius=10;b.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];[b setTitle:[NSString stringWithFormat:@"  %@  ›",name] forState:UIControlStateNormal];[b setTitleColor:[self ink] forState:UIControlStateNormal];b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;[b.heightAnchor constraintEqualToConstant:34].active=YES;
  UIImage *icon=nil;@try{SEL sel=NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");if([UIImage respondsToSelector:sel])icon=((id(*)(id,SEL,id,NSInteger,CGFloat))objc_msgSend)(UIImage.class,sel,bid,0,UIScreen.mainScreen.scale);}@catch(NSException *e){}
  if([icon isKindOfClass:UIImage.class]){UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(24,24)];icon=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0,0,24,24) cornerRadius:5] addClip];[icon drawInRect:CGRectMake(0,0,24,24)];}];[b setImage:[icon imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal] forState:UIControlStateNormal];}
  [b addAction:[UIAction actionWithHandler:^(UIAction *x){ws.settingsBid=bid;ws.settingsName=name;[ws go:22];}] forControlEvents:UIControlEventTouchUpInside];[list addArrangedSubview:b];count++;
 }if(!count)[list addArrangedSubview:[self caption:@"未找到匹配应用"]];
}
- (void)header:(NSString *)title sub:(NSString *)sub{
 for(UIView *v in self.stack.arrangedSubviews.copy){[self.stack removeArrangedSubview:v];[v removeFromSuperview];}
 self.stack.spacing=self.page==5?5:self.page==1?4:7;
 self.navTitle.text=title.length?title:@"芒果设置";[self setSideReturnVisible:self.page!=9&&self.page!=20];
 if(sub.length)[self.stack addArrangedSubview:[self caption:sub]];
}
- (void)number:(NSString *)title value:(NSInteger)value max:(NSInteger)max done:(void (^)(NSInteger))done{
 // A compact numeric alert avoids full-screen text editors.
 UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:[NSString stringWithFormat:@"1–%ld",(long)max] preferredStyle:UIAlertControllerStyleAlert];a.view.tintColor=[self ink];
 [a addTextFieldWithConfigurationHandler:^(UITextField *f){f.keyboardType=UIKeyboardTypeNumberPad;f.text=[NSString stringWithFormat:@"%ld",(long)value];}];
 __weak UIAlertController *wa=a;
 [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
 [a addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act){NSString *s=wa.textFields.firstObject.text;NSInteger n=s.integerValue;if(s.length&&[s rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet].location==NSNotFound&&n>=1&&n<=max){done(n);}}]];
 MangoAttachTapPulse(a.view);[self presentViewController:a animated:YES completion:nil];
}
- (void)previewImportedMemoMedia:(UILongPressGestureRecognizer *)g{if(g.state!=UIGestureRecognizerStateBegan)return;NSDictionary *a=objc_getAssociatedObject(g.view,&MangoMemoMediaPreviewKey);if(!a)return;UIWindow *w=self.view.window?:self.targetWindow;if(MangoMemoIsVideo(a))MangoMemoOpenVideo(w,a);else MangoMemoOpenImage(w,a);}
- (void)previewMemoPhoto:(UILongPressGestureRecognizer *)g{if(g.state!=UIGestureRecognizerStateBegan)return;UIImage *im=MangoMemoBuiltinPhoto((NSUInteger)g.view.tag);if(!im)return;MangoMemoOpenPicture(self.view.window?:self.targetWindow,im);}
- (void)updateMemoFooter{
 if(!self.memoScrollBottom){for(NSLayoutConstraint *c in self.card.contentView.constraints){if([c.firstItem isKindOfClass:UIScrollView.class]&&c.firstAttribute==NSLayoutAttributeBottom&&c.secondItem==self.card.contentView){self.memoScrollBottom=c;break;}}}
 if(self.page!=6){[self.memoFooter removeFromSuperview];self.memoFooter=nil;self.memoScrollBottom.constant=0;return;}
 if(!self.memoFooter){__weak typeof(self) ws=self;
 UIStackView *f=[[UIStackView alloc]initWithArrangedSubviews:@[[self button:@"取消" selected:NO block:^{[ws cancelMemo];}],[self button:@"保存" selected:YES block:^{[ws saveMemo];}]]];f.axis=UILayoutConstraintAxisHorizontal;f.distribution=UIStackViewDistributionFillEqually;f.spacing=8;f.translatesAutoresizingMaskIntoConstraints=NO;[self.card.contentView addSubview:f];self.memoFooter=f;
 [NSLayoutConstraint activateConstraints:@[[f.leadingAnchor constraintEqualToAnchor:self.card.contentView.leadingAnchor constant:18],[f.trailingAnchor constraintEqualToAnchor:self.card.contentView.trailingAnchor constant:-18-MangoReturnRailWidth],[f.bottomAnchor constraintEqualToAnchor:self.card.contentView.bottomAnchor constant:-12]]];}
 self.memoScrollBottom.constant=-72;
}
- (void)mountMemoStackInOuterScroll:(BOOL)outer{
 UIStackView *fixed=self.memoFixedStack;if(!fixed)return;
 UIView *host=self.card.contentView;
 if(outer&&fixed.superview!=self.memoOuterStack){
  [NSLayoutConstraint deactivateConstraints:self.memoFixedRules?:@[]];self.memoFixedRules=nil;
  [fixed removeFromSuperview];[self.memoOuterStack addArrangedSubview:fixed];
 }else if(!outer&&fixed.superview!=host){
  [self.memoOuterStack removeArrangedSubview:fixed];[fixed removeFromSuperview];
  fixed.translatesAutoresizingMaskIntoConstraints=NO;[host addSubview:fixed];
  self.memoFixedRules=@[[fixed.topAnchor constraintEqualToAnchor:host.topAnchor constant:70],
    [fixed.leadingAnchor constraintEqualToAnchor:host.leadingAnchor constant:18],
    [fixed.trailingAnchor constraintEqualToAnchor:host.trailingAnchor constant:-18-MangoReturnRailWidth]];
  [NSLayoutConstraint activateConstraints:self.memoFixedRules];
 }
 self.contentScroll.hidden=!outer;self.contentScroll.scrollEnabled=YES;self.contentScroll.showsVerticalScrollIndicator=outer;
 self.returnScroll.sideReturn=outer?self.sideReturnButton:nil;
 self.memoListScroll.memoRail=outer?nil:self.sideReturnButton;
 self.memoListScroll.railViewport=self.contentScroll;
}
- (void)prepareMemoStack{
 if(self.page!=5||!self.memoManager){
  if(self.memoFixedStack){
   [NSLayoutConstraint deactivateConstraints:self.memoFixedRules?:@[]];self.memoFixedRules=nil;
   [self.memoOuterStack removeArrangedSubview:self.memoFixedStack];[self.memoFixedStack removeFromSuperview];self.memoFixedStack=nil;
  }
  self.stack=self.memoOuterStack?:self.stack;
  self.contentScroll.hidden=NO;self.contentScroll.scrollEnabled=YES;self.contentScroll.showsVerticalScrollIndicator=YES;self.returnScroll.sideReturn=self.sideReturnButton;
  return;
 }
 if(!self.memoFixedStack){
  for(UIView *v in self.memoOuterStack.arrangedSubviews.copy){[self.memoOuterStack removeArrangedSubview:v];[v removeFromSuperview];}
  UIStackView *fixed=[UIStackView new];fixed.axis=UILayoutConstraintAxisVertical;fixed.spacing=5;fixed.translatesAutoresizingMaskIntoConstraints=NO;
  self.memoFixedStack=fixed;self.stack=fixed;[self mountMemoStackInOuterScroll:NO];
 }else self.stack=self.memoFixedStack;
}
- (CGFloat)memoListPreferredHeight{
 CGFloat total=self.memoListCount?self.memoListCount*46+MAX(0,(NSInteger)self.memoListCount-1)*5:0;
 return MIN(total,self.memoManager?450:199);
}
- (void)layoutMemoListViewport{
 if(self.page!=5||!self.memoManager||!self.memoFixedStack)return;
 CGRect safe=MangoUIPanelViewport(self.view,YES);
 if(safe.size.width<=1||safe.size.height<=1)return;
 CGFloat width=MangoUIPanelWidth(MangoUIPanelViewport(self.view,NO),580);
 CGFloat available=MAX(1,MIN(620,safe.size.height-16));
 CGSize fit=[self.stack systemLayoutSizeFittingSize:CGSizeMake(MAX(1,width-36-self.returnRailWidth),UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
 CGFloat fixed=MAX(0,fit.height-(self.memoListHeight?self.memoListHeight.constant:0))+38+self.fixedHeaderHeight;
 CGFloat room=MAX(0,available-fixed-2);
 CGFloat total=self.memoListCount*46+MAX(0,(NSInteger)self.memoListCount-1)*5;
 CGFloat desired=self.memoManager?total:MIN(total,199);
 BOOL outer=self.memoListHeight?room<46:fixed>available;
 if(self.memoListHeight){
  CGFloat height=MIN(desired,MAX(46,room));
  if(fabs(self.memoListHeight.constant-height)>.5)self.memoListHeight.constant=height;
 }
 // Only extremely short layouts use the ordinary outer scroll to keep
 // all controls reachable. Both list and outer scroll remain enabled there.
 [self mountMemoStackInOuterScroll:outer];
 NSString *layout=[NSString stringWithFormat:@"panel#%@ manager=%d outer=%d rows=%lu height=%.0f",MangoDiagID(self),self.memoManager,outer,(unsigned long)self.memoListCount,self.memoListHeight.constant];
 if(![self.memoLayoutDiagnostic isEqualToString:layout]){self.memoLayoutDiagnostic=layout;MangoDiagEvent(@"列表布局",layout);}
}
- (void)clearReminderPinned{
 [NSLayoutConstraint deactivateConstraints:self.reminderPinnedRules?:@[]];self.reminderPinnedRules=nil;if(self.reminderPinned.superview==self.stack)[self.stack removeArrangedSubview:self.reminderPinned];[self.reminderPinned removeFromSuperview];self.reminderPinned=nil;
 if(!self.reminderScrollTop)for(NSLayoutConstraint *c in self.card.contentView.constraints)if(c.firstItem==self.contentScroll&&c.firstAttribute==NSLayoutAttributeTop&&c.secondItem==self.card.contentView){self.reminderScrollTop=c;break;}
 self.reminderScrollTop.constant=50;self.fixedHeaderHeight=50;
}
- (void)pinReminderRows:(NSArray<UIView *> *)rows{
 if(!rows.count)return;UIView *host=self.card.contentView;
 UIStackView *p=[UIStackView new];p.axis=UILayoutConstraintAxisVertical;p.spacing=4;p.translatesAutoresizingMaskIntoConstraints=NO;
 for(UIView *v in rows){[self.stack removeArrangedSubview:v];[v removeFromSuperview];[p addArrangedSubview:v];}
 UIView *line=[UIView new];line.backgroundColor=[UIColor colorWithRed:.88 green:.55 blue:.69 alpha:.25];[line.heightAnchor constraintEqualToConstant:.5].active=YES;[p addArrangedSubview:line];
 [host addSubview:p];self.reminderPinned=p;self.reminderPinnedRules=@[[p.topAnchor constraintEqualToAnchor:host.topAnchor constant:58],[p.leadingAnchor constraintEqualToAnchor:host.leadingAnchor constant:18],[p.trailingAnchor constraintEqualToAnchor:host.trailingAnchor constant:-18-MangoReturnRailWidth]];
 [NSLayoutConstraint activateConstraints:self.reminderPinnedRules];[self layoutReminderPinned];
}
- (void)layoutReminderPinned{
 if(!self.reminderPinned)return;CGRect safe=MangoUIPanelViewport(self.view,NO);if(!MangoUIRectOK(safe))return;
 CGFloat width=MAX(1,MangoUIPanelWidth(safe,580)-36-MangoReturnRailWidth);
 CGFloat h=[self.reminderPinned systemLayoutSizeFittingSize:CGSizeMake(width,UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel].height;
 CGRect available=MangoUIPanelViewport(self.view,YES);
 if(!MangoUIRectOK(available))return;
 BOOL useScroll=available.size.height-16<58+h+100;
 UIView *host=self.card.contentView;UIStackView *p=self.reminderPinned;
 if(useScroll&&p.superview!=self.stack){
  [NSLayoutConstraint deactivateConstraints:self.reminderPinnedRules?:@[]];self.reminderPinnedRules=nil;[p removeFromSuperview];[self.stack insertArrangedSubview:p atIndex:0];
 }else if(!useScroll&&p.superview!=host){
  [self.stack removeArrangedSubview:p];[p removeFromSuperview];[host addSubview:p];
  self.reminderPinnedRules=@[[p.topAnchor constraintEqualToAnchor:host.topAnchor constant:58],[p.leadingAnchor constraintEqualToAnchor:host.leadingAnchor constant:18],[p.trailingAnchor constraintEqualToAnchor:host.trailingAnchor constant:-18-MangoReturnRailWidth]];
  [NSLayoutConstraint activateConstraints:self.reminderPinnedRules];
 }
 CGFloat top=useScroll?50:58+h+4;if(fabs(self.reminderScrollTop.constant-top)>.5)self.reminderScrollTop.constant=top;self.fixedHeaderHeight=top;
}
- (void)styleTestButton:(UIButton *)b{
 b.accessibilityIdentifier=@"MangoTestButton";
 UIColor *light=[UIColor colorWithRed:.94 green:.51 blue:.70 alpha:1],*deep=[UIColor colorWithRed:.65 green:.17 blue:.37 alpha:1];b.backgroundColor=light;b.layer.cornerRadius=14;b.layer.cornerCurve=kCACornerCurveContinuous;b.layer.borderWidth=.7;b.layer.borderColor=[UIColor colorWithWhite:1 alpha:.85].CGColor;[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];[b setTitle:@"测试" forState:UIControlStateNormal];
 b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];[b setImage:[UIImage systemImageNamed:@"play.circle" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];b.tintColor=UIColor.whiteColor;[b.widthAnchor constraintEqualToConstant:68].active=YES;
 [b addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *v=(UIButton *)a.sender;v.backgroundColor=deep;if(!UIAccessibilityIsReduceMotionEnabled())v.transform=CGAffineTransformMakeScale(.94,.94);}] forControlEvents:UIControlEventTouchDown|UIControlEventTouchDragEnter];
 [b addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *v=(UIButton *)a.sender;v.backgroundColor=deep;[UIView animateWithDuration:.26 delay:0 usingSpringWithDamping:.72 initialSpringVelocity:.2 options:UIViewAnimationOptionBeginFromCurrentState animations:^{v.backgroundColor=light;v.transform=CGAffineTransformIdentity;} completion:nil];}] forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchCancel|UIControlEventTouchUpOutside|UIControlEventTouchDragExit];
}
- (void)viewDidLayoutSubviews{
 // The sizing helpers and inherited sheet must consume one oriented
 // canvas; resolve the card before resizing embedded editors and rails.
 MangoUIPanelCanvasSync(self.view);
 [self layoutReminderPinned];[self layoutMemoListViewport];
 [super viewDidLayoutSubviews];
 if(self.page==1)[self resizeCareEditor];
 if(self.page==5&&self.contentScroll.hidden){
  if(self.memoListScroll)MangoUpdateSideReturnForViewport(self.sideReturnButton,self.contentScroll,self.memoListScroll);
  else MangoUpdateSideReturn(self.sideReturnButton,self.contentScroll);
 }
}
- (void)addDiagnosticSection:(NSString *)name lines:(NSArray<NSString *> *)lines{
 if(!lines.count)return;
 UILabel *heading=[self caption:name];heading.font=[UIFont systemFontOfSize:13 weight:UIFontWeightBold];heading.textColor=[UIColor colorWithRed:.72 green:.26 blue:.45 alpha:1];
 UIStackView *col=[UIStackView new];col.axis=UILayoutConstraintAxisVertical;col.spacing=5;col.translatesAutoresizingMaskIntoConstraints=NO;
 [col addArrangedSubview:heading];
 for(NSString *line in lines){
  UILabel *l=[self caption:line];l.font=[UIFont systemFontOfSize:12 weight:UIFontWeightRegular];l.textAlignment=NSTextAlignmentLeft;l.numberOfLines=0;
  l.lineBreakMode=NSLineBreakByCharWrapping;
  if([line containsString:@"运行中"]||[line containsString:@"已启动"]||[line containsString:@"读写正常"]||[line containsString:@"已确认"])l.textColor=[UIColor colorWithRed:.21 green:.44 blue:.34 alpha:1];
  else if([line containsString:@"失败"]||[line containsString:@"未匹配"]||[line containsString:@"读取中"])l.textColor=[UIColor colorWithRed:.65 green:.32 blue:.31 alpha:1];
  [col addArrangedSubview:l];
 }
 UIView *card=[UIView new];card.backgroundColor=[UIColor colorWithRed:1 green:.90 blue:.95 alpha:.78];card.layer.cornerRadius=14;card.layer.borderWidth=.6;card.layer.borderColor=[UIColor colorWithWhite:1 alpha:.85].CGColor;[card addSubview:col];
 [NSLayoutConstraint activateConstraints:@[[col.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:10],[col.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-10],[col.topAnchor constraintEqualToAnchor:card.topAnchor constant:9],[col.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-9]]];
 [self.stack addArrangedSubview:card];
}
- (void)renderDiagnosticText:(NSString *)info{
 NSString *section=@"版本与运行状态";NSMutableArray<NSString *> *lines=[NSMutableArray array];
 for(NSString *raw in [info componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]){
  if(!raw.length)continue;
  NSString *next=nil;
  if([raw hasPrefix:@"备忘录窗口："]||[raw hasPrefix:@"窗口与状态栏："])next=@"窗口与状态栏";
  else if([raw hasPrefix:@"悬浮详情："])next=@"悬浮运行详情";
  else if([raw hasPrefix:@"最近运行事件："])next=@"全局关键事件";
  else if([raw hasPrefix:@"备忘录存储："]||[raw hasPrefix:@"共享访问组件："]||[raw hasPrefix:@"存储根目录："])next=@"存储与共享";
  else if([raw hasPrefix:@"备忘录："]||[raw hasPrefix:@"统一提醒："]||[raw hasPrefix:@"独立提醒："]||[raw hasPrefix:@"关心提醒："]||[raw hasPrefix:@"悬浮："])next=@"提醒与悬浮";
  else if([raw hasPrefix:@"模式："]||[raw hasPrefix:@"快手模式："]||[raw hasPrefix:@"容器："]||[raw hasPrefix:@"启动："]||[raw hasPrefix:@"翻页："])next=@"滑动运行";
  else if([raw hasPrefix:@"作品："]||[raw hasPrefix:@"原生接口："]||[raw hasPrefix:@"TT："])next=@"作品与播放器";
  else if([raw hasPrefix:@"作品识别："]||[raw hasPrefix:@"商品卡/热点卡："]||[raw hasPrefix:@"作品时钟："]||[raw hasPrefix:@"倒计时："])next=@"识别与倒计时";
  else if([raw hasPrefix:@"通用容器诊断："]||[raw hasPrefix:@"小说："])next=@"应用专项诊断";
  if(next&&![next isEqualToString:section]){[self addDiagnosticSection:section lines:lines];[lines removeAllObjects];section=next;}
  [lines addObject:raw];
 }
 [self addDiagnosticSection:section lines:lines];
}
- (void)render{
 if(self.page==5&&self.memoListScroll)self.memoListOffset=self.memoListScroll.contentOffset.y;
 self.memoListScroll=nil;self.memoListHeight=nil;[self clearReminderPinned];[self prepareMemoStack];
 MangoCareStore *d=[MangoCareStore shared];__weak typeof(self) ws=self;
 if(self.page==9){
  [self header:@"" sub:nil];for(UIView *v in self.stack.arrangedSubviews.copy){[self.stack removeArrangedSubview:v];[v removeFromSuperview];}
  self.stack.spacing=10;
  UIColor *accent=[UIColor colorWithRed:.77 green:.27 blue:.48 alpha:1];
  UILabel *brand=[self caption:@"🥭"];brand.font=[UIFont systemFontOfSize:30];brand.textAlignment=NSTextAlignmentCenter;[brand.widthAnchor constraintEqualToConstant:46].active=YES;
  UILabel *title=[self caption:@"芒果自动滑动"];title.font=[UIFont systemFontOfSize:19 weight:UIFontWeightBold];
  UILabel *sub=[self caption:@"MANGO  /  日常陪伴"];sub.font=[UIFont systemFontOfSize:10 weight:UIFontWeightMedium];sub.textColor=[UIColor colorWithRed:.52 green:.27 blue:.42 alpha:1];
  UIStackView *titles=[[UIStackView alloc]initWithArrangedSubviews:@[title,sub]];titles.axis=UILayoutConstraintAxisVertical;titles.spacing=3;
  UIButton *close=[UIButton buttonWithType:UIButtonTypeSystem];[close setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightBold]] forState:UIControlStateNormal];close.tintColor=accent;close.backgroundColor=[UIColor colorWithWhite:1 alpha:.78];close.layer.cornerRadius=15;[close.widthAnchor constraintEqualToConstant:30].active=YES;[close.heightAnchor constraintEqualToConstant:30].active=YES;[close addAction:[UIAction actionWithHandler:^(UIAction *a){[ws closePanel];}] forControlEvents:UIControlEventTouchUpInside];
  UIStackView *top=[[UIStackView alloc]initWithArrangedSubviews:@[brand,titles,[UIView new]]];top.alignment=UIStackViewAlignmentCenter;top.spacing=8;[self.stack addArrangedSubview:top];
  NSMutableArray<UIView *> *tiles=[NSMutableArray array];NSArray *names=@[@"小芒关心你",@"小芒备忘录"],*symbols=@[@"heart.fill",@"note.text"],*hints=@[@"温柔陪伴",@"随手记录"];
  for(NSInteger i=0;i<2;i++){
   NSInteger page=i?5:0;UIButton *tile=[UIButton buttonWithType:UIButtonTypeCustom];tile.backgroundColor=[UIColor colorWithRed:1 green:i?.95:.91 blue:i?.98:.95 alpha:.98];tile.layer.cornerRadius=21;tile.layer.cornerCurve=kCACornerCurveContinuous;tile.layer.borderWidth=1;tile.layer.borderColor=[UIColor colorWithWhite:1 alpha:.95].CGColor;tile.accessibilityLabel=names[i];[tile.heightAnchor constraintEqualToConstant:112].active=YES;
   UIView *circle=[UIView new];circle.backgroundColor=[UIColor colorWithRed:1 green:.80 blue:.89 alpha:.85];circle.layer.cornerRadius=19;circle.translatesAutoresizingMaskIntoConstraints=NO;circle.userInteractionEnabled=NO;
   UIImageView *glyph=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:symbols[i] withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightSemibold]]];glyph.tintColor=accent;glyph.contentMode=UIViewContentModeScaleAspectFit;glyph.translatesAutoresizingMaskIntoConstraints=NO;[circle addSubview:glyph];
   UILabel *name=[self caption:names[i]];name.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];name.textAlignment=NSTextAlignmentCenter;name.adjustsFontSizeToFitWidth=YES;name.minimumScaleFactor=.8;
   UILabel *hint=[self caption:hints[i]];hint.font=[UIFont systemFontOfSize:11 weight:UIFontWeightMedium];hint.textColor=[UIColor colorWithRed:.55 green:.29 blue:.43 alpha:1];hint.textAlignment=NSTextAlignmentCenter;
   UIStackView *column=[[UIStackView alloc]initWithArrangedSubviews:@[circle,name,hint]];column.axis=UILayoutConstraintAxisVertical;column.alignment=UIStackViewAlignmentCenter;column.spacing=5;column.userInteractionEnabled=NO;column.translatesAutoresizingMaskIntoConstraints=NO;[tile addSubview:column];
   [NSLayoutConstraint activateConstraints:@[[circle.widthAnchor constraintEqualToConstant:38],[circle.heightAnchor constraintEqualToConstant:38],[glyph.centerXAnchor constraintEqualToAnchor:circle.centerXAnchor],[glyph.centerYAnchor constraintEqualToAnchor:circle.centerYAnchor],[glyph.widthAnchor constraintEqualToConstant:22],[glyph.heightAnchor constraintEqualToConstant:22],[column.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],[column.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor constant:6],[column.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-6]]];
   [tile addAction:[UIAction actionWithHandler:^(UIAction *a){[ws go:page];}] forControlEvents:UIControlEventTouchUpInside];[tiles addObject:tile];
  }
  [self row:tiles];MangoOrdinaryCapsule *ordinary=[MangoOrdinaryCapsule new];[ordinary refreshState];
  UIView *ordinaryRow=MangoOrdinaryCapsuleRow(ordinary);[ordinaryRow.widthAnchor constraintEqualToConstant:128].active=YES;UIView *spacer=top.arrangedSubviews.lastObject;[top removeArrangedSubview:spacer];[spacer removeFromSuperview];[titles setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];[top addArrangedSubview:ordinaryRow];UIButton *diagnostic=[self button:@"诊断信息  ›" selected:NO block:^{[ws go:10];}];[diagnostic setImage:[[UIImage systemImageNamed:@"waveform.path.ecg"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] forState:UIControlStateNormal];diagnostic.tintColor=accent;diagnostic.backgroundColor=[UIColor colorWithWhite:1 alpha:.56];[self.stack addArrangedSubview:diagnostic];[self switchRow:@"合并小芒返回" on:![d boolForKey:@"MangoGlobalBackOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoGlobalBackOff"];notify_post("com.mango.scroll.global.keyboard.v1");}];
 }else if(self.page==20){
  [self header:@"芒果悬浮功能" sub:@"MANGO · 与悬浮面板共用设置"];[self switchRow:@"合并小芒返回" on:![d boolForKey:@"MangoGlobalBackOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoGlobalBackOff"];notify_post("com.mango.scroll.global.keyboard.v1");}];NSInteger backOpacity=[d objectForKey:@"MangoGlobalBackOpacity"]?[d integerForKey:@"MangoGlobalBackOpacity"]:93;[self addButton:[NSString stringWithFormat:@"返回箭头透明度 · %ld%%  ›",(long)backOpacity] block:^{[ws number:@"返回箭头透明度（40–100）" value:backOpacity max:100 done:^(NSInteger n){[d setInteger:MAX(40,n) forKey:@"MangoGlobalBackOpacity"];[ws render];}];}];
  BOOL edgeLeft=[d boolForKey:@"MangoEdgeLeft"];UILabel *sideLabel=[self caption:edgeLeft?@"‹ 芒果悬浮 · 左侧":@"芒果悬浮 · 右侧 ›"];sideLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];UISwitch *sideSwitch=[MangoGlassToggle new];sideSwitch.on=edgeLeft;[sideSwitch setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];sideSwitch.accessibilityLabel=@"悬浮位置";sideSwitch.accessibilityValue=edgeLeft?@"左侧":@"右侧";__weak UILabel *weakSideLabel=sideLabel;
  [sideSwitch addAction:[UIAction actionWithHandler:^(UIAction *a){UISwitch *sw=(UISwitch *)a.sender;[d setBool:sw.on forKey:@"MangoEdgeLeft"];weakSideLabel.text=sw.on?@"‹ 芒果悬浮 · 左侧":@"芒果悬浮 · 右侧 ›";sw.accessibilityValue=sw.on?@"左侧":@"右侧";MangoDiagEvent(@"芒果悬浮",sw.on?@"设置左侧":@"设置右侧");}] forControlEvents:UIControlEventValueChanged];
  UIStackView *sideRow=[[UIStackView alloc]initWithArrangedSubviews:@[sideLabel,sideSwitch]];sideRow.axis=UILayoutConstraintAxisHorizontal;sideRow.alignment=UIStackViewAlignmentCenter;sideRow.spacing=8;[sideRow.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;[self.stack addArrangedSubview:sideRow];
  UIButton *slideSettings=[self button:@"◈ 自动滑动  ›" selected:NO block:^{[ws go:21];}];slideSettings.enabled=MangoPluginEnabled();slideSettings.alpha=slideSettings.enabled?1:.45;[self.stack addArrangedSubview:slideSettings];
  // 系统相册智能翻页入口已移除
  [self addButton:@"♡ 小芒关心你  ›" block:^{[ws go:0];}];
  [self addButton:@"▤ 小芒备忘录  ›" block:^{[ws go:5];}];
  if(!MangoMemoShared())[self.stack addArrangedSubview:[self caption:@"备忘录独立保存已开启；此处管理系统设置内的独立备忘录，其他应用请在各自悬浮面板管理。"]];
  [self addButton:@"诊断信息  ›" block:^{[ws go:10];}];
 
 }else if(self.page==21){
  [self header:@"应用滑动设置" sub:@"选择应用 · 设置与该应用悬浮面板同步"];
  UITextField *search=[self field:self.settingsSearch?:@"" placeholder:@"搜索应用或 Bundle ID"];search.clearButtonMode=UITextFieldViewModeWhileEditing;search.autocorrectionType=UITextAutocorrectionTypeNo;search.returnKeyType=UIReturnKeyDone;
  [search addAction:[UIAction actionWithHandler:^(UIAction *x){ws.settingsSearch=((UITextField *)x.sender).text;[ws refreshSettingsApps];}] forControlEvents:UIControlEventEditingChanged];
  [search addAction:[UIAction actionWithHandler:^(UIAction *x){[(UITextField *)x.sender resignFirstResponder];}] forControlEvents:UIControlEventEditingDidEndOnExit];
  UIStackView *list=[UIStackView new];list.axis=UILayoutConstraintAxisVertical;list.spacing=4;self.settingsAppList=list;[self.stack addArrangedSubview:list];[self refreshSettingsApps];
 
 }else if(self.page==22){
  NSString *bid=self.settingsBid;NSDictionary *base=MangoSharedSnapshot(Domain)[@"Apps"][bid]?:@{};
  [self header:self.settingsName?:@"应用滑动设置" sub:bid];
  NSString *gameKey=[@"MangoGameApp." stringByAppendingString:bid];
  NSNumber *gameValue=[d objectForKey:gameKey];
  [self addButton:[NSString stringWithFormat:@"游戏免打扰识别 · %@  ›",gameValue?(gameValue.boolValue?@"游戏":@"非游戏"):@"自动"] block:^{
   UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"当前应用类型" message:bid preferredStyle:UIAlertControllerStyleAlert];
   for(NSInteger choice=0;choice<3;choice++){
    [menu addAction:[UIAlertAction actionWithTitle:@[@"自动识别",@"游戏",@"非游戏"][choice] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
     if(!choice)[d removeObjectForKey:gameKey];else [d setBool:choice==1 forKey:gameKey];[ws render];
    }]];
   }
   [menu addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
   [ws presentViewController:menu animated:YES completion:nil];
  }];
  [self switchRow:@"当前 App 滑动" on:MangoSlideAppEnabled(bid) block:^(BOOL on){MangoSetSlideAppEnabled(bid,on);[ws render];}];
  if([bid isEqual:@"com.apple.mobileslideshow"]){
   [self switchRow:@"相册智能翻页" on:MangoPhotoOptionEnabled(bid) block:^(BOOL on){MangoSetAppOption(bid,@"photoSmart",@(on));[ws render];}];
   NSInteger seconds=[MangoAppOption(bid,@"photoInterval") integerValue];if(seconds<2||seconds>4000)seconds=5;
   [self.stack addArrangedSubview:[self caption:[NSString stringWithFormat:@"照片停留时间 · %ld 秒",(long)seconds]]];
   for(NSArray *group in @[@[@3,@5,@8],@[@10,@15,@20]]){NSMutableArray *buttons=[NSMutableArray new];for(NSNumber *value in group){[buttons addObject:[self button:[NSString stringWithFormat:@"%@ 秒",value] selected:seconds==value.integerValue block:^{MangoSetAppOption(bid,@"photoInterval",value);[ws render];}]];}[self row:buttons];}
   [self addButton:@"自定义停留时间  ›" block:^{[ws number:@"照片停留时间（2–4000秒）" value:seconds max:4000 done:^(NSInteger value){MangoSetAppOption(bid,@"photoInterval",@(MAX(2,value)));[ws render];}];}];
   [self.stack addArrangedSubview:[self caption:@"单张浏览向左滑动启动 · 向右滑动停止 · 视频按真实播放完成切换 · 缩放及编辑保持原生交互"]];
  }else{
  NSInteger sp=[MangoAppOption(bid,@"speed") integerValue];if(sp<10||sp>400)sp=[base[@"speed"] integerValue]?:65;
  NSInteger sec=[MangoAppOption(bid,@"interval") integerValue];if(sec<2||sec>4000)sec=[base[@"interval"] integerValue]?:10;
  [self addButton:[NSString stringWithFormat:@"滑动速度 · %ld pt/s  ›",(long)sp] block:^{[ws number:@"滑动速度（10–400 pt/s）" value:sp max:400 done:^(NSInteger n){MangoSetAppOption(bid,@"speed",@(MAX(10,n)));[ws render];}];}];
  [self addButton:[NSString stringWithFormat:@"定时与倒计时 · %ld秒  ›",(long)sec] block:^{[ws number:@"自定义倒计时（2–4000秒）" value:sec max:4000 done:^(NSInteger n){MangoSetAppOption(bid,@"interval",@(MAX(2,n)));[ws render];}];}];
  if(![bid isEqualToString:@"com.ss.iphone.ugc.Aweme"]){id timed=MangoAppOption(bid,@"timed");[self switchRow:@"定时翻页" on:timed?[timed boolValue]:[base[@"mode"] integerValue]==1 block:^(BOOL on){if(on){NSInteger m=[base[@"mode"] integerValue];MangoSetAppOption(bid,@"baseMode",@(m==4?4:0));}MangoSetAppOption(bid,@"timed",@(on));[ws render];}];} id watch=MangoAppOption(bid,@"watch");[self switchRow:@"看完就滑" on:!watch||[watch boolValue] block:^(BOOL on){MangoSetAppOption(bid,@"watch",@(on));}];
  if([bid isEqualToString:@"com.ss.iphone.ugc.Aweme"]){id ad=MangoAppOption(bid,@"ad");[self switchRow:@"广告秒滑" on:!ad||[ad boolValue] block:^(BOOL on){MangoSetAppOption(bid,@"ad",@(on));}];}
  [self.stack addArrangedSubview:[self caption:@"滚动模式、手势灵敏度与应用勾选仍可在系统设置的应用管理中调整。"]];
  }
 
 }else if(self.page==10){
  NSString *info=self.diagnosticText.length?self.diagnosticText:[NSString stringWithFormat:MANGO_VERSION @" · %@%@%@",NSBundle.mainBundle.bundleIdentifier?:@"未知",MangoMemoDiagnostics(),[MangoStoreDiagnostics() stringByAppendingString:MangoCareDiagnostics()]];
  info=[[info stringByAppendingString:MangoMemoManagerSummary()] stringByAppendingString:MangoDiagHistory()];
  [self header:@"运行诊断" sub:@"仅显示运行状态，不包含备忘录正文"];
  UIButton *copy=[UIButton buttonWithType:UIButtonTypeCustom];copy.backgroundColor=[UIColor colorWithRed:.98 green:.61 blue:.77 alpha:1];copy.layer.cornerRadius=13;copy.layer.cornerCurve=kCACornerCurveContinuous;[copy.heightAnchor constraintEqualToConstant:38].active=YES;copy.accessibilityLabel=@"复制诊断";
  UIImageView *copyIcon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"doc.on.doc"]];copyIcon.tintColor=[self ink];copyIcon.contentMode=UIViewContentModeScaleAspectFit;[copyIcon.widthAnchor constraintEqualToConstant:18].active=YES;[copyIcon.heightAnchor constraintEqualToConstant:18].active=YES;
  UILabel *copyText=[self caption:@"复制诊断"];copyText.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];UIStackView *copyContent=[[UIStackView alloc]initWithArrangedSubviews:@[copyIcon,copyText]];copyContent.axis=UILayoutConstraintAxisHorizontal;copyContent.alignment=UIStackViewAlignmentCenter;copyContent.spacing=5;copyContent.translatesAutoresizingMaskIntoConstraints=NO;copyContent.userInteractionEnabled=NO;[copy addSubview:copyContent];[NSLayoutConstraint activateConstraints:@[[copyContent.centerXAnchor constraintEqualToAnchor:copy.centerXAnchor],[copyContent.centerYAnchor constraintEqualToAnchor:copy.centerYAnchor]]];
  __weak UIButton *weakCopy=copy;__weak UIImageView *weakIcon=copyIcon;__weak UILabel *weakText=copyText;UIColor *base=copy.backgroundColor,*down=[UIColor colorWithRed:.94 green:.48 blue:.68 alpha:1];
  [copy addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *b=weakCopy;[UIView animateWithDuration:.09 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{b.backgroundColor=down;b.transform=CGAffineTransformMakeScale(.96,.96);} completion:nil];}] forControlEvents:UIControlEventTouchDown];
  [copy addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *b=weakCopy;[UIView animateWithDuration:.15 animations:^{b.backgroundColor=base;b.transform=CGAffineTransformIdentity;}];}] forControlEvents:UIControlEventTouchCancel|UIControlEventTouchUpOutside];
  [copy addAction:[UIAction actionWithHandler:^(UIAction *a){UIButton *b=weakCopy;if(!b)return;NSString *latest=ws.diagnosticProvider?ws.diagnosticProvider():nil;NSString *raw=latest.length?latest:ws.diagnosticText.length?ws.diagnosticText:[NSString stringWithFormat:MANGO_VERSION @" · %@%@%@",NSBundle.mainBundle.bundleIdentifier?:@"未知",MangoMemoDiagnostics(),[MangoStoreDiagnostics() stringByAppendingString:MangoCareDiagnostics()]];UIPasteboard.generalPasteboard.string=[[raw stringByAppendingString:MangoMemoManagerSummary()] stringByAppendingString:MangoDiagHistory()];++ws.copyGeneration;
  [UIView performWithoutAnimation:^{weakIcon.image=[UIImage systemImageNamed:@"checkmark.circle.fill"];weakText.text=@"复制成功";b.accessibilityLabel=@"复制成功";[b layoutIfNeeded];}];[UIView animateWithDuration:.24 delay:0 usingSpringWithDamping:.67 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{b.backgroundColor=base;b.transform=CGAffineTransformIdentity;} completion:nil];
  MangoDiagEvent(@"运行诊断",@"复制成功 · 主动关闭");[ws finishDiagnosticAction];}] forControlEvents:UIControlEventTouchUpInside];[self.stack addArrangedSubview:copy];
  [self addButton:@"详细诊断 · 复制最近240条" block:^{UIPasteboard.generalPasteboard.string=MangoDiagSharedHistory(YES);MangoDiagEvent(@"运行诊断",@"详细诊断复制成功 · 主动关闭");[ws finishDiagnosticAction];}];
  [self addButton:@"清空日志" block:^{UIAlertController *a=[UIAlertController alertControllerWithTitle:@"清空全局历史" message:@"不会删除备忘录或设置。" preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"清空" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){MangoDiagClearWithCompletion(^(BOOL ok){if(ok)[ws finishDiagnosticAction];else [ws error:@"清空失败，请重试。"];});}]];[ws presentViewController:a animated:YES completion:nil];}];
  [self renderDiagnosticText:info];
 }else if(self.page==0){
  [self header:@"小芒关心你" sub:nil];self.stack.spacing=3;
  [self switchRow:@"启用暖心提醒" on:![d boolForKey:@"MangoCareOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoCareOff"];MangoCareReset();}];UIStackView *careSwitch=(UIStackView *)self.stack.arrangedSubviews.lastObject;
  [self switchRow:@"游戏时免打扰" on:![d boolForKey:@"MangoCareGameQuietOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoCareGameQuietOff"];}];
  [self switchRow:@"紧急事件时提醒" on:![d boolForKey:@"MangoCareGameUrgentOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoCareGameUrgentOff"];}];
  UILabel *clock=[self caption:MangoCareStatusText()];clock.font=[UIFont systemFontOfSize:11 weight:UIFontWeightMedium];clock.textColor=[UIColor colorWithRed:.70 green:.32 blue:.49 alpha:1];clock.numberOfLines=2;[self.stack addArrangedSubview:clock];
  __weak UILabel *weakClock=clock;
  NSTimer *clockTimer=[NSTimer timerWithTimeInterval:1 repeats:YES block:^(NSTimer *timer){UILabel *live=weakClock;if(!live||!live.superview||ws.page!=0||!ws.viewIfLoaded.window){[timer invalidate];return;}live.text=MangoCareStatusText();}];
  [NSRunLoop.mainRunLoop addTimer:clockTimer forMode:NSRunLoopCommonModes];
  UIButton *time=[self memoTile:@"首次提醒时间" subtitle:[NSString stringWithFormat:@"%ld 分钟",(long)MangoCareMinutes()] symbol:@"clock" block:^{
   UIAlertController *menu=[UIAlertController alertControllerWithTitle:@"首次提醒时间" message:nil preferredStyle:UIAlertControllerStyleAlert];
   for(NSNumber *n in @[@10,@15,@20,@30,@45])[menu addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ 分钟",n] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[d setInteger:n.integerValue forKey:@"MangoCareMinutes"];MangoCareReset();[ws render];}]];
   [menu addAction:[UIAlertAction actionWithTitle:@"自定义" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[ws number:@"首次提醒时间" value:MangoCareMinutes() max:120 done:^(NSInteger n){[d setInteger:n forKey:@"MangoCareMinutes"];MangoCareReset();[ws render];}];}]];
   [menu addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[ws presentViewController:menu animated:YES completion:nil];
  }];time.backgroundColor=[UIColor colorWithWhite:1 alpha:.64];[self.stack addArrangedSubview:time];
  [self switchRow:@"每10分钟重复提醒" on:![d boolForKey:@"MangoCareRepeatOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoCareRepeatOff"];}];UIView *repeat=self.stack.arrangedSubviews.lastObject;
  UIButton *content=[self memoTile:@"提醒内容" subtitle:@"直接写文案 · 编辑标题" symbol:@"text.bubble" block:^{[ws go:1];}];content.backgroundColor=[UIColor colorWithWhite:1 alpha:.64];[self.stack addArrangedSubview:content];
  [self.stack addArrangedSubview:[self caption:@"卡片样式"]];
  NSMutableArray *styles=[NSMutableArray array];NSArray *styleNames=[@[@"心动",@"花漾",@"轻语",@"星河温柔",@"香槟鎏金"] arrayByAddingObjectsFromArray:MangoMagicNames(YES)];for(NSInteger j=0;j<10;j++){NSInteger choice=j;UIButton *b=[self careStyleTile:j name:styleNames[j] selected:MangoCareStyle()==j block:^{[d setInteger:choice forKey:@"MangoCareStyle"];[ws render];}];[styles addObject:b];if(styles.count==5){[self row:styles.copy];[styles removeAllObjects];}}
  UISegmentedControl *deck=[[UISegmentedControl alloc]initWithItems:@[@"单张卡片",@"堆叠卡片"]];deck.selectedSegmentIndex=[d boolForKey:@"MangoCareDeck"]?1:0;deck.selectedSegmentTintColor=[UIColor colorWithRed:1 green:.77 blue:.87 alpha:1];[deck addAction:[UIAction actionWithHandler:^(UIAction *x){[d setBool:((UISegmentedControl *)x.sender).selectedSegmentIndex==1 forKey:@"MangoCareDeck"];} ] forControlEvents:UIControlEventValueChanged];[self.stack addArrangedSubview:deck];
  [self.stack addArrangedSubview:[self caption:@"弹窗位置"]];
  UISegmentedControl *pos=[[UISegmentedControl alloc]initWithItems:@[@"上方",@"居中",@"下方"]];pos.selectedSegmentIndex=MAX(0,MIN(2,[d integerForKey:@"MangoCarePosition"]));pos.selectedSegmentTintColor=[UIColor colorWithRed:1 green:.77 blue:.87 alpha:1];[pos addAction:[UIAction actionWithHandler:^(UIAction *x){[d setInteger:((UISegmentedControl *)x.sender).selectedSegmentIndex forKey:@"MangoCarePosition"];} ] forControlEvents:UIControlEventValueChanged];[self.stack addArrangedSubview:pos];
  NSDictionary *media=[d objectForKey:@"MangoCareMedia"];BOOL random=MangoCareRandomMode();NSInteger photo=MangoCareResolvedPhoto(NO);NSArray *names=MangoMemoPhotoNames();NSString *mediaName=media?(MangoMemoIsVideo(media)?@"相册视频":@"相册照片"):(MangoValidPhoto(photo)?(random?[NSString stringWithFormat:@"随机 · %@",names[photo-1]]:names[photo-1]):@"未选择");
  UIButton *mediaRow=[self memoTile:@"卡片背景图/视频" subtitle:mediaName symbol:nil block:^{[ws go:13];}];mediaRow.backgroundColor=[UIColor colorWithWhite:1 alpha:.64];[self.stack addArrangedSubview:mediaRow];
  [self attachMemoThumbnail:mediaRow media:media photo:photo];if(MangoMemoIsVideo(media))[self switchRow:@"视频声音" on:MangoVideoSound(media) block:^(BOOL on){MangoSetVideoSound(media,on);}];
  UIButton *test=[self button:@"测试" selected:NO block:^{UIWindow *w=mangoVideoControlSource?:ws.targetWindow?:ws.view.window;UIViewController *parent=ws.presentingViewController;BOOL direct=ws.settingsEntry||!ws.parentCard;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.28*NSEC_PER_SEC)),dispatch_get_main_queue(),^{[ws dismissViewControllerAnimated:NO completion:^{mangoMemoSettingsOpen=NO;if(direct)MangoCareShow(w);else [parent dismissViewControllerAnimated:NO completion:^{MangoCareShow(w);}];}];});}];[self styleTestButton:test];[careSwitch addArrangedSubview:test];[(UILabel *)careSwitch.arrangedSubviews.firstObject setFont:[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold]];[self pinReminderRows:@[careSwitch,clock,repeat]];
 
 }else if(self.page==1||self.page==2||self.page==3||self.page==4){
  self.page=1;[self header:@"提醒内容" sub:nil];self.editIndex=-1;self.editBuiltins=NO;
  self.careEditorCaption=[self caption:@"我的暖心文案"];[self.stack addArrangedSubview:self.careEditorCaption];
   self.careEditorHost=[UIView new];[self.stack addArrangedSubview:self.careEditorHost];
   self.input=[UITextView new];self.input.translatesAutoresizingMaskIntoConstraints=NO;self.input.font=[UIFont systemFontOfSize:15];self.input.textColor=[self ink];self.input.tintColor=[self ink];self.input.backgroundColor=[UIColor colorWithWhite:1 alpha:.85];self.input.layer.cornerRadius=12;self.input.textContainerInset=UIEdgeInsetsMake(7,8,7,8);self.input.scrollEnabled=NO;self.input.accessibilityLabel=@"输入暖心文案，支持换行与 Emoji";[self.careEditorHost addSubview:self.input];
   self.careEditorWidth=[self.input.widthAnchor constraintEqualToConstant:180];self.careEditorWidth.priority=UILayoutPriorityDefaultHigh;self.careEditorHeight=[self.input.heightAnchor constraintEqualToConstant:36];
   [NSLayoutConstraint activateConstraints:@[self.careEditorWidth,self.careEditorHeight,[self.input.leadingAnchor constraintEqualToAnchor:self.careEditorHost.leadingAnchor],[self.input.trailingAnchor constraintLessThanOrEqualToAnchor:self.careEditorHost.trailingAnchor],[self.input.topAnchor constraintEqualToAnchor:self.careEditorHost.topAnchor],[self.input.bottomAnchor constraintEqualToAnchor:self.careEditorHost.bottomAnchor]]];
  self.careSaveButton=[self button:@"＋ 添加文案" selected:YES block:^{
   NSString *text=ws.input.text;if(![text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)return;
   BOOL built=ws.editBuiltins;NSMutableArray *a=[(built?MangoCareBuiltins():MangoCareRows()) mutableCopy];NSInteger index=ws.editIndex;
   if(index>=0&&index<(NSInteger)a.count)a[index]=!built&&MangoCareUrgent(a[index])?(id)@{@"text":text,@"urgent":@YES}:text;else if(index<0)[a addObject:text];else{[ws error:@"文案已变化，请重新选择。"];return;}
   NSString *key=built?@"MangoCareBuiltinsV2":@"MangoCareMessages";id saved=[d access:key value:a write:YES];if(![saved isEqual:a]){[ws error:@"保存失败，请重试。"];return;}
   [ws clearCareEditor];[ws refreshCareRows];
  }];self.careCancelButton=[self button:@"取消" selected:NO block:^{[ws clearCareEditor];}];self.careCancelButton.hidden=NO;
  UIStackView *saveRow=[[UIStackView alloc]initWithArrangedSubviews:@[self.careSaveButton,self.careCancelButton]];saveRow.axis=UILayoutConstraintAxisHorizontal;saveRow.spacing=6;[self.careCancelButton.widthAnchor constraintEqualToConstant:60].active=YES;[self.stack addArrangedSubview:saveRow];
  [self.stack addArrangedSubview:[self caption:@"提醒标题"]];NSString *title=[d stringForKey:@"MangoCareTitle"];self.careTitleField=[self field:title.length?title:@"小芒关心你" placeholder:@"小芒关心你"];
  [self.stack removeArrangedSubview:self.careTitleField];[self.careTitleField removeFromSuperview];
  UIButton *saveTitle=[self button:@"保存" selected:NO block:^{NSString *value=[ws.careTitleField.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(!value.length)value=@"小芒关心你";id saved=[d access:@"MangoCareTitle" value:value write:YES];if(![saved isEqual:value])[ws error:@"标题保存失败，请重试。"];else [ws.careTitleField resignFirstResponder];}];[saveTitle.widthAnchor constraintEqualToConstant:52].active=YES;
  UIStackView *titleRow=[[UIStackView alloc]initWithArrangedSubviews:@[self.careTitleField,saveTitle]];titleRow.axis=UILayoutConstraintAxisHorizontal;titleRow.alignment=UIStackViewAlignmentCenter;titleRow.spacing=6;[self.stack addArrangedSubview:titleRow];
  NSArray *sources=@[@"内置文案",@"自定义",@"混合随机"];NSInteger source=MAX(0,MIN(2,[d integerForKey:@"MangoCareSource"]));
  UIStackView *choices=[UIStackView new];choices.axis=UILayoutConstraintAxisHorizontal;choices.spacing=4;choices.distribution=UIStackViewDistributionFillEqually;choices.hidden=YES;
  __weak UIStackView *weakChoices=choices;
  UIButton *sourceRow=[self button:[NSString stringWithFormat:@"文案来源 · %@  ⌄",sources[source]] selected:NO block:^{weakChoices.hidden=!weakChoices.hidden;}];__weak UIButton *weakSource=sourceRow;
  [self.stack addArrangedSubview:sourceRow];[self.stack addArrangedSubview:choices];
  for(NSInteger j=0;j<3;j++){[choices addArrangedSubview:[self button:sources[j] selected:j==source block:^{id saved=[d access:@"MangoCareSource" value:@(j) write:YES];if(![saved isEqual:@(j)]){[ws error:@"文案来源保存失败，请重试。"];return;}[weakSource setTitle:[NSString stringWithFormat:@"文案来源 · %@  ⌄",sources[j]] forState:UIControlStateNormal];for(NSUInteger k=0;k<weakChoices.arrangedSubviews.count;k++)weakChoices.arrangedSubviews[k].backgroundColor=k==(NSUInteger)j?[UIColor colorWithRed:.98 green:.76 blue:.86 alpha:.85]:[ws pink];weakChoices.hidden=YES;[ws refreshCareRows];}]];}
self.careBuiltinsExpanded = NO;self.careCustomExpanded=NO;

self.careRows = [UIStackView new];
self.careRows.axis = UILayoutConstraintAxisVertical;
self.careRows.spacing = 5;
[self.stack addArrangedSubview:self.careRows];
[self refreshCareRows];
  [self row:@[[self button:@"恢复默认" selected:NO block:^{[d removeObjectForKey:@"MangoCareTitle"];[d removeObjectForKey:@"MangoCareSource"];[d removeObjectForKey:@"MangoCareBuiltins"];[d removeObjectForKey:@"MangoCareBuiltinsV2"];ws.careTitleField.text=@"小芒关心你";[weakSource setTitle:@"文案来源 · 内置文案  ⌄" forState:UIControlStateNormal];weakChoices.hidden=YES;for(NSUInteger k=0;k<weakChoices.arrangedSubviews.count;k++)weakChoices.arrangedSubviews[k].backgroundColor=k==0?[UIColor colorWithRed:.98 green:.76 blue:.86 alpha:.85]:[ws pink];if(ws.editBuiltins)[ws clearCareEditor];[ws refreshCareRows];}],[self button:@"测试" selected:NO block:^{UIWindow *w=mangoVideoControlSource?:ws.targetWindow?:ws.view.window;UIViewController *parent=ws.presentingViewController;BOOL direct=ws.settingsEntry||!ws.parentCard;[ws.view endEditing:YES];if(MangoVideoControlOwns(ws.view.window))[(MangoVideoControlWindow *)ws.view.window restoreInputKey];[ws dismissViewControllerAnimated:NO completion:^{mangoMemoSettingsOpen=NO;if(direct)MangoCareShow(w);else [parent dismissViewControllerAnimated:NO completion:^{MangoCareShow(w);}];}];}]]];
 }else if(self.page==13){
 [self header:@"关心卡片媒体" sub:@"内置照片与备忘录共用 · 相册视频静音"];
 NSDictionary *a=[d objectForKey:@"MangoCareMedia"];NSInteger photo=[d integerForKey:@"MangoCarePhoto"];
 [self addButton:@"不使用媒体" block:^{[d removeObjectForKey:@"MangoCareMedia"];[d removeObjectForKey:@"MangoCarePhoto"];if(a)MangoMemoRemoveAttachment(a);[ws go:0];}];
 [self row:@[[self button:@"随机风景" selected:MangoCareRandomMode() block:^{[d setInteger:MangoRandomPick(MangoCareResolvedPhoto(NO)) forKey:@"MangoCareRandomPick"];[d setBool:NO forKey:@"MangoCareRandomShown"];[d setInteger:0 forKey:@"MangoCarePhoto"];[d removeObjectForKey:@"MangoCareMedia"];if(a)MangoMemoRemoveAttachment(a);[ws go:0];}]]];
 [self row:@[[self button:@"相册照片" selected:NO block:^{[ws openMediaPicker:NO];}],[self button:@"相册视频" selected:NO block:^{[ws openMediaPicker:YES];}]]];[self addButton:@"从文件导入视频" block:^{[ws pickVideoFiles];}];
 if(a)[self addButton:MangoMemoIsVideo(a)?@"播放已选视频":@"查看已选照片" block:^{if(MangoMemoIsVideo(a))MangoMemoOpenVideo(ws.view.window?:ws.targetWindow,a);else MangoMemoOpenImage(ws.view.window?:ws.targetWindow,a);}];
 NSArray *names=MangoMemoPhotoNames();if(self.photoCategory<0||self.photoCategory>3)self.photoCategory=0;
 NSArray *catNames=@[@"自然风景",@"唯美人像",@"治愈天空",@"乡村风景"];for(NSInteger c=0;c<4;c+=2){NSMutableArray *buttons=[NSMutableArray array];for(NSInteger k=c;k<c+2;k++){NSInteger category=k;[buttons addObject:[self button:catNames[k] selected:self.photoCategory==k block:^{ws.photoCategory=category;[ws render];}]];}[self row:buttons];}
 NSMutableArray<NSNumber *> *indices=[NSMutableArray array];for(NSUInteger j=0;j<MangoMemoPhotoCount;j++)if(MangoMemoPhotoCategory(j)==self.photoCategory)[indices addObject:@(j)];
 if(!indices.count)[self.stack addArrangedSubview:[self caption:@"此分类暂无内置照片"]];UIScrollView *grid=[UIScrollView new];grid.showsVerticalScrollIndicator=YES;grid.directionalLockEnabled=YES;[grid.heightAnchor constraintEqualToConstant:MIN(264,MAX(1,ceil(indices.count/2.0)*88-6))].active=YES;[self.stack addArrangedSubview:grid];UIStackView *rows=[UIStackView new];rows.axis=UILayoutConstraintAxisVertical;rows.spacing=6;rows.translatesAutoresizingMaskIntoConstraints=NO;[grid addSubview:rows];[NSLayoutConstraint activateConstraints:@[[rows.leadingAnchor constraintEqualToAnchor:grid.contentLayoutGuide.leadingAnchor],[rows.trailingAnchor constraintEqualToAnchor:grid.contentLayoutGuide.trailingAnchor],[rows.topAnchor constraintEqualToAnchor:grid.contentLayoutGuide.topAnchor],[rows.bottomAnchor constraintEqualToAnchor:grid.contentLayoutGuide.bottomAnchor],[rows.widthAnchor constraintEqualToAnchor:grid.frameLayoutGuide.widthAnchor]]];
 for(NSUInteger i=0;i<indices.count;i+=2){NSMutableArray *row=[NSMutableArray array];for(NSUInteger position=i;position<MIN(i+2,indices.count);position++){NSUInteger j=indices[position].unsignedIntegerValue;NSUInteger idx=j;BOOL chosen=photo==(NSInteger)j+1&&!a;UIButton *tile=[UIButton buttonWithType:UIButtonTypeCustom];tile.clipsToBounds=YES;tile.layer.cornerRadius=12;tile.layer.borderWidth=chosen?2:.6;tile.layer.borderColor=(chosen?[UIColor colorWithRed:.82 green:.32 blue:.55 alpha:1]:UIColor.whiteColor).CGColor;tile.backgroundColor=[self pink];tile.tag=j;tile.accessibilityLabel=names[j];[tile.heightAnchor constraintEqualToConstant:82].active=YES;
 UIImageView *iv=[UIImageView new];iv.translatesAutoresizingMaskIntoConstraints=NO;iv.contentMode=UIViewContentModeScaleAspectFill;iv.clipsToBounds=YES;iv.userInteractionEnabled=NO;[tile addSubview:iv];UILabel *caption=[self caption:chosen?[@"✓ " stringByAppendingString:names[j]]:names[j]];caption.font=[UIFont systemFontOfSize:11 weight:UIFontWeightMedium];caption.textAlignment=NSTextAlignmentCenter;caption.backgroundColor=[UIColor colorWithWhite:1 alpha:.88];caption.translatesAutoresizingMaskIntoConstraints=NO;caption.userInteractionEnabled=NO;[tile addSubview:caption];[NSLayoutConstraint activateConstraints:@[[iv.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],[iv.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],[iv.topAnchor constraintEqualToAnchor:tile.topAnchor],[iv.bottomAnchor constraintEqualToAnchor:caption.topAnchor],[caption.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],[caption.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],[caption.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor],[caption.heightAnchor constraintEqualToConstant:20]]];
 __weak UIImageView *weakIV=iv;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *im=MangoMemoBuiltinPhoto(idx);dispatch_async(dispatch_get_main_queue(),^{weakIV.image=im;});});
 [tile addAction:[UIAction actionWithHandler:^(UIAction *x){[d setInteger:idx+1 forKey:@"MangoCarePhoto"];if([d integerForKey:@"MangoCarePhoto"]!=idx+1){[ws error:@"照片选择未保存，请重试。"];return;}[d removeObjectForKey:@"MangoCareMedia"];if(a)MangoMemoRemoveAttachment(a);[ws go:0];}] forControlEvents:UIControlEventTouchUpInside];[tile addGestureRecognizer:[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(previewMemoPhoto:)]];[row addObject:tile];}if(row.count==1)[row addObject:[UIView new]];UIStackView *r=[[UIStackView alloc]initWithArrangedSubviews:row];r.axis=UILayoutConstraintAxisHorizontal;r.spacing=7;r.distribution=UIStackViewDistributionFillEqually;[rows addArrangedSubview:r];}

 }else if(self.page==5){
  NSArray *items=MangoMemoItems();NSUInteger selected=MangoMemoEnabled().count;[self header:self.memoManager?@"全部备忘录":@"小芒备忘录" sub:[NSString stringWithFormat:@"%lu/150 · 已勾选 %lu 条",(unsigned long)items.count,(unsigned long)selected]];UIView *summary=self.stack.arrangedSubviews.firstObject;UIStackView *memoSwitch=nil;UIView *memoTools=nil;
  if(!self.memoManager){
  [self switchRow:@"备忘录总开关" on:MangoMemoOn() block:^(BOOL on){[d setBool:on forKey:@"MangoMemoOn"];if(!on&&[mangoReminderBanner isKindOfClass:MangoMemoBanner.class])[(MangoMemoBanner *)mangoReminderBanner close];}];memoSwitch=(UIStackView *)self.stack.arrangedSubviews.lastObject;
  [self switchRow:@"游戏时免打扰" on:![d boolForKey:@"MangoMemoGameQuietOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoMemoGameQuietOff"];}];
  [self switchRow:@"紧急事件时提醒" on:![d boolForKey:@"MangoMemoGameUrgentOff"] block:^(BOOL on){[d setBool:!on forKey:@"MangoMemoGameUrgentOff"];}];

  UIButton *globalTime=[self memoTile:@"全局提醒" subtitle:MangoMemoGlobalDateText() symbol:@"clock" block:^{[ws go:7];}];
  UILabel *guide=[self caption:@"单条提醒优先，未设置时使用全局提醒。"];guide.font=[UIFont systemFontOfSize:10];
  UIButton *duration=[self memoTile:@"显示时长" subtitle:[NSString stringWithFormat:@"%ld秒",(long)MangoMemoSeconds()] symbol:@"timer" block:^{[ws number:@"自定义显示时长（秒）" value:MangoMemoSeconds() max:60 done:^(NSInteger n){[d setInteger:n forKey:@"MangoMemoSeconds"];[ws render];}];}];[self row:@[globalTime,duration]];[self.stack addArrangedSubview:guide];
  }
  if(!self.memoManager){[self.stack addArrangedSubview:[self caption:@"卡片样式"]];[self row:@[[self memoThemeTile:0],[self memoThemeTile:1],[self memoThemeTile:2],[self memoThemeTile:3],[self memoThemeTile:4]]];[self row:@[[self memoThemeTile:5],[self memoThemeTile:6],[self memoThemeTile:7],[self memoThemeTile:8],[self memoThemeTile:9]]];}
  if(items.count||self.memoManager){
   BOOL all=items.count&&selected==items.count;UIButton *select=[self button:all?@"取消全选":@"✓ 全选" selected:all block:^{MangoMemoSetSelected(nil,!all,YES);[ws render];}];select.accessibilityLabel=all?@"取消全选":@"全选";
   UIButton *del=[self button:[NSString stringWithFormat:@"删除(%lu)",(unsigned long)selected] selected:NO block:^{[ws confirmDeleteSelected];}];del.enabled=selected>0;del.alpha=selected?1:.45;del.backgroundColor=[UIColor colorWithRed:1 green:.84 blue:.88 alpha:1];[del setTitleColor:[UIColor colorWithRed:.68 green:.19 blue:.32 alpha:1] forState:UIControlStateNormal];
   UIButton *create=[self button:@"＋ 新建" selected:NO block:^{[ws beginMemo:nil];}];create.enabled=items.count<150;create.alpha=create.enabled?1:.45;
   select.enabled=items.count>0;select.alpha=select.enabled?1:.45;
   BOOL expanded=self.memoManager;
   UIButton *toggle=[self button:expanded?@"⌃ 收纳":@"⌄ 展开" selected:expanded block:^{if(ws.memoManager)[ws closePanel];else [ws openMemoManager];}];
   MangoDisclosureButton(toggle,expanded,YES);toggle.enabled=expanded||items.count>0;toggle.alpha=toggle.enabled?1:.45;toggle.accessibilityLabel=expanded?@"收纳备忘录列表":@"展开全部备忘录窗口";toggle.accessibilityHint=expanded?@"返回紧凑列表，右上角关闭全部设置":@"打开完整备忘录列表";
   for(UIButton *b in @[select,del,create,toggle]){b.titleLabel.font=[UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];b.titleLabel.minimumScaleFactor=.75;b.layer.cornerRadius=11;b.layer.borderWidth=.65;b.layer.borderColor=[UIColor colorWithWhite:1 alpha:.8].CGColor;}
   UIStackView *toolbar=[[UIStackView alloc]initWithArrangedSubviews:@[select,del,create,toggle]];toolbar.axis=UILayoutConstraintAxisHorizontal;toolbar.spacing=4;toolbar.distribution=UIStackViewDistributionFillEqually;[self.stack addArrangedSubview:toolbar];memoTools=toolbar;
  }else if(items.count<150){[self addButton:@"＋ 新建备忘录" block:^{[ws beginMemo:nil];}];memoTools=self.stack.arrangedSubviews.lastObject;}
  NSDateFormatter *fmt=[NSDateFormatter new];fmt.dateFormat=@"yyyy-MM-dd HH:mm";
  self.memoListCount=items.count;
  UIStackView *memoRows=[UIStackView new];memoRows.axis=UILayoutConstraintAxisVertical;memoRows.spacing=5;memoRows.translatesAutoresizingMaskIntoConstraints=YES;
  for(NSDictionary *m in items){
   BOOL on=![m[@"off"] boolValue];NSString *title=m[@"title"];if(!title.length)title=[m[@"body"] length]?m[@"body"]:@"附件备忘";
   UIButton *check=[self button:on?@"✓":@"○" selected:on block:^{MangoMemoSetSelected(m[@"id"],!on,NO);[ws render];}];[check.widthAnchor constraintEqualToConstant:36].active=YES;check.accessibilityLabel=on?@"取消勾选":@"勾选";
   NSTimeInterval remind=[m[@"remindAt"] doubleValue];
   NSString *status=remind>0?[NSString stringWithFormat:@"已设置独立提醒 · %@",[fmt stringFromDate:[NSDate dateWithTimeIntervalSince1970:remind]]]:@"未设置独立提醒 · 点击编辑";
   NSInteger photo=MangoMemoSelectedPhoto(m);if(MangoMemoRandomMode(m)&&MangoValidPhoto(photo))status=[status stringByAppendingFormat:@" · 随机 %@",MangoMemoPhotoNames()[photo-1]];
   if([m[@"urgent"] boolValue])status=[@"🔴 紧急 · " stringByAppendingString:status];
   UIButton *edit=[self memoTile:title subtitle:status symbol:nil block:^{[ws beginMemo:m];}];[self attachMemoThumbnail:edit media:MangoMemoSelectedMedia(m) photo:photo];
   NSMutableArray *rowViews=[NSMutableArray arrayWithObjects:check,edit,nil];NSDictionary *video=MangoMemoSelectedMedia(m);if(!MangoMemoIsVideo(video)){for(NSDictionary *a in MangoMemoAttachments(m))if(MangoMemoIsVideo(a)){video=a;break;}}if(MangoMemoIsVideo(video)){NSDictionary *chosen=video;UIButton *audio=[self button:MangoVideoSound(chosen)?@"有声":@"静音" selected:MangoVideoSound(chosen) block:nil];[audio addAction:[UIAction actionWithHandler:^(UIAction *a){BOOL on=!MangoVideoSound(chosen);MangoSetVideoSound(chosen,on);on=MangoVideoSound(chosen);UIButton *button=(UIButton *)a.sender;[button setTitle:on?@"有声":@"静音" forState:UIControlStateNormal];button.accessibilityValue=on?@"有声":@"静音";button.backgroundColor=on?[UIColor colorWithRed:.98 green:.72 blue:.84 alpha:1]:[ws pink];if([mangoLocalVideo.media[@"id"] isEqual:chosen[@"id"]])mangoLocalVideo.player.muted=!on;MangoDiagEvent(@"本地媒体",@"声音开关局部更新 · 保留列表与预览");}] forControlEvents:UIControlEventTouchUpInside];audio.accessibilityLabel=@"视频声音开关";[audio.widthAnchor constraintEqualToConstant:46].active=YES;[rowViews addObject:audio];}UIStackView *r=[[UIStackView alloc]initWithArrangedSubviews:rowViews];r.axis=UILayoutConstraintAxisHorizontal;r.alignment=UIStackViewAlignmentCenter;r.spacing=6;[r.heightAnchor constraintEqualToConstant:46].active=YES;[memoRows addArrangedSubview:r];
  }
  if(items.count&&!self.memoManager){for(UIView *r in memoRows.arrangedSubviews.copy){[memoRows removeArrangedSubview:r];[r removeFromSuperview];[self.stack addArrangedSubview:r];}}
  else if(items.count){
   MangoMemoRowsScroll *list=[MangoMemoRowsScroll new];list.translatesAutoresizingMaskIntoConstraints=NO;list.showsVerticalScrollIndicator=YES;list.alwaysBounceVertical=NO;list.bounces=YES;list.directionalLockEnabled=YES;list.canCancelContentTouches=YES;list.delaysContentTouches=YES;list.scrollEnabled=YES;list.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;list.layer.cornerRadius=12;list.clipsToBounds=YES;
   list.rowsHeight=items.count*46+(items.count-1)*5;list.memoRows=memoRows;
   memoRows.frame=CGRectMake(0,0,1,list.rowsHeight);[list addSubview:memoRows];list.contentSize=CGSizeMake(1,list.rowsHeight);
   self.memoListScroll=list;self.memoListHeight=[list.heightAnchor constraintEqualToConstant:[self memoListPreferredHeight]];self.memoListHeight.active=YES;
   [self.stack addArrangedSubview:list];
   __weak MangoMemoRowsScroll *weakList=list;CGFloat saved=MAX(0,self.memoListOffset);
   dispatch_async(dispatch_get_main_queue(),^{MangoMemoRowsScroll *live=weakList;if(!live||live!=ws.memoListScroll)return;[ws.view layoutIfNeeded];[live layoutIfNeeded];[live setContentOffset:CGPointMake(0,MIN(saved,MAX(0,live.contentSize.height-live.bounds.size.height))) animated:NO];});
  }else if(self.memoManager){[self.stack addArrangedSubview:[self caption:@"暂无备忘录，点击新建添加。"]];}
  if(!self.memoManager){
 UIButton *test=[self button:[NSString stringWithFormat:@"测试(%lu)",(unsigned long)selected] selected:NO block:^{
 if(!MangoMemoEnabled().count){[ws error:@"请先勾选至少一条备忘录。"];return;}
 UIWindow *w=mangoVideoControlSource?:ws.targetWindow?:ws.view.window;UIViewController *parent=ws.presentingViewController;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.28*NSEC_PER_SEC)),dispatch_get_main_queue(),^{MangoMemoStartTest();BOOL direct=ws.settingsEntry||!ws.parentCard;[ws dismissViewControllerAnimated:YES completion:^{mangoMemoSettingsOpen=NO;if(direct)MangoMemoTick(w);else [parent dismissViewControllerAnimated:YES completion:^{MangoMemoTick(w);}];}];});
 }];test.accessibilityLabel=@"测试已选备忘录";[self styleTestButton:test];[memoSwitch addArrangedSubview:test];[(UILabel *)memoSwitch.arrangedSubviews.firstObject setFont:[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold]];NSMutableArray *fixed=[NSMutableArray arrayWithObjects:summary,memoSwitch,nil];if(memoTools)[fixed addObject:memoTools];[self pinReminderRows:fixed];
 }
 
 }else if(self.page==6){
  [self header:@"编辑备忘录" sub:self.imports?@"正在导入附件":nil];self.stack.spacing=6;
  self.memoTitle=[self field:self.draft[@"title"] placeholder:@"标题（可选）"];
  self.memoBody=[self editor:self.draft[@"body"] height:78];
  [self switchRow:@"标记为紧急事项" on:[self.draft[@"urgent"] boolValue] block:^(BOOL on){ws.draft[@"urgent"]=@(on);}];
  [self switchRow:@"启用此条" on:![self.draft[@"off"] boolValue] block:^(BOOL on){ws.draft[@"off"]=@(!on);}];
  NSArray *previewNames=[@[@"随机风景"] arrayByAddingObjectsFromArray:MangoMemoPhotoNames()];
  NSInteger im=MangoMemoImageMode(self.draft);
  UILabel *imageTitle=[self caption:@"媒体样式"];[self.stack addArrangedSubview:imageTitle];
  UISegmentedControl *seg=[[UISegmentedControl alloc]initWithItems:@[@"不显示",@"背景图/视频",@"预览图/视频"]];seg.selectedSegmentIndex=im;seg.selectedSegmentTintColor=[UIColor colorWithRed:.98 green:.69 blue:.81 alpha:1];[seg setTitleTextAttributes:@{NSForegroundColorAttributeName:[self ink],NSFontAttributeName:[UIFont systemFontOfSize:12 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
  [seg addAction:[UIAction actionWithHandler:^(UIAction *act){[ws captureDraft];NSInteger value=((UISegmentedControl *)act.sender).selectedSegmentIndex;ws.draft[@"imageMode"]=@(value);ws.draft[@"backgroundOn"]=@(value==1);ws.draft[@"contentPhotoOn"]=@(value==2);[ws render];}] forControlEvents:UIControlEventValueChanged];[self.stack addArrangedSubview:seg];
  if(im){NSString *pk=im==1?@"previewPhoto":@"contentPhoto",*ak=im==1?@"previewAttachmentID":@"contentAttachmentID";NSInteger idx=[self.draft[pk] integerValue];NSString *name=self.draft[ak]?@"相册媒体":idx>=0&&idx<=(NSInteger)MangoMemoPhotoCount?previewNames[idx]:@"随机";
   NSDictionary *selectedMedia=nil;for(NSDictionary *a in MangoMemoAttachments(self.draft))if([a[@"id"] isEqual:self.draft[ak]]){selectedMedia=a;break;}if(selectedMedia)name=MangoMemoIsVideo(selectedMedia)?@"相册视频":@"相册照片";
   NSInteger photo=MangoMemoSelectedPhoto(self.draft);if(MangoMemoRandomMode(self.draft)&&MangoValidPhoto(photo))name=[NSString stringWithFormat:@"随机 · %@",MangoMemoPhotoNames()[photo-1]];
   UIButton *mediaRow=[self memoTile:im==1?@"背景图/视频":@"预览图/视频" subtitle:name symbol:nil block:^{[ws captureDraft];ws.selectingBackground=im==1;[ws go:12];}];[self attachMemoThumbnail:mediaRow media:selectedMedia photo:photo];[self.stack addArrangedSubview:mediaRow];}
  NSTimeInterval remind=[self.draft[@"remindAt"] doubleValue];NSDateFormatter *fmt=[NSDateFormatter new];fmt.dateFormat=@"yyyy-MM-dd HH:mm";
  [self addButton:remind>0?[NSString stringWithFormat:@"独立提醒 · %@  ›",[fmt stringFromDate:[NSDate dateWithTimeIntervalSince1970:remind]]]:@"◷  独立提醒时间  ›" block:^{[ws captureDraft];[ws go:11];}];
  if(remind>0)[self addButton:@"取消独立提醒" block:^{[ws captureDraft];[ws.draft removeObjectForKey:@"remindAt"];[ws render];}];
  [self row:@[[self button:@"▧  相册附件" selected:NO block:^{[ws pickPhotos];}],[self button:@"＋  文件附件" selected:NO block:^{[ws pickFiles];}]]];
  NSArray *attachments=MangoMemoAttachments(self.draft);
  self.filePreviewInput=nil;
  NSDictionary *firstFile=nil;for(NSDictionary *a in attachments)if(!MangoMemoThumbnail(a,32)){firstFile=a;break;}
  if(firstFile){
   [self.stack addArrangedSubview:[self caption:@"文件预览图文案 · 此条备忘录共用"]];
   self.filePreviewInput=[self editor:MangoMemoFileCaption(self.draft) height:66];
   [self addButton:@"查看文件预览图  ›" block:^{[ws captureDraft];[ws go:8];}];
  }
  for(NSUInteger i=0;i<attachments.count;i++){
   NSDictionary *a=attachments[i];UIImage *thumb=MangoMemoThumbnail(a,160);UIImage *rowImage=thumb?:MangoMemoFileCard(a,self.draft);
   UIButton *open=[self button:MangoMemoFileText(a) selected:NO block:^{if(MangoMemoIsVideo(a)){[ws captureDraft];[ws.view endEditing:YES];if(!MangoMemoOpenVideo(ws.view.window?:ws.targetWindow,a))[ws error:@"视频无法预览。"];}else if(thumb){[ws captureDraft];[ws.view endEditing:YES];if(!MangoMemoOpenImage(ws.view.window?:ws.targetWindow,a))[ws error:@"图片无法预览。"];}else [ws shareAttachment:a];}];
   if(rowImage){[open setTitle:@"" forState:UIControlStateNormal];UIImageView *iv=[[UIImageView alloc]initWithImage:rowImage];iv.translatesAutoresizingMaskIntoConstraints=NO;iv.contentMode=UIViewContentModeScaleAspectFit;iv.layer.cornerRadius=7;iv.clipsToBounds=YES;iv.userInteractionEnabled=NO;[open addSubview:iv];
    UILabel *name=[self caption:MangoMemoFileText(a)];name.translatesAutoresizingMaskIntoConstraints=NO;name.numberOfLines=1;name.lineBreakMode=NSLineBreakByTruncatingMiddle;name.userInteractionEnabled=NO;[open addSubview:name];
    [NSLayoutConstraint activateConstraints:@[[iv.leadingAnchor constraintEqualToAnchor:open.leadingAnchor constant:8],[iv.centerYAnchor constraintEqualToAnchor:open.centerYAnchor],[iv.widthAnchor constraintEqualToConstant:35],[iv.heightAnchor constraintEqualToConstant:30],[name.leadingAnchor constraintEqualToAnchor:iv.trailingAnchor constant:7],[name.trailingAnchor constraintEqualToAnchor:open.trailingAnchor constant:-7],[name.centerYAnchor constraintEqualToAnchor:open.centerYAnchor]]];}
   UIButton *remove=[self button:@"删除" selected:NO block:^{[ws captureDraft];NSMutableArray *list=[MangoMemoAttachments(ws.draft) mutableCopy];if(i<list.count){NSDictionary *item=list[i];for(NSString *key in @[@"previewAttachmentID",@"contentAttachmentID"])if([ws.draft[key] isEqual:item[@"id"]])[ws.draft removeObjectForKey:key];if(![ws.originalAttachments containsObject:item])MangoMemoRemoveAttachment(item);[list removeObjectAtIndex:i];ws.draft[@"attachments"]=list;}[ws render];}];
   if(MangoMemoIsVideo(a))[self switchRow:@"视频声音" on:MangoVideoSound(a) block:^(BOOL on){MangoSetVideoSound(a,on);}];UIStackView *r=[[UIStackView alloc]initWithArrangedSubviews:@[open,remove]];r.axis=UILayoutConstraintAxisHorizontal;r.spacing=6;[remove.widthAnchor constraintEqualToConstant:60].active=YES;[self.stack addArrangedSubview:r];
  }
  if(self.originalAttachments!=nil&&[MangoMemoItems() filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"id == %@",self.draft[@"id"]]].count)[self addButton:@"删除此条备忘录" block:^{[ws deleteMemo];}];
 }else if(self.page==8){
  [self header:@"文件预览图" sub:@"自动生成 · 不修改原文件"];
  NSDictionary *file=nil;for(NSDictionary *a in MangoMemoAttachments(self.draft))if(!MangoMemoThumbnail(a,32)){file=a;break;}
  if(file){UIImageView *iv=[[UIImageView alloc]initWithImage:MangoMemoFileCard(file,self.draft)];iv.contentMode=UIViewContentModeScaleAspectFit;[iv.heightAnchor constraintEqualToConstant:174].active=YES;[self.stack addArrangedSubview:iv];}
 
 }else if(self.page==12){
  [self header:@"选择图像或视频" sub:self.selectingBackground?@"用于卡片背景 · 点击选中 · 长按预览":@"用于内容预览 · 点击选中 · 长按预览"];
  NSArray *names=MangoMemoPhotoNames();
  if(self.photoCategory<0||self.photoCategory>3)self.photoCategory=0;
  NSString *photoKey=self.selectingBackground?@"previewPhoto":@"contentPhoto",*albumKey=self.selectingBackground?@"previewAttachmentID":@"contentAttachmentID",*onKey=self.selectingBackground?@"backgroundOn":@"contentPhotoOn";
  NSInteger chosen=self.draft[albumKey]?-2:[self.draft[photoKey] integerValue];
  [self row:@[[self button:@"相册照片" selected:NO block:^{[ws openMediaPicker:NO];}],[self button:@"相册视频" selected:NO block:^{[ws openMediaPicker:YES];}]]];[self addButton:@"从文件导入视频" block:^{[ws pickVideoFiles];}];
  NSMutableArray<NSDictionary *> *mediaItems=[NSMutableArray array];
  for(NSDictionary *att in MangoMemoAttachments(self.draft))if(MangoMemoIsVideo(att)||MangoMemoThumbnail(att,80))[mediaItems addObject:att];
  if(mediaItems.count)[self.stack addArrangedSubview:[self caption:@"已导入媒体 · 长按预览"]];
  for(NSUInteger i=0;i<mediaItems.count;i+=2){
   NSMutableArray *row=[NSMutableArray array];
   for(NSUInteger j=i;j<MIN(i+2,mediaItems.count);j++){
    NSDictionary *att=mediaItems[j];BOOL video=MangoMemoIsVideo(att),selected=[att[@"id"] isEqual:self.draft[albumKey]];
    UIButton *tile=[UIButton buttonWithType:UIButtonTypeCustom];tile.backgroundColor=[self pink];tile.clipsToBounds=YES;tile.layer.cornerRadius=14;tile.layer.borderWidth=selected?2.5:.6;tile.layer.borderColor=(selected?[UIColor colorWithRed:.82 green:.32 blue:.55 alpha:1]:UIColor.whiteColor).CGColor;tile.tag=j;
    tile.accessibilityLabel=video?@"已导入视频":@"已导入照片";tile.accessibilityTraits=UIAccessibilityTraitButton|(selected?UIAccessibilityTraitSelected:0);
    [tile.heightAnchor constraintEqualToConstant:86].active=YES;
    UIImageView *iv=[UIImageView new];iv.translatesAutoresizingMaskIntoConstraints=NO;iv.contentMode=UIViewContentModeScaleAspectFill;iv.clipsToBounds=YES;iv.userInteractionEnabled=NO;[tile addSubview:iv];
    [NSLayoutConstraint activateConstraints:@[[iv.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],[iv.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],[iv.topAnchor constraintEqualToAnchor:tile.topAnchor],[iv.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor]]];
    if(video){UIImageView *play=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"play.circle.fill"]];play.tintColor=UIColor.whiteColor;play.backgroundColor=[UIColor colorWithWhite:0 alpha:.28];play.layer.cornerRadius=15;play.translatesAutoresizingMaskIntoConstraints=NO;play.userInteractionEnabled=NO;[tile addSubview:play];[NSLayoutConstraint activateConstraints:@[[play.centerXAnchor constraintEqualToAnchor:tile.centerXAnchor],[play.centerYAnchor constraintEqualToAnchor:tile.centerYAnchor],[play.widthAnchor constraintEqualToConstant:30],[play.heightAnchor constraintEqualToConstant:30]]];}
    if(selected){UIImageView *mark=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];mark.tintColor=[UIColor colorWithRed:.82 green:.32 blue:.55 alpha:1];mark.backgroundColor=UIColor.whiteColor;mark.layer.cornerRadius=10;mark.translatesAutoresizingMaskIntoConstraints=NO;mark.userInteractionEnabled=NO;[tile addSubview:mark];[NSLayoutConstraint activateConstraints:@[[mark.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor constant:-5],[mark.topAnchor constraintEqualToAnchor:tile.topAnchor constant:5],[mark.widthAnchor constraintEqualToConstant:20],[mark.heightAnchor constraintEqualToConstant:20]]];}
    __weak UIImageView *weakIV=iv;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *im=MangoMemoMediaThumb(att,0);dispatch_async(dispatch_get_main_queue(),^{weakIV.image=im?:[UIImage systemImageNamed:video?@"play.rectangle":@"photo"];});});
    objc_setAssociatedObject(tile,&MangoMemoMediaPreviewKey,att,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [tile addGestureRecognizer:[[UILongPressGestureRecognizer alloc]initWithTarget:self action:@selector(previewImportedMemoMedia:)]];
    [tile addAction:[UIAction actionWithHandler:^(UIAction *x){ws.draft[albumKey]=att[@"id"];ws.draft[onKey]=@YES;ws.draft[@"imageMode"]=@(ws.selectingBackground?1:2);ws.draft[@"backgroundOn"]=@(ws.selectingBackground);ws.draft[@"contentPhotoOn"]=@(!ws.selectingBackground);[ws go:6];}] forControlEvents:UIControlEventTouchUpInside];
    [row addObject:tile];
   }
   if(row.count==1)[row addObject:[UIView new]];[self row:row];
  }
  [self row:@[[self button:@"随机风景" selected:chosen==0 block:^{[ws.draft removeObjectForKey:albumKey];ws.draft[photoKey]=@0;ws.draft[@"randomToken"]=NSUUID.UUID.UUIDString;ws.draft[@"randomPick"]=@(MangoRandomPick([ws.draft[@"randomPick"] integerValue]));ws.draft[onKey]=@YES;ws.draft[@"imageMode"]=@(ws.selectingBackground?1:2);ws.draft[@"backgroundOn"]=@(ws.selectingBackground);ws.draft[@"contentPhotoOn"]=@(!ws.selectingBackground);[ws go:6];}],[self button:@"不使用" selected:ws.draft[onKey]&&![ws.draft[onKey] boolValue] block:^{ws.draft[onKey]=@NO;ws.draft[@"imageMode"]=@0;ws.draft[@"backgroundOn"]=@NO;ws.draft[@"contentPhotoOn"]=@NO;[ws go:6];}]]];
  NSArray *catNames=@[@"自然风景",@"唯美人像",@"治愈天空",@"乡村风景"];
  for(NSInteger c=0;c<4;c+=2){NSMutableArray *buttons=[NSMutableArray array];for(NSInteger k=c;k<c+2;k++){NSInteger category=k;[buttons addObject:[self button:catNames[k] selected:self.photoCategory==k block:^{ws.photoCategory=category;[ws render];}]];}[self row:buttons];}
  NSMutableArray<NSNumber *> *indices=[NSMutableArray array];for(NSUInteger j=0;j<MangoMemoPhotoCount;j++)if(MangoMemoPhotoCategory(j)==self.photoCategory)[indices addObject:@(j)];
  for(NSUInteger i=0;i<indices.count;i+=2){NSMutableArray *row=[NSMutableArray array];for(NSUInteger position=i;position<MIN(i+2,indices.count);position++){NSUInteger j=indices[position].unsignedIntegerValue;
   UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.clipsToBounds=YES;b.layer.cornerRadius=14;[b.heightAnchor constraintEqualToConstant:72].active=YES;b.backgroundColor=[self pink];b.accessibilityLabel=names[j];b.layer.borderWidth=chosen==(NSInteger)j+1?3:0;b.layer.borderColor=[UIColor colorWithRed:.82 green:.32 blue:.55 alpha:1].CGColor;
   UIImageView *iv=[[UIImageView alloc]initWithFrame:CGRectZero];iv.translatesAutoresizingMaskIntoConstraints=NO;iv.contentMode=UIViewContentModeScaleAspectFill;iv.clipsToBounds=YES;iv.userInteractionEnabled=NO;[b addSubview:iv];
   [NSLayoutConstraint activateConstraints:@[[iv.leadingAnchor constraintEqualToAnchor:b.leadingAnchor],[iv.trailingAnchor constraintEqualToAnchor:b.trailingAnchor],[iv.topAnchor constraintEqualToAnchor:b.topAnchor],[iv.bottomAnchor constraintEqualToAnchor:b.bottomAnchor]]];
   UILabel *label=[self caption:chosen==(NSInteger)j+1?[NSString stringWithFormat:@"✓ %@",names[j]]:names[j]];label.translatesAutoresizingMaskIntoConstraints=NO;label.backgroundColor=[UIColor colorWithWhite:1 alpha:.84];label.textAlignment=NSTextAlignmentCenter;label.userInteractionEnabled=NO;[b addSubview:label];
   [NSLayoutConstraint activateConstraints:@[[label.leadingAnchor constraintEqualToAnchor:b.leadingAnchor],[label.trailingAnchor constraintEqualToAnchor:b.trailingAnchor],[label.bottomAnchor constraintEqualToAnchor:b.bottomAnchor],[label.heightAnchor constraintEqualToConstant:21]]];
   __weak UIImageView *weakIV=iv;dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{UIImage *image=MangoMemoBuiltinPhoto(j);dispatch_async(dispatch_get_main_queue(),^{weakIV.image=image;});});
   [b addAction:[UIAction actionWithHandler:^(UIAction *a){[ws.draft removeObjectForKey:albumKey];ws.draft[photoKey]=@(j+1);ws.draft[onKey]=@YES;ws.draft[@"imageMode"]=@(ws.selectingBackground?1:2);ws.draft[@"backgroundOn"]=@(ws.selectingBackground);ws.draft[@"contentPhotoOn"]=@(!ws.selectingBackground);[ws go:6];}] forControlEvents:UIControlEventTouchUpInside];b.tag=j;[b addGestureRecognizer:[[UILongPressGestureRecognizer alloc]initWithTarget:ws action:@selector(previewMemoPhoto:)]];[row addObject:b];
  }if(row.count==1){UIView *spacer=[UIView new];[row addObject:spacer];}[self row:row];}
 
 }else if(self.page==11){
  [self header:@"自定义提醒时间" sub:@"选择日期、小时与分钟，不设重复周期"];
  UIDatePicker *picker=[UIDatePicker new];picker.datePickerMode=UIDatePickerModeDateAndTime;picker.preferredDatePickerStyle=UIDatePickerStyleWheels;picker.locale=[NSLocale localeWithLocaleIdentifier:@"zh_CN"];picker.minuteInterval=1;
  NSTimeInterval t=[self.draft[@"remindAt"] doubleValue];if(t>0)picker.date=[NSDate dateWithTimeIntervalSince1970:t];picker.minimumDate=NSDate.date;[picker.heightAnchor constraintEqualToConstant:168].active=YES;[self.stack addArrangedSubview:picker];self.memoDatePicker=picker;
  [self row:@[[self button:@"取消" selected:NO block:^{[ws go:6];}],[self button:@"确定" selected:YES block:^{NSTimeInterval value=floor(ws.memoDatePicker.date.timeIntervalSince1970/60)*60;if(value<=NSDate.date.timeIntervalSince1970){[ws error:@"请选择未来时间。"];return;}ws.draft[@"remindAt"]=@(value);[ws go:6];}]]];
 }else if(self.page==7){
  [self header:@"全局提醒时间" sub:@"仅用于未设置独立提醒时间的备忘录"];
  UIDatePicker *picker=[UIDatePicker new];picker.datePickerMode=UIDatePickerModeDateAndTime;picker.preferredDatePickerStyle=UIDatePickerStyleWheels;picker.locale=[NSLocale localeWithLocaleIdentifier:@"zh_CN"];picker.minuteInterval=1;
  NSTimeInterval time=MangoMemoGlobalDate();picker.date=time>0?[NSDate dateWithTimeIntervalSince1970:time]:[NSDate dateWithTimeIntervalSinceNow:60];[picker.heightAnchor constraintEqualToConstant:168].active=YES;[self.stack addArrangedSubview:picker];self.memoDatePicker=picker;
  [self row:@[[self button:@"取消" selected:NO block:^{[ws go:5];}],[self button:@"确定" selected:YES block:^{NSTimeInterval t=floor(ws.memoDatePicker.date.timeIntervalSince1970/60)*60;if(t!=MangoMemoGlobalDate()){[d setDouble:t forKey:@"MangoMemoGlobalDate"];[d removeObjectForKey:@"MangoMemoGlobalDelivered"];[d removeObjectForKey:@"MangoMemoPartial"];}[ws go:5];}]]];
 }
 [self.stack addArrangedSubview:MangoCredits()];[self updateMemoFooter];[self layoutMemoListViewport];[self.contentScroll setNeedsLayout];[self.view setNeedsLayout];
}
- (void)beginMemo:(NSDictionary *)m{
 if(!m&&MangoMemoItems().count>=150)return;
 self.memoTitle=nil;self.memoBody=nil;self.filePreviewInput=nil;
 self.draft=m?[m mutableCopy]:[@{@"id":NSUUID.UUID.UUIDString,@"title":@"",@"body":@"",@"attachments":@[],@"off":@NO} mutableCopy];
 self.originalAttachments=[MangoMemoAttachments(self.draft) copy];[self go:6];
}
- (void)captureDraft{if(self.memoTitle)self.draft[@"title"]=self.memoTitle.text?:@"";if(self.memoBody)self.draft[@"body"]=self.memoBody.text?:@"";if(self.filePreviewInput)self.draft[@"filePreviewText"]=self.filePreviewInput.text?:@"";}
- (void)error:(NSString *)message{
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"小芒备忘录" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)cancelMemo{
 if(self.imports)return;for(NSDictionary *a in MangoMemoAttachments(self.draft))if(![self.originalAttachments containsObject:a])MangoMemoRemoveAttachment(a);self.draft=nil;[self go:5];
}
- (void)saveMemo{
 if(self.imports)return;[self captureDraft];
 if(![self.draft[@"title"] length]&&![self.draft[@"body"] length]&&!MangoMemoAttachments(self.draft).count){[self error:@"请输入文字或添加附件。"];return;}
 NSMutableArray *a=[MangoMemoItems() mutableCopy];NSUInteger idx=[a indexOfObjectPassingTest:^BOOL(NSDictionary *m,NSUInteger i,BOOL *stop){return [m[@"id"] isEqual:self.draft[@"id"]];}];
 if(idx!=NSNotFound)a[idx]=[self.draft copy];else if(a.count<150)[a addObject:[self.draft copy]];else{[self error:@"最多保存150条备忘录。"];return;}
 [[MangoCareStore shared] setObject:a forKey:@"MangoMemoItems"];if(![MangoMemoItems() isEqual:a]){[self error:@"保存失败，请检查共享存储权限。"];return;}for(NSDictionary *item in self.originalAttachments)if(![MangoMemoAttachments(self.draft) containsObject:item])MangoMemoRemoveAttachment(item);self.draft=nil;[self go:5];
}
- (void)deleteMemo{
 if(self.imports)return;NSMutableArray *a=[MangoMemoItems() mutableCopy];NSString *ident=self.draft[@"id"];NSIndexSet *idx=[a indexesOfObjectsPassingTest:^BOOL(NSDictionary *m,NSUInteger i,BOOL *stop){return [m[@"id"] isEqual:ident];}];[a removeObjectsAtIndexes:idx];[[MangoCareStore shared] setObject:a forKey:@"MangoMemoItems"];if(![MangoMemoItems() isEqual:a]){[self error:@"删除未保存，请检查共享存储权限。"];return;}
 [[MangoCareStore shared] removeObjectForKey:[@"MangoMemoRandom." stringByAppendingString:ident]];for(NSDictionary *item in self.originalAttachments)MangoMemoRemoveAttachment(item);for(NSDictionary *item in MangoMemoAttachments(self.draft))if(![self.originalAttachments containsObject:item])MangoMemoRemoveAttachment(item);self.draft=nil;[self go:5];
}
- (void)shareAttachment:(NSDictionary *)a{
 [self captureDraft];NSURL *u=MangoMemoURL(a);if(!u||![NSFileManager.defaultManager fileExistsAtPath:u.path]){[self error:@"附件已不可用。"];return;}
 UIActivityViewController *v=[[UIActivityViewController alloc]initWithActivityItems:@[u] applicationActivities:nil];v.popoverPresentationController.sourceView=self.card;v.popoverPresentationController.sourceRect=self.card.bounds;[self presentViewController:v animated:YES completion:nil];
}
- (void)pickFiles{
 if(self.imports)return;[self captureDraft];[self.view endEditing:YES];
 UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypeItem] asCopy:YES];p.allowsMultipleSelection=YES;p.delegate=self;[self presentViewController:p animated:YES completion:nil];
}
- (void)pickPhotos{
 UIAlertController *a=[UIAlertController alertControllerWithTitle:@"选择相册媒体" message:nil preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self) ws=self;[a addAction:[UIAlertAction actionWithTitle:@"照片" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[ws openMediaPicker:NO];}]];[a addAction:[UIAlertAction actionWithTitle:@"视频" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){[ws openMediaPicker:YES];}]];[a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)pickVideoFiles{
 if(self.imports)return;[self captureDraft];[self.view endEditing:YES];UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypeMovie,UTTypeVideo] asCopy:YES];p.delegate=self;p.allowsMultipleSelection=NO;[self presentViewController:p animated:YES completion:nil];
}
- (void)openMediaPicker:(BOOL)video{
 if(self.imports)return;[self captureDraft];[self.view endEditing:YES];
 PHPickerConfiguration *c=[[PHPickerConfiguration alloc]initWithPhotoLibrary:PHPhotoLibrary.sharedPhotoLibrary];c.filter=video?PHPickerFilter.videosFilter:PHPickerFilter.imagesFilter;MangoDiagEvent(@"本地媒体",video?@"打开视频专用相册":@"打开照片相册");c.selectionLimit=(self.page==12||self.page==13)?1:0;c.preferredAssetRepresentationMode=PHPickerConfigurationAssetRepresentationModeCurrent;
 PHPickerViewController *p=[[PHPickerViewController alloc]initWithConfiguration:c];p.delegate=self;[self presentViewController:p animated:YES completion:nil];
}
- (void)finishImport:(NSDictionary *)a{
 if(self.page==13){BOOL success=NO;if(a){MangoCareStore *d=[MangoCareStore shared];NSDictionary *old=[d objectForKey:@"MangoCareMedia"];[d setObject:a forKey:@"MangoCareMedia"];if([[d objectForKey:@"MangoCareMedia"] isEqual:a]){[d removeObjectForKey:@"MangoCarePhoto"];if(old)MangoMemoRemoveAttachment(old);success=YES;}else MangoMemoRemoveAttachment(a);}if(self.imports)self.imports--;if(success)[self go:0];else{[self render];if(a)[self error:@"媒体未保存，请重试。"];}return;}
 if(self.draft&&a){[self captureDraft];NSMutableArray *list=[MangoMemoAttachments(self.draft) mutableCopy];if(self.page==12){NSMutableDictionary *image=[a mutableCopy];image[@"imageOnly"]=@YES;[list addObject:image];self.draft[@"attachments"]=list;self.draft[self.selectingBackground?@"previewAttachmentID":@"contentAttachmentID"]=a[@"id"];self.draft[@"imageMode"]=@(self.selectingBackground?1:2);self.draft[@"backgroundOn"]=@(self.selectingBackground);self.draft[@"contentPhotoOn"]=@(!self.selectingBackground);[self go:6];}else{[list addObject:a];self.draft[@"attachments"]=list;}}else if(a)MangoMemoRemoveAttachment(a);
 if(self.imports)self.imports--;if(self.page==6)[self render];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls{
 if((!self.draft&&self.page!=13)||!urls.count)return;self.imports+=urls.count;[self render];__weak typeof(self) ws=self;
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{for(NSURL *u in urls){NSError *err=nil;NSDictionary *a=MangoMemoImport(u,nil,&err);dispatch_async(dispatch_get_main_queue(),^{if(ws)[ws finishImport:a];else if(a)MangoMemoRemoveAttachment(a);if(!a&&ws&&!ws.imports)[ws error:@"部分附件导入失败，请检查文件是否已下载。"];});}});
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results{
 [picker dismissViewControllerAnimated:YES completion:nil];if((!self.draft&&self.page!=13)||!results.count)return;self.imports+=results.count;[self render];__weak typeof(self) ws=self;
 for(PHPickerResult *r in results){NSItemProvider *p=r.itemProvider;NSString *type=nil;for(NSString *candidate in p.registeredTypeIdentifiers){UTType *ut=[UTType typeWithIdentifier:candidate];if([ut conformsToType:UTTypeMovie]||[ut conformsToType:UTTypeVideo]){type=candidate;break;}}if(!type)for(NSString *candidate in p.registeredTypeIdentifiers){if([[UTType typeWithIdentifier:candidate] conformsToType:UTTypeImage]){type=candidate;break;}}if(!type){[self finishImport:nil];continue;}
  [p loadFileRepresentationForTypeIdentifier:type completionHandler:^(NSURL *url,NSError *error){NSError *err=nil;NSDictionary *a=url?MangoMemoImport(url,p.suggestedName,&err):nil;if(a&&([[UTType typeWithIdentifier:type] conformsToType:UTTypeMovie]||[[UTType typeWithIdentifier:type] conformsToType:UTTypeVideo])){NSMutableDictionary *video=[a mutableCopy];video[@"video"]=@YES;a=video;}dispatch_async(dispatch_get_main_queue(),^{if(ws)[ws finishImport:a];else if(a)MangoMemoRemoveAttachment(a);if(!a&&ws&&!ws.imports)[ws error:@"部分媒体导入失败。"];});}];
 }
}
@end

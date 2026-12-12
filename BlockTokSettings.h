// BlockTok's own scrollable settings sheet; no host alert content is modified.
@interface QBSettingsSheet : UITableViewController
@property(nonatomic,copy) NSArray<NSArray<NSDictionary *> *> *(^loadRows)(void);
@property(nonatomic,copy) void (^runAction)(NSString *, BOOL);
@property(nonatomic,copy) void (^changeOpacity)(QBOpacityKind, int);
@property(nonatomic,copy) void (^changeGlyphOpacity)(int);
@end

@implementation QBSettingsSheet
- (instancetype)init {return [super initWithStyle:UITableViewStyleInsetGrouped];}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"BlockTok Settings";
    self.view.accessibilityIdentifier=@"BlockTok.settings";
    self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closeSheet)];
    self.tableView.rowHeight=UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight=66;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(policyChanged:)
        name:@"BlockTok.SettingsPolicyChanged" object:nil];
}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];[self refreshSettings];}
- (void)closeSheet {[self dismissViewControllerAnimated:YES completion:nil];}
- (void)refreshSettings {[self.tableView reloadData];}
- (void)policyChanged:(__unused NSNotification *)notice {[self refreshSettings];}
- (NSInteger)numberOfSectionsInTableView:(__unused UITableView *)tableView {return 4;}
- (NSInteger)tableView:(__unused UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.loadRows?self.loadRows()[section].count:0;
}
- (NSString *)tableView:(__unused UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"Blocking options",@"Diagnostics and errors",@"Button opacity",@"Updates"][section];
}
- (NSDictionary *)rowAt:(NSIndexPath *)indexPath {
    return self.loadRows?self.loadRows()[indexPath.section][indexPath.row]:nil;
}
- (NSString *)tableView:(__unused UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return section==2?@"Icon opacity is shared across all four controls. Background opacity is set separately for each button.":nil;
}
- (UITableViewCell *)opacityCellForRow:(NSDictionary *)row {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    UILabel *name=[UILabel new];name.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    name.adjustsFontForContentSizeCategory=YES;name.numberOfLines=0;name.text=row[@"title"];
    name.isAccessibilityElement=NO;
    UILabel *percentage=[UILabel new];
    percentage.font=[UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightMedium];
    percentage.font=[[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline] scaledFontForFont:percentage.font];
    percentage.adjustsFontForContentSizeCategory=YES;percentage.textColor=UIColor.secondaryLabelColor;
    [percentage setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    percentage.isAccessibilityElement=NO;
    UIView *sample=[UIView new];
    sample.layer.cornerRadius=14;sample.isAccessibilityElement=NO;
    UIImageView *symbol=[[UIImageView alloc] initWithImage:QBReadableGlyph(row[@"glyph"],UIColor.whiteColor)];
    symbol.contentMode=UIViewContentModeCenter;symbol.translatesAutoresizingMaskIntoConstraints=NO;
    symbol.tag=8721;symbol.alpha=QBGlyphOpacity();
    [sample addSubview:symbol];
    [NSLayoutConstraint activateConstraints:@[
        [sample.widthAnchor constraintEqualToConstant:28],[sample.heightAnchor constraintEqualToConstant:28],
        [symbol.centerXAnchor constraintEqualToAnchor:sample.centerXAnchor],[symbol.centerYAnchor constraintEqualToAnchor:sample.centerYAnchor]
    ]];
    UISlider *slider=[UISlider new];
    BOOL center=[row[@"center"] boolValue];
    slider.minimumValue=center?QBGlyphOpacityMin:QBOpacityMinPercent;
    slider.maximumValue=center?QBGlyphOpacityMax:QBOpacityMaxPercent;
    slider.value=[row[@"opacity"] intValue];slider.continuous=YES;
    slider.accessibilityLabel=center?row[@"title"]:[row[@"title"] stringByAppendingString:@" background opacity"];
    slider.accessibilityHint=center?@"Adjusts the symbols on all four BlockTok controls.":@"Adjusts this button’s background only.";
    QBOpacityKind kind=(QBOpacityKind)[row[@"kind"] intValue];
    slider.accessibilityIdentifier=center?@"BlockTok.settings.opacity.icons":[NSString stringWithFormat:@"BlockTok.settings.opacity.%d",kind];
    UIColor *fill=row[@"fill"];
    void (^showPercent)(int)=^(int percent){
        percentage.text=[NSNumberFormatter localizedStringFromNumber:@(percent/100.0) numberStyle:NSNumberFormatterPercentStyle];
        sample.backgroundColor=[fill colorWithAlphaComponent:(center?QBStoredOpacity(QBOpacityQuickSend):percent)/100.0];
        if(center)symbol.alpha=percent/100.0;
    };
    showPercent((int)slider.value);
    slider.accessibilityValue=percentage.text;
    __weak QBSettingsSheet *weakSelf=self;
    __weak UISlider *weakSlider=slider;
    [slider addAction:[UIAction actionWithHandler:^(__unused UIAction *action){
        UISlider *control=weakSlider;
        if(!control)return;
        int percent=center?QBClampGlyphOpacityPercent(control.value):QBClampOpacityPercent(control.value,[row[@"opacity"] intValue]);
        showPercent(percent);
        control.accessibilityValue=percentage.text;
        QBSettingsSheet *sheet=weakSelf;
        if(center){
            if(sheet.changeGlyphOpacity)sheet.changeGlyphOpacity(percent);
            for(UITableViewCell *visible in sheet.tableView.visibleCells){
                [visible.contentView viewWithTag:8721].alpha=percent/100.0;
            }
        }else if(sheet.changeOpacity)sheet.changeOpacity(kind,percent);
    }] forControlEvents:UIControlEventValueChanged];
    UIStackView *top=[[UIStackView alloc] initWithArrangedSubviews:@[sample,name,percentage]];
    top.axis=UILayoutConstraintAxisHorizontal;top.alignment=UIStackViewAlignmentCenter;top.spacing=10;
    UIStackView *body=[[UIStackView alloc] initWithArrangedSubviews:@[top,slider]];
    body.axis=UILayoutConstraintAxisVertical;body.spacing=1;
    body.translatesAutoresizingMaskIntoConstraints=NO;
    [cell.contentView addSubview:body];
    UILayoutGuide *margin=cell.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [body.topAnchor constraintEqualToAnchor:margin.topAnchor],[body.bottomAnchor constraintEqualToAnchor:margin.bottomAnchor],
        [body.leadingAnchor constraintEqualToAnchor:margin.leadingAnchor],[body.trailingAnchor constraintEqualToAnchor:margin.trailingAnchor],
        [slider.heightAnchor constraintGreaterThanOrEqualToConstant:44]
    ]];
    return cell;
}
- (UITableViewCell *)tableView:(__unused UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *row=[self rowAt:indexPath];
    if(row[@"opacity"])return [self opacityCellForRow:row];
    BOOL enabled=[row[@"enabled"] boolValue];
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.textLabel.text=row[@"title"];
    cell.textLabel.numberOfLines=0;
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.textLabel.adjustsFontForContentSizeCategory=YES;
    cell.detailTextLabel.text=row[@"hint"];
    cell.detailTextLabel.numberOfLines=0;
    cell.detailTextLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    cell.detailTextLabel.adjustsFontForContentSizeCategory=YES;
    cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    if(row[@"value"]){
        UISwitch *toggle=[UISwitch new];
        toggle.on=[row[@"value"] boolValue];
        toggle.enabled=enabled;
        toggle.accessibilityLabel=row[@"title"];
        toggle.accessibilityHint=row[@"hint"];
        toggle.accessibilityIdentifier=[@"BlockTok.settings." stringByAppendingString:row[@"id"]];
        __weak QBSettingsSheet *weakSelf=self;
        NSString *key=[row[@"id"] copy];
        [toggle addAction:[UIAction actionWithHandler:^(UIAction *action){
            QBSettingsSheet *sheet=weakSelf;
            if(sheet.runAction)sheet.runAction(key,((UISwitch *)action.sender).on);
        }] forControlEvents:UIControlEventValueChanged];
        cell.accessoryView=toggle;
        cell.selectionStyle=UITableViewCellSelectionStyleNone;
        cell.textLabel.isAccessibilityElement=NO;
        cell.detailTextLabel.isAccessibilityElement=NO;
    }else{
        cell.accessoryType=enabled?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;
        cell.selectionStyle=enabled?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;
        cell.accessibilityHint=row[@"hint"];
        if(!enabled)cell.accessibilityTraits|=UIAccessibilityTraitNotEnabled;
    }
    if(!enabled)cell.textLabel.textColor=UIColor.secondaryLabelColor;
    else if([row[@"id"] isEqual:@"clear"])cell.textLabel.textColor=UIColor.systemRedColor;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *row=[self rowAt:indexPath];
    if(!row[@"value"]&&[row[@"enabled"] boolValue]&&self.runAction)self.runAction(row[@"id"],YES);
}
- (void)confirmTitle:(NSString *)title message:(NSString *)message action:(NSString *)action
           perform:(void (^)(void))perform {
    if(self.presentedViewController||!self.viewIfLoaded.window)return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    objc_setAssociatedObject(alert,&QBOwnedPresentationKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak QBSettingsSheet *weakSelf=self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *item){
        [weakSelf refreshSettings];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:action style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *item){
        if(perform)perform();
        [weakSelf refreshSettings];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
@end

static NSDictionary *QBSettingRow(NSString *key,NSString *title,NSString *hint,NSNumber *value,BOOL enabled) {
    if(value)return @{@"id":key,@"title":title,@"hint":hint,@"value":value,@"enabled":@(enabled)};
    return @{@"id":key,@"title":title,@"hint":hint,@"enabled":@(enabled)};
}

static NSDictionary *QBOpacitySliderRow(QBOpacityKind kind,NSString *title,int percent,UIColor *fill,UIImage *glyph) {
    return @{@"kind":@(kind),@"title":title,@"opacity":@(percent),@"fill":fill,@"glyph":glyph};
}

static NSDictionary *QBGlyphOpacitySliderRow(int percent,UIColor *fill,UIImage *glyph) {
    return @{@"kind":@(QBOpacityQuickSend),@"title":@"Icon opacity",@"opacity":@(percent),@"fill":fill,@"glyph":glyph,@"center":@YES};
}

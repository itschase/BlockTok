// BlockTok's own scrollable settings sheet; no host alert content is modified.
@interface QBSettingsSheet : UITableViewController
@property(nonatomic,copy) NSArray<NSArray<NSDictionary *> *> *(^loadRows)(void);
@property(nonatomic,copy) void (^runAction)(NSString *, BOOL);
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
- (NSInteger)numberOfSectionsInTableView:(__unused UITableView *)tableView {return 3;}
- (NSInteger)tableView:(__unused UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.loadRows?self.loadRows()[section].count:0;
}
- (NSString *)tableView:(__unused UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @[@"Blocking options",@"Diagnostics and errors",@"Updates"][section];
}
- (NSDictionary *)rowAt:(NSIndexPath *)indexPath {
    return self.loadRows?self.loadRows()[indexPath.section][indexPath.row]:nil;
}
- (UITableViewCell *)tableView:(__unused UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *row=[self rowAt:indexPath];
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

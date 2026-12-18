#import "AppSections.h"
#import "AppSettingsViewController.h"
#import "DevViewController.h"
#import "MDTheme.h"

static UITableViewCell *SectionRow(UITableView *table, NSString *title, NSString *symbol,
                                   NSString *detail, BOOL opensPage) {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"SectionRow"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"SectionRow"];
    UIListContentConfiguration *content = [UIListContentConfiguration valueCellConfiguration];
    content.text = title;
    content.secondaryText = detail;
    content.textProperties.color = MDThemeText();
    content.secondaryTextProperties.color = MDThemeMuted();
    content.image = [UIImage systemImageNamed:symbol];
    content.imageProperties.tintColor = MDThemeAccent();
    cell.contentConfiguration = content;
    UIBackgroundConfiguration *background = [UIBackgroundConfiguration listGroupedCellConfiguration];
    background.backgroundColor = MDThemePanel();
    cell.backgroundConfiguration = background;
    cell.accessoryType = opensPage ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    cell.selectionStyle = opensPage ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    return cell;
}

@implementation SettingsListViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Cài đặt";
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme)
                                                 name:MDThemeDidChangeNotification object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
}

- (void)applyTheme {
    self.tableView.backgroundColor = MDThemeBg();
    MDThemeApplyToNavigationBar(self.navigationController.navigationBar);
    [self.tableView reloadData];
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return MDThemeIsLight() ? UIStatusBarStyleDarkContent : UIStatusBarStyleLightContent;
}

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return 2; }

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    switch (indexPath.row) {
        case 0: return SectionRow(table, @"Giao diện", @"circle.lefthalf.filled", MDThemeIsLight() ? @"Sáng" : @"Tối", YES);
        default: return SectionRow(table, @"Nhà phát triển", @"person.crop.circle", nil, YES);
    }
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [table deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row == 0) {
        AppSettingsViewController *appearance = [AppSettingsViewController new];
        appearance.modalPresentationStyle = UIModalPresentationOverFullScreen;
        appearance.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
        [self presentViewController:appearance animated:YES completion:nil];
        return;
    }
    UIViewController *page = [DevViewController new];
    page.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    [self.navigationController pushViewController:page animated:YES];
}
@end

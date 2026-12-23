#import "CCUISearchResultViewController.h"
#import "CCUnitDataProvider.h"
#import "CCUnitSelectionViewController.h"
#import "CPLocalize.h"

@implementation CCUISearchResultViewController {
    NSArray<CalculateUnitCategory *> *_cachedFilteredUnits;
}
@synthesize searchText = _searchText;

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
}

- (CalculateUnit *)_unitForIndexPath:(NSIndexPath *)indexPath {
    if (_searchText.length == 0) {
        NSArray *recents = [CCUnitDataProvider sharedInstance].recentUnits;
        if (indexPath.row >= 0 && (NSUInteger)indexPath.row < recents.count) {
            return recents[indexPath.row];
        }
        return nil;
    }
    NSArray *filtered = [self _filteredUnits];
    if (indexPath.section >= 0 && (NSUInteger)indexPath.section < filtered.count) {
        CalculateUnitCategory *category = filtered[indexPath.section];
        if (indexPath.row >= 0 && (NSUInteger)indexPath.row < category.units.count) {
            return category.units[indexPath.row];
        }
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"SearchResultCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"SearchResultCell"];
    }

    cell.textLabel.textColor = [UIColor labelColor];
    cell.detailTextLabel.textColor = [UIColor systemGray2Color];
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    cell.userInteractionEnabled = YES;

    CalculateUnit *unit = [self _unitForIndexPath:indexPath];
    if (!unit) return cell;

    cell.textLabel.text = unit.displayName;

    BOOL isInput = [[self _conversionViewController].stagedUnitType isEqualToString:@"editingInputUnit"];
    NSUInteger otherID = isInput ? [CCUnitDataProvider sharedInstance].resultUnitID : [CCUnitDataProvider sharedInstance].inputUnitID;

    UIColor *detailColor = [UIColor systemGray2Color];
    if (unit.unitID == (NSInteger)otherID) {
        cell.textLabel.textColor = [[UIColor labelColor] colorWithAlphaComponent:0.5];
        detailColor = [[UIColor systemGray2Color] colorWithAlphaComponent:0.5];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }

    BOOL isFav = [[CCUnitDataProvider sharedInstance] isUnitFavorited:unit];
    if (isFav) {
        NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] initWithString:@"★ "
                                                                                 attributes:@{NSForegroundColorAttributeName: [UIColor systemOrangeColor]}];
        [attr appendAttributedString:[[NSAttributedString alloc] initWithString:(unit.shortName ?: @"")
                                                                     attributes:@{NSForegroundColorAttributeName: detailColor}]];
        cell.detailTextLabel.attributedText = attr;
    } else {
        cell.detailTextLabel.attributedText = nil;
        cell.detailTextLabel.text = unit.shortName;
        cell.detailTextLabel.textColor = detailColor;
    }

    return cell;
}

- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    CalculateUnit *unit = [self _unitForIndexPath:indexPath];
    if (!unit) return nil;

    BOOL isInput = [[self _conversionViewController].stagedUnitType isEqualToString:@"editingInputUnit"];
    NSUInteger otherID = isInput ? [CCUnitDataProvider sharedInstance].resultUnitID : [CCUnitDataProvider sharedInstance].inputUnitID;
    if (unit.unitID == (NSInteger)otherID) {
        return nil;
    }
    return indexPath;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    CalculateUnit *selectedUnit = nil;
    CCUnitDataProvider *provider = [CCUnitDataProvider sharedInstance];
    BOOL isInput = [[self _conversionViewController].stagedUnitType isEqualToString:@"editingInputUnit"];

    if (_searchText.length == 0) {
        if (indexPath.row >= 0 && (NSUInteger)indexPath.row < provider.recentUnits.count) {
            selectedUnit = provider.recentUnits[indexPath.row];
        }
    } else {
        NSArray *filtered = [self _filteredUnits];
        if (indexPath.section >= 0 && (NSUInteger)indexPath.section < filtered.count) {
            CalculateUnitCategory *category = filtered[indexPath.section];
            if (indexPath.row >= 0 && (NSUInteger)indexPath.row < category.units.count) {
                selectedUnit = category.units[indexPath.row];
            }
        }
    }

    if (!selectedUnit) return;

    if (isInput) {
        [provider setInputUnitID:selectedUnit.unitID];
    } else {
        [provider setResultUnitID:selectedUnit.unitID];
    }

    [self.tableView reloadData];
    [[self _conversionViewController] updateConversionUI];
    [self.view.window.rootViewController dismissViewControllerAnimated:YES completion:nil];
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (_searchText.length > 0) return nil;

    UIView *headerView = [[UIView alloc] init];
    headerView.backgroundColor = [UIColor systemGroupedBackgroundColor];

    UILabel *recentLabel = [[UILabel alloc] init];
    recentLabel.translatesAutoresizingMaskIntoConstraints = NO;
    recentLabel.text = [CPLocalize localizedStringForKey:@"RECENT_UNITS" fallback:@"Recent Units"];
    recentLabel.textColor = [UIColor systemGrayColor];
    recentLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    recentLabel.textAlignment = NSTextAlignmentLeft;
    [headerView addSubview:recentLabel];

    UIButton *clearButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [clearButton setTitle:[CPLocalize localizedStringForKey:@"CLEAR" fallback:@"Clear"] forState:UIControlStateNormal];
    [clearButton setTitleColor:[UIColor systemGrayColor] forState:UIControlStateNormal];
    [clearButton addTarget:self action:@selector(_clearRecentUnits) forControlEvents:UIControlEventTouchUpInside];
    clearButton.translatesAutoresizingMaskIntoConstraints = NO;
    clearButton.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
    [headerView addSubview:clearButton];

    [NSLayoutConstraint activateConstraints:@[
        [recentLabel.leadingAnchor constraintEqualToAnchor:headerView.leadingAnchor constant:20],
        [recentLabel.centerYAnchor constraintEqualToAnchor:headerView.centerYAnchor],
        [recentLabel.trailingAnchor constraintEqualToAnchor:clearButton.leadingAnchor constant:-10],

        [clearButton.trailingAnchor constraintEqualToAnchor:headerView.trailingAnchor constant:-20],
        [clearButton.centerYAnchor constraintEqualToAnchor:headerView.centerYAnchor]
    ]];

    return headerView;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return [self _unitForIndexPath:indexPath] != nil;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    CalculateUnit *unit = [self _unitForIndexPath:indexPath];
    if (!unit) return nil;

    BOOL isFav = [[CCUnitDataProvider sharedInstance] isUnitFavorited:unit];
    NSString *favTitle = isFav
        ? [CPLocalize localizedStringForKey:@"UNFAVORITE" fallback:@"Unfavorite"]
        : [CPLocalize localizedStringForKey:@"FAVORITE" fallback:@"Favorite"];

    __weak typeof(self) weakSelf = self;
    UIContextualAction *favAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                                            title:favTitle
                                                                          handler:^(UIContextualAction *action, __kindof UIView *sourceView, void (^completionHandler)(BOOL)) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            completionHandler(NO);
            return;
        }
        [[CCUnitDataProvider sharedInstance] toggleFavoriteUnit:unit];
        [strongSelf.tableView reloadData];
        [[strongSelf _conversionViewController] reloadCategoryUnits];
        completionHandler(YES);
    }];
    favAction.backgroundColor = isFav ? [UIColor systemGrayColor] : [UIColor systemOrangeColor];
    favAction.image = [UIImage systemImageNamed:(isFav ? @"star.slash.fill" : @"star.fill")];

    if (_searchText.length == 0) {
        UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                                   title:[CPLocalize localizedStringForKey:@"DELETE" fallback:@"Delete"]
                                                                                 handler:^(UIContextualAction *action, __kindof UIView *sourceView, void (^completionHandler)(BOOL)) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || indexPath.row < 0 || (NSUInteger)indexPath.row >= [CCUnitDataProvider sharedInstance].recentUnits.count) {
                completionHandler(NO);
                return;
            }
            [[CCUnitDataProvider sharedInstance] removeRecentUnitAtIndex:indexPath.row];
            [strongSelf.tableView reloadData];
            completionHandler(YES);
        }];
        deleteAction.image = [UIImage systemImageNamed:@"trash.fill"];

        UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[deleteAction, favAction]];
        config.performsFirstActionWithFullSwipe = NO;
        return config;
    }

    UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[favAction]];
    config.performsFirstActionWithFullSwipe = YES;
    return config;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (_searchText.length == 0) {
        return [CCUnitDataProvider sharedInstance].recentUnits.count;
    }
    NSArray *filtered = [self _filteredUnits];
    if (section < 0 || (NSUInteger)section >= filtered.count) return 0;
    return ((CalculateUnitCategory *)filtered[section]).units.count;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (_searchText.length == 0) return 1;
    return [self _filteredUnits].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_searchText.length == 0) return nil;
    NSArray *filtered = [self _filteredUnits];
    if (section < 0 || (NSUInteger)section >= filtered.count) return nil;
    return ((CalculateUnitCategory *)filtered[section]).displayName;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 55;
}

- (void)setSearchText:(NSString *)searchText {
    _searchText = [searchText copy];
    _cachedFilteredUnits = nil;
    [self.tableView reloadData];
}

- (void)_clearRecentUnits {
    [[CCUnitDataProvider sharedInstance] clearRecentUnits];
    [self.tableView reloadData];
}

- (CCUnitSelectionViewController *)_conversionViewController {
    return (CCUnitSelectionViewController *)self.presentingViewController;
}

- (NSArray<CalculateUnitCategory *> *)_filteredUnits {
    if (_searchText.length == 0) return @[];
    if (_cachedFilteredUnits) return _cachedFilteredUnits;

    NSMutableArray *filteredUnits = [NSMutableArray array];
    for (CalculateUnitCategory *category in [CCUnitDataProvider sharedInstance].unitCollection.categories) {
        CalculateUnitCategory *filteredCategory = [category filteredUnitsMatchingString:_searchText];
        if (filteredCategory && filteredCategory.units.count > 0) {
            [filteredUnits addObject:filteredCategory];
        }
    }
    _cachedFilteredUnits = [filteredUnits copy];
    return _cachedFilteredUnits;
}

@end

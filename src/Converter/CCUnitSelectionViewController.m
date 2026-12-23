#import "CCUnitSelectionViewController.h"
#import "CCConversionDisplayView.h"
#import "CPCurrencyRateManager.h"
#import "CPLocalize.h"
#import "CalculatorPlus.h"
#import <UIKit/UIScreen+Private.h>

@implementation CCUnitSelectionViewController {
    NSArray<CalculateUnit *> *_favoriteUnits;
    NSArray<CalculateUnit *> *_otherUnits;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemBackgroundColor];
    [self _setupSubviews];
}

- (void)_close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)_setupSubviews {
    UIBarButtonItem *closeButton = [[UIBarButtonItem alloc] initWithTitle:[CPLocalize localizedStringForKey:@"DONE" fallback:@"Done"]
                                                                    style:UIBarButtonItemStyleDone
                                                                   target:self
                                                                   action:@selector(_close)];
    self.navigationItem.rightBarButtonItem = closeButton;
    self.navigationController.navigationBar.tintColor = [UIColor systemOrangeColor];

    _resultsViewController = [[CCUISearchResultViewController alloc] init];

    _searchController = [[UISearchController alloc] initWithSearchResultsController:_resultsViewController];
    _searchController.searchResultsUpdater = self;
    _searchController.searchBar.delegate = self;
    _searchController.showsSearchResultsController = YES;
    _searchController.obscuresBackgroundDuringPresentation = NO;
    _searchController.searchBar.placeholder = [CPLocalize localizedStringForKey:@"SEARCH_UNITS" fallback:@"Search all units"];
    self.navigationItem.searchController = _searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;

    _categoryScrollView = [[UIScrollView alloc] init];
    _categoryScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    _categoryScrollView.showsHorizontalScrollIndicator = NO;
    _categoryScrollView.backgroundColor = [UIColor systemBackgroundColor];
    [self.view addSubview:_categoryScrollView];

    _categoryStackView = [[UIStackView alloc] init];
    _categoryStackView.axis = UILayoutConstraintAxisHorizontal;
    _categoryStackView.distribution = UIStackViewDistributionEqualSpacing;
    _categoryStackView.spacing = 5;
    _categoryStackView.alignment = UIStackViewAlignmentCenter;
    _categoryStackView.translatesAutoresizingMaskIntoConstraints = NO;
    [_categoryScrollView addSubview:_categoryStackView];

    [NSLayoutConstraint activateConstraints:@[
        [_categoryScrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_categoryScrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_categoryScrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_categoryScrollView.heightAnchor constraintEqualToConstant:30],

        [_categoryStackView.leadingAnchor constraintEqualToAnchor:_categoryScrollView.contentLayoutGuide.leadingAnchor constant:20],
        [_categoryStackView.trailingAnchor constraintEqualToAnchor:_categoryScrollView.contentLayoutGuide.trailingAnchor constant:-20],
        [_categoryStackView.topAnchor constraintEqualToAnchor:_categoryScrollView.contentLayoutGuide.topAnchor],
        [_categoryStackView.bottomAnchor constraintEqualToAnchor:_categoryScrollView.contentLayoutGuide.bottomAnchor],
        [_categoryStackView.heightAnchor constraintEqualToAnchor:_categoryScrollView.heightAnchor]
    ]];

    [self _initializeButtons];
    [self _reloadCategoryUnits];

    _unitTableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _unitTableView.translatesAutoresizingMaskIntoConstraints = NO;
    _unitTableView.dataSource = self;
    _unitTableView.delegate = self;
    _unitTableView.backgroundColor = [UIColor systemBackgroundColor];
    [self.view addSubview:_unitTableView];

    CPCurrencyRateManager *rateManager = [CPCurrencyRateManager sharedManager];
    _currencyFooterView = [[CCUICurrencyFooterView alloc] initWithSourceName:rateManager.activeSourceDisplayName
                                                             lastUpdatedDate:rateManager.lastUpdatedDate];
    _currencyFooterView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_currencyFooterView];

    CGFloat footerHeight = ([[UIScreen mainScreen] _referenceBounds].size.height <= 735.0) ? 50.0 : 65.0;
    [NSLayoutConstraint activateConstraints:@[
        [_unitTableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_unitTableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_unitTableView.topAnchor constraintEqualToAnchor:_categoryScrollView.bottomAnchor],

        [_currencyFooterView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_currencyFooterView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_currencyFooterView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_currencyFooterView.heightAnchor constraintEqualToConstant:footerHeight]
    ]];

    _tableViewBottomToFooterConstraint = [_unitTableView.bottomAnchor constraintEqualToAnchor:_currencyFooterView.topAnchor];
    _tableViewBottomToViewConstraint = [_unitTableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor];
    [self _updateFooterConstraints];
}

- (void)_initializeButtons {
    CCUnitDataProvider *provider = [CCUnitDataProvider sharedInstance];
    CalculateUnit *currentUnit = [provider unitForID:provider.inputUnitID];
    if (currentUnit) provider.categoryID = currentUnit.category.categoryID;

    for (CalculateUnitCategory *category in provider.unitCollection.categories) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = category.categoryID;
        [button.titleLabel setFont:[UIFont systemFontOfSize:12 weight:UIFontWeightRegular]];
        [button addTarget:self action:@selector(_categoryButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        [button setTitle:category.displayName forState:UIControlStateNormal];
        [button setTitleColor:[UIColor systemOrangeColor] forState:UIControlStateNormal];
        [button setTitleColor:[UIColor whiteColor] forState:UIControlStateSelected];
        button.contentEdgeInsets = UIEdgeInsetsMake(4, 10, 4, 10);
        button.layer.cornerRadius = 11.5;
        button.clipsToBounds = YES;
        [_categoryStackView addArrangedSubview:button];

        if (category.categoryID == (NSInteger)provider.categoryID) {
            button.selected = YES;
            button.backgroundColor = [UIColor systemOrangeColor];

            dispatch_async(dispatch_get_main_queue(), ^{
                CGRect visibleRect = [self->_categoryScrollView convertRect:button.bounds fromView:button];
                CGFloat offsetX = CGRectGetMidX(visibleRect) - CGRectGetWidth(self->_categoryScrollView.bounds) / 2.0;
                CGFloat maxOffset = MAX(0.0, self->_categoryScrollView.contentSize.width - self->_categoryScrollView.bounds.size.width);
                offsetX = MAX(0.0, MIN(offsetX, maxOffset));
                [self->_categoryScrollView setContentOffset:CGPointMake(offsetX, 0) animated:NO];
            });
        }
    }
}

- (void)_categoryButtonTapped:(UIButton *)sender {
    for (UIButton *button in _categoryStackView.arrangedSubviews) {
        button.selected = NO;
        button.backgroundColor = [UIColor clearColor];
    }

    sender.selected = YES;
    sender.backgroundColor = [UIColor systemOrangeColor];

    [CCUnitDataProvider sharedInstance].categoryID = sender.tag;
    [self _reloadCategoryUnits];
    [self _updateFooterConstraints];
    [_unitTableView reloadData];
    if ([self tableView:_unitTableView numberOfRowsInSection:0] > 0) {
        [_unitTableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0] atScrollPosition:UITableViewScrollPositionTop animated:NO];
    }
}

- (void)reloadCategoryUnits {
    [self _reloadCategoryUnits];
    [_unitTableView reloadData];
}

- (void)_reloadCategoryUnits {
    CCUnitDataProvider *provider = [CCUnitDataProvider sharedInstance];
    CalculateUnitCategory *selectedCategory = [provider categoryForID:provider.categoryID];
    _favoriteUnits = [provider favoriteUnitsForCategory:selectedCategory];
    _otherUnits = [provider nonFavoriteUnitsForCategory:selectedCategory];
}

- (CalculateUnit *)_unitForIndexPath:(NSIndexPath *)indexPath {
    if (_favoriteUnits.count > 0) {
        if (indexPath.section == 0) {
            if (indexPath.row >= 0 && (NSUInteger)indexPath.row < _favoriteUnits.count) {
                return _favoriteUnits[indexPath.row];
            }
            return nil;
        }
        if (indexPath.section == 1) {
            if (indexPath.row >= 0 && (NSUInteger)indexPath.row < _otherUnits.count) {
                return _otherUnits[indexPath.row];
            }
            return nil;
        }
        return nil;
    }
    if (indexPath.section == 0 && indexPath.row >= 0 && (NSUInteger)indexPath.row < _otherUnits.count) {
        return _otherUnits[indexPath.row];
    }
    return nil;
}

- (void)_updateFooterConstraints {
    if ([CCUnitDataProvider sharedInstance].categoryID == (NSUInteger)[CCUnitDataProvider sharedInstance].currencyCategory.categoryID) {
        _currencyFooterView.hidden = NO;
        _tableViewBottomToFooterConstraint.active = YES;
        _tableViewBottomToViewConstraint.active = NO;

        CPCurrencyRateManager *rateManager = [CPCurrencyRateManager sharedManager];
        [_currencyFooterView updateSourceName:rateManager.activeSourceDisplayName lastUpdatedDate:rateManager.lastUpdatedDate];
    } else {
        _currencyFooterView.hidden = YES;
        _tableViewBottomToFooterConstraint.active = NO;
        _tableViewBottomToViewConstraint.active = YES;
    }
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (_favoriteUnits.count > 0) ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_favoriteUnits.count == 0) return nil;
    if (section == 0) {
        return [CPLocalize localizedStringForKey:@"FAVORITES" fallback:@"Favorites"];
    }
    return [CPLocalize localizedStringForKey:@"ALL_UNITS" fallback:@"All"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (_favoriteUnits.count > 0) {
        return (section == 0) ? _favoriteUnits.count : _otherUnits.count;
    }
    return _otherUnits.count;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return [self _unitForIndexPath:indexPath] != nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"UnitCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"UnitCell"];
        cell.tintColor = [UIColor systemOrangeColor];
    }

    CalculateUnit *unit = [self _unitForIndexPath:indexPath];
    if (!unit) return cell;

    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.textLabel.textColor = [UIColor labelColor];
    cell.detailTextLabel.textColor = [UIColor systemGray2Color];
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    cell.userInteractionEnabled = YES;

    cell.textLabel.text = unit.displayName;

    BOOL isInput = [self.stagedUnitType isEqualToString:@"editingInputUnit"];
    NSUInteger selectedID = isInput ? [CCUnitDataProvider sharedInstance].inputUnitID : [CCUnitDataProvider sharedInstance].resultUnitID;
    NSUInteger otherID = isInput ? [CCUnitDataProvider sharedInstance].resultUnitID : [CCUnitDataProvider sharedInstance].inputUnitID;

    UIColor *detailColor = [UIColor systemGray2Color];
    if (unit.unitID == (NSInteger)selectedID) {
        cell.accessoryType = UITableViewCellAccessoryCheckmark;
        cell.textLabel.textColor = [UIColor systemOrangeColor];
        detailColor = [UIColor systemOrangeColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (unit.unitID == (NSInteger)otherID) {
        cell.textLabel.textColor = [[UIColor labelColor] colorWithAlphaComponent:0.5];
        detailColor = [[UIColor systemGray2Color] colorWithAlphaComponent:0.5];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }

    BOOL isFavorite = (_favoriteUnits.count > 0 && indexPath.section == 0);
    if (isFavorite) {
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

    BOOL isInput = [self.stagedUnitType isEqualToString:@"editingInputUnit"];
    NSUInteger selectedID = isInput ? [CCUnitDataProvider sharedInstance].inputUnitID : [CCUnitDataProvider sharedInstance].resultUnitID;
    NSUInteger otherID = isInput ? [CCUnitDataProvider sharedInstance].resultUnitID : [CCUnitDataProvider sharedInstance].inputUnitID;

    if (unit.unitID == (NSInteger)selectedID || unit.unitID == (NSInteger)otherID) {
        return nil;
    }
    return indexPath;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    CalculateUnit *unit = [self _unitForIndexPath:indexPath];
    if (!unit) return nil;

    BOOL isFav = [[CCUnitDataProvider sharedInstance] isUnitFavorited:unit];
    NSString *title = isFav
        ? [CPLocalize localizedStringForKey:@"UNFAVORITE" fallback:@"Unfavorite"]
        : [CPLocalize localizedStringForKey:@"FAVORITE" fallback:@"Favorite"];

    __weak typeof(self) weakSelf = self;
    UIContextualAction *favAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                                            title:title
                                                                          handler:^(UIContextualAction *action, __kindof UIView *sourceView, void (^completionHandler)(BOOL)) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            completionHandler(NO);
            return;
        }
        [[CCUnitDataProvider sharedInstance] toggleFavoriteUnit:unit];
        [strongSelf _reloadCategoryUnits];
        [strongSelf->_unitTableView reloadData];
        completionHandler(YES);
    }];
    favAction.backgroundColor = isFav ? [UIColor systemGrayColor] : [UIColor systemOrangeColor];
    favAction.image = [UIImage systemImageNamed:(isFav ? @"star.slash.fill" : @"star.fill")];

    UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[favAction]];
    config.performsFirstActionWithFullSwipe = YES;
    return config;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    CCUnitDataProvider *provider = [CCUnitDataProvider sharedInstance];
    CalculateUnit *unit = [self _unitForIndexPath:indexPath];
    if (!unit) return;

    BOOL isInput = [self.stagedUnitType isEqualToString:@"editingInputUnit"];
    if (isInput) {
        [provider setInputUnitID:unit.unitID];
    } else {
        [provider setResultUnitID:unit.unitID];
    }

    [_unitTableView reloadData];
    [self updateConversionUI];
    [self _close];
}

- (void)updateConversionUI {
    CalculatorController *calculatorController = [[CCUnitDataProvider sharedInstance] calculatorController];
    DisplayView *displayView = (DisplayView *)([calculatorController getSwiftIvar:@"displayController"].view);
    [displayView.unitConversionDisplayView updateButtonTitles];
    [calculatorController updateConvertedValue];
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 55;
}

#pragma mark - UISearchResultsUpdating

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    _resultsViewController.searchText = searchController.searchBar.text;
}

@end

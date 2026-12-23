#import <AudioToolbox/AudioToolbox.h>
#import <objc/runtime.h>
#import <substrate.h>

#import "CalculatorPlus.h"
#import "CalculatorHistoryViewController.h"
#import "CalculatorHistoryRecordManager.h"
#import "CalculatorHistoryRecord.h"
#import "CalculatorHistoryRecordCell.h"
#import "CalculatorHistoryExpressionFormatter.h"
#import "CPLocalize.h"
#import "Utils.h"
#import "UIFont+Rounded.h"

#define WEAK_BOOM 1519

@implementation CalculatorHistoryViewController {
    UIView *_emptyStateView;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.view.backgroundColor = [UIColor systemBackgroundColor];

    self.navigationItem.title = [CPLocalize localizedStringForKey:@"HISTORY"];
    self.navigationController.navigationBar.tintColor = [UIColor systemOrangeColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:[CPLocalize localizedStringForKey:@"DONE"]
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(_dismiss)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:[CPLocalize localizedStringForKey:@"CLEAR"]
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(clearHistory)];

    [self _setupSubviews];
    [_tableView registerClass:[CalculatorHistoryRecordCell class] forCellReuseIdentifier:@"HistoryCell"];
}

- (void)_setupSubviews {
    _tableView = [[UITableView alloc] init];
    _tableView.translatesAutoresizingMaskIntoConstraints = NO;
    _tableView.delegate = self;
    _tableView.dataSource = self;
    _tableView.backgroundColor = [UIColor systemBackgroundColor];
    _tableView.tableFooterView = [UIView new];
    [self.view addSubview:_tableView];

    [NSLayoutConstraint activateConstraints:@[
        [_tableView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    _data = [[CalculatorHistoryRecordManager sharedManager] historyRecords];
    if (_data.count == 0) {
        [self _addNoHistoryLabel];
    }
}

- (void)_dismiss {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)clearHistory {
    if (_data.count == 0) return;
    AudioServicesPlaySystemSound(WEAK_BOOM);

    [[CalculatorHistoryRecordManager sharedManager] clearHistory];
    _data = @[];
    [_tableView reloadData];
    [self _addNoHistoryLabel];
}

- (void)setDisplayValue:(NSString *)value {
    if (value.length == 0) return;

    NSNumberFormatter *numberFormatter = [[NSNumberFormatter alloc] init];
    numberFormatter.usesGroupingSeparator = NO;
    numberFormatter.maximumFractionDigits = 15;
    numberFormatter.numberStyle = NSNumberFormatterDecimalStyle;

    NSDictionary *options = @{
        CalculateKeyNumberFormatter: numberFormatter,
    };

    Class calculateCls = objc_getClass("Calculate");
    NSString *formattedResult = value;
    if (calculateCls) {
        CalculateResult *result = [calculateCls evaluate:value options:options];
        result.locales = @[[NSLocale localeWithLocaleIdentifier:@"en_US"]];
        if (result.formattedResult.length > 0) {
            formattedResult = result.formattedResult;
        }
    }

    Class displayValueCls = objc_getClass("Calculator.DisplayValue");
    if (!displayValueCls) return;

    DisplayValue *displayValue = [[displayValueCls alloc] initWithValue:formattedResult userEntered:YES];
    if (!displayValue) return;

    id appDelegate = [UIApplication sharedApplication].delegate;
    CalculatorController *controller = (CalculatorController *)[appDelegate getSwiftIvar:@"controller"];
    if (!controller) return;

    CalculatorModel *model = (CalculatorModel *)[controller getSwiftIvar:@"model"];
    if (!model) return;

    [controller calculatorModel:model didUpdateDisplayValue:displayValue shouldFlashDisplay:NO];
    Ivar displayValueIvar = class_getInstanceVariable([model class], "displayValue");
    if (displayValueIvar) {
        MSHookIvar<DisplayValue *>(model, "displayValue") = displayValue;
    }
}

- (void)_splitExpression:(NSString *)equation intoExpression:(NSString **)outExpr result:(NSString **)outResult {
    NSRange eqRange = [equation rangeOfString:@"=" options:NSBackwardsSearch];
    if (eqRange.location == NSNotFound) {
        if (outExpr) *outExpr = equation ?: @"";
        if (outResult) *outResult = equation ?: @"";
        return;
    }

    NSString *lhs = [[equation substringToIndex:eqRange.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSString *rhs = [[equation substringFromIndex:NSMaxRange(eqRange)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (outExpr) *outExpr = lhs ?: @"";
    if (outResult) *outResult = rhs ?: @"";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _data.count;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return indexPath.row >= 0 && (NSUInteger)indexPath.row < _data.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 60;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= _data.count) return;

    AudioServicesPlaySystemSound(WEAK_BOOM);

    CalculatorHistoryRecord *record = _data[indexPath.row];
    if (!record) return;

    NSString *result = nil;
    [self _splitExpression:record.expression intoExpression:nil result:&result];
    [self setDisplayValue:result];

    [tableView setEditing:NO animated:YES];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    CalculatorHistoryRecordCell *cell = [tableView dequeueReusableCellWithIdentifier:@"HistoryCell"];
    if (!cell) {
        cell = [[CalculatorHistoryRecordCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"HistoryCell"];
    }

    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= _data.count) return cell;

    CalculatorHistoryRecord *record = _data[indexPath.row];
    NSArray *dateComponents = [[CalculatorHistoryExpressionFormatter sharedFormatter] relativeDateComponentsFromDate:record.date];
    cell.textLabel.text = dateComponents.firstObject;
    cell.detailTextLabel.text = dateComponents.lastObject;

    cell.resultLabel.attributedText = [[CalculatorHistoryExpressionFormatter sharedFormatter] formatEquation:record.expression];
    cell.resultLabel.textAlignment = NSTextAlignmentRight;

    return cell;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= _data.count) return nil;

    __weak typeof(self) weakSelf = self;
    UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                               title:[CPLocalize localizedStringForKey:@"DELETE"]
                                                                             handler:^(UIContextualAction *action, __kindof UIView *sourceView, void (^completionHandler)(BOOL)) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || indexPath.row < 0 || (NSUInteger)indexPath.row >= strongSelf->_data.count) {
            completionHandler(NO);
            return;
        }
        [[CalculatorHistoryRecordManager sharedManager] removeRecordAtIndex:indexPath.row];
        strongSelf->_data = [[CalculatorHistoryRecordManager sharedManager] historyRecords];
        [strongSelf->_tableView reloadData];
        if (strongSelf->_data.count == 0) [strongSelf _addNoHistoryLabel];
        completionHandler(YES);
    }];
    deleteAction.image = [UIImage systemImageNamed:@"trash.fill"];

    UIContextualAction *copyAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                                             title:[CPLocalize localizedStringForKey:@"COPY_RESULT"]
                                                                           handler:^(UIContextualAction *action, __kindof UIView *sourceView, void (^completionHandler)(BOOL)) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || indexPath.row < 0 || (NSUInteger)indexPath.row >= strongSelf->_data.count) {
            completionHandler(NO);
            return;
        }
        AudioServicesPlaySystemSound(WEAK_BOOM);
        CalculatorHistoryRecord *record = strongSelf->_data[indexPath.row];
        NSString *result = nil;
        [strongSelf _splitExpression:record.expression intoExpression:nil result:&result];
        [UIPasteboard generalPasteboard].string = result ?: @"";
        completionHandler(YES);
    }];
    copyAction.image = [UIImage systemImageNamed:@"doc.on.doc.fill"];

    return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction, copyAction]];
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath point:(CGPoint)point {
    if (indexPath.row < 0 || (NSUInteger)indexPath.row >= _data.count) return nil;

    CalculatorHistoryRecord *record = _data[indexPath.row];
    NSString *expression = nil;
    NSString *result = nil;
    [self _splitExpression:record.expression intoExpression:&expression result:&result];

    UIImage *copyImage = [[[UIImage systemImageNamed:@"doc.on.doc"]
                           imageWithTintColor:[UIColor systemOrangeColor]]
                          imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];

    UIAction *copyExpressionAction = [UIAction actionWithTitle:[CPLocalize localizedStringForKey:@"COPY_EXPRESSION"]
                                                         image:copyImage
                                                    identifier:nil
                                                       handler:^(__kindof UIAction * _Nonnull action) {
        AudioServicesPlaySystemSound(WEAK_BOOM);
        [UIPasteboard generalPasteboard].string = expression ?: @"";
    }];
    if (@available(iOS 15.0, *)) {
        copyExpressionAction.subtitle = [NSString stringWithFormat:@"%@%@", CalcHistoryAttributedSubtitlePrefix, record.expression ?: @""];
    }

    UIAction *copyResultAction = [UIAction actionWithTitle:[CPLocalize localizedStringForKey:@"COPY_RESULT"]
                                                     image:copyImage
                                                identifier:nil
                                                   handler:^(__kindof UIAction * _Nonnull action) {
        AudioServicesPlaySystemSound(WEAK_BOOM);
        [UIPasteboard generalPasteboard].string = result ?: @"";
    }];
    if (@available(iOS 15.0, *)) {
        copyResultAction.subtitle = result;
    }

    __weak typeof(self) weakSelf = self;
    UIAction *deleteAction = [UIAction actionWithTitle:[CPLocalize localizedStringForKey:@"DELETE"]
                                                 image:[UIImage systemImageNamed:@"trash.fill"]
                                            identifier:nil
                                               handler:^(__kindof UIAction * _Nonnull action) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || indexPath.row < 0 || (NSUInteger)indexPath.row >= strongSelf->_data.count) return;
        [[CalculatorHistoryRecordManager sharedManager] removeRecordAtIndex:indexPath.row];
        strongSelf->_data = [[CalculatorHistoryRecordManager sharedManager] historyRecords];
        [strongSelf->_tableView reloadData];
        if (strongSelf->_data.count == 0) [strongSelf _addNoHistoryLabel];
    }];
    deleteAction.attributes = UIMenuElementAttributesDestructive;

    UIMenu *copySubgroup = [UIMenu menuWithTitle:@""
                                           image:nil
                                      identifier:nil
                                         options:UIMenuOptionsDisplayInline
                                        children:@[copyExpressionAction, copyResultAction]];

    UIMenu *deleteSubgroup = [UIMenu menuWithTitle:@""
                                             image:nil
                                        identifier:nil
                                           options:UIMenuOptionsDisplayInline
                                          children:@[deleteAction]];

    UIMenu *menu = [UIMenu menuWithTitle:@"" children:@[copySubgroup, deleteSubgroup]];
    return [UIContextMenuConfiguration configurationWithIdentifier:nil
                                                   previewProvider:nil
                                                    actionProvider:^UIMenu * _Nullable(NSArray<UIMenuElement *> * _Nonnull suggestedActions) {
        return menu;
    }];
}

- (BOOL)_canShowWhileLocked {
    return YES;
}

- (void)_addNoHistoryLabel {
    if (_emptyStateView) {
        [_emptyStateView removeFromSuperview];
        _emptyStateView = nil;
    }

    UIView *view = [[UIView alloc] init];
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [_tableView addSubview:view];
    _emptyStateView = view;

    [NSLayoutConstraint activateConstraints:@[
        [view.centerXAnchor constraintEqualToAnchor:_tableView.centerXAnchor],
        [view.centerYAnchor constraintEqualToAnchor:_tableView.centerYAnchor constant:-50],
        [view.widthAnchor constraintEqualToConstant:220],
        [view.heightAnchor constraintEqualToConstant:200]
    ]];

    UIImageView *clockView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"clock"]];
    clockView.tintColor = [UIColor systemGray2Color];
    clockView.translatesAutoresizingMaskIntoConstraints = NO;
    [view addSubview:clockView];
    [NSLayoutConstraint activateConstraints:@[
        [clockView.centerXAnchor constraintEqualToAnchor:view.centerXAnchor],
        [clockView.centerYAnchor constraintEqualToAnchor:view.centerYAnchor constant:-15],
        [clockView.widthAnchor constraintEqualToConstant:50],
        [clockView.heightAnchor constraintEqualToConstant:50]
    ]];

    UILabel *label = [[UILabel alloc] init];
    label.text = [CPLocalize localizedStringForKey:@"NO_HISTORY"];
    label.font = [UIFont roundedFontOfSize:22 weight:UIFontWeightRegular];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = [UIColor systemGray2Color];
    label.numberOfLines = 0;
    [view addSubview:label];

    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:view.centerXAnchor],
        [label.leadingAnchor constraintEqualToAnchor:view.leadingAnchor],
        [label.trailingAnchor constraintEqualToAnchor:view.trailingAnchor],
        [label.topAnchor constraintEqualToAnchor:clockView.bottomAnchor constant:10]
    ]];
}

@end

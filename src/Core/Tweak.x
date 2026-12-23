#import <dlfcn.h>
#import <notify.h>
#import <objc/runtime.h>
#import <substrate.h>

#import "CalculatorPlus.h"
#import "CPPaths.h"
#import "CPSettings.h"
#import "CPLocalize.h"
#import "CalculatorHistoryRecord.h"
#import "CalculatorHistoryRecordManager.h"
#import "CalculatorHistoryExpressionFormatter.h"
#import "CalculatorHistoryViewController.h"
#import "Utils.h"
#import "CCUnitDataProvider.h"
#import "CCConversionDisplayView.h"
#import "CPCurrencyRateManager.h"

NSString *CalculateKeyNumberFormatter = @"CalculateKeyNumberFormatter";
NSInteger specialBehavior = SpecialBehavior_none;
BOOL bypassDefault = NO;

static __weak DisplayView *sCurrentDisplayView = nil;
static BOOL sDidNotifySettingsReload = NO;

static void cp_handleSettingsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        CPCurrencySource oldSource = [CPSettings sharedSettings].currencySource;
        NSString *oldCustomURL = [CPSettings sharedSettings].currencyCustomURL;

        [[CPSettings sharedSettings] reload];
        [CPLocalize reload];

        DisplayView *displayView = sCurrentDisplayView;
        if (displayView) {
            [displayView cp_refreshNavigationItems];
            if (displayView.unitConversionDisplayView) {
                [displayView.unitConversionDisplayView updateButtonTitles];
            }
        }

        if ([CPSettings sharedSettings].autoClearEnabled) {
            [[CalculatorHistoryRecordManager sharedManager] pruneExpiredRecordsIfNeeded];
        }

        CPCurrencySource newSource = [CPSettings sharedSettings].currencySource;
        NSString *newCustomURL = [CPSettings sharedSettings].currencyCustomURL;
        if (newSource != oldSource || ![newCustomURL isEqualToString:oldCustomURL]) {
            [[CPCurrencyRateManager sharedManager] forceRefreshWithCompletion:^(BOOL success) {
                if (success && displayView && displayView.isUnitConversionMode) {
                    UIResponder *responder = displayView;
                    while (responder) {
                        if ([responder isKindOfClass:objc_getClass("Calculator.CalculatorController")]) {
                            [(CalculatorController *)responder updateConvertedValue];
                            break;
                        }
                        responder = responder.nextResponder;
                    }
                }
            }];
        }
    });
}

static void cp_handleRefreshCurrency(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    [[CPSettings sharedSettings] reload];
    [[CPCurrencyRateManager sharedManager] forceRefreshWithCompletion:^(BOOL success) {
        if (!success) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            DisplayView *displayView = sCurrentDisplayView;
            if (displayView && displayView.isUnitConversionMode) {
                UIResponder *responder = displayView;
                while (responder) {
                    if ([responder isKindOfClass:objc_getClass("Calculator.CalculatorController")]) {
                        [(CalculatorController *)responder updateConvertedValue];
                        break;
                    }
                    responder = responder.nextResponder;
                }
            }
        });
    }];
}

static void cp_handleClearHistory(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[CalculatorHistoryRecordManager sharedManager] clearHistory];
    });
}

static NSString *cp_formatNumbersInResult(NSString *result) {
    if (result.length == 0) return result;

    static NSRegularExpression *regex = nil;
    static dispatch_once_t regexOnce;
    dispatch_once(&regexOnce, ^{
        regex = [NSRegularExpression regularExpressionWithPattern:@"\\d+\\.?\\d*" options:0 error:nil];
    });
    if (!regex) return result;

    NSArray<NSTextCheckingResult *> *matches = [regex matchesInString:result options:0 range:NSMakeRange(0, result.length)];
    if (matches.count == 0) return result;

    NSNumberFormatter *enFormatter = [[NSNumberFormatter alloc] init];
    enFormatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US"];
    enFormatter.numberStyle = NSNumberFormatterDecimalStyle;

    NSNumberFormatter *localFormatter = [[NSNumberFormatter alloc] init];
    localFormatter.locale = [NSLocale currentLocale];

    NSMutableString *mutableResult = [result mutableCopy];
    for (NSInteger i = matches.count - 1; i >= 0; i--) {
        NSRange matchRange = matches[i].range;
        if (matchRange.location == NSNotFound || NSMaxRange(matchRange) > mutableResult.length) {
            continue;
        }

        NSString *strNumber = [result substringWithRange:matchRange];
        NSNumber *number = [enFormatter numberFromString:strNumber];
        if (!number) continue;

        double val = fabs([number doubleValue]);
        if (val > 100000.0) {
            localFormatter.numberStyle = NSNumberFormatterScientificStyle;
            localFormatter.maximumFractionDigits = 2;
        } else if (val > 0.0 && val < 1.0) {
            localFormatter.numberStyle = NSNumberFormatterDecimalStyle;
            localFormatter.maximumFractionDigits = 10;
        } else {
            localFormatter.numberStyle = NSNumberFormatterDecimalStyle;
            localFormatter.maximumFractionDigits = 6;
        }

        NSString *formatted = [localFormatter stringFromNumber:number];
        if (formatted) {
            [mutableResult replaceCharactersInRange:matchRange withString:formatted];
        }
    }

    return [mutableResult copy];
}

%hook DisplayView
%property (nonatomic, strong) UINavigationBar *cp_navigationBar;
%property (nonatomic, strong) UINavigationItem *cp_navigationItem;
%property (nonatomic, assign) BOOL isUnitConversionMode;
%property (nonatomic, strong) CCConversionDisplayView *unitConversionDisplayView;

- (void)didMoveToSuperview {
    %orig;

    DisplayView *displayView = (DisplayView *)self;
    if (!displayView.superview) return;

    sCurrentDisplayView = displayView;

    if (!displayView.cp_navigationBar) {
        UINavigationBar *navBar = [[UINavigationBar alloc] init];
        navBar.translatesAutoresizingMaskIntoConstraints = NO;
        UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
        [appearance configureWithTransparentBackground];
        navBar.standardAppearance = appearance;
        if (@available(iOS 15.0, *)) {
            navBar.scrollEdgeAppearance = appearance;
        }

        UINavigationItem *navItem = [[UINavigationItem alloc] init];
        [navBar setItems:@[navItem]];
        [displayView addSubview:navBar];

        [NSLayoutConstraint activateConstraints:@[
            [navBar.topAnchor constraintEqualToAnchor:displayView.topAnchor],
            [navBar.leadingAnchor constraintEqualToAnchor:displayView.leadingAnchor],
            [navBar.trailingAnchor constraintEqualToAnchor:displayView.trailingAnchor],
            [navBar.heightAnchor constraintEqualToConstant:50.0]
        ]];

        displayView.cp_navigationBar = navBar;
        displayView.cp_navigationItem = navItem;
    }

    // Do NOT initialize CCUnitDataProvider or hit the network synchronously here;
    // doing so blocks the main thread during launch and breaks the SpringBoard zoom animation.
    [displayView bringSubviewToFront:displayView.cp_navigationBar];
    [displayView cp_disableGestureTouchDelays];
    [displayView cp_refreshNavigationItems];

    if (!sDidNotifySettingsReload) {
        sDidNotifySettingsReload = YES;
        // Pre-warm all caches completely off the main thread shortly after launch
        // so the very first button tap is instantaneous with zero main-thread stalls.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            [[CalculatorHistoryRecordManager sharedManager] pruneExpiredRecordsIfNeeded];
            [[CalculatorHistoryExpressionFormatter sharedFormatter] relativeDateComponentsFromDate:[NSDate date]];
            [[CPCurrencyRateManager sharedManager] refreshIfNeededWithCompletion:nil];
            if ([CPSettings sharedSettings].converterEnabled) {
                [CCUnitDataProvider prewarmInBackground];
            }
        });
    }
}

- (void)layoutSubviews {
    %orig;
    DisplayView *displayView = (DisplayView *)self;
    if (displayView.cp_navigationBar) {
        [displayView bringSubviewToFront:displayView.cp_navigationBar];
    }
    [displayView cp_disableGestureTouchDelays];
}

%new
- (void)cp_disableGestureTouchDelays {
    DisplayView *displayView = (DisplayView *)self;
    for (UIGestureRecognizer *gr in displayView.gestureRecognizers) {
        if (gr.delaysTouchesBegan) gr.delaysTouchesBegan = NO;
        if (gr.delaysTouchesEnded) gr.delaysTouchesEnded = NO;
    }
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    DisplayView *displayView = (DisplayView *)self;
    if (displayView.cp_navigationBar) {
        CGPoint location = [gestureRecognizer locationInView:displayView.cp_navigationBar];
        if (CGRectContainsPoint(displayView.cp_navigationBar.bounds, location)) {
            return NO;
        }
    }
    return %orig;
}

%new
- (void)cp_refreshNavigationItems {
    DisplayView *displayView = (DisplayView *)self;
    if (!displayView.cp_navigationItem) return;

    BOOL isLandscape = NO;
    CGSize boundsSize = displayView.window ? displayView.window.bounds.size : displayView.bounds.size;
    if (boundsSize.width > boundsSize.height && boundsSize.height > 0) {
        isLandscape = YES;
    }

    CPSettings *settings = [CPSettings sharedSettings];

    if (settings.historyEnabled) {
        if (!displayView.cp_navigationItem.leftBarButtonItem) {
            [displayView.cp_navigationItem setLeftBarButtonItem:[displayView cp_leftBarButtonItem] animated:NO];
        }
    } else if (displayView.cp_navigationItem.leftBarButtonItem) {
        [displayView.cp_navigationItem setLeftBarButtonItem:nil animated:NO];
    }

    if (settings.converterEnabled && !isLandscape) {
        NSInteger desiredTag = displayView.isUnitConversionMode ? 2 : 1;
        UIBarButtonItem *currentRight = displayView.cp_navigationItem.rightBarButtonItem;
        if (!currentRight || currentRight.tag != desiredTag) {
            [displayView.cp_navigationItem setRightBarButtonItem:[displayView cp_rightBarButtonItem] animated:NO];
        }
        if (displayView.isUnitConversionMode && displayView.unitConversionDisplayView) {
            displayView.unitConversionDisplayView.hidden = NO;
        }
    } else {
        if (!settings.converterEnabled && displayView.isUnitConversionMode) {
            displayView.isUnitConversionMode = NO;
            [displayView.unitConversionDisplayView removeFromSuperview];
            displayView.unitConversionDisplayView = nil;
        } else if (isLandscape && displayView.unitConversionDisplayView) {
            displayView.unitConversionDisplayView.hidden = YES;
        }
        if (displayView.cp_navigationItem.rightBarButtonItem) {
            [displayView.cp_navigationItem setRightBarButtonItem:nil animated:NO];
        }
    }
}

%new
- (UIBarButtonItem *)cp_leftBarButtonItem {
    UIImage *historyImage = [UIImage calc_systemImageWithName:@"clock.arrow.circlepath"];
    UIBarButtonItem *item = [[UIBarButtonItem alloc] initWithImage:historyImage
                                                             style:UIBarButtonItemStylePlain
                                                            target:self
                                                            action:@selector(cp_historyButtonTapped)];
    item.tintColor = [UIColor systemOrangeColor];
    return item;
}

%new
- (UIBarButtonItem *)cp_rightBarButtonItem {
    DisplayView *displayView = (DisplayView *)self;
    if (displayView.isUnitConversionMode) {
        UIImage *cancelImage = [UIImage calc_systemImageNamed:@"xmark.circle.fill"];
        UIBarButtonItem *item = [[UIBarButtonItem alloc] initWithImage:cancelImage
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(cp_converterButtonTapped)];
        item.tintColor = [UIColor systemOrangeColor];
        item.tag = 2;
        return item;
    }

    if (displayView.unitConversionDisplayView) {
        displayView.unitConversionDisplayView.hidden = YES;
    }

    UIImage *conversionImage = [UIImage calc_systemImageNamed:@"arrow.up.arrow.down"];
    UIBarButtonItem *item = [[UIBarButtonItem alloc] initWithImage:conversionImage
                                                             style:UIBarButtonItemStylePlain
                                                            target:self
                                                            action:@selector(cp_converterButtonTapped)];
    item.tintColor = [UIColor systemOrangeColor];
    item.tag = 1;
    return item;
}

%new
- (void)cp_historyButtonTapped {
    if (![CPSettings sharedSettings].historyEnabled) return;

    DisplayView *displayView = (DisplayView *)self;
    CalculatorHistoryViewController *vc = [[CalculatorHistoryViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;

    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = nav.sheetPresentationController;
        sheet.detents = @[
            [UISheetPresentationControllerDetent mediumDetent],
            [UISheetPresentationControllerDetent largeDetent]
        ];
        sheet.selectedDetentIdentifier = UISheetPresentationControllerDetentIdentifierMedium;
        sheet.prefersGrabberVisible = YES;
        sheet.prefersScrollingExpandsWhenScrolledToEdge = YES;
        sheet.largestUndimmedDetentIdentifier = nil;
    }

    UIViewController *rootViewController = displayView.window.rootViewController;
    if (rootViewController && !rootViewController.presentedViewController) {
        [rootViewController presentViewController:nav animated:YES completion:nil];
    }
}

%new
- (void)cp_converterButtonTapped {
    if (![CPSettings sharedSettings].converterEnabled) return;

    DisplayView *displayView = (DisplayView *)self;
    displayView.isUnitConversionMode = !displayView.isUnitConversionMode;

    if (displayView.isUnitConversionMode) {
        // Lazy initialization of unit/currency provider only when entering converter mode
        CCUnitDataProvider *provider = [CCUnitDataProvider sharedInstance];
        if (!provider) {
            displayView.isUnitConversionMode = NO;
            return;
        }

        if (!displayView.unitConversionDisplayView) {
            CCConversionDisplayView *conversionView = [[CCConversionDisplayView alloc] init];
            conversionView.translatesAutoresizingMaskIntoConstraints = NO;
            [displayView addSubview:conversionView];
            [NSLayoutConstraint activateConstraints:@[
                [conversionView.leadingAnchor constraintEqualToAnchor:displayView.leadingAnchor],
                [conversionView.trailingAnchor constraintEqualToAnchor:displayView.trailingAnchor],
                [conversionView.topAnchor constraintEqualToAnchor:displayView.cp_navigationBar.bottomAnchor],
                [conversionView.bottomAnchor constraintEqualToAnchor:displayView.bottomAnchor]
            ]];
            displayView.unitConversionDisplayView = conversionView;
        } else {
            displayView.unitConversionDisplayView.hidden = NO;
            [displayView.unitConversionDisplayView updateButtonTitles];
            CalculatorModel *model = provider.calculatorModel;
            DisplayValue *currentVal = model ? (DisplayValue *)[model getSwiftIvar:@"displayValue"] : nil;
            if (currentVal) {
                [displayView.unitConversionDisplayView didUpdateDisplayValue:currentVal];
            }
        }
        [displayView bringSubviewToFront:displayView.cp_navigationBar];

        // Refresh exchange rates asynchronously if stale
        [[CPCurrencyRateManager sharedManager] refreshIfNeededWithCompletion:^(BOOL success) {
            if (!success) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (displayView.isUnitConversionMode && displayView.unitConversionDisplayView) {
                    DisplayValue *activeVal = displayView.unitConversionDisplayView.activeUnitDisplayView.displayValue;
                    if (activeVal) {
                        [displayView.unitConversionDisplayView didUpdateDisplayValue:activeVal];
                    }
                }
            });
        }];
    }

    [displayView.cp_navigationItem setRightBarButtonItem:[displayView cp_rightBarButtonItem] animated:NO];
}

%end

%hook DisplayViewController

- (void)longPress:(UILongPressGestureRecognizer *)gestureRecognizer {
    DisplayViewController *vc = (DisplayViewController *)self;
    DisplayView *displayView = vc.view;
    if (!displayView.isUnitConversionMode || !displayView.unitConversionDisplayView || displayView.unitConversionDisplayView.hidden) {
        %orig;
        return;
    }

    if (gestureRecognizer.state == UIGestureRecognizerStateBegan) {
        [vc becomeFirstResponder];
        UIMenuController *menuController = [UIMenuController sharedMenuController];
        UILabel *displayLabel = displayView.unitConversionDisplayView.activeUnitDisplayView.displayLabel;
        if (displayLabel) {
            [menuController showMenuFromView:displayLabel rect:[displayLabel effectiveTextBounds]];
        }
    }
}

- (void)doubleTap:(UITapGestureRecognizer *)gestureRecognizer {
    DisplayViewController *vc = (DisplayViewController *)self;
    DisplayView *displayView = vc.view;
    if (!displayView.isUnitConversionMode || !displayView.unitConversionDisplayView || displayView.unitConversionDisplayView.hidden) {
        %orig;
        return;
    }

    if (gestureRecognizer.state == UIGestureRecognizerStateEnded) {
        [vc becomeFirstResponder];
        UIMenuController *menuController = [UIMenuController sharedMenuController];
        UILabel *displayLabel = displayView.unitConversionDisplayView.activeUnitDisplayView.displayLabel;
        if (displayLabel) {
            [menuController showMenuFromView:displayLabel rect:[displayLabel effectiveTextBounds]];
        }
    }
}

- (void)copy:(id)sender {
    DisplayViewController *vc = (DisplayViewController *)self;
    DisplayView *displayView = vc.view;
    if (!displayView.isUnitConversionMode || !displayView.unitConversionDisplayView || displayView.unitConversionDisplayView.hidden) {
        %orig;
        return;
    }

    NSString *text = displayView.unitConversionDisplayView.activeUnitDisplayView.displayLabel.text;
    if (text.length > 0) {
        [UIPasteboard generalPasteboard].string = text;
    }
}

%end

%hook CalculatorController

- (void)calculatorModel:(id)calculatorModel didUpdateDisplayValue:(DisplayValue *)displayValue shouldFlashDisplay:(BOOL)shouldFlashDisplay {
    %orig;

    DisplayViewController *displayVC = (DisplayViewController *)[self getSwiftIvar:@"displayController"];
    DisplayView *displayView = displayVC.view;
    if (!displayView || !displayView.isUnitConversionMode || !displayView.unitConversionDisplayView) return;
    [displayView.unitConversionDisplayView didUpdateDisplayValue:displayValue];
}

- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    %orig;

    DisplayViewController *displayVC = (DisplayViewController *)[self getSwiftIvar:@"displayController"];
    DisplayView *displayView = displayVC.view;
    if (!displayView) return;

    if (size.width > size.height) {
        displayView.unitConversionDisplayView.hidden = YES;
        [displayView.cp_navigationItem setRightBarButtonItem:nil animated:YES];
    } else {
        if ([CPSettings sharedSettings].converterEnabled) {
            [displayView.cp_navigationItem setRightBarButtonItem:[displayView cp_rightBarButtonItem] animated:YES];
            if (displayView.isUnitConversionMode) {
                displayView.unitConversionDisplayView.hidden = NO;
            }
        }
    }
}

%new
- (void)updateConvertedValue {
    DisplayViewController *displayVC = (DisplayViewController *)[self getSwiftIvar:@"displayController"];
    DisplayView *displayView = displayVC.view;
    if (!displayView || !displayView.unitConversionDisplayView) return;

    DisplayValue *displayValue = displayView.unitConversionDisplayView.activeUnitDisplayView.displayValue;
    if (!displayValue) return;

    CalculatorModel *model = [CCUnitDataProvider sharedInstance].calculatorModel;
    if (!model) return;

    [self calculatorModel:model didUpdateDisplayValue:displayValue shouldFlashDisplay:NO];
}

%end

%hook CalculatorModel

- (void)buttonPressed:(CalculatorButtonID)buttonID {
    switch (buttonID) {
        case CalculatorButton_percent:
            specialBehavior = SpecialBehavior_percent;
            break;
        case CalculatorButton_reciprocal:
            specialBehavior = SpecialBehavior_reciprocal;
            break;
        case CalculatorButton_squareRoot:
        case CalculatorButton_cubeRoot:
            specialBehavior = SpecialBehavior_radical;
            break;
        case CalculatorButton_root:
            specialBehavior = SpecialBehavior_radical;
            bypassDefault = YES;
            break;
        case CalculatorButton_logarithmBase10:
        case CalculatorButton_logarithm:
            specialBehavior = SpecialBehavior_logarithm;
            bypassDefault = YES;
            break;
        case CalculatorButton_logarithmBase2:
            specialBehavior = SpecialBehavior_logarithm;
            break;
        case CalculatorButton_timesPowerOfTen:
            specialBehavior = SpecialBehavior_scientificNotation;
            bypassDefault = YES;
            break;
        default:
            if (!bypassDefault) specialBehavior = SpecialBehavior_none;
            break;
    }

    %orig;
}

%end

%hook _UIContextMenuCellContentView

- (void)setSubtitle:(NSString *)subtitle {
    if (!subtitle || ![subtitle hasPrefix:CalcHistoryAttributedSubtitlePrefix]) {
        %orig;
        return;
    }

    NSString *rawSubtitle = [subtitle substringFromIndex:CalcHistoryAttributedSubtitlePrefix.length];
    if ([rawSubtitle hasSuffix:@" ="]) {
        rawSubtitle = [rawSubtitle substringToIndex:rawSubtitle.length - 2];
    }

    %orig(rawSubtitle);

    UILabel *subtitleLabel = [(_UIContextMenuCellContentView *)self subtitleLabel];
    if (!subtitleLabel) return;

    UIFont *font = [subtitleLabel font] ?: [UIFont systemFontOfSize:12.0];
    UIColor *color = [subtitleLabel textColor] ?: [UIColor secondaryLabelColor];

    NSAttributedString *attributedSubtitle = [[CalculatorHistoryExpressionFormatter sharedFormatter] formatEquation:rawSubtitle
                                                                                                               font:font
                                                                                                              color:color
                                                                                                     expressionOnly:YES];
    if ([attributedSubtitle length] > 0) {
        subtitleLabel.attributedText = attributedSubtitle;
    }
}

%end

static int (*orig_CalculatePerformExpression)(char *expr, int significantDigits, int flags, char *answer);

static int hooked_CalculatePerformExpression(char *expr, int significantDigits, int flags, char *answer) {
    bypassDefault = NO;
    int ret = orig_CalculatePerformExpression(expr, significantDigits, flags, answer);

    if (![CPSettings sharedSettings].historyEnabled) {
        return ret;
    }
    if (!expr || !answer) {
        return ret;
    }

    NSString *expression = [NSString stringWithUTF8String:expr];
    NSString *answerString = [NSString stringWithUTF8String:answer];
    if (expression.length == 0 || answerString.length == 0 || [expression containsString:@".)"]) {
        return ret;
    }

    NSString *formatted = [[CalculatorHistoryExpressionFormatter sharedFormatter] parseExpression:expression];
    if (formatted.length == 0) {
        return ret;
    }

    NSString *result = [NSString stringWithFormat:@"%@ = %@", formatted, answerString];
    result = cp_formatNumbersInResult(result);

    NSArray<NSString *> *parts = [result componentsSeparatedByString:@" = "];
    NSString *lhs = parts.firstObject ?: @"";
    if ([lhs containsString:@"E"] && [lhs containsString:@">>"]) {
        NSRange range = rangeOfNthOccurrence(result, @">>", 1);
        if (range.location != NSNotFound) {
            NSString *first = [result substringToIndex:range.location];
            if (first.length == 0) {
                range = rangeOfNthOccurrence(result, @">>", 2);
                if (range.location != NSNotFound) {
                    first = [[result substringToIndex:range.location] stringByReplacingOccurrencesOfString:@">>" withString:@""];
                }
            }
            if (range.location != NSNotFound && NSMaxRange(range) <= result.length) {
                NSString *tail = [result substringFromIndex:NSMaxRange(range)];
                NSString *second = [[[tail componentsSeparatedByString:@" = "] firstObject] stringByReplacingOccurrencesOfString:@">>" withString:@""] ?: @"";
                NSString *third = parts.lastObject ?: @"";

                if ([result containsString:@"√"]) {
                    result = [NSString stringWithFormat:@">>%@>>%@ = %@", first, second, third];
                } else {
                    result = [NSString stringWithFormat:@"(%@)>>%@>> = %@", first, second, third];
                }
            }
        }
    }

    CalculatorHistoryRecord *record = [[CalculatorHistoryRecord alloc] initWithExpression:result];
    [[CalculatorHistoryRecordManager sharedManager] addRecord:record];

    return ret;
}

%ctor {
    CFNotificationCenterRef darwinCenter = CFNotificationCenterGetDarwinNotifyCenter();
    CFNotificationCenterAddObserver(darwinCenter, NULL, cp_handleSettingsChanged,
                                    (__bridge CFStringRef)CPSettingsChangedNotification,
                                    NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(darwinCenter, NULL, cp_handleRefreshCurrency,
                                    (__bridge CFStringRef)CPRefreshCurrencyNotification,
                                    NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    CFNotificationCenterAddObserver(darwinCenter, NULL, cp_handleClearHistory,
                                    (__bridge CFStringRef)CPClearHistoryNotification,
                                    NULL, CFNotificationSuspensionBehaviorDeliverImmediately);

    void *handle = dlopen("/System/Library/PrivateFrameworks/Calculate.framework/Calculate", RTLD_LAZY);
    if (handle) {
        void *sym = dlsym(handle, "CalculatePerformExpression");
        if (sym) {
            MSHookFunction(sym, (void *)hooked_CalculatePerformExpression, (void **)&orig_CalculatePerformExpression);
        }
    }

    Class displayViewCls = objc_getClass("Calculator.DisplayView");
    Class displayVCls = objc_getClass("Calculator.DisplayViewController");
    Class calcCtrlCls = objc_getClass("Calculator.CalculatorController");
    Class calcModelCls = objc_getClass("Calculator.CalculatorModel");

    if (displayViewCls && displayVCls && calcCtrlCls && calcModelCls) {
        %init(DisplayView = displayViewCls,
              DisplayViewController = displayVCls,
              CalculatorController = calcCtrlCls,
              CalculatorModel = calcModelCls);
    }
}

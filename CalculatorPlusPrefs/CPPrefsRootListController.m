#import "CPPrefsRootListController.h"
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>

@interface PSSpecifier (CPPrivate)
- (void)setValues:(NSArray *)values titles:(NSArray *)titles;
- (void)setKeyboardType:(UIKeyboardType)type autoCaps:(UITextAutocapitalizationType)autoCaps autoCorrection:(UITextAutocorrectionType)autoCorrection;
- (void)setButtonAction:(SEL)action;
@end

#if defined(THEOS_PACKAGE_SCHEME_ROOTHIDE)
#import <roothide.h>
#define CP_PREFS_PATH(nsPath) jbroot(nsPath)
#else
#import <rootless.h>
#define CP_PREFS_PATH(nsPath) ROOT_PATH_NS(nsPath)
#endif

static NSString *const CPPrefsPlistRelPath = @"/var/mobile/Library/Preferences/com.goddancing.calculatorplus.plist";
static NSString *const CPSettingsChangedNotify = @"com.goddancing.calculatorplus/settingsChanged";
static NSString *const CPRefreshCurrencyNotify = @"com.goddancing.calculatorplus/refreshCurrency";
static NSString *const CPClearHistoryNotify = @"com.goddancing.calculatorplus/clearHistory";

@implementation CPPrefsRootListController

- (NSString *)_prefsFilePath {
    return CP_PREFS_PATH(CPPrefsPlistRelPath);
}

- (NSMutableDictionary *)_loadPrefs {
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:[self _prefsFilePath]];
    return dict ? [dict mutableCopy] : [NSMutableDictionary dictionary];
}

- (void)_savePrefs:(NSDictionary *)prefs {
    NSString *path = [self _prefsFilePath];
    NSString *dir = [path stringByDeletingLastPathComponent];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    [prefs writeToFile:path atomically:YES];
}

- (void)_postNotification:(NSString *)name {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)name,
                                         NULL, NULL, YES);
}

- (NSString *)_resolvedLanguage {
    NSDictionary *prefs = [self _loadPrefs];
    NSString *lang = prefs[@"language"];
    if ([lang isKindOfClass:[NSString class]] && ([lang isEqualToString:@"zh-Hans"] || [lang isEqualToString:@"en"])) {
        return lang;
    }
    for (NSString *pref in [NSLocale preferredLanguages]) {
        if ([pref hasPrefix:@"zh"]) return @"zh-Hans";
        if ([pref hasPrefix:@"en"]) return @"en";
    }
    return @"en";
}

- (NSString *)_tr:(NSString *)zh en:(NSString *)en {
    return [[self _resolvedLanguage] isEqualToString:@"zh-Hans"] ? zh : en;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return [specifier propertyForKey:@"default"];
    NSDictionary *prefs = [self _loadPrefs];
    id val = prefs[key];
    return val ?: [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (!key) return;

    NSMutableDictionary *prefs = [self _loadPrefs];
    id finalValue = value;

    if ([key isEqualToString:@"retentionDays"]) {
        NSInteger days = [value integerValue];
        if (days < 1) days = 1;
        if (days > 3650) days = 3650;
        finalValue = [NSString stringWithFormat:@"%ld", (long)days];
    }

    if (finalValue) {
        prefs[key] = finalValue;
    } else {
        [prefs removeObjectForKey:key];
    }
    [self _savePrefs:prefs];
    [self _postNotification:CPSettingsChangedNotify];

    if ([key isEqualToString:@"language"] || [key isEqualToString:@"currencySource"]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self reloadSpecifiers];
        });
    }
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *list = [NSMutableArray array];

        // Section: Modules
        PSSpecifier *modulesGroup = [PSSpecifier groupSpecifierWithName:[self _tr:@"功能开关" en:@"Features"]];
        [list addObject:modulesGroup];

        PSSpecifier *historySwitch = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"启用历史记录" en:@"Enable History"]
                                                                    target:self
                                                                       set:@selector(setPreferenceValue:specifier:)
                                                                       get:@selector(readPreferenceValue:)
                                                                    detail:nil
                                                                      cell:PSSwitchCell
                                                                      edit:nil];
        [historySwitch setProperty:@"historyEnabled" forKey:@"key"];
        [historySwitch setProperty:@YES forKey:@"default"];
        [list addObject:historySwitch];

        PSSpecifier *converterSwitch = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"启用单位与汇率换算" en:@"Enable Unit & Currency Converter"]
                                                                      target:self
                                                                         set:@selector(setPreferenceValue:specifier:)
                                                                         get:@selector(readPreferenceValue:)
                                                                      detail:nil
                                                                        cell:PSSwitchCell
                                                                        edit:nil];
        [converterSwitch setProperty:@"converterEnabled" forKey:@"key"];
        [converterSwitch setProperty:@YES forKey:@"default"];
        [list addObject:converterSwitch];

        // Section: History Auto-Clear
        PSSpecifier *historyGroup = [PSSpecifier groupSpecifierWithName:[self _tr:@"历史记录管理" en:@"History Management"]];
        [historyGroup setProperty:[self _tr:@"开启自动清除后，将在启动或新增记录时自动清理超过保留天数的记录。" en:@"When enabled, records older than the retention period are pruned automatically."]
                           forKey:@"footerText"];
        [list addObject:historyGroup];

        PSSpecifier *autoClearSwitch = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"自动清除过期记录" en:@"Auto-Clear Expired History"]
                                                                      target:self
                                                                         set:@selector(setPreferenceValue:specifier:)
                                                                         get:@selector(readPreferenceValue:)
                                                                      detail:nil
                                                                        cell:PSSwitchCell
                                                                        edit:nil];
        [autoClearSwitch setProperty:@"autoClearEnabled" forKey:@"key"];
        [autoClearSwitch setProperty:@NO forKey:@"default"];
        [list addObject:autoClearSwitch];

        PSSpecifier *daysField = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"保留天数" en:@"Retention Days"]
                                                                target:self
                                                                   set:@selector(setPreferenceValue:specifier:)
                                                                   get:@selector(readPreferenceValue:)
                                                                detail:nil
                                                                  cell:PSEditTextCell
                                                                  edit:nil];
        [daysField setProperty:@"retentionDays" forKey:@"key"];
        [daysField setProperty:@"30" forKey:@"default"];
        [daysField setProperty:@"30" forKey:@"placeholder"];
        [daysField setKeyboardType:UIKeyboardTypeNumberPad autoCaps:UITextAutocapitalizationTypeNone autoCorrection:UITextAutocorrectionTypeNo];
        [list addObject:daysField];

        PSSpecifier *clearNowButton = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"立即清空历史记录" en:@"Clear History Now"]
                                                                     target:self
                                                                        set:nil
                                                                        get:nil
                                                                     detail:nil
                                                                       cell:PSButtonCell
                                                                       edit:nil];
        [clearNowButton setButtonAction:@selector(clearHistoryTapped)];
        [list addObject:clearNowButton];

        // Section: Exchange Rate Source
        PSSpecifier *currencyGroup = [PSSpecifier groupSpecifierWithName:[self _tr:@"汇率数据源" en:@"Exchange Rate Source"]];
        [currencyGroup setProperty:[self _tr:@"默认使用 exchangerate.fun（国内稳定、每小时刷新）。自定义 URL 需返回包含 rates 或 conversion_rates 字段的 JSON。" en:@"Defaults to exchangerate.fun (hourly updates). Custom URL must return JSON containing a rates or conversion_rates object."]
                            forKey:@"footerText"];
        [list addObject:currencyGroup];

        PSSpecifier *sourcePicker = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"数据源" en:@"Data Source"]
                                                                   target:self
                                                                      set:@selector(setPreferenceValue:specifier:)
                                                                      get:@selector(readPreferenceValue:)
                                                                   detail:NSClassFromString(@"PSListItemsController")
                                                                     cell:PSLinkListCell
                                                                     edit:nil];
        [sourcePicker setProperty:@"currencySource" forKey:@"key"];
        [sourcePicker setProperty:@"exchangerate_fun" forKey:@"default"];
        [sourcePicker setValues:@[@"exchangerate_fun", @"open_er_api", @"frankfurter", @"apple_native", @"custom"]
                         titles:@[
                             [self _tr:@"exchangerate.fun（每小时）" en:@"exchangerate.fun (Hourly)"],
                             [self _tr:@"open.er-api.com（每日）" en:@"open.er-api.com (Daily)"],
                             [self _tr:@"Frankfurter / 欧洲央行" en:@"Frankfurter (ECB)"],
                             [self _tr:@"Apple 原生 CurrencyCache" en:@"Apple Native CurrencyCache"],
                             [self _tr:@"自定义 API URL" en:@"Custom API URL"]
                         ]];
        [list addObject:sourcePicker];

        NSDictionary *prefs = [self _loadPrefs];
        NSString *currentSource = prefs[@"currencySource"] ?: @"exchangerate_fun";
        if ([currentSource isEqualToString:@"custom"]) {
            PSSpecifier *customURLField = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"自定义 URL" en:@"Custom URL"]
                                                                         target:self
                                                                            set:@selector(setPreferenceValue:specifier:)
                                                                            get:@selector(readPreferenceValue:)
                                                                         detail:nil
                                                                           cell:PSEditTextCell
                                                                           edit:nil];
            [customURLField setProperty:@"currencyCustomURL" forKey:@"key"];
            [customURLField setProperty:@"" forKey:@"default"];
            [customURLField setProperty:@"https://example.com/latest.json" forKey:@"placeholder"];
            [customURLField setKeyboardType:UIKeyboardTypeURL autoCaps:UITextAutocapitalizationTypeNone autoCorrection:UITextAutocorrectionTypeNo];
            [list addObject:customURLField];
        }

        PSSpecifier *refreshButton = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"立即刷新汇率" en:@"Refresh Exchange Rates Now"]
                                                                    target:self
                                                                       set:nil
                                                                       get:nil
                                                                    detail:nil
                                                                      cell:PSButtonCell
                                                                      edit:nil];
        [refreshButton setButtonAction:@selector(refreshCurrencyTapped)];
        [list addObject:refreshButton];

        // Section: Language (bottom)
        PSSpecifier *langGroup = [PSSpecifier groupSpecifierWithName:[self _tr:@"语言" en:@"Language"]];
        [langGroup setProperty:[self _tr:@"CalculatorPlus v1.0.6 — 由 GodDancing 整合维护" en:@"CalculatorPlus v1.0.6 — Maintained by GodDancing"]
                        forKey:@"footerText"];
        [list addObject:langGroup];

        PSSpecifier *langPicker = [PSSpecifier preferenceSpecifierNamed:[self _tr:@"界面语言" en:@"Display Language"]
                                                                 target:self
                                                                    set:@selector(setPreferenceValue:specifier:)
                                                                    get:@selector(readPreferenceValue:)
                                                                 detail:NSClassFromString(@"PSListItemsController")
                                                                   cell:PSLinkListCell
                                                                   edit:nil];
        [langPicker setProperty:@"language" forKey:@"key"];
        [langPicker setProperty:@"system" forKey:@"default"];
        [langPicker setValues:@[@"system", @"zh-Hans", @"en"]
                       titles:@[
                           [self _tr:@"跟随系统" en:@"Follow System"],
                           @"简体中文",
                           @"English"
                       ]];
        [list addObject:langPicker];

        _specifiers = list;
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"CalculatorPlus";
}

- (void)reloadSpecifiers {
    [super reloadSpecifiers];
}

- (void)refreshCurrencyTapped {
    [self _postNotification:CPRefreshCurrencyNotify];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"CalculatorPlus"
                                                                   message:[self _tr:@"已发送汇率刷新请求。" en:@"Exchange rate refresh requested."]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:[self _tr:@"好" en:@"OK"] style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)clearHistoryTapped {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[self _tr:@"确认清空历史记录？" en:@"Clear all history?"]
                                                                   message:[self _tr:@"此操作无法撤销。" en:@"This action cannot be undone."]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:[self _tr:@"取消" en:@"Cancel"] style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:[self _tr:@"清空" en:@"Clear"] style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [self _postNotification:CPClearHistoryNotify];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end

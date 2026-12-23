#import "CPSettings.h"
#import "CPPaths.h"

NSString *const CPSettingsChangedNotification = @"com.goddancing.calculatorplus/settingsChanged";
NSString *const CPRefreshCurrencyNotification = @"com.goddancing.calculatorplus/refreshCurrency";
NSString *const CPClearHistoryNotification = @"com.goddancing.calculatorplus/clearHistory";
NSString *const CPPreferencesDomain = @"com.goddancing.calculatorplus";

@implementation CPSettings {
    NSDictionary *_prefs;
}

+ (instancetype)sharedSettings {
    static CPSettings *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self reload];
    }
    return self;
}

- (void)reload {
    NSString *path = CPPreferencesPath();
    NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:path];
    if (!dict) {
        dict = [[NSUserDefaults standardUserDefaults] persistentDomainForName:CPPreferencesDomain];
    }
    _prefs = dict ?: @{};
}

- (BOOL)historyEnabled {
    id val = _prefs[@"historyEnabled"];
    return val ? [val boolValue] : YES;
}

- (BOOL)converterEnabled {
    id val = _prefs[@"converterEnabled"];
    return val ? [val boolValue] : YES;
}

- (BOOL)autoClearEnabled {
    id val = _prefs[@"autoClearEnabled"];
    return val ? [val boolValue] : NO;
}

- (NSInteger)retentionDays {
    id val = _prefs[@"retentionDays"];
    NSInteger days = val ? [val integerValue] : 30;
    if (days < 1) days = 1;
    if (days > 3650) days = 3650;
    return days;
}

- (NSString *)currencySourceKey {
    id val = _prefs[@"currencySource"];
    if ([val isKindOfClass:[NSString class]] && ((NSString *)val).length > 0) {
        return val;
    }
    return @"exchangerate_fun";
}

- (CPCurrencySource)currencySource {
    return [[self class] sourceFromKey:self.currencySourceKey];
}

- (NSString *)currencyCustomURL {
    id val = _prefs[@"currencyCustomURL"];
    if ([val isKindOfClass:[NSString class]]) {
        return [(NSString *)val stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    }
    return @"";
}

- (NSString *)languageCode {
    id val = _prefs[@"language"];
    if ([val isKindOfClass:[NSString class]]) {
        NSString *code = val;
        if ([code isEqualToString:@"zh-Hans"] || [code isEqualToString:@"en"] || [code isEqualToString:@"system"]) {
            return code;
        }
    }
    return @"system";
}

+ (CPCurrencySource)sourceFromKey:(NSString *)key {
    if ([key isEqualToString:@"open_er_api"]) return CPCurrencySourceOpenERAPI;
    if ([key isEqualToString:@"frankfurter"]) return CPCurrencySourceFrankfurter;
    if ([key isEqualToString:@"apple_native"]) return CPCurrencySourceAppleNative;
    if ([key isEqualToString:@"custom"]) return CPCurrencySourceCustom;
    return CPCurrencySourceExchangeRateFun;
}

+ (NSString *)keyFromSource:(CPCurrencySource)source {
    switch (source) {
        case CPCurrencySourceOpenERAPI: return @"open_er_api";
        case CPCurrencySourceFrankfurter: return @"frankfurter";
        case CPCurrencySourceAppleNative: return @"apple_native";
        case CPCurrencySourceCustom: return @"custom";
        case CPCurrencySourceExchangeRateFun:
        default:
            return @"exchangerate_fun";
    }
}

@end

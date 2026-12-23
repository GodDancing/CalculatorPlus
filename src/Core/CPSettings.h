#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const CPSettingsChangedNotification;
extern NSString *const CPRefreshCurrencyNotification;
extern NSString *const CPClearHistoryNotification;
extern NSString *const CPPreferencesDomain;

typedef NS_ENUM(NSInteger, CPCurrencySource) {
    CPCurrencySourceExchangeRateFun = 0,
    CPCurrencySourceOpenERAPI = 1,
    CPCurrencySourceFrankfurter = 2,
    CPCurrencySourceAppleNative = 3,
    CPCurrencySourceCustom = 4,
};

@interface CPSettings : NSObject

@property (nonatomic, readonly) BOOL historyEnabled;
@property (nonatomic, readonly) BOOL converterEnabled;
@property (nonatomic, readonly) BOOL autoClearEnabled;
@property (nonatomic, readonly) NSInteger retentionDays;
@property (nonatomic, readonly) CPCurrencySource currencySource;
@property (nonatomic, readonly, copy) NSString *currencySourceKey;
@property (nonatomic, readonly, copy) NSString *currencyCustomURL;
@property (nonatomic, readonly, copy) NSString *languageCode; // "system", "zh-Hans", "en"

+ (instancetype)sharedSettings;
- (void)reload;
+ (CPCurrencySource)sourceFromKey:(NSString *)key;
+ (NSString *)keyFromSource:(CPCurrencySource)source;

@end

NS_ASSUME_NONNULL_END

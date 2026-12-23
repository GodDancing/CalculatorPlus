#import <Foundation/Foundation.h>
#import "CPSettings.h"

NS_ASSUME_NONNULL_BEGIN

@interface CPCurrencyRateManager : NSObject

@property (nonatomic, readonly, nullable) NSDictionary<NSString *, NSNumber *> *rates;
@property (nonatomic, readonly, nullable) NSDate *lastUpdatedDate;
@property (nonatomic, readonly, copy) NSString *activeSourceDisplayName;

+ (instancetype)sharedManager;
- (void)refreshIfNeededWithCompletion:(void (^ _Nullable)(BOOL success))completion;
- (void)forceRefreshWithCompletion:(void (^ _Nullable)(BOOL success))completion;
+ (NSString *)displayNameForSource:(CPCurrencySource)source;

@end

NS_ASSUME_NONNULL_END

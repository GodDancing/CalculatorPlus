#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface CPLocalize : NSObject

+ (nullable NSBundle *)mainBundle;
+ (NSString *)resolvedLanguageCode;
+ (NSLocale *)resolvedLocale;
+ (NSUInteger)generation;
+ (void)reload;
+ (NSString *)localizedStringForKey:(NSString *)key;
+ (NSString *)localizedStringForKey:(NSString *)key fallback:(NSString *)fallback;
+ (NSString *)localizedUnitStringForKey:(NSString *)key fallback:(NSString *)fallback;
+ (NSString *)localizedCategoryNameForKey:(NSString *)key;

@end

NS_ASSUME_NONNULL_END

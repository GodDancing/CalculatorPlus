#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "CPPaths.h"

@implementation NSBundle (CalculatorUnit)

+ (NSBundle *)calculator_mainBundle {
    static NSBundle *mainBundle = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cls = objc_getClass("Calculator.CalculatorController");
        if (cls) {
            mainBundle = [NSBundle bundleForClass:cls];
        } else {
            mainBundle = [NSBundle mainBundle];
        }
    });
    return mainBundle;
}

- (NSString *)calc_localizedStringForKey:(NSString *)key
                                   value:(NSString *)value
                                   table:(NSString *)tableName {
    static NSBundle *fallbackBundle = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fallbackBundle = [NSBundle bundleWithPath:CPBundlePath()];
    });

    NSString *localizedString = [self localizedStringForKey:key value:@"." table:tableName];
    if ([localizedString length] == 1 && [localizedString isEqualToString:@"."]) {
        return [fallbackBundle localizedStringForKey:key value:value table:tableName] ?: value ?: key;
    }

    return localizedString ?: value ?: key;
}

@end

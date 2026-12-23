#import "CCUnitDataProvider.h"
#import "CPCurrencyRateManager.h"
#import "CalculatorPlus.h"
#import <objc/runtime.h>

@implementation CCUnitDataProvider

+ (instancetype)sharedInstance {
    static CCUnitDataProvider *sharedInstance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedInstance = [[self alloc] init];
    });
    return sharedInstance;
}

+ (void)prewarmInBackground {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        [self sharedInstance];
    });
}

- (CalculatorController *)calculatorController {
    if (!_calculatorController) {
        id delegate = [UIApplication sharedApplication].delegate;
        _calculatorController = [delegate getSwiftIvar:@"controller"];
    }
    return _calculatorController;
}

- (CalculatorModel *)calculatorModel {
    if (!_calculatorModel) {
        CalculatorController *controller = self.calculatorController;
        _calculatorModel = (CalculatorModel *)[controller getSwiftIvar:@"model"];
    }
    return _calculatorModel;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        self.calculateFrameworkBundle = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/Calculate.framework"];
        if (!self.calculateFrameworkBundle) {
            return nil;
        }
        [self.calculateFrameworkBundle load];

        NSString *path = [_calculateFrameworkBundle pathForResource:@"ConverterUnits" ofType:@"plist"];
        if (!path) {
            return nil;
        }
        NSDictionary *unitsDictionary = [NSDictionary dictionaryWithContentsOfFile:path];
        self.unitCollection = [[CalculateUnitCollection alloc] init];
        [self.unitCollection loadCategoriesFromDictionary:unitsDictionary];

        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        if (![defaults objectForKey:@"Converter.InputUnitID"]) {
            CalculateUnit *defaultInputUnit = [self.unitCollection unitForName:@"USD"];
            if (defaultInputUnit) {
                [defaults setInteger:defaultInputUnit.unitID forKey:@"Converter.InputUnitID"];
            }
        }
        if (![defaults objectForKey:@"Converter.ResultUnitID"]) {
            CalculateUnit *defaultResultUnit = [self.unitCollection unitForName:@"CNY"] ?: [self.unitCollection unitForName:@"EUR"];
            if (defaultResultUnit) {
                [defaults setInteger:defaultResultUnit.unitID forKey:@"Converter.ResultUnitID"];
            }
        }
        if (![defaults objectForKey:@"Converter.CategoryID"]) {
            CalculateUnitCategory *defaultCategory = [self.unitCollection categoryForName:@"Currency"];
            if (defaultCategory) {
                [defaults setInteger:defaultCategory.categoryID forKey:@"Converter.CategoryID"];
            }
        }

        _converter = [[Converter alloc] init];
        Class formatterCls = objc_getClass("Calculator.CalculatorNumberFormatter");
        if (formatterCls) {
            self.numberFormatter = [[formatterCls alloc] initWithMaximumDigitCount:15];
        }

        _recentUnits = [NSMutableArray array];
        NSArray *recentUnitIDs = [defaults arrayForKey:@"Converter.RecentUnits"];
        if ([recentUnitIDs isKindOfClass:[NSArray class]]) {
            for (NSNumber *unitID in recentUnitIDs) {
                if (![unitID isKindOfClass:[NSNumber class]]) continue;
                CalculateUnit *unit = [self unitForID:unitID.integerValue];
                if (unit) [_recentUnits addObject:unit];
            }
        }
    }
    return self;
}

- (DisplayValue *)convertDisplayValue:(DisplayValue *)value direction:(CCUnitConversionDirection)direction {
    if (!value) return nil;

    CalculateUnit *inputUnit, *resultUnit;
    if (direction == CCUnitConversionDirectionInputToResult) {
        inputUnit = [self unitForID:[self inputUnitID]];
        resultUnit = [self unitForID:[self resultUnitID]];
    } else {
        inputUnit = [self unitForID:[self resultUnitID]];
        resultUnit = [self unitForID:[self inputUnitID]];
    }

    if (!inputUnit || !resultUnit) return nil;

    NSString *rawVal = [value valueString];
    if (!rawVal) return nil;

    NSNumber *inputValue = [self.numberFormatter numberFromString:rawVal];
    if (!inputValue) return nil;

    Class displayValueCls = objc_getClass("Calculator.DisplayValue");
    if (!displayValueCls) return nil;

    if (!inputUnit.category.isCurrency) {
        [_converter setConversionType:inputUnit.name];
        [_converter setInputValue:inputValue];
        [_converter setInputUnit:inputUnit.name];
        [_converter setOutputUnit:resultUnit.name];

        NSNumber *convertedValue = [_converter _operateConversionForOutputUnit:resultUnit.name];
        if (!convertedValue) return nil;

        NSString *formattedValue = [self.numberFormatter stringFromNumber:convertedValue];
        if (!formattedValue) return nil;
        return [[displayValueCls alloc] initWithValue:formattedValue userEntered:NO];
    }

    NSDictionary<NSString *, NSNumber *> *currencyData = [CPCurrencyRateManager sharedManager].rates;
    if (!currencyData || currencyData.count == 0) {
        return nil;
    }

    NSNumber *inputRate = currencyData[[inputUnit.name uppercaseString]];
    NSNumber *resultRate = currencyData[[resultUnit.name uppercaseString]];
    if (!inputRate || !resultRate) {
        return nil;
    }

    NSDecimalNumber *inputAmount = [NSDecimalNumber decimalNumberWithDecimal:[inputValue decimalValue]];
    if ([inputAmount isEqualToNumber:[NSDecimalNumber notANumber]]) {
        return nil;
    }

    NSDecimalNumber *inputRateDecimal = [NSDecimalNumber decimalNumberWithDecimal:[inputRate decimalValue]];
    NSDecimalNumber *resultRateDecimal = [NSDecimalNumber decimalNumberWithDecimal:[resultRate decimalValue]];
    if ([inputRateDecimal isEqualToNumber:[NSDecimalNumber zero]] || [inputRateDecimal isEqualToNumber:[NSDecimalNumber notANumber]]) {
        return nil;
    }

    NSDecimalNumber *rateRatio = [resultRateDecimal decimalNumberByDividingBy:inputRateDecimal];
    NSDecimalNumber *converted = [inputAmount decimalNumberByMultiplyingBy:rateRatio];

    double absVal = fabs([converted doubleValue]);
    short scale = 2;
    if (absVal > 0.0 && absVal < 0.01) {
        scale = 6;
    } else if (absVal > 0.0 && absVal < 1.0) {
        scale = 4;
    }

    NSDecimalNumberHandler *roundingBehavior = [NSDecimalNumberHandler decimalNumberHandlerWithRoundingMode:NSRoundPlain
                                                                                                        scale:scale
                                                                                             raiseOnExactness:NO
                                                                                              raiseOnOverflow:NO
                                                                                             raiseOnUnderflow:NO
                                                                                          raiseOnDivideByZero:NO];
    NSDecimalNumber *roundedConverted = [converted decimalNumberByRoundingAccordingToBehavior:roundingBehavior];
    NSString *formattedValue = [self.numberFormatter stringFromNumber:roundedConverted];
    if (!formattedValue) return nil;
    return [[displayValueCls alloc] initWithValue:formattedValue userEntered:NO];
}

- (void)setInputUnitID:(NSUInteger)inputUnitID {
    [self addRecentUnitID:inputUnitID];
    [[NSUserDefaults standardUserDefaults] setInteger:inputUnitID forKey:@"Converter.InputUnitID"];
    [self _syncUnitsForChangedUnitID:inputUnitID isInput:YES];
}

- (void)setResultUnitID:(NSUInteger)resultUnitID {
    [self addRecentUnitID:resultUnitID];
    [[NSUserDefaults standardUserDefaults] setInteger:resultUnitID forKey:@"Converter.ResultUnitID"];
    [self _syncUnitsForChangedUnitID:resultUnitID isInput:NO];
}

- (void)setCategoryID:(NSUInteger)categoryID {
    [[NSUserDefaults standardUserDefaults] setInteger:categoryID forKey:@"Converter.CategoryID"];
}

- (NSUInteger)inputUnitID {
    return [[NSUserDefaults standardUserDefaults] integerForKey:@"Converter.InputUnitID"];
}

- (NSUInteger)resultUnitID {
    return [[NSUserDefaults standardUserDefaults] integerForKey:@"Converter.ResultUnitID"];
}

- (NSUInteger)categoryID {
    return [[NSUserDefaults standardUserDefaults] integerForKey:@"Converter.CategoryID"];
}

- (NSMutableArray<CalculateUnit *> *)recentUnits {
    if (_recentUnits) return _recentUnits;

    NSArray *recentUnitIDs = [[NSUserDefaults standardUserDefaults] arrayForKey:@"Converter.RecentUnits"];
    _recentUnits = [NSMutableArray array];
    if ([recentUnitIDs isKindOfClass:[NSArray class]]) {
        for (NSNumber *unitID in recentUnitIDs) {
            if (![unitID isKindOfClass:[NSNumber class]]) continue;
            CalculateUnit *unit = [self unitForID:unitID.integerValue];
            if (unit) [_recentUnits addObject:unit];
        }
    }
    return _recentUnits;
}

- (void)addRecentUnitID:(NSUInteger)unitID {
    CalculateUnit *unit = [self unitForID:unitID];
    if (!unit) return;
    [self addRecentUnit:unit];
}

- (void)addRecentUnit:(CalculateUnit *)unit {
    if (!unit) return;
    NSMutableArray *recentUnits = [self recentUnits];
    [recentUnits removeObject:unit];
    [recentUnits insertObject:unit atIndex:0];
    if (recentUnits.count > 20) {
        [recentUnits removeLastObject];
    }
    [[NSUserDefaults standardUserDefaults] setObject:[recentUnits valueForKey:@"unitID"] forKey:@"Converter.RecentUnits"];
}

- (void)clearRecentUnits {
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"Converter.RecentUnits"];
    _recentUnits = [NSMutableArray array];
}

- (void)removeRecentUnitAtIndex:(NSUInteger)index {
    if (index >= self.recentUnits.count) return;
    NSMutableArray *recentUnits = [self recentUnits];
    [recentUnits removeObjectAtIndex:index];
    [[NSUserDefaults standardUserDefaults] setObject:[recentUnits valueForKey:@"unitID"] forKey:@"Converter.RecentUnits"];
}

- (CalculateUnitCategory *)categoryForID:(NSInteger)categoryID {
    return [self.unitCollection categoryForID:categoryID];
}

- (CalculateUnit *)unitForID:(NSInteger)unitID {
    return [self.unitCollection unitForID:unitID];
}

- (CalculateUnitCategory *)currencyCategory {
    for (CalculateUnitCategory *category in self.unitCollection.categories) {
        if (category.isCurrency) return category;
    }
    return nil;
}

static NSString *const CPFavoriteUnitsByCategoryKey = @"Converter.FavoriteUnitsByCategory";

- (NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *)_mutableFavoritesMap {
    NSDictionary *stored = [[NSUserDefaults standardUserDefaults] dictionaryForKey:CPFavoriteUnitsByCategoryKey];
    NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *map = [NSMutableDictionary dictionary];
    if ([stored isKindOfClass:[NSDictionary class]]) {
        [stored enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
            if ([key isKindOfClass:[NSString class]] && [obj isKindOfClass:[NSArray class]]) {
                NSMutableArray<NSString *> *names = [NSMutableArray array];
                for (id item in (NSArray *)obj) {
                    if ([item isKindOfClass:[NSString class]]) {
                        [names addObject:item];
                    }
                }
                map[key] = names;
            }
        }];
    }
    return map;
}

- (BOOL)isUnitFavorited:(CalculateUnit *)unit {
    if (!unit || unit.name.length == 0 || unit.category.name.length == 0) return NO;
    NSDictionary *stored = [[NSUserDefaults standardUserDefaults] dictionaryForKey:CPFavoriteUnitsByCategoryKey];
    NSArray *names = stored[unit.category.name];
    return [names isKindOfClass:[NSArray class]] && [names containsObject:unit.name];
}

- (void)toggleFavoriteUnit:(CalculateUnit *)unit {
    if (!unit || unit.name.length == 0 || unit.category.name.length == 0) return;
    NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *map = [self _mutableFavoritesMap];
    NSMutableArray<NSString *> *names = map[unit.category.name] ?: [NSMutableArray array];
    if ([names containsObject:unit.name]) {
        [names removeObject:unit.name];
    } else {
        [names insertObject:unit.name atIndex:0];
    }
    if (names.count > 0) {
        map[unit.category.name] = names;
    } else {
        [map removeObjectForKey:unit.category.name];
    }
    [[NSUserDefaults standardUserDefaults] setObject:map forKey:CPFavoriteUnitsByCategoryKey];
}

- (NSArray<CalculateUnit *> *)favoriteUnitsForCategory:(CalculateUnitCategory *)category {
    if (!category || category.name.length == 0) return @[];
    NSDictionary *stored = [[NSUserDefaults standardUserDefaults] dictionaryForKey:CPFavoriteUnitsByCategoryKey];
    NSArray *favNames = stored[category.name];
    if (![favNames isKindOfClass:[NSArray class]] || favNames.count == 0) return @[];

    NSMutableDictionary<NSString *, CalculateUnit *> *byName = [NSMutableDictionary dictionaryWithCapacity:category.units.count];
    for (CalculateUnit *unit in category.units) {
        if (unit.name.length > 0) byName[unit.name] = unit;
    }

    NSMutableArray<CalculateUnit *> *result = [NSMutableArray arrayWithCapacity:favNames.count];
    for (id name in favNames) {
        if (![name isKindOfClass:[NSString class]]) continue;
        CalculateUnit *unit = byName[name];
        if (unit) [result addObject:unit];
    }
    return result;
}

- (NSArray<CalculateUnit *> *)nonFavoriteUnitsForCategory:(CalculateUnitCategory *)category {
    if (!category) return @[];
    NSDictionary *stored = [[NSUserDefaults standardUserDefaults] dictionaryForKey:CPFavoriteUnitsByCategoryKey];
    NSArray *favNames = stored[category.name];
    if (![favNames isKindOfClass:[NSArray class]] || favNames.count == 0) {
        return category.units ?: @[];
    }

    NSSet<NSString *> *favSet = [NSSet setWithArray:favNames];
    NSMutableArray<CalculateUnit *> *result = [NSMutableArray arrayWithCapacity:category.units.count];
    for (CalculateUnit *unit in category.units) {
        if (![favSet containsObject:unit.name]) {
            [result addObject:unit];
        }
    }
    return result;
}

- (void)_syncUnitsForChangedUnitID:(NSUInteger)unitID isInput:(BOOL)isInput {
    CalculateUnit *changedUnit = [self unitForID:unitID];
    CalculateUnitCategory *category = changedUnit.category;
    if (!changedUnit || !category) return;

    NSString *otherKey = isInput ? @"Converter.ResultUnitID" : @"Converter.InputUnitID";
    NSUInteger otherUnitID = [[NSUserDefaults standardUserDefaults] integerForKey:otherKey];
    CalculateUnit *otherUnit = [self unitForID:otherUnitID];

    if (!otherUnit || otherUnit.category.categoryID != category.categoryID) {
        CalculateUnit *newOtherUnit = [self.unitCollection defaultUnitForCategory:category.categoryID excludingUnitID:unitID];
        if (newOtherUnit) {
            [[NSUserDefaults standardUserDefaults] setInteger:newOtherUnit.unitID forKey:otherKey];
            [self addRecentUnit:newOtherUnit];
        }
    }
}

@end

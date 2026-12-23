#import "CalculateUnitCollection.h"
#import "CalculateUnit.h"
#import "CCUnitDataProvider.h"

@implementation CalculateUnitCollection

- (instancetype)init {
    self = [super init];
    if (self) {
        _categories = [NSMutableArray array];
        _categoriesByID = [NSMutableDictionary dictionary];
        _unitsByID = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)loadCategoriesFromDictionary:(NSDictionary *)dictionary {
    if (![dictionary isKindOfClass:[NSDictionary class]]) return;

    __block NSInteger unitID = 0;
    __block NSInteger categoryID = 0;
    [dictionary enumerateKeysAndObjectsUsingBlock:^(NSString *categoryName, NSDictionary *categoryInfo, BOOL *stop) {
        if (![categoryInfo isKindOfClass:[NSDictionary class]]) return;
        CalculateUnitCategory *category = [[CalculateUnitCategory alloc] initWithName:categoryName categoryInfo:categoryInfo];
        category.categoryID = categoryID++;
        _categoriesByID[@(category.categoryID)] = category;

        [category.units enumerateObjectsUsingBlock:^(CalculateUnit *unit, NSUInteger idx, BOOL *stop) {
            unit.unitID = unitID++;
            _unitsByID[@(unit.unitID)] = unit;
        }];

        [category.units sortUsingComparator:^NSComparisonResult(CalculateUnit *unit1, CalculateUnit *unit2) {
            return [(unit1.name ?: @"") compare:(unit2.name ?: @"")];
        }];

        [_categories addObject:category];
    }];

    [_categories sortUsingComparator:^NSComparisonResult(CalculateUnitCategory *category1, CalculateUnitCategory *category2) {
        return [(category1.name ?: @"") compare:(category2.name ?: @"")];
    }];
}

- (CalculateUnitCategory *)categoryForID:(NSInteger)categoryID {
    return _categoriesByID[@(categoryID)];
}

- (CalculateUnit *)unitForID:(NSInteger)unitID {
    return _unitsByID[@(unitID)];
}

- (CalculateUnitCategory *)categoryForName:(NSString *)name {
    for (CalculateUnitCategory *category in _categories) {
        if ([category.name isEqualToString:name]) return category;
    }
    return nil;
}

- (CalculateUnit *)unitForName:(NSString *)name {
    for (CalculateUnitCategory *category in _categories) {
        for (CalculateUnit *unit in category.units) {
            if ([unit.name isEqualToString:name]) return unit;
        }
    }
    return nil;
}

- (CalculateUnit *)defaultUnitForCategory:(NSInteger)categoryID excludingUnitID:(NSInteger)excludedUnitID {
    CalculateUnitCategory *category = [self categoryForID:categoryID];
    if (!category) return nil;

    NSArray *recentUnits = [CCUnitDataProvider sharedInstance].recentUnits;
    for (CalculateUnit *unit in recentUnits) {
        if (unit.unitID != excludedUnitID && unit.category.categoryID == categoryID) {
            return unit;
        }
    }

    for (CalculateUnit *unit in category.units) {
        if (unit.unitID != excludedUnitID) return unit;
    }

    return nil;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<%@: %p, categories.count: %lu>",
            NSStringFromClass([self class]),
            self,
            (unsigned long)_categories.count];
}

@end

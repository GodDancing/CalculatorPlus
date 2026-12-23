#import <Foundation/Foundation.h>

#import "CalculateUnits.h"

@interface CalculateUnitCollection : NSObject {
    NSMutableArray<CalculateUnitCategory *> *_categories;
    NSMutableDictionary<NSNumber *, CalculateUnitCategory *> *_categoriesByID;
    NSMutableDictionary<NSNumber *, CalculateUnit *> *_unitsByID;
}
@property (nonatomic, strong) NSMutableArray<CalculateUnitCategory *> *categories;
- (void)loadCategoriesFromDictionary:(NSDictionary *)dictionary;
- (CalculateUnit *)unitForName:(NSString *)name;
- (CalculateUnit *)unitForID:(NSInteger)unitID;
- (CalculateUnitCategory *)categoryForName:(NSString *)name;
- (CalculateUnitCategory *)categoryForID:(NSInteger)categoryID;

- (CalculateUnit *)defaultUnitForCategory:(NSInteger)categoryID excludingUnitID:(NSInteger)excludedUnitID;

@end
#import "CalculateUnit.h"
#import "CalculateUnitCollection.h"
#import "CPLocalize.h"
#import <Extensions/Extensions.h>

@implementation CalculateUnit
@synthesize displayName = _displayName;
@synthesize shortName = _shortName;

- (instancetype)initWithName:(NSString *)name unitInfo:(NSDictionary *)unitInfo {
    self = [super init];
    if (self) {
        _name = name ?: @"";
        _unitID = -1;
    }
    return self;
}

- (void)_invalidateCacheIfNeeded {
    NSUInteger currentGen = [CPLocalize generation];
    if (_cachedGeneration != currentGen) {
        _cachedGeneration = currentGen;
        _displayName = nil;
        _shortName = nil;
    }
}

- (NSString *)displayName {
    [self _invalidateCacheIfNeeded];
    if (!_displayName) {
        if (self.category.isCurrency) {
            NSLocale *locale = [CPLocalize resolvedLocale];
            _displayName = [locale displayNameForKey:NSLocaleCurrencyCode value:_name] ?: _name;
        } else {
            NSString *title = [_name stringByAppendingString:@" (Title)"];
            _displayName = [CPLocalize localizedUnitStringForKey:title fallback:_name];
        }
    }
    return _displayName ?: _name;
}

- (NSString *)shortName {
    [self _invalidateCacheIfNeeded];
    if (!_shortName) {
        NSString *title = [_name stringByAppendingString:@" (Short)"];
        _shortName = [CPLocalize localizedUnitStringForKey:title fallback:_name];
    }
    return _shortName ?: _name;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<%@: %p, %@ (%@), unitID: %ld>",
            NSStringFromClass([self class]),
            self,
            [self shortName],
            [self displayName],
            (long)_unitID];
}

@end

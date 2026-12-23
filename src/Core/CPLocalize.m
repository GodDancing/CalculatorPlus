#import "CPLocalize.h"
#import "CPPaths.h"
#import "CPSettings.h"

static NSDictionary *sLocalizedStrings = nil;
static NSDictionary *sLocalizedUnitStrings = nil;
static NSString *sCachedLanguage = nil;
static NSUInteger sGeneration = 1;
static NSObject *sLock = nil;

@implementation CPLocalize

+ (void)initialize {
    if (self == [CPLocalize class]) {
        sLock = [[NSObject alloc] init];
    }
}

+ (NSBundle *)mainBundle {
    static NSBundle *bundle = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        bundle = [NSBundle bundleWithPath:CPBundlePath()];
    });
    return bundle;
}

+ (NSString *)resolvedLanguageCode {
    NSString *configured = [CPSettings sharedSettings].languageCode;
    if ([configured isEqualToString:@"zh-Hans"] || [configured isEqualToString:@"en"]) {
        return configured;
    }

    NSArray<NSString *> *preferred = [NSLocale preferredLanguages];
    for (NSString *lang in preferred) {
        if ([lang hasPrefix:@"zh"]) {
            return @"zh-Hans";
        }
        if ([lang hasPrefix:@"en"]) {
            return @"en";
        }
    }
    return @"en";
}

+ (NSLocale *)resolvedLocale {
    NSString *code = [self resolvedLanguageCode];
    if ([code isEqualToString:@"zh-Hans"]) {
        return [NSLocale localeWithLocaleIdentifier:@"zh_Hans"];
    }
    return [NSLocale localeWithLocaleIdentifier:@"en_US"];
}

+ (NSUInteger)generation {
    @synchronized(sLock) {
        return sGeneration;
    }
}

+ (void)reload {
    @synchronized(sLock) {
        sLocalizedStrings = nil;
        sLocalizedUnitStrings = nil;
        sCachedLanguage = nil;
        sGeneration++;
    }
}

+ (NSDictionary *)_stringsDictionary {
    @synchronized(sLock) {
        NSString *lang = [self resolvedLanguageCode];
        if (sLocalizedStrings && [sCachedLanguage isEqualToString:lang]) {
            return sLocalizedStrings;
        }

        NSBundle *bundle = [self mainBundle];
        NSString *resourcePath = bundle.resourcePath;
        if (resourcePath.length == 0) {
            sLocalizedStrings = @{};
            sLocalizedUnitStrings = nil;
            sCachedLanguage = lang;
            return sLocalizedStrings;
        }

        NSString *path = [resourcePath stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.lproj/Localizable.strings", lang]];
        if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
            path = [resourcePath stringByAppendingPathComponent:@"en.lproj/Localizable.strings"];
        }

        NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:path];
        sLocalizedStrings = dict ?: @{};
        sLocalizedUnitStrings = nil;
        sCachedLanguage = lang;
        return sLocalizedStrings;
    }
}

+ (NSDictionary *)_unitStringsDictionary {
    @synchronized(sLock) {
        NSString *lang = [self resolvedLanguageCode];
        if (sLocalizedUnitStrings && [sCachedLanguage isEqualToString:lang]) {
            return sLocalizedUnitStrings;
        }

        NSBundle *bundle = [self mainBundle];
        NSString *resourcePath = bundle.resourcePath;
        if (resourcePath.length == 0) {
            sLocalizedUnitStrings = @{};
            sCachedLanguage = lang;
            return sLocalizedUnitStrings;
        }

        NSString *path = [resourcePath stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.lproj/LocalizableUnits.strings", lang]];
        if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
            path = [resourcePath stringByAppendingPathComponent:@"en.lproj/LocalizableUnits.strings"];
        }
        if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
            path = [resourcePath stringByAppendingPathComponent:@"LocalizableUnits.strings"];
        }

        NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:path];
        sLocalizedUnitStrings = dict ?: @{};
        if (![sCachedLanguage isEqualToString:lang]) {
            sLocalizedStrings = nil;
            sCachedLanguage = lang;
        }
        return sLocalizedUnitStrings;
    }
}

+ (NSString *)localizedStringForKey:(NSString *)key {
    return [self localizedStringForKey:key fallback:key];
}

+ (NSString *)localizedStringForKey:(NSString *)key fallback:(NSString *)fallback {
    if (key.length == 0) return fallback ?: @"";
    NSDictionary *dict = [self _stringsDictionary];
    NSString *value = dict[key];
    return value ?: (fallback ?: key);
}

+ (NSString *)localizedUnitStringForKey:(NSString *)key fallback:(NSString *)fallback {
    if (key.length == 0) return fallback ?: @"";
    NSDictionary *dict = [self _unitStringsDictionary];
    NSString *value = dict[key];
    return value ?: (fallback ?: key);
}

+ (NSString *)localizedCategoryNameForKey:(NSString *)key {
    if (key.length == 0) return @"";
    NSString *lookupKey = [@"CATEGORY_" stringByAppendingString:key];
    return [self localizedStringForKey:lookupKey fallback:key];
}

@end

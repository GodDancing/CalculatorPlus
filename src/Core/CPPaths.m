#import "CPPaths.h"

#if TARGET_OS_SIMULATOR
#define CP_PATH(nsPath) [NSString stringWithFormat:@"/opt/simject%@", (nsPath)]
#elif defined(THEOS_PACKAGE_SCHEME_ROOTHIDE)
#import <roothide.h>
#define CP_PATH(nsPath) jbroot(nsPath)
#else
#import <rootless.h>
#define CP_PATH(nsPath) ROOT_PATH_NS(nsPath)
#endif

NSString *CPResolvePath(NSString *path) {
    if (!path) return @"";
    return CP_PATH(path);
}

NSString *CPBundlePath(void) {
    return CPResolvePath(@"/Library/Tweak Support/CalculatorPlus.bundle");
}

NSString *CPPreferencesPath(void) {
    return CPResolvePath(@"/var/mobile/Library/Preferences/com.goddancing.calculatorplus.plist");
}

NSString *CPDataDirectoryPath(void) {
    return CPResolvePath(@"/var/mobile/Library/Application Support/CalculatorPlus");
}

NSString *CPFallbackDataDirectoryPath(void) {
    NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES);
    NSString *base = paths.firstObject ?: [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support"];
    return [base stringByAppendingPathComponent:@"CalculatorPlus"];
}

NSString *CPHistoryFilePath(void) {
    return [CPDataDirectoryPath() stringByAppendingPathComponent:@"history.plist"];
}

NSString *CPCurrencyCacheFilePath(void) {
    return [CPDataDirectoryPath() stringByAppendingPathComponent:@"currency_cache.json"];
}

void CPEnsureDirectoryExists(NSString *path) {
    if (path.length == 0) return;
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:path]) {
        [fm createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:nil];
    }
}

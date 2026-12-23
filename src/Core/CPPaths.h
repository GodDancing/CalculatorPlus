#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

NSString *CPResolvePath(NSString *path);
NSString *CPBundlePath(void);
NSString *CPPreferencesPath(void);
NSString *CPDataDirectoryPath(void);
NSString *CPHistoryFilePath(void);
NSString *CPCurrencyCacheFilePath(void);
NSString *CPFallbackDataDirectoryPath(void);
void CPEnsureDirectoryExists(NSString *path);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END

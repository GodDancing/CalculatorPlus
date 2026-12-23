#import "CPCurrencyRateManager.h"
#import "CPPaths.h"
#import "CPLocalize.h"
#import <Calculate/CurrencyCache.h>

@implementation CPCurrencyRateManager {
    dispatch_queue_t _stateQueue;
    NSDictionary<NSString *, NSNumber *> *_rates;
    NSDate *_lastUpdatedDate;
    NSString *_activeSourceKey;
    NSString *_cachePath;
    BOOL _isRefreshing;
}

+ (instancetype)sharedManager {
    static CPCurrencyRateManager *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _stateQueue = dispatch_queue_create("com.goddancing.calculatorplus.currency", DISPATCH_QUEUE_SERIAL);
        _activeSourceKey = [CPSettings sharedSettings].currencySourceKey;

        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSString *path = [self _resolveWritableCachePath];
            dispatch_sync(self->_stateQueue, ^{
                self->_cachePath = path;
            });
            [self _loadCacheFromDisk];
        });
    }
    return self;
}

- (NSURLSession *)_sharedSession {
    static NSURLSession *session = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration defaultSessionConfiguration];
        config.timeoutIntervalForRequest = 10.0;
        config.timeoutIntervalForResource = 15.0;
        session = [NSURLSession sessionWithConfiguration:config];
    });
    return session;
}

- (NSString *)_resolveWritableCachePath {
    NSString *primaryDir = CPDataDirectoryPath();
    CPEnsureDirectoryExists(primaryDir);
    if ([[NSFileManager defaultManager] isWritableFileAtPath:primaryDir]) {
        return [primaryDir stringByAppendingPathComponent:@"currency_cache.json"];
    }
    NSString *fallbackDir = CPFallbackDataDirectoryPath();
    CPEnsureDirectoryExists(fallbackDir);
    return [fallbackDir stringByAppendingPathComponent:@"currency_cache.json"];
}

- (NSDictionary<NSString *, NSNumber *> *)rates {
    __block NSDictionary<NSString *, NSNumber *> *copy = nil;
    dispatch_sync(_stateQueue, ^{
        copy = _rates;
    });
    // Never call Apple's CurrencyCache synchronously on the main thread!
    return copy.count > 0 ? copy : nil;
}

- (NSDate *)lastUpdatedDate {
    __block NSDate *date = nil;
    dispatch_sync(_stateQueue, ^{
        date = _lastUpdatedDate;
    });
    return date;
}

- (NSString *)activeSourceDisplayName {
    __block NSString *key = nil;
    dispatch_sync(_stateQueue, ^{
        key = _activeSourceKey;
    });
    CPCurrencySource source = [CPSettings sourceFromKey:key ?: [CPSettings sharedSettings].currencySourceKey];
    return [[self class] displayNameForSource:source];
}

+ (NSString *)displayNameForSource:(CPCurrencySource)source {
    switch (source) {
        case CPCurrencySourceExchangeRateFun:
            return @"exchangerate.fun";
        case CPCurrencySourceOpenERAPI:
            return @"open.er-api.com";
        case CPCurrencySourceFrankfurter:
            return @"Frankfurter (ECB)";
        case CPCurrencySourceAppleNative:
            return [CPLocalize localizedStringForKey:@"SOURCE_APPLE" fallback:@"Apple Native"];
        case CPCurrencySourceCustom:
            return [CPLocalize localizedStringForKey:@"SOURCE_CUSTOM" fallback:@"Custom API"];
    }
}

- (void)_loadCacheFromDisk {
    __block NSString *path = nil;
    dispatch_sync(_stateQueue, ^{
        path = self->_cachePath;
    });
    if (path.length == 0) return;

    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) {
        NSString *primary = CPCurrencyCacheFilePath();
        if (![path isEqualToString:primary]) {
            data = [NSData dataWithContentsOfFile:primary];
        }
    }
    if (!data) return;

    NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![json isKindOfClass:[NSDictionary class]]) return;

    NSDictionary *rates = json[@"rates"];
    NSNumber *updatedAt = json[@"updatedAt"];
    NSString *source = json[@"source"];

    dispatch_sync(_stateQueue, ^{
        if ([rates isKindOfClass:[NSDictionary class]] && rates.count > 0) {
            self->_rates = [rates copy];
        }
        if ([updatedAt isKindOfClass:[NSNumber class]]) {
            self->_lastUpdatedDate = [NSDate dateWithTimeIntervalSince1970:[updatedAt doubleValue]];
        }
        if ([source isKindOfClass:[NSString class]] && source.length > 0) {
            self->_activeSourceKey = [source copy];
        }
    });
}

- (void)_saveCacheToDiskRates:(NSDictionary<NSString *, NSNumber *> *)rates
                       source:(NSString *)sourceKey
                    updatedAt:(NSDate *)date {
    if (rates.count == 0) return;

    NSDictionary *payload = @{
        @"source": sourceKey ?: @"exchangerate_fun",
        @"updatedAt": @([date timeIntervalSince1970]),
        @"rates": rates
    };
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    if (!data) return;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        __block NSString *path = nil;
        dispatch_sync(self->_stateQueue, ^{
            path = self->_cachePath;
        });
        if (!path) {
            path = [self _resolveWritableCachePath];
            dispatch_sync(self->_stateQueue, ^{
                self->_cachePath = path;
            });
        }
        CPEnsureDirectoryExists([path stringByDeletingLastPathComponent]);
        BOOL ok = [data writeToFile:path atomically:YES];
        if (!ok) {
            NSString *fallbackDir = CPFallbackDataDirectoryPath();
            CPEnsureDirectoryExists(fallbackDir);
            NSString *fallbackPath = [fallbackDir stringByAppendingPathComponent:@"currency_cache.json"];
            dispatch_sync(self->_stateQueue, ^{
                self->_cachePath = fallbackPath;
            });
            [data writeToFile:fallbackPath atomically:YES];
        }
    });
}

- (void)refreshIfNeededWithCompletion:(void (^)(BOOL success))completion {
    CPSettings *settings = [CPSettings sharedSettings];
    NSString *desiredSourceKey = settings.currencySourceKey;
    CPCurrencySource sourceType = settings.currencySource;

    dispatch_async(_stateQueue, ^{
        BOOL needsRefresh = NO;
        if (!self->_isRefreshing) {
            if (!self->_rates || self->_rates.count == 0 || !self->_lastUpdatedDate) {
                needsRefresh = YES;
            } else if (![self->_activeSourceKey isEqualToString:desiredSourceKey]) {
                needsRefresh = YES;
            } else {
                NSTimeInterval age = [[NSDate date] timeIntervalSinceDate:self->_lastUpdatedDate];
                NSTimeInterval maxAge = (sourceType == CPCurrencySourceExchangeRateFun) ? 3600.0 : 21600.0;
                if (age > maxAge) {
                    needsRefresh = YES;
                }
            }
        }

        if (!needsRefresh) {
            if (completion) completion(YES);
            return;
        }

        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            [self forceRefreshWithCompletion:completion];
        });
    });
}

- (void)forceRefreshWithCompletion:(void (^)(BOOL success))completion {
    __block BOOL alreadyRefreshing = NO;
    dispatch_sync(_stateQueue, ^{
        if (_isRefreshing) {
            alreadyRefreshing = YES;
        } else {
            _isRefreshing = YES;
        }
    });
    if (alreadyRefreshing) {
        if (completion) completion(NO);
        return;
    }

    CPCurrencySource primary = [CPSettings sharedSettings].currencySource;
    NSString *customURL = [CPSettings sharedSettings].currencyCustomURL;

    NSMutableArray<NSNumber *> *attempts = [NSMutableArray arrayWithObject:@(primary)];
    if (primary != CPCurrencySourceOpenERAPI) [attempts addObject:@(CPCurrencySourceOpenERAPI)];
    if (primary != CPCurrencySourceExchangeRateFun) [attempts addObject:@(CPCurrencySourceExchangeRateFun)];
    if (primary != CPCurrencySourceAppleNative) [attempts addObject:@(CPCurrencySourceAppleNative)];

    [self _attemptSources:attempts index:0 customURL:customURL completion:completion];
}

- (void)_finishWithSuccess:(BOOL)success completion:(void (^)(BOOL))completion {
    dispatch_sync(_stateQueue, ^{
        _isRefreshing = NO;
    });
    if (completion) completion(success);
}

- (void)_attemptSources:(NSArray<NSNumber *> *)sources
                  index:(NSUInteger)index
              customURL:(NSString *)customURL
             completion:(void (^)(BOOL))completion {
    if (index >= sources.count) {
        [self _finishWithSuccess:NO completion:completion];
        return;
    }

    CPCurrencySource source = (CPCurrencySource)[sources[index] integerValue];
    __weak typeof(self) weakSelf = self;

    [self _fetchFromSource:source customURL:customURL completion:^(NSDictionary<NSString *, NSNumber *> *rates, NSDate *updatedAt) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        if (rates.count > 0) {
            NSString *sourceKey = [CPSettings keyFromSource:source];
            NSDate *date = updatedAt ?: [NSDate date];
            dispatch_sync(strongSelf->_stateQueue, ^{
                strongSelf->_rates = [rates copy];
                strongSelf->_lastUpdatedDate = date;
                strongSelf->_activeSourceKey = sourceKey;
            });
            [strongSelf _saveCacheToDiskRates:rates source:sourceKey updatedAt:date];
            [strongSelf _finishWithSuccess:YES completion:completion];
        } else {
            // Only fall back further if we didn't already have cached rates OR user requested first source
            if (index == 0) {
                [strongSelf _attemptSources:sources index:index + 1 customURL:customURL completion:completion];
            } else {
                [strongSelf _finishWithSuccess:NO completion:completion];
            }
        }
    }];
}

- (void)_fetchFromSource:(CPCurrencySource)source
               customURL:(NSString *)customURL
              completion:(void (^)(NSDictionary<NSString *, NSNumber *> * _Nullable rates, NSDate * _Nullable updatedAt))completion {
    if (source == CPCurrencySourceAppleNative) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            CurrencyCache *cache = [CurrencyCache shared];
            BOOL ok = [cache refresh];
            NSDictionary *data = ok ? [cache currencyData] : nil;
            if ([data isKindOfClass:[NSDictionary class]] && data.count > 0) {
                completion(data, [cache lastRefreshDate] ?: [NSDate date]);
            } else {
                completion(nil, nil);
            }
        });
        return;
    }

    NSString *urlString = nil;
    switch (source) {
        case CPCurrencySourceExchangeRateFun:
            urlString = @"https://api.exchangerate.fun/latest";
            break;
        case CPCurrencySourceOpenERAPI:
            urlString = @"https://open.er-api.com/v6/latest/USD";
            break;
        case CPCurrencySourceFrankfurter:
            urlString = @"https://api.frankfurter.dev/v1/latest?base=USD";
            break;
        case CPCurrencySourceCustom:
            urlString = customURL;
            break;
        default:
            break;
    }

    NSURL *url = urlString.length > 0 ? [NSURL URLWithString:urlString] : nil;
    if (!url || (![url.scheme isEqualToString:@"https"] && ![url.scheme isEqualToString:@"http"])) {
        completion(nil, nil);
        return;
    }

    NSURLRequest *request = [NSURLRequest requestWithURL:url
                                             cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                         timeoutInterval:10.0];

    NSURLSessionDataTask *task = [[self _sharedSession] dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error || !data) {
            completion(nil, nil);
            return;
        }
        if ([response isKindOfClass:[NSHTTPURLResponse class]]) {
            NSInteger statusCode = ((NSHTTPURLResponse *)response).statusCode;
            if (statusCode < 200 || statusCode >= 300) {
                completion(nil, nil);
                return;
            }
        }

        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if (![json isKindOfClass:[NSDictionary class]]) {
            completion(nil, nil);
            return;
        }

        NSDictionary *rawRates = json[@"rates"];
        if (![rawRates isKindOfClass:[NSDictionary class]]) {
            rawRates = json[@"conversion_rates"];
        }
        if (![rawRates isKindOfClass:[NSDictionary class]] || rawRates.count == 0) {
            completion(nil, nil);
            return;
        }

        NSString *baseCode = json[@"base"];
        if (![baseCode isKindOfClass:[NSString class]]) {
            baseCode = json[@"base_code"];
        }

        NSMutableDictionary<NSString *, NSNumber *> *normalized = [NSMutableDictionary dictionaryWithCapacity:rawRates.count + 1];
        [rawRates enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
            if ([key isKindOfClass:[NSString class]] && [obj isKindOfClass:[NSNumber class]]) {
                double d = [obj doubleValue];
                if (isfinite(d) && d > 0.0) {
                    normalized[[key uppercaseString]] = obj;
                }
            }
        }];

        if ([baseCode isKindOfClass:[NSString class]] && baseCode.length > 0 && !normalized[[baseCode uppercaseString]]) {
            normalized[[baseCode uppercaseString]] = @1.0;
        }
        if (!normalized[@"USD"]) {
            normalized[@"USD"] = @1.0;
        }

        // Normalize all rates relative to USD if base is non-USD
        NSNumber *usdFactor = normalized[@"USD"];
        if (usdFactor && [usdFactor doubleValue] > 0.0 && fabs([usdFactor doubleValue] - 1.0) > 1e-9) {
            double divisor = [usdFactor doubleValue];
            NSMutableDictionary<NSString *, NSNumber *> *usdBased = [NSMutableDictionary dictionaryWithCapacity:normalized.count];
            [normalized enumerateKeysAndObjectsUsingBlock:^(NSString *code, NSNumber *val, BOOL *stop) {
                usdBased[code] = @([val doubleValue] / divisor);
            }];
            usdBased[@"USD"] = @1.0;
            normalized = usdBased;
        }

        completion([normalized copy], [NSDate date]);
    }];
    [task resume];
}

@end

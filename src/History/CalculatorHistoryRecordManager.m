#import "CalculatorHistoryRecordManager.h"
#import "CalculatorHistoryRecord.h"
#import "CPPaths.h"
#import "CPSettings.h"

static NSString *const CPLegacyEquationsKey = @"CHEquations";
static NSString *const CPLegacyDatesKey = @"CHDates";
static NSString *const CPLegacyMigratedKey = @"CalculatorPlus.HistoryMigrated";

@implementation CalculatorHistoryRecordManager {
    dispatch_queue_t _ioQueue;
    dispatch_queue_t _diskQueue;
    NSString *_activeStoragePath;
    NSMutableArray<NSDictionary *> *_memoryRecords;
    BOOL _loaded;
}

+ (instancetype)sharedManager {
    static CalculatorHistoryRecordManager *sharedManager = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedManager = [[self alloc] init];
    });
    return sharedManager;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _ioQueue = dispatch_queue_create("com.goddancing.calculatorplus.history", DISPATCH_QUEUE_SERIAL);
        _diskQueue = dispatch_queue_create("com.goddancing.calculatorplus.history.disk", DISPATCH_QUEUE_SERIAL);
        _memoryRecords = [NSMutableArray array];
        _loaded = NO;
        [self _loadAsync];
    }
    return self;
}

- (NSString *)_resolveWritableHistoryPath {
    if (_activeStoragePath) return _activeStoragePath;

    NSString *primaryDir = CPDataDirectoryPath();
    CPEnsureDirectoryExists(primaryDir);
    NSString *primaryFile = [primaryDir stringByAppendingPathComponent:@"history.plist"];

    if ([[NSFileManager defaultManager] isWritableFileAtPath:primaryDir]) {
        _activeStoragePath = primaryFile;
        return _activeStoragePath;
    }

    NSString *fallbackDir = CPFallbackDataDirectoryPath();
    CPEnsureDirectoryExists(fallbackDir);
    _activeStoragePath = [fallbackDir stringByAppendingPathComponent:@"history.plist"];
    return _activeStoragePath;
}

- (void)_loadAsync {
    dispatch_async(_ioQueue, ^{
        if (self->_loaded) return;
        self->_loaded = YES;

        NSString *path = [self _resolveWritableHistoryPath];
        if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
            NSString *primaryFile = CPHistoryFilePath();
            if (![path isEqualToString:primaryFile] && [[NSFileManager defaultManager] fileExistsAtPath:primaryFile]) {
                path = primaryFile;
            }
        }

        NSArray *arr = [NSArray arrayWithContentsOfFile:path];
        if ([arr isKindOfClass:[NSArray class]]) {
            self->_memoryRecords = [arr mutableCopy];
        } else {
            self->_memoryRecords = [NSMutableArray array];
        }

        // One-time migration from legacy CalculatorHistory standardUserDefaults
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        if (![defaults boolForKey:CPLegacyMigratedKey]) {
            NSArray *legacyExpressions = [defaults objectForKey:CPLegacyEquationsKey];
            NSArray *legacyDates = [defaults objectForKey:CPLegacyDatesKey];

            if ([legacyExpressions isKindOfClass:[NSArray class]] &&
                [legacyDates isKindOfClass:[NSArray class]] &&
                legacyExpressions.count > 0 &&
                legacyExpressions.count == legacyDates.count &&
                self->_memoryRecords.count == 0) {
                for (NSUInteger i = 0; i < legacyExpressions.count; i++) {
                    id expr = legacyExpressions[i];
                    id dateNum = legacyDates[i];
                    if ([expr isKindOfClass:[NSString class]] && [dateNum isKindOfClass:[NSNumber class]]) {
                        [self->_memoryRecords addObject:@{
                            @"expression": expr,
                            @"timestamp": dateNum
                        }];
                    }
                }
                [self _persistSnapshotAsync:[self->_memoryRecords copy]];
            }
            [defaults setBool:YES forKey:CPLegacyMigratedKey];
        }
    });
}

- (void)_persistSnapshotAsync:(NSArray<NSDictionary *> *)snapshot {
    NSString *targetPath = [self _resolveWritableHistoryPath];
    dispatch_async(_diskQueue, ^{
        NSString *path = targetPath;
        CPEnsureDirectoryExists([path stringByDeletingLastPathComponent]);
        BOOL ok = [snapshot writeToFile:path atomically:YES];
        if (!ok) {
            NSString *fallbackDir = CPFallbackDataDirectoryPath();
            CPEnsureDirectoryExists(fallbackDir);
            NSString *fallbackPath = [fallbackDir stringByAppendingPathComponent:@"history.plist"];
            [snapshot writeToFile:fallbackPath atomically:YES];
            dispatch_async(self->_ioQueue, ^{
                self->_activeStoragePath = fallbackPath;
            });
        }
    });
}

- (BOOL)_pruneExpiredLocked {
    CPSettings *settings = [CPSettings sharedSettings];
    if (!settings.autoClearEnabled) return NO;

    NSInteger days = settings.retentionDays;
    NSTimeInterval cutoff = [[NSDate date] timeIntervalSince1970] - (days * 86400.0);

    NSIndexSet *expired = [_memoryRecords indexesOfObjectsPassingTest:^BOOL(NSDictionary *obj, NSUInteger idx, BOOL *stop) {
        if (![obj isKindOfClass:[NSDictionary class]]) return YES;
        id ts = obj[@"timestamp"];
        if (![ts isKindOfClass:[NSNumber class]]) return NO;
        return [ts doubleValue] < cutoff;
    }];

    if (expired.count > 0) {
        [_memoryRecords removeObjectsAtIndexes:expired];
        return YES;
    }
    return NO;
}

- (void)pruneExpiredRecordsIfNeeded {
    dispatch_async(_ioQueue, ^{
        if ([self _pruneExpiredLocked]) {
            [self _persistSnapshotAsync:[self->_memoryRecords copy]];
        }
    });
}

- (NSArray<CalculatorHistoryRecord *> *)historyRecords {
    __block NSArray<NSDictionary *> *snapshot = nil;
    dispatch_sync(_ioQueue, ^{
        if ([self _pruneExpiredLocked]) {
            [self _persistSnapshotAsync:[self->_memoryRecords copy]];
        }
        snapshot = [self->_memoryRecords copy];
    });

    NSMutableArray<CalculatorHistoryRecord *> *result = [NSMutableArray arrayWithCapacity:snapshot.count];
    for (NSDictionary *item in snapshot) {
        if (![item isKindOfClass:[NSDictionary class]]) continue;
        NSString *expr = item[@"expression"];
        NSNumber *ts = item[@"timestamp"];
        if (![expr isKindOfClass:[NSString class]] || ![ts isKindOfClass:[NSNumber class]]) continue;

        CalculatorHistoryRecord *record = [[CalculatorHistoryRecord alloc] initWithExpression:expr
                                                                                         date:[NSDate dateWithTimeIntervalSince1970:[ts doubleValue]]];
        [result addObject:record];
    }
    return result;
}

- (void)addRecord:(CalculatorHistoryRecord *)record {
    if (!record || record.expression.length == 0) return;

    NSDate *date = record.date ?: [NSDate date];
    NSDictionary *entry = @{
        @"expression": record.expression,
        @"timestamp": @([date timeIntervalSince1970])
    };

    dispatch_async(_ioQueue, ^{
        [self _pruneExpiredLocked];
        [self->_memoryRecords insertObject:entry atIndex:0];
        [self _persistSnapshotAsync:[self->_memoryRecords copy]];
    });
}

- (void)removeRecordAtIndex:(NSInteger)index {
    if (index < 0) return;
    dispatch_sync(_ioQueue, ^{
        if ((NSUInteger)index >= self->_memoryRecords.count) return;
        [self->_memoryRecords removeObjectAtIndex:(NSUInteger)index];
        [self _persistSnapshotAsync:[self->_memoryRecords copy]];
    });
}

- (void)clearHistory {
    dispatch_async(_ioQueue, ^{
        [self->_memoryRecords removeAllObjects];
        [self _persistSnapshotAsync:@[]];
    });
}

@end

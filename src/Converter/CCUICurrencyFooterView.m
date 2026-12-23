#import "CCUICurrencyFooterView.h"
#import "CPLocalize.h"
#import <UIKit/UIScreen+Private.h>

@implementation CCUICurrencyFooterView

- (instancetype)initWithSourceName:(NSString *)sourceName lastUpdatedDate:(NSDate *)date {
    self = [super init];
    if (self) {
        self.backgroundColor = [UIColor systemGray6Color];

        _sourceLabel = [[UILabel alloc] init];
        _sourceLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        _sourceLabel.textColor = [UIColor secondaryLabelColor];
        _sourceLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_sourceLabel];

        _lastUpdatedLabel = [[UILabel alloc] init];
        _lastUpdatedLabel.font = [UIFont systemFontOfSize:12];
        _lastUpdatedLabel.textColor = [UIColor secondaryLabelColor];
        _lastUpdatedLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _lastUpdatedLabel.textAlignment = NSTextAlignmentRight;
        [self addSubview:_lastUpdatedLabel];

        CGFloat screenHeight = [[UIScreen mainScreen] _referenceBounds].size.height;
        if (screenHeight <= 735.0) {
            [_sourceLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor].active = YES;
        } else {
            [_sourceLabel.bottomAnchor constraintEqualToAnchor:self.centerYAnchor].active = YES;
        }

        [NSLayoutConstraint activateConstraints:@[
            [_sourceLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:15],
            [_lastUpdatedLabel.centerYAnchor constraintEqualToAnchor:_sourceLabel.centerYAnchor],
            [_lastUpdatedLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-15],
            [_lastUpdatedLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_sourceLabel.trailingAnchor constant:10]
        ]];

        [self updateSourceName:sourceName lastUpdatedDate:date];
    }
    return self;
}

- (void)updateSourceName:(NSString *)sourceName lastUpdatedDate:(NSDate *)date {
    _sourceName = sourceName ?: @"";
    _lastUpdatedDate = date;
    _sourceLabel.text = _sourceName;
    _lastUpdatedLabel.text = [self lastUpdatedText];
}

- (NSString *)lastUpdatedText {
    NSString *prefix = [CPLocalize localizedStringForKey:@"LAST_UPDATED" fallback:@"Updated"];
    if (!_lastUpdatedDate) {
        NSString *unknown = [CPLocalize localizedStringForKey:@"UNKNOWN" fallback:@"Unknown"];
        return [NSString stringWithFormat:@"%@: %@", prefix, unknown];
    }
    NSString *formattedDate = [self _formattedStringFromDate:_lastUpdatedDate];
    return [NSString stringWithFormat:@"%@: %@", prefix, formattedDate];
}

- (NSString *)_formattedStringFromDate:(NSDate *)date {
    static NSDateFormatter *timeFormatter = nil;
    static NSDateFormatter *dateFormatter = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        timeFormatter = [[NSDateFormatter alloc] init];
        timeFormatter.dateStyle = NSDateFormatterNoStyle;
        timeFormatter.timeStyle = NSDateFormatterShortStyle;

        dateFormatter = [[NSDateFormatter alloc] init];
        dateFormatter.dateStyle = NSDateFormatterShortStyle;
        dateFormatter.timeStyle = NSDateFormatterNoStyle;
    });

    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSLocale *locale = [CPLocalize resolvedLocale];

    if ([calendar isDateInToday:date]) {
        timeFormatter.locale = locale;
        return [timeFormatter stringFromDate:date];
    } else if ([calendar isDateInYesterday:date]) {
        return [CPLocalize localizedStringForKey:@"YESTERDAY" fallback:@"Yesterday"];
    } else {
        dateFormatter.locale = locale;
        return [dateFormatter stringFromDate:date];
    }
}

@end

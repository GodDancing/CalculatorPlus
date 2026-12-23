#import <UIKit/UIKit.h>

@interface CCUICurrencyFooterView : UIView {
    NSDate *_lastUpdatedDate;
    NSString *_sourceName;
}

@property (nonatomic, strong) UILabel *sourceLabel;
@property (nonatomic, strong) UILabel *lastUpdatedLabel;

- (instancetype)initWithSourceName:(NSString *)sourceName lastUpdatedDate:(NSDate *)date;
- (void)updateSourceName:(NSString *)sourceName lastUpdatedDate:(NSDate *)date;

@end

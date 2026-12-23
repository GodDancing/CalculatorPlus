#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <Extensions/Extensions.h>

#ifdef DEBUG
#define CPLog(fmt, ...) NSLog(@"[CalculatorPlus] " fmt, ##__VA_ARGS__)
#else
#define CPLog(fmt, ...) do {} while (0)
#endif

typedef NS_ENUM(NSInteger, SpecialBehavior) {
    SpecialBehavior_none = -1,
    SpecialBehavior_percent,
    SpecialBehavior_radical,
    SpecialBehavior_reciprocal,
    SpecialBehavior_scientificNotation,
    SpecialBehavior_logarithm,
};

typedef NS_ENUM(NSInteger, CalculatorButtonID) {
    CalculatorButton_none = 0,
    CalculatorButton_clear,
    unknown,
    CalculatorButton_negate,
    CalculatorButton_percent,
    CalculatorButton_divide,
    CalculatorButton_multiply,
    CalculatorButton_subtract,
    CalculatorButton_add,
    CalculatorButton_equals,
    CalculatorButton_decimal,
    CalculatorButton_digit0,
    CalculatorButton_digit1,
    CalculatorButton_digit2,
    CalculatorButton_digit3,
    CalculatorButton_digit4,
    CalculatorButton_digit5,
    CalculatorButton_digit6,
    CalculatorButton_digit7,
    CalculatorButton_digit8,
    CalculatorButton_digit9,
    CalculatorButton_openParenthesis,
    CalculatorButton_closeParenthesis,
    CalculatorButton_memoryClear,
    CalculatorButton_memoryAdd,
    CalculatorButton_memorySubtract,
    CalculatorButton_memoryRecall,
    CalculatorButton_shift,
    CalculatorButton_square,
    CalculatorButton_cube,
    CalculatorButton_power,
    CalculatorButton_exponential,
    CalculatorButton_exponentialBase10,
    CalculatorButton_reciprocal,
    CalculatorButton_squareRoot,
    CalculatorButton_cubeRoot,
    CalculatorButton_root,
    CalculatorButton_logarithmNatural,
    CalculatorButton_logarithmBase10,
    CalculatorButton_factorial,
    CalculatorButton_sine,
    CalculatorButton_cosine,
    CalculatorButton_tangent,
    CalculatorButton_eulerNumber,
    CalculatorButton_timesPowerOfTen,
    CalculatorButton_radians,
    CalculatorButton_hyperbolicSine,
    CalculatorButton_hyperbolicCosine,
    CalculatorButton_hyperbolicTangent,
    CalculatorButton_pi,
    CalculatorButton_random,
    CalculatorButton_allClear,
    unknown2,
    CalculatorButton_degrees,
    CalculatorButton_exponentialBaseY,
    CalculatorButton_exponentialBase2,
    CalculatorButton_logarithm,
    CalculatorButton_logarithmBase2,
    CalculatorButton_inverseSine,
    CalculatorButton_inverseCosine,
    CalculatorButton_inverseTangent,
    CalculatorButton_inverseHyperbolicSine,
    CalculatorButton_inverseHyperbolicCosine,
    CalculatorButton_inverseHyperbolicTangent,
};

#ifdef __cplusplus
extern "C" {
#endif
extern NSString *CalculateKeyNumberFormatter;
extern NSInteger specialBehavior;
extern BOOL bypassDefault;
#ifdef __cplusplus
}
#endif

@class CCConversionDisplayView;

@interface CalculateResult : NSObject
@property (readonly, nonatomic) NSString *formattedResult;
@property (nonatomic, copy) NSArray<NSLocale *> *locales;
@end

@interface Calculate : NSObject
+ (CalculateResult *)evaluate:(NSString *)expression
                      options:(NSDictionary *)options;
@end

@interface CalculatorModel : NSObject
@end

@interface DisplayValue : NSObject
- (NSString *)accessibilityStringValue;
- (instancetype)initWithValue:(NSString *)value userEntered:(BOOL)userEntered;
- (NSString *)valueString;
- (BOOL)isUserEntered;
@end

@interface DisplayView : UIView
- (UILabel *)accessibilityValueLabel;
@end

@interface DisplayViewController : UIViewController
@property (nonatomic, strong) DisplayView *view;
@end

@interface CalculatorController : UIViewController
@property (nonatomic, strong) DisplayViewController *accessibilityDisplayController;
- (void)calculatorModel:(CalculatorModel *)model
  didUpdateDisplayValue:(DisplayValue *)displayValue
     shouldFlashDisplay:(BOOL)shouldFlash;
- (void)updateConvertedValue;
@end

@interface CalculatorNumberFormatter : NSNumberFormatter
- (instancetype)initWithMaximumDigitCount:(NSUInteger)maximumDigitCount;
@end

@interface CalculatorKeypadButton : UIView
- (NSInteger)accessibilityCalculatorButtonID;
@end

@interface _UIContextMenuCellContentView : UIView
@property (retain, nonatomic) UILabel *subtitleLabel;
@end

@interface DisplayView (CalculatorPlus)
@property (nonatomic, strong) UINavigationBar *cp_navigationBar;
@property (nonatomic, strong) UINavigationItem *cp_navigationItem;
@property (nonatomic, strong) CCConversionDisplayView *unitConversionDisplayView;
@property (nonatomic, assign) BOOL isUnitConversionMode;
- (UIBarButtonItem *)cp_rightBarButtonItem;
- (UIBarButtonItem *)cp_leftBarButtonItem;
- (void)cp_refreshNavigationItems;
- (void)cp_disableGestureTouchDelays;
@end

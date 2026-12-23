#import "CalculatorHistoryExpressionFormatter.h"
#import "Utils.h"
#import "CPLocalize.h"
#import "CalculatorPlus.h"

@implementation CalculatorHistoryExpressionFormatter {
    NSDateFormatter *_dateFormatter;
    NSDateFormatter *_timeFormatter;
    NSString *_cachedLocaleID;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _dateFormatter = [[NSDateFormatter alloc] init];
        _dateFormatter.calendar = [NSCalendar autoupdatingCurrentCalendar];
        _dateFormatter.doesRelativeDateFormatting = YES;
        _dateFormatter.dateStyle = NSDateFormatterMediumStyle;
        _dateFormatter.timeStyle = NSDateFormatterNoStyle;

        _timeFormatter = [[NSDateFormatter alloc] init];
        _timeFormatter.calendar = [NSCalendar autoupdatingCurrentCalendar];
        _timeFormatter.dateStyle = NSDateFormatterNoStyle;
        _timeFormatter.timeStyle = NSDateFormatterShortStyle;

        [self _syncLocaleIfNeeded];
    }
    return self;
}

+ (instancetype)sharedFormatter {
    static CalculatorHistoryExpressionFormatter *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[self alloc] init];
    });
    return shared;
}

- (void)_syncLocaleIfNeeded {
    NSLocale *targetLocale = [CPLocalize resolvedLocale];
    NSString *localeID = targetLocale.localeIdentifier ?: @"en_US";
    if (![_cachedLocaleID isEqualToString:localeID]) {
        _cachedLocaleID = localeID;
        _dateFormatter.locale = targetLocale;
        _timeFormatter.locale = targetLocale;
    }
}

- (NSArray *)relativeDateComponentsFromDate:(NSDate *)date {
    [self _syncLocaleIfNeeded];
    NSDate *safeDate = date ?: [NSDate date];
    NSString *relativeDate = [_dateFormatter stringFromDate:safeDate] ?: @"";
    NSString *formattedTime = [_timeFormatter stringFromDate:safeDate] ?: @"";
    return @[relativeDate, formattedTime];
}

- (NSAttributedString *)formatEquation:(NSString *)equation {
    return [self formatEquation:equation font:nil color:nil expressionOnly:NO];
}

- (NSAttributedString *)formatEquation:(NSString *)equation
                                  font:(UIFont *)font
                                 color:(UIColor *)color
                        expressionOnly:(BOOL)expressionOnly {
    if (equation.length == 0) return [[NSAttributedString alloc] initWithString:@""];

    UIFont *baseFont = font ?: [UIFont systemFontOfSize:20.0];
    CGFloat scriptScale = 0.6;
    CGFloat scriptOffsetScale = 0.5;

    UIFont *scriptFont = [UIFont fontWithDescriptor:baseFont.fontDescriptor
                                               size:baseFont.pointSize * scriptScale];

    NSNumber *superscriptOffset = @(baseFont.pointSize * scriptOffsetScale);
    NSNumber *subscriptOffset = @(-(baseFont.pointSize * scriptOffsetScale));

    static NSRegularExpression *expRegex = nil;
    static NSRegularExpression *superscriptRegex = nil;
    static NSRegularExpression *subscriptRegex = nil;
    static dispatch_once_t regexOnce;
    dispatch_once(&regexOnce, ^{
        expRegex = [NSRegularExpression regularExpressionWithPattern:@"E([+-]?\\d+)" options:0 error:nil];
        superscriptRegex = [NSRegularExpression regularExpressionWithPattern:@">>(.*?)>>" options:0 error:nil];
        subscriptRegex = [NSRegularExpression regularExpressionWithPattern:@"<<(.*?)<<" options:0 error:nil];
    });

    NSArray<NSTextCheckingResult *> *matches = [expRegex matchesInString:equation options:0 range:NSMakeRange(0, equation.length)];

    for (NSInteger i = matches.count - 1; i >= 0; i--) {
        NSTextCheckingResult *match = matches[i];
        NSRange fullRange = [match rangeAtIndex:0];
        NSRange exponentRange = [match rangeAtIndex:1];
        NSString *exponent = [equation substringWithRange:exponentRange];
        NSString *replacement = [NSString stringWithFormat:@"×10>>%@>>", exponent];
        equation = [equation stringByReplacingCharactersInRange:fullRange withString:replacement];
    }

    if (expressionOnly) {
        NSRange equalsRange = [equation rangeOfString:@"=" options:NSBackwardsSearch];
        if (equalsRange.location != NSNotFound) {
            equation = [equation substringToIndex:equalsRange.location];
        }
    }

    NSMutableDictionary *baseAttributes = [NSMutableDictionary dictionaryWithObject:baseFont forKey:NSFontAttributeName];
    if (color) {
        baseAttributes[NSForegroundColorAttributeName] = color;
    }

    NSMutableAttributedString *attributedString = [[NSMutableAttributedString alloc] initWithString:equation
                                                                                         attributes:baseAttributes];

    if (!expressionOnly && !color) {
        NSRange currentEqualsRange = [equation rangeOfString:@"=" options:NSBackwardsSearch];
        if (currentEqualsRange.location != NSNotFound) {
            NSRange lhsRange = NSMakeRange(0, NSMaxRange(currentEqualsRange));
            [attributedString addAttribute:NSForegroundColorAttributeName
                                     value:[UIColor systemOrangeColor]
                                     range:lhsRange];
        }
    }

    NSArray<NSTextCheckingResult *> *superscriptMatches = [superscriptRegex matchesInString:attributedString.string
                                                                                    options:0
                                                                                      range:NSMakeRange(0, attributedString.string.length)];
    for (NSTextCheckingResult *match in superscriptMatches) {
        NSRange contentRange = [match rangeAtIndex:1];
        [attributedString addAttributes:@{
            NSFontAttributeName: scriptFont,
            NSBaselineOffsetAttributeName: superscriptOffset
        } range:contentRange];
    }

    NSArray<NSTextCheckingResult *> *subscriptMatches = [subscriptRegex matchesInString:attributedString.string
                                                                                options:0
                                                                                  range:NSMakeRange(0, attributedString.string.length)];
    for (NSTextCheckingResult *match in subscriptMatches) {
        NSRange contentRange = [match rangeAtIndex:1];
        [attributedString addAttributes:@{
            NSFontAttributeName: scriptFont,
            NSBaselineOffsetAttributeName: subscriptOffset
        } range:contentRange];
    }

    [attributedString.mutableString replaceOccurrencesOfString:@"<<"
                                                    withString:@""
                                                       options:0
                                                         range:NSMakeRange(0, attributedString.mutableString.length)];

    [attributedString.mutableString replaceOccurrencesOfString:@">>"
                                                    withString:@""
                                                       options:0
                                                         range:NSMakeRange(0, attributedString.mutableString.length)];

    return attributedString;
}

- (NSString *)parseExpression:(NSString *)expression {
    if (expression.length == 0) return @"";

    if ([expression isEqualToString:@"pi"] || [expression isEqualToString:@"exp(1)"]) return @"";
    expression = [expression stringByReplacingOccurrencesOfString:@"3.141592653589793238462643383279503" withString:@"π"];
    expression = [expression stringByReplacingOccurrencesOfString:@"2.718281828459045235360287471352662" withString:@"e"];

    if (specialBehavior == SpecialBehavior_radical && (![expression containsString:@"pow"] || ![expression containsString:@"/"])) {
        specialBehavior = SpecialBehavior_none;
    }
    if ([expression containsString:@"pow("] && [expression containsString:@")*("]) {
        specialBehavior = SpecialBehavior_scientificNotation;
    }
    if (specialBehavior == SpecialBehavior_logarithm && ![expression containsString:@"log("]) {
        specialBehavior = SpecialBehavior_none;
    }
    if ([expression containsString:@"log("]) {
        specialBehavior = SpecialBehavior_logarithm;
    }

    if ([expression containsString:@"pow("] && [expression containsString:@"1.0/"]) {
        NSArray *components = [expression componentsSeparatedByString:@",(1.0/"];
        if (components.count >= 2) {
            NSString *radicand = [components.firstObject componentsSeparatedByString:@"pow("].lastObject ?: @"";
            NSString *index = [components.lastObject stringByReplacingOccurrencesOfString:@"))" withString:@""];
            return [NSString stringWithFormat:@"%@√(%@)", superscript(index), radicand];
        }
    }

    switch (specialBehavior) {
        case SpecialBehavior_percent: {
            specialBehavior = SpecialBehavior_none;
            NSString *lhs = [expression componentsSeparatedByString:@"/"].firstObject ?: expression;
            lhs = [lhs stringByReplacingOccurrencesOfString:@"(" withString:@""];
            lhs = [lhs stringByReplacingOccurrencesOfString:@")" withString:@""];
            lhs = [NSString stringWithFormat:@"%@％", lhs];
            if ([lhs isEqualToString:@"0％"]) return @"";
            return lhs;
        }
        case SpecialBehavior_radical: {
            specialBehavior = SpecialBehavior_none;
            NSArray *components = [expression componentsSeparatedByString:@","];
            if (components.count >= 2) {
                NSString *radicand = [components.firstObject componentsSeparatedByString:@"("].lastObject ?: @"";
                if ([radicand isEqualToString:@"0"]) return @"";
                NSString *index = [components.lastObject componentsSeparatedByString:@"/"].lastObject ?: @"";
                index = [index stringByReplacingOccurrencesOfString:@")" withString:@""];
                if ([index isEqualToString:@"2"]) return [NSString stringWithFormat:@"√(%@)", radicand];
                if ([index isEqualToString:@"3"]) return [NSString stringWithFormat:@"∛(%@)", radicand];
                return [NSString stringWithFormat:@"%@√(%@)", superscript(index), radicand];
            }
            break;
        }
        case SpecialBehavior_reciprocal: {
            NSString *inner = [[expression componentsSeparatedByString:@"("].lastObject stringByReplacingOccurrencesOfString:@")" withString:@""] ?: expression;
            return [NSString stringWithFormat:@"%@>>-1>>", inner];
        }
        case SpecialBehavior_scientificNotation: {
            specialBehavior = SpecialBehavior_none;
            NSArray *components = [expression componentsSeparatedByString:@")*("];
            if (components.count >= 2) {
                NSString *coefficient = [components.lastObject stringByReplacingOccurrencesOfString:@")" withString:@""];
                NSString *exponent = [components.firstObject componentsSeparatedByString:@","].lastObject ?: @"";
                return [NSString stringWithFormat:@"%@×10%@", coefficient, superscript(exponent)];
            }
            break;
        }
        case SpecialBehavior_logarithm: {
            specialBehavior = SpecialBehavior_none;
            NSArray *components = [expression componentsSeparatedByString:@"log("];
            if (components.count >= 3) {
                NSString *base = [components.lastObject stringByReplacingOccurrencesOfString:@")" withString:@""];
                NSString *argument = [[components[1] componentsSeparatedByString:@"("].lastObject stringByReplacingOccurrencesOfString:@")/" withString:@""] ?: @"";
                return [NSString stringWithFormat:@"log%@(%@)", subscript(base), argument];
            }
            break;
        }
        default:
            break;
    }

    NSCharacterSet *validChars = [NSCharacterSet characterSetWithCharactersInString:@"abcdfghijklmnopqrstuvwxyz"];
    BOOL basicExpression = ([expression.lowercaseString rangeOfCharacterFromSet:validChars].location == NSNotFound);

    if (basicExpression) {
        expression = [expression stringByReplacingOccurrencesOfString:@"(" withString:@" "];
        expression = [expression stringByReplacingOccurrencesOfString:@")" withString:@" "];
        expression = [expression stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        expression = [expression stringByReplacingOccurrencesOfString:@"*" withString:@"×"];
        expression = [expression stringByReplacingOccurrencesOfString:@"/" withString:@"÷"];
    } else {
        NSArray *components = [expression componentsSeparatedByString:@"("];
        if (components.count >= 2) {
            NSString *head = components.firstObject;
            NSString *tail = components.lastObject;
            if ([head isEqualToString:@"exp"]) {
                expression = [NSString stringWithFormat:@"e%@", superscript([tail componentsSeparatedByString:@")"].firstObject ?: @"")];
            } else if ([head isEqualToString:@"pow"]) {
                NSArray *args = [tail componentsSeparatedByString:@","];
                if (args.count >= 2) {
                    NSString *base = args.firstObject ?: @"";
                    NSString *exponent = [[args.lastObject stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] stringByReplacingOccurrencesOfString:@")" withString:@""];
                    expression = [NSString stringWithFormat:@"%@%@", base, superscript(exponent)];
                }
            }

            for (NSString *trigFunction in @[@"sin", @"cos", @"tan"]) {
                if ([head containsString:trigFunction]) {
                    NSString *function = [head stringByReplacingOccurrencesOfString:@"d" withString:@""];
                    if ([head hasPrefix:@"a"]) {
                        function = [function substringFromIndex:1];
                        function = [NSString stringWithFormat:@"%@⁻¹", function];
                    }
                    expression = [NSString stringWithFormat:@"%@(%@", function, tail];
                }
            }
        }
    }

    return expression;
}

@end

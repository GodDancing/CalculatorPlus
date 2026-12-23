#import "UIImage+CalculatorPlus.h"

@implementation UIImage (CalculatorPlus)

+ (UIImage *)calc_systemImageNamed:(NSString *)name {
    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:20
                                                                                       weight:UIImageSymbolWeightMedium
                                                                                        scale:UIImageSymbolScaleMedium];
    return [UIImage systemImageNamed:name withConfiguration:config];
}

+ (UIImage *)calc_systemImageWithName:(NSString *)name {
    return [self calc_systemImageNamed:name];
}

@end

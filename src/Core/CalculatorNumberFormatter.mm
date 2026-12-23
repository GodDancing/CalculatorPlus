#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <substrate.h>
#import "NSBundle+CalculatorUnit.h"

static NSObject *cp_numberFormatterBridgedInit(id self, SEL _cmd, NSInteger maximumDigitCount) {
    struct objc_super superInfo = { self, [NSNumberFormatter class] };
    NSNumberFormatter *instance = ((id (*)(struct objc_super *, SEL))objc_msgSendSuper)(&superInfo, @selector(init));
    if (!instance) return nil;

    Ivar maxDigitsIvar = class_getInstanceVariable([instance class], "maximumDigitCount");
    if (maxDigitsIvar) {
        MSHookIvar<NSInteger>(instance, "maximumDigitCount") = maximumDigitCount;
    }
    Ivar allowSciIvar = class_getInstanceVariable([instance class], "allowScientific");
    if (allowSciIvar) {
        MSHookIvar<BOOL>(instance, "allowScientific") = YES;
    }

    instance.numberStyle = NSNumberFormatterDecimalStyle;
    NSBundle *bundle = [NSBundle calculator_mainBundle];
    NSString *localeError = [bundle localizedStringForKey:@"Error" value:@"Error" table:nil] ?: @"Error";

    instance.notANumberSymbol = localeError;
    instance.nilSymbol = localeError;
    instance.exponentSymbol = @"e";

    return instance;
}

__attribute__((constructor)) static void cp_init_CalculatorNumberFormatter(void) {
    Class cls = objc_getClass("Calculator.CalculatorNumberFormatter");
    if (!cls) return;

    class_addMethod(cls,
                    sel_getUid("initWithMaximumDigitCount:"),
                    (IMP)cp_numberFormatterBridgedInit,
                    "@@:q");
}

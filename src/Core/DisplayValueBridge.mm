#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <substrate.h>

extern "C" void writeSwiftString(NSString *, void *);
extern "C" NSString *swiftStringToNSString(void *);

static NSObject *cp_displayValueBridgedInit(id self, SEL _cmd, NSString *value, BOOL userEntered) {
    struct objc_super superInfo = { self, [[self class] superclass] };
    id instance = ((id (*)(struct objc_super *, SEL))objc_msgSendSuper)(&superInfo, @selector(init));
    if (!instance) return nil;

    Ivar valueIvar = class_getInstanceVariable([instance class], "value");
    if (!valueIvar) return nil;

    void *valuePtr = (char *)(__bridge void *)instance + ivar_getOffset(valueIvar);
    if (!valuePtr) return nil;

    writeSwiftString(value ?: @"", valuePtr);
    Ivar userEnteredIvar = class_getInstanceVariable([instance class], "userEntered");
    if (userEnteredIvar) {
        MSHookIvar<BOOL>(instance, "userEntered") = userEntered;
    }

    return instance;
}

static NSString *cp_getDisplayValue(id self, SEL _cmd) {
    Ivar valueIvar = class_getInstanceVariable([self class], "value");
    if (!valueIvar) return nil;

    void *valuePtr = (char *)(__bridge void *)self + ivar_getOffset(valueIvar);
    if (!valuePtr) return nil;

    return swiftStringToNSString(valuePtr);
}

static BOOL cp_getUserEntered(id self, SEL _cmd) {
    Ivar userEnteredIvar = class_getInstanceVariable([self class], "userEntered");
    if (!userEnteredIvar) return NO;
    return MSHookIvar<BOOL>(self, "userEntered");
}

static NSString *cp_displayValueDescription(id self, SEL _cmd) {
    NSString *value = cp_getDisplayValue(self, _cmd);
    BOOL userEntered = cp_getUserEntered(self, _cmd);
    return [NSString stringWithFormat:@"<DisplayValue: value=%@, userEntered=%@>", value, userEntered ? @"YES" : @"NO"];
}

__attribute__((constructor)) static void cp_init_DisplayValueBridge(void) {
    Class cls = objc_getClass("Calculator.DisplayValue");
    if (!cls) return;

    class_addMethod(cls, sel_getUid("initWithValue:userEntered:"), (IMP)cp_displayValueBridgedInit, "@@:@@B");
    class_addMethod(cls, sel_getUid("valueString"), (IMP)cp_getDisplayValue, "@@:");
    class_addMethod(cls, sel_getUid("isUserEntered"), (IMP)cp_getUserEntered, "B@:");
    class_addMethod(cls, sel_getUid("description"), (IMP)cp_displayValueDescription, "@@:");
}

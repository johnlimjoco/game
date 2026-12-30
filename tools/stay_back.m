// Loaded into the test copy of Godot only (tools/capture.sh): ignores every request to come to the
// front, so a hidden test never takes the keyboard from whatever the user is doing.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static void ignore(id self, SEL _cmd, ...) {}
static BOOL no(id self, SEL _cmd, ...) { return NO; }
static BOOL yes(id self, SEL _cmd, ...) { return YES; }
static void to_back(NSWindow *self, SEL _cmd, id sender) { [self orderBack:sender]; }

static void swap(Class c, SEL s, IMP with) {
	Method m = class_getInstanceMethod(c, s);
	if (m) {
		class_replaceMethod(c, s, with, method_getTypeEncoding(m));
	}
}

static OSStatus keep_type(const ProcessSerialNumber *psn, ProcessApplicationTransformState type) { return noErr; }
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *with, *was; } swaps[] = {
	{(const void *)keep_type, (const void *)TransformProcessType},
};

__attribute__((constructor)) static void stay_back(void) {
	swap([NSApplication class], @selector(activateIgnoringOtherApps:), (IMP)ignore);
	swap([NSApplication class], @selector(activate), (IMP)ignore);
	swap([NSApplication class], @selector(setActivationPolicy:), (IMP)yes);
	swap([NSRunningApplication class], @selector(activateWithOptions:), (IMP)no);
	swap([NSWindow class], @selector(makeKeyAndOrderFront:), (IMP)to_back);
	swap([NSWindow class], @selector(orderFrontRegardless), (IMP)ignore);
}

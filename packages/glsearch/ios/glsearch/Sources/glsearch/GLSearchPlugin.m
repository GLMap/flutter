#import "GLSearchPlugin.h"
#import "GLSearchFlutterNative.h"
@implementation GLSearchPlugin
+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    // Dart calls the SDK through the Objective-C runtime; the reference keeps the helper in the application.
    [GLSearchFlutterNative class];
}
@end

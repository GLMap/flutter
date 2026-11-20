#import "GLRoutePlugin.h"
#import "GLRouteFlutterNative.h"
@implementation GLRoutePlugin
+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    // Dart calls the SDK through the Objective-C runtime; the reference keeps the helper in the application.
    [GLRouteFlutterNative class];
}
@end

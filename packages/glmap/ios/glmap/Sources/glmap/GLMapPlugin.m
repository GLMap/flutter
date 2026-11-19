#import "GLMapPlugin.h"
#import "GLMapFlutterNative.h"
extern void GlobusFlutterMapRegister(void *registrar);
@implementation GLMapPlugin
+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    GlobusFlutterMapRegister((__bridge void *)registrar);
}
+ (GLMapView *)mapViewForId:(int64_t)viewId {
    return [GLMapFlutterNative mapViewForId:viewId];
}
@end

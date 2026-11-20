#import <GLMapCore/GLMapCore.h>
#import <GLRoute/GLRoute.h>

NS_ASSUME_NONNULL_BEGIN

/// Helpers the Dart layer calls through the Objective-C runtime.
@interface GLRouteFlutterNative : NSObject
/// The request as the routing engine receives it; empty for a request without points, where the SDK returns nil.
+ (NSString *)jsonOfRequest:(GLRouteRequest *)request;
/// The language of the instructions; empty when none is set, where the SDK returns nil.
+ (NSString *)localeOfRequest:(GLRouteRequest *)request;
/// Copies the points of a route as x, y pairs in internal map units; xy holds two values per point of the route.
+ (void)copyPointsOfRoute:(GLRoute *)route to:(double *)xy;
/// The height at an index of an elevation profile; NAN outside the profile.
+ (double)heightAtIndex:(uint32_t)index ofElevation:(GLRouteElevation *)elevation;
@end

NS_ASSUME_NONNULL_END

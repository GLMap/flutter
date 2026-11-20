#import "GLRouteFlutterNative.h"

@implementation GLRouteFlutterNative

+ (NSString *)jsonOfRequest:(GLRouteRequest *)request {
    return request.json ?: @"";
}

+ (NSString *)localeOfRequest:(GLRouteRequest *)request {
    return request.locale ?: @"";
}

+ (void)copyPointsOfRoute:(GLRoute *)route to:(double *)xy {
    __block double *next = xy;
    [route enumPointsFrom:0
                withBlock:^(GLMapPoint point, float height) {
                  *next++ = point.x;
                  *next++ = point.y;
                }];
}

+ (double)heightAtIndex:(uint32_t)index ofElevation:(GLRouteElevation *)elevation {
    // The SDK raises an exception outside the profile and does not tell its size.
    @try {
        return [elevation heightAtIndex:index];
    } @catch (NSException *exception) {
        return NAN;
    }
}

@end

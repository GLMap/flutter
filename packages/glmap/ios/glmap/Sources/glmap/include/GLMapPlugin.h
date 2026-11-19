#import <Flutter/Flutter.h>
#import <GLMap/GLMap.h>

@interface GLMapPlugin : NSObject<FlutterPlugin>
/// Returns the native map view of a Dart GLMapController by its nativeId, or nil once the widget is removed. Main thread only.
+ (nullable GLMapView *)mapViewForId:(int64_t)nativeId;
@end

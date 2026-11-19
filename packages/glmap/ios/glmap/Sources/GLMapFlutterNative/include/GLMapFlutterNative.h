#import <GLMap/GLMap.h>
#import <GLMapCore/GLMapCore.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^GLMapFlutterPointBlock)(CGPoint point);

/// Map view of the GLMap widget.
@interface GLMapFlutterView : GLMapView
/// Insets of the visible map area, in points.
@property(nonatomic, assign) UIEdgeInsets visibleInsets;
/// Called with the location of a tap in the view.
@property(nonatomic, copy, nullable) GLMapFlutterPointBlock onTap;
/// Called with the location of a long press when it begins.
@property(nonatomic, copy, nullable) GLMapFlutterPointBlock onLongPress;
/// The camera state, or nil before the view is on screen and has a size to convert with.
@property(nonatomic, readonly, nullable) GLMapViewState *visibleState;
/// Drops every block set on the view; they may belong to a Dart isolate that no longer exists.
- (void)clearBlocks;
@end

/// Raster tile source whose tile URLs come from {x}, {y}, {z} templates picked by tile position.
@interface GLMapFlutterRasterTileSource : GLMapRasterTileSource
- (nullable instancetype)initWithURLTemplates:(NSArray<NSString *> *)urlTemplates cachePath:(nullable NSString *)cachePath;
@end

/// Helpers the Dart layer calls through the Objective-C runtime. Main thread only.
@interface GLMapFlutterNative : NSObject
/// Returns the native map view of a GLMap widget by the nativeId of its controller.
+ (nullable GLMapFlutterView *)mapViewForId:(int64_t)nativeId;
+ (void)setMapView:(nullable GLMapFlutterView *)mapView forId:(int64_t)nativeId;
/// Vector objects of a marker layer near a point; distance is in points.
+ (NSArray<GLMapVectorObject *> *)objectsOfLayer:(GLMapMarkerLayer *)layer atMapView:(GLMapView *)mapView nearPoint:(GLMapPoint)point distance:(double)distance;
/// Replaces the vector objects of a marker layer.
+ (void)replaceObjects:(GLMapVectorObjectArray *)current ofLayer:(GLMapMarkerLayer *)layer with:(GLMapVectorObjectArray *)objects;
/// Renders an SVG Flutter asset; an empty tint keeps the original colours.
+ (nullable UIImage *)imageFromSvgAsset:(NSString *)asset scale:(double)scale tint:(GLMapColor)tint;
@end

NS_ASSUME_NONNULL_END

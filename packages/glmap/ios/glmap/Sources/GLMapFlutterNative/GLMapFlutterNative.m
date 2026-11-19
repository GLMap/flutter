#import "GLMapFlutterNative.h"
#import <Flutter/Flutter.h>

@implementation GLMapFlutterView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _visibleInsets = UIEdgeInsetsZero;
        __weak GLMapFlutterView *weakSelf = self;
        self.tapGestureBlock = ^(UIGestureRecognizer *recognizer) {
          GLMapFlutterView *view = weakSelf;
          if (view.onTap) view.onTap([recognizer locationInView:view]);
        };
        self.longPressGestureBlock = ^(UIGestureRecognizer *recognizer) {
          GLMapFlutterView *view = weakSelf;
          if (recognizer.state == UIGestureRecognizerStateBegan && view.onLongPress) view.onLongPress([recognizer locationInView:view]);
        };
    }
    return self;
}

- (void)setVisibleInsets:(UIEdgeInsets)visibleInsets {
    _visibleInsets = visibleInsets;
    __weak GLMapFlutterView *weakSelf = self;
    self.visibleMapInsetsProvider = ^UIEdgeInsets {
      GLMapFlutterView *view = weakSelf;
      return view ? view->_visibleInsets : UIEdgeInsetsZero;
    };
    [self invalidateVisibleMapInsets];
}

- (GLMapViewState *)visibleState {
    return self.window && !CGRectIsEmpty(self.bounds) ? self.state : nil;
}

- (void)clearBlocks {
    self.onTap = nil;
    self.onLongPress = nil;
    self.panGestureBlock = nil;
    self.bboxChangedBlock = nil;
    self.mapDidMoveBlock = nil;
    self.onMapCenterChangedByGesture = nil;
    self.onMapAngleChangedByGesture = nil;
    self.onMapZoomChangedByGesture = nil;
    self.onMapPitchChangedByGesture = nil;
    self.visibleTilesChangedBlock = nil;
    self.centerTileStateChangedBlock = nil;
}

@end

@implementation GLMapFlutterRasterTileSource {
    NSArray<NSString *> *_templates;
}

- (instancetype)initWithURLTemplates:(NSArray<NSString *> *)urlTemplates cachePath:(NSString *)cachePath {
    if ((self = [super initWithCachePath:cachePath])) {
        _templates = [urlTemplates copy];
    }
    return self;
}

- (NSURL *)urlForTilePos:(GLMapTilePos)pos {
    if (_templates.count == 0) return nil;
    NSString *url = _templates[(NSUInteger)(pos.x + pos.y) % _templates.count];
    url = [url stringByReplacingOccurrencesOfString:@"{x}" withString:[NSString stringWithFormat:@"%d", (int)pos.x]];
    url = [url stringByReplacingOccurrencesOfString:@"{y}" withString:[NSString stringWithFormat:@"%d", (int)pos.y]];
    url = [url stringByReplacingOccurrencesOfString:@"{z}" withString:[NSString stringWithFormat:@"%d", (int)pos.z]];
    return [NSURL URLWithString:url];
}

@end

@implementation GLMapFlutterNative

+ (NSMapTable<NSNumber *, GLMapFlutterView *> *)views {
    static NSMapTable<NSNumber *, GLMapFlutterView *> *views;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      views = [NSMapTable strongToWeakObjectsMapTable];
    });
    return views;
}

+ (GLMapFlutterView *)mapViewForId:(int64_t)nativeId {
    return [self.views objectForKey:@(nativeId)];
}

+ (void)setMapView:(GLMapFlutterView *)mapView forId:(int64_t)nativeId {
    if (mapView)
        [self.views setObject:mapView forKey:@(nativeId)];
    else
        [self.views removeObjectForKey:@(nativeId)];
}

+ (NSArray<GLMapVectorObject *> *)objectsOfLayer:(GLMapMarkerLayer *)layer atMapView:(GLMapView *)mapView nearPoint:(GLMapPoint)point distance:(double)distance {
    NSMutableArray<GLMapVectorObject *> *result = [NSMutableArray array];
    for (id object in [layer objectsAtMapView:mapView nearPoint:&point distance:distance])
        if ([object isKindOfClass:GLMapVectorObject.class]) [result addObject:object];
    return result;
}

+ (void)replaceObjects:(GLMapVectorObjectArray *)current ofLayer:(GLMapMarkerLayer *)layer with:(GLMapVectorObjectArray *)objects {
    [layer add:objects.array remove:current.array animated:NO completion:nil];
}

+ (UIImage *)imageFromSvgAsset:(NSString *)asset scale:(double)scale tint:(GLMapColor)tint {
    NSString *path = [NSBundle.mainBundle pathForResource:[FlutterDartProject lookupKeyForAsset:asset] ofType:nil];
    return path ? [GLMapVectorImageFactory.sharedFactory imageFromSvg:path withScale:scale andTintColor:tint] : nil;
}

@end

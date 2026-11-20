#import <GLMapCore/GLMapCore.h>
#import <GLSearch/GLSearch.h>

NS_ASSUME_NONNULL_BEGIN

/// Helpers the Dart layer calls through the Objective-C runtime: the SDK offers most of them as categories of Core classes.
@interface GLSearchFlutterNative : NSObject
/// Limits a search to an area.
+ (void)setBBox:(GLMapBBox)bbox ofSearch:(GLSearch *)search;
/// Creates a text filter; a negative tagSetMask stands for the default tag sets.
+ (GLSearchFilter *)filterWithQuery:(NSString *)query tagSetMask:(NSInteger)tagSetMask;
/// Creates a filter of the value of one tag.
+ (GLSearchFilter *)filterWithValue:(NSString *)value ofTag:(NSString *)tag;
/// The map object of the visible label nearest to a point of the view; the point and the distance are in points.
+ (nullable GLMapVectorObject *)mapObjectNearPoint:(CGPoint)point inState:(GLMapViewState *)state maxDistance:(double)maxDistance;
/// Relations near a map point; the distance is in points.
+ (nullable NSArray<GLMapVectorObject *> *)relationsNearPoint:(GLMapPoint)point
                                                      inState:(GLMapViewState *)state
                                                  maxDistance:(double)maxDistance
                                                      filters:(nullable NSArray<GLSearchFilter *> *)filters;
+ (nullable GLMapVectorObjectArray *)visiblePolygonFragmentsOf:(GLMapVectorObject *)object inState:(GLMapViewState *)state;
+ (nullable GLSearchCategory *)searchCategoryOf:(GLMapVectorObject *)object;
+ (NSInteger)geometryKindOf:(GLMapVectorObject *)object;
+ (nullable NSArray<GLMapValue *> *)searchTypesOf:(GLMapVectorObject *)object;
+ (nullable GLMapValue *)searchSecondaryTextOf:(GLMapVectorObject *)object;
+ (nullable GLMapValue *)addressOf:(GLMapVectorObject *)object style:(GLSearchAddressStyle)style localeSettings:(GLMapLocaleSettings *)localeSettings;
+ (nullable NSArray<GLMapValue *> *)localizedAddressNamesOf:(GLMapVectorObject *)object localeSettings:(GLMapLocaleSettings *)localeSettings;
+ (nullable NSDictionary<NSNumber *, GLMapValue *> *)matchedCategoryTagsOf:(GLMapVectorObject *)object;
/// The lines of a relation glued in travel direction; nil when the object is not a relation.
+ (nullable GLMapVectorObject *)loadMergedLinesOf:(GLMapVectorObject *)relation forward:(BOOL)isForward inMap:(nullable GLMapInfo *)map;
/// The stops of a route relation in route order; nil when the object is not a relation.
+ (nullable GLMapVectorObjectArray *)loadStopsOf:(GLMapVectorObject *)relation inMap:(nullable GLMapInfo *)map;
@end

NS_ASSUME_NONNULL_END

#import "GLSearchFlutterNative.h"

/// The setter the SDK implements. The one its header declares only stores the value.
@interface GLSearch (GLSearchFlutterNative)
- (void)setBBox:(GLMapBBox)bbox;
@end

@implementation GLSearchFlutterNative

+ (void)setBBox:(GLMapBBox)bbox ofSearch:(GLSearch *)search {
    if ([search respondsToSelector:@selector(setBBox:)]) [search setBBox:bbox];
    else search.bbox = bbox;
}

+ (GLSearchFilter *)filterWithQuery:(NSString *)query tagSetMask:(NSInteger)tagSetMask {
    return tagSetMask < 0 ? [[GLSearchFilter alloc] initWithQuery:query] : [[GLSearchFilter alloc] initWithQuery:query tagSetMask:(GLSearchTagSetMask)tagSetMask];
}

+ (GLSearchFilter *)filterWithValue:(NSString *)value ofTag:(NSString *)tag {
    return [[GLSearchFilter alloc] initWithQuery:value tag:tag];
}

+ (GLMapVectorObject *)mapObjectNearPoint:(CGPoint)point inState:(GLMapViewState *)state maxDistance:(double)maxDistance {
    return [state mapObjectAt:point maxDistance:maxDistance];
}

+ (NSArray<GLMapVectorObject *> *)relationsNearPoint:(GLMapPoint)point
                                             inState:(GLMapViewState *)state
                                         maxDistance:(double)maxDistance
                                             filters:(NSArray<GLSearchFilter *> *)filters {
    return [state relationsNearPoint:point maxDistance:maxDistance withFilters:filters];
}

+ (GLMapVectorObjectArray *)visiblePolygonFragmentsOf:(GLMapVectorObject *)object inState:(GLMapViewState *)state {
    return [state loadVisiblePolygonsOf:object];
}

+ (GLSearchCategory *)searchCategoryOf:(GLMapVectorObject *)object {
    return object.searchCategory;
}

+ (NSInteger)geometryKindOf:(GLMapVectorObject *)object {
    return object.searchGeometryKind;
}

+ (NSArray<GLMapValue *> *)searchTypesOf:(GLMapVectorObject *)object {
    return object.searchTypes;
}

+ (GLMapValue *)searchSecondaryTextOf:(GLMapVectorObject *)object {
    return object.searchSecondaryText;
}

+ (GLMapValue *)addressOf:(GLMapVectorObject *)object style:(GLSearchAddressStyle)style localeSettings:(GLMapLocaleSettings *)localeSettings {
    return [object addressWithStyle:style localeSettings:localeSettings];
}

+ (NSArray<GLMapValue *> *)localizedAddressNamesOf:(GLMapVectorObject *)object localeSettings:(GLMapLocaleSettings *)localeSettings {
    return [object localizedAddressNames:localeSettings];
}

+ (NSDictionary<NSNumber *, GLMapValue *> *)matchedCategoryTagsOf:(GLMapVectorObject *)object {
    return [object matchedCategoryTags];
}

+ (GLMapVectorObject *)loadMergedLinesOf:(GLMapVectorObject *)relation forward:(BOOL)isForward inMap:(GLMapInfo *)map {
    return [relation isKindOfClass:GLMapVectorRelation.class] ? [(GLMapVectorRelation *)relation loadMergedLines:isForward inMap:map] : nil;
}

+ (GLMapVectorObjectArray *)loadStopsOf:(GLMapVectorObject *)relation inMap:(GLMapInfo *)map {
    return [relation isKindOfClass:GLMapVectorRelation.class] ? [(GLMapVectorRelation *)relation loadStopsInMap:map] : nil;
}

@end

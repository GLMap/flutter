#import "GLMapCoreNative.h"
#import <Flutter/Flutter.h>

/// Defined in Swift, where the SDK's activation convenience finds its resource bundle.
extern bool GlobusFlutterCoreActivate(const char *apiKey);

/// The cancellation flag of a tile caching request.
@interface GLMapCoreTileRequest : NSObject
@property(atomic, assign) BOOL cancelled;
@end

@implementation GLMapCoreTileRequest
@end

@implementation GLMapCoreNative

static NSString *activatedKey;

+ (BOOL)activateWithApiKey:(NSString *)apiKey {
    if ([apiKey isEqualToString:activatedKey]) return YES;
    const char *key = apiKey.UTF8String;
    if (!key || !GlobusFlutterCoreActivate(key)) return NO;
    activatedKey = [apiKey copy];
    return YES;
}

+ (BOOL)isActivated {
    @try {
        return GLMapManager.sharedManager != nil;
    } @catch (NSException *exception) {
        return NO;
    }
}

+ (NSError *)addDataSet:(GLMapInfoDataSet)dataSet path:(NSString *)path bbox:(GLMapBBox)bbox {
    return GLMapNSErrorFromError([GLMapManager.sharedManager addDataSet:dataSet path:path bbox:bbox]);
}

+ (void)requestElevationAtPoint:(GLMapGeoPoint)point completion:(GLMapFloatBlock)completion {
    [GLMapManager.sharedManager elevationAtPoint:point completion:completion];
}

+ (id)cacheTiles:(NSArray<NSNumber *> *)tiles progress:(GLMapCoreTileBlock)progress {
    GLMapCoreTileRequest *request = [GLMapCoreTileRequest new];
    [GLMapManager.sharedManager cacheTiles:tiles
                             progressBlock:^BOOL(uint64_t tile, NSError *error) {
                               if (request.cancelled) return NO;
                               progress(tile, error);
                               return YES;
                             }];
    return request;
}

+ (void)cancelTiles:(id)request {
    ((GLMapCoreTileRequest *)request).cancelled = YES;
}

+ (id)observeStates:(GLMapCoreInfoBlock)states tasks:(GLMapCoreTaskBlock)tasks {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    NSMutableArray *observers = [NSMutableArray array];
    [observers addObject:[center addObserverForName:kGLMapInfoStateChanged
                                             object:nil
                                              queue:nil
                                         usingBlock:^(NSNotification *note) {
                                           if ([note.object isKindOfClass:GLMapInfo.class]) states(note.object);
                                         }]];
    NSArray<NSString *> *names = @[kGLMapDownloadTaskStarted, kGLMapDownloadTaskProgress, kGLMapDownloadTaskFinished];
    for (NSInteger event = 0; event < (NSInteger)names.count; event++) {
        [observers addObject:[center addObserverForName:names[event]
                                                 object:nil
                                                  queue:nil
                                             usingBlock:^(NSNotification *note) {
                                               if ([note.object isKindOfClass:GLMapDownloadTask.class]) tasks(event, note.object);
                                             }]];
    }
    return observers;
}

+ (void)removeObserver:(id)observer {
    for (id item in (NSArray *)observer) [NSNotificationCenter.defaultCenter removeObserver:item];
}

+ (NSString *)pathForAsset:(NSString *)asset {
    return [NSBundle.mainBundle pathForResource:[FlutterDartProject lookupKeyForAsset:asset] ofType:nil];
}

+ (NSString *)defaultStylePath {
    return self.isActivated ? [GLMapManager.sharedManager.resourcesBundle pathForResource:@"DefaultStyle" ofType:@"bundle"] : nil;
}

+ (UIImage *)imageWithData:(NSData *)data scale:(double)scale {
    return [UIImage imageWithData:data scale:scale];
}

+ (UIImage *)imageWithRGBA:(NSData *)rgba width:(NSInteger)width height:(NSInteger)height scale:(double)scale {
    if (width <= 0 || height <= 0 || rgba.length < (NSUInteger)(width * height * 4)) return nil;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)rgba);
    CGImageRef image = CGImageCreate(width, height, 8, 32, width * 4, space, kCGBitmapByteOrderDefault | kCGImageAlphaPremultipliedLast, provider, NULL, false,
                                     kCGRenderingIntentDefault);
    UIImage *result = image ? [UIImage imageWithCGImage:image scale:scale orientation:UIImageOrientationUp] : nil;
    CGImageRelease(image);
    CGDataProviderRelease(provider);
    CGColorSpaceRelease(space);
    return result;
}

+ (NSData *)pngData:(UIImage *)image {
    return UIImagePNGRepresentation(image);
}

+ (CGSize)imageSize:(UIImage *)image {
    return image.size;
}

+ (double)imageScale:(UIImage *)image {
    return image.scale;
}

@end

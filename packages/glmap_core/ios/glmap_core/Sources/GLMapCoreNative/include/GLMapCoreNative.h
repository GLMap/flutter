#import <GLMapCore/GLMapCore.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^GLMapCoreInfoBlock)(GLMapInfo *info);
/// A download task event: 0 started, 1 progress, 2 finished.
typedef void (^GLMapCoreTaskBlock)(NSInteger event, GLMapDownloadTask *task);
typedef void (^GLMapCoreTileBlock)(uint64_t tile, NSError *_Nullable error);

/// Helpers the Dart layer calls through the Objective-C runtime. Main thread only.
@interface GLMapCoreNative : NSObject
/// Activates the SDK with the resources bundled with its Swift package; a repeated call with the same key does nothing.
+ (BOOL)activateWithApiKey:(NSString *)apiKey;
/// Whether the SDK has a shared manager; using it before activation raises an exception.
+ (BOOL)isActivated;
/// Adds a data set file; nil on success.
+ (nullable NSError *)addDataSet:(GLMapInfoDataSet)dataSet path:(NSString *)path bbox:(GLMapBBox)bbox;
+ (void)requestElevationAtPoint:(GLMapGeoPoint)point completion:(GLMapFloatBlock)completion;
/// Caches tiles, reporting each one, until the returned request is passed to cancelTiles:.
+ (id)cacheTiles:(NSArray<NSNumber *> *)tiles progress:(GLMapCoreTileBlock)progress;
+ (void)cancelTiles:(id)request;
/// Forwards map state and download task notifications until the returned observer is passed to removeObserver:.
+ (id)observeStates:(GLMapCoreInfoBlock)states tasks:(GLMapCoreTaskBlock)tasks;
+ (void)removeObserver:(id)observer;
/// Bundle path of a Flutter asset file or directory.
+ (nullable NSString *)pathForAsset:(NSString *)asset;
/// Directory of the SDK's bundled default style.
+ (nullable NSString *)defaultStylePath;
+ (nullable UIImage *)imageWithData:(NSData *)data scale:(double)scale;
/// Creates an image from premultiplied RGBA bytes.
+ (nullable UIImage *)imageWithRGBA:(NSData *)rgba width:(NSInteger)width height:(NSInteger)height scale:(double)scale;
+ (nullable NSData *)pngData:(UIImage *)image;
+ (CGSize)imageSize:(UIImage *)image;
+ (double)imageScale:(UIImage *)image;
@end

NS_ASSUME_NONNULL_END

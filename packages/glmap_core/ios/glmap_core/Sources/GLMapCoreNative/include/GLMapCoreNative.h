#import <GLMapCore/GLMapCore.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Helpers the Dart layer calls through the Objective-C runtime. Main thread only.
@interface GLMapCoreNative : NSObject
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

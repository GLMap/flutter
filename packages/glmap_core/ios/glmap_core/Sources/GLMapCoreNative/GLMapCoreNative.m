#import "GLMapCoreNative.h"
#import <Flutter/Flutter.h>

@implementation GLMapCoreNative

+ (NSString *)pathForAsset:(NSString *)asset {
    return [NSBundle.mainBundle pathForResource:[FlutterDartProject lookupKeyForAsset:asset] ofType:nil];
}

+ (NSString *)defaultStylePath {
    return [GLMapManager.sharedManager.resourcesBundle pathForResource:@"DefaultStyle" ofType:@"bundle"];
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

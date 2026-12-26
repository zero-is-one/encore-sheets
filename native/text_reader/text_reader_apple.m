#import "text_reader.h"

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <Vision/Vision.h>

#include <stdlib.h>
#include <string.h>

// Adds each word of |line| to |out|. Vision finds lines; where a word is in
// one, it says when asked.
static void AddWords(VNRecognizedTextObservation *line, int32_t width,
                     int32_t height, NSMutableString *out) {
  VNRecognizedText *best = [line topCandidates:1].firstObject;
  if (best == nil) return;
  NSString *text = best.string;
  NSCharacterSet *space = NSCharacterSet.whitespaceAndNewlineCharacterSet;
  NSUInteger at = 0;
  while (at < text.length) {
    if ([space characterIsMember:[text characterAtIndex:at]]) {
      at++;
      continue;
    }
    NSUInteger end = at;
    while (end < text.length &&
           ![space characterIsMember:[text characterAtIndex:end]]) {
      end++;
    }
    NSRange range = NSMakeRange(at, end - at);
    VNRectangleObservation *found = [best boundingBoxForRange:range error:nil];
    // Fractions of the picture, from its bottom left corner.
    CGRect box = found != nil ? found.boundingBox : line.boundingBox;
    [out appendFormat:@"%f\t%f\t%f\t%f\t%d\t%@\n", CGRectGetMinX(box) * width,
                      (1 - CGRectGetMaxY(box)) * height,
                      CGRectGetMaxX(box) * width,
                      (1 - CGRectGetMinY(box)) * height,
                      (int)(best.confidence * 100),
                      [text substringWithRange:range]];
    at = end;
  }
}

char *encore_text_read(const uint8_t *gray, int32_t width, int32_t height) {
  if (gray == NULL || width <= 0 || height <= 0) return NULL;
  @autoreleasepool {
    CGColorSpaceRef space = CGColorSpaceCreateDeviceGray();
    NSData *pixels = [NSData dataWithBytes:gray
                                    length:(NSUInteger)width * height];
    CGDataProviderRef provider =
        CGDataProviderCreateWithCFData((__bridge CFDataRef)pixels);
    CGImageRef image = CGImageCreate(
        width, height, 8, 8, width, space, (CGBitmapInfo)kCGImageAlphaNone,
        provider, NULL, false, kCGRenderingIntentDefault);
    CGDataProviderRelease(provider);
    CGColorSpaceRelease(space);
    if (image == NULL) return NULL;

    VNRecognizeTextRequest *request = [[VNRecognizeTextRequest alloc] init];
    request.recognitionLevel = VNRequestTextRecognitionLevelAccurate;
    if (@available(iOS 16.0, macOS 13.0, *)) {
      request.automaticallyDetectsLanguage = YES;
    }
    VNImageRequestHandler *handler =
        [[VNImageRequestHandler alloc] initWithCGImage:image options:@{}];
    BOOL read = [handler performRequests:@[ request ] error:nil];
    CGImageRelease(image);
    if (!read) return NULL;

    NSMutableString *out = [NSMutableString string];
    for (VNRecognizedTextObservation *line in request.results) {
      AddWords(line, width, height, out);
    }
    return strdup(out.UTF8String);
  }
}

void encore_text_free(char *text) { free(text); }

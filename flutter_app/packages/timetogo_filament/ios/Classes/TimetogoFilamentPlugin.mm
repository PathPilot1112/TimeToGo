#import "TimetogoFilamentPlugin.h"
#import <CoreVideo/CoreVideo.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>

#include "../../src/ffi_bridge.h"

@interface TtgIosRenderSession : NSObject <FlutterTexture>
@property(nonatomic, assign) int64_t textureId;
@property(nonatomic, assign) void* nativeHandle;
@property(nonatomic, assign) CVPixelBufferRef pixelBuffer;
@property(nonatomic, strong) CAMetalLayer* metalLayer;
@property(nonatomic, strong) CADisplayLink* displayLink;
@property(nonatomic, weak) NSObject<FlutterTextureRegistry>* registry;
@end

@implementation TtgIosRenderSession

- (instancetype)initWithWidth:(int32_t)width
                       height:(int32_t)height
                      backend:(int32_t)backend
                     registry:(NSObject<FlutterTextureRegistry>*)registry {
  self = [super init];
  if (self) {
    _registry = registry;
    [self recreatePixelBufferWithWidth:width height:height];

    _metalLayer = [CAMetalLayer layer];
    _metalLayer.device = MTLCreateSystemDefaultDevice();
    _metalLayer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    _metalLayer.drawableSize = CGSizeMake(width, height);

    // Preferred Metal backend (code 3) on iOS
    _nativeHandle = ttg_create_engine((__bridge void*)_metalLayer, (uint32_t)width, (uint32_t)height, backend == 0 ? 3 : backend);

    _displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(onDisplayLink:)];
    [_displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
  }
  return self;
}

- (void)recreatePixelBufferWithWidth:(int32_t)width height:(int32_t)height {
  if (_pixelBuffer) {
    CVPixelBufferRelease(_pixelBuffer);
    _pixelBuffer = NULL;
  }
  NSDictionary* attrs = @{
    (id)kCVPixelBufferCGImageCompatibilityKey : @YES,
    (id)kCVPixelBufferCGBitmapContextCompatibilityKey : @YES,
    (id)kCVPixelBufferMetalCompatibilityKey : @YES,
    (id)kCVPixelBufferIOSurfacePropertiesKey : @{},
  };
  CVPixelBufferCreate(
      kCFAllocatorDefault,
      (size_t)MAX(width, 1),
      (size_t)MAX(height, 1),
      kCVPixelFormatType_32BGRA,
      (__bridge CFDictionaryRef)attrs,
      &_pixelBuffer);
}

- (void)onDisplayLink:(CADisplayLink*)link {
  (void)link;
  if (_textureId > 0 && _registry) {
    [_registry textureFrameAvailable:_textureId];
  }
}

- (CVPixelBufferRef)copyPixelBuffer {
  if (_pixelBuffer) {
    CVPixelBufferRetain(_pixelBuffer);
  }
  return _pixelBuffer;
}

- (void)resizeWidth:(int32_t)width height:(int32_t)height {
  [self recreatePixelBufferWithWidth:width height:height];
  _metalLayer.drawableSize = CGSizeMake(MAX(width, 1), MAX(height, 1));
  if (_nativeHandle) {
    ttg_resize_viewport(_nativeHandle, (uint32_t)MAX(width, 1), (uint32_t)MAX(height, 1));
  }
}

- (void)pause {
  _displayLink.paused = YES;
  if (_nativeHandle) ttg_pause_engine(_nativeHandle);
}

- (void)resume {
  _displayLink.paused = NO;
  if (_nativeHandle) ttg_resume_engine(_nativeHandle);
}

- (void)disposeSession {
  [_displayLink invalidate];
  _displayLink = nil;
  if (_nativeHandle) {
    ttg_destroy_engine(_nativeHandle);
    _nativeHandle = NULL;
  }
  if (_pixelBuffer) {
    CVPixelBufferRelease(_pixelBuffer);
    _pixelBuffer = NULL;
  }
  _metalLayer = nil;
}

- (void)dealloc {
  [self disposeSession];
}
@end

@interface TimetogoFilamentPlugin ()
@property(nonatomic, weak) NSObject<FlutterTextureRegistry>* textureRegistry;
@property(nonatomic, strong) NSMutableDictionary<NSNumber*, TtgIosRenderSession*>* sessions;
@end

@implementation TimetogoFilamentPlugin

+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar>*)registrar {
  FlutterMethodChannel* channel =
      [FlutterMethodChannel methodChannelWithName:@"com.timetogo/filament"
                                  binaryMessenger:[registrar messenger]];
  TimetogoFilamentPlugin* instance = [[TimetogoFilamentPlugin alloc] init];
  instance.textureRegistry = [registrar textures];
  instance.sessions = [NSMutableDictionary dictionary];
  [registrar addMethodCallDelegate:instance channel:channel];
  [registrar addApplicationDelegate:instance];
}

- (void)handleMethodCall:(FlutterMethodCall*)call result:(FlutterResult)result {
  NSDictionary* args = [call.arguments isKindOfClass:[NSDictionary class]] ? call.arguments : @{};
  if ([@"createRenderer" isEqualToString:call.method]) {
    int32_t w = MAX([args[@"width"] intValue], 1);
    int32_t h = MAX([args[@"height"] intValue], 1);
    int32_t backend = [args[@"backend"] intValue];

    TtgIosRenderSession* session = [[TtgIosRenderSession alloc] initWithWidth:w height:h backend:backend registry:self.textureRegistry];
    int64_t tid = [self.textureRegistry registerTexture:session];
    session.textureId = tid;
    self.sessions[@(tid)] = session;

    char errBuf[512] = {0};
    ttg_copy_last_error(session.nativeHandle, errBuf, sizeof(errBuf));
    result(@{
      @"textureId" : @(tid),
      @"nativeHandle" : @((int64_t)session.nativeHandle),
      @"diagnostic" : [NSString stringWithUTF8String:errBuf],
    });
  } else if ([@"resizeRenderer" isEqualToString:call.method]) {
    NSNumber* tid = args[@"textureId"];
    TtgIosRenderSession* session = self.sessions[tid];
    if (!session) {
      result([FlutterError errorWithCode:@"NO_SESSION" message:@"Renderer session not found." details:nil]);
      return;
    }
    [session resizeWidth:MAX([args[@"width"] intValue], 1) height:MAX([args[@"height"] intValue], 1)];
    result(@YES);
  } else if ([@"pauseRenderer" isEqualToString:call.method]) {
    TtgIosRenderSession* session = self.sessions[args[@"textureId"]];
    [session pause];
    result(@YES);
  } else if ([@"resumeRenderer" isEqualToString:call.method]) {
    TtgIosRenderSession* session = self.sessions[args[@"textureId"]];
    [session resume];
    result(@YES);
  } else if ([@"disposeRenderer" isEqualToString:call.method]) {
    NSNumber* tid = args[@"textureId"];
    TtgIosRenderSession* session = self.sessions[tid];
    if (session) {
      [self.textureRegistry unregisterTexture:tid.longLongValue];
      [session disposeSession];
      [self.sessions removeObjectForKey:tid];
    }
    result(@YES);
  } else {
    result(FlutterMethodNotImplemented);
  }
}

- (void)applicationWillResignActive:(UIApplication*)application {
  (void)application;
  for (TtgIosRenderSession* s in self.sessions.allValues) [s pause];
}

- (void)applicationDidBecomeActive:(UIApplication*)application {
  (void)application;
  for (TtgIosRenderSession* s in self.sessions.allValues) [s resume];
}

- (void)applicationWillTerminate:(UIApplication*)application {
  (void)application;
  for (NSNumber* tid in [self.sessions.allKeys copy]) {
    TtgIosRenderSession* s = self.sessions[tid];
    [self.textureRegistry unregisterTexture:tid.longLongValue];
    [s disposeSession];
    [self.sessions removeObjectForKey:tid];
  }
}

@end

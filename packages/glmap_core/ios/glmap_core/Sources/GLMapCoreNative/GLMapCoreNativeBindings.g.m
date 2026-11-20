#include <stdint.h>
#import <Foundation/Foundation.h>
#import <objc/message.h>
#import "include/GLMapCoreNative.h"

#if !__has_feature(objc_arc)
#error "This file must be compiled with ARC enabled"
#endif

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wundeclared-selector"

typedef struct {
  int64_t version;
  void* (*newWaiter)(void);
  void (*awaitWaiter)(void*);
  void* (*currentIsolate)(void);
  void (*enterIsolate)(void*);
  void (*exitIsolate)(void);
  int64_t (*getMainPortId)(void);
  bool (*getCurrentThreadOwnsIsolate)(int64_t);
  void (*invokeListenerPortBlock)(int64_t port, void*);
  void (*invokeBlockingPortBlock)(int64_t port, void*, void*);
} DOBJC_Context;

id objc_retainBlock(id);

#define BLOCKING_BLOCK_IMPL(ctx, TYPE, SIG, INVOKE_DIRECT, INVOKE_LISTENER)    \
  assert(ctx->version >= 1);                                                   \
  void* targetIsolate = ctx->currentIsolate();                                 \
  int64_t targetPort = ctx->getMainPortId == NULL ? 0 : ctx->getMainPortId();  \
  __block __weak TYPE weakSelfBlock = nil;                                     \
  TYPE strongSelfBlock = [SIG {                                                \
    void* currentIsolate = ctx->currentIsolate();                              \
    bool mayEnterIsolate =                                                     \
        currentIsolate == NULL &&                                              \
        ctx->getCurrentThreadOwnsIsolate != NULL &&                            \
        ctx->getCurrentThreadOwnsIsolate(targetPort);                          \
    if (currentIsolate == targetIsolate || mayEnterIsolate) {                  \
      if (mayEnterIsolate) {                                                   \
        ctx->enterIsolate(targetIsolate);                                      \
      }                                                                        \
      INVOKE_DIRECT;                                                           \
      if (mayEnterIsolate) {                                                   \
        ctx->exitIsolate();                                                    \
      }                                                                        \
    } else {                                                                   \
      void* waiter = ctx->newWaiter();                                         \
      TYPE selfRetain = [weakSelfBlock copy];                                  \
      INVOKE_LISTENER;                                                         \
      ctx->awaitWaiter(waiter);                                                \
      (void)selfRetain;                                                        \
    }                                                                          \
  } copy];                                                                     \
  weakSelfBlock = strongSelfBlock;                                             \
  return strongSelfBlock;


__attribute__((visibility("default")))
@interface _x86rn5_BlockArgs_xtuoz7 : NSObject
@property (copy) id block;
@property (strong) id arg0;
@end
@implementation _x86rn5_BlockArgs_xtuoz7
@end

typedef void  (^_ListenerTrampoline)(id arg0);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline _x86rn5_wrapListenerBlock_xtuoz7(
    int64_t port, DOBJC_Context* ctx) NS_RETURNS_RETAINED {
  __block __weak _ListenerTrampoline weakSelfBlock = nil;
  _ListenerTrampoline strongSelfBlock = [^void(id arg0) {
    @autoreleasepool {
      _x86rn5_BlockArgs_xtuoz7* args = [[_x86rn5_BlockArgs_xtuoz7 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      ctx->invokeListenerPortBlock(port, (__bridge_retained void*)args);
    }
  } copy];
  weakSelfBlock = strongSelfBlock;
  return strongSelfBlock;
}

typedef void  (^_BlockingTrampoline)(void * waiter, id arg0);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline _x86rn5_wrapBlockingBlock_xtuoz7(int64_t port, DOBJC_Context* ctx,
    void (*directInvoke)(void*)) NS_RETURNS_RETAINED {
  BLOCKING_BLOCK_IMPL(ctx, _ListenerTrampoline, ^void(id arg0), {
    @autoreleasepool {
      _x86rn5_BlockArgs_xtuoz7* args = [[_x86rn5_BlockArgs_xtuoz7 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      directInvoke((__bridge_retained void*)args);
    }
  }, {
    @autoreleasepool {
      _x86rn5_BlockArgs_xtuoz7* args = [[_x86rn5_BlockArgs_xtuoz7 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      ctx->invokeBlockingPortBlock(port, (__bridge_retained void*)args, waiter);
    }
  });
}

__attribute__((visibility("default")))
@interface _x86rn5_BlockArgs_rnu2c5 : NSObject
@property (copy) id block;
@property (strong) id arg0;
@property BOOL arg1;
@property (strong) id arg2;
@end
@implementation _x86rn5_BlockArgs_rnu2c5
@end

typedef void  (^_ListenerTrampoline_1)(id arg0, BOOL arg1, id arg2);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_1 _x86rn5_wrapListenerBlock_rnu2c5(
    int64_t port, DOBJC_Context* ctx) NS_RETURNS_RETAINED {
  __block __weak _ListenerTrampoline_1 weakSelfBlock = nil;
  _ListenerTrampoline_1 strongSelfBlock = [^void(id arg0, BOOL arg1, id arg2) {
    @autoreleasepool {
      _x86rn5_BlockArgs_rnu2c5* args = [[_x86rn5_BlockArgs_rnu2c5 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      args.arg2 = arg2;
      ctx->invokeListenerPortBlock(port, (__bridge_retained void*)args);
    }
  } copy];
  weakSelfBlock = strongSelfBlock;
  return strongSelfBlock;
}

typedef void  (^_BlockingTrampoline_1)(void * waiter, id arg0, BOOL arg1, id arg2);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_1 _x86rn5_wrapBlockingBlock_rnu2c5(int64_t port, DOBJC_Context* ctx,
    void (*directInvoke)(void*)) NS_RETURNS_RETAINED {
  BLOCKING_BLOCK_IMPL(ctx, _ListenerTrampoline_1, ^void(id arg0, BOOL arg1, id arg2), {
    @autoreleasepool {
      _x86rn5_BlockArgs_rnu2c5* args = [[_x86rn5_BlockArgs_rnu2c5 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      args.arg2 = arg2;
      directInvoke((__bridge_retained void*)args);
    }
  }, {
    @autoreleasepool {
      _x86rn5_BlockArgs_rnu2c5* args = [[_x86rn5_BlockArgs_rnu2c5 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      args.arg2 = arg2;
      ctx->invokeBlockingPortBlock(port, (__bridge_retained void*)args, waiter);
    }
  });
}

__attribute__((visibility("default")))
@interface _x86rn5_BlockArgs_1kva9v1 : NSObject
@property (copy) id block;
@property long arg0;
@property (strong) id arg1;
@end
@implementation _x86rn5_BlockArgs_1kva9v1
@end

typedef void  (^_ListenerTrampoline_2)(long arg0, id arg1);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_2 _x86rn5_wrapListenerBlock_1kva9v1(
    int64_t port, DOBJC_Context* ctx) NS_RETURNS_RETAINED {
  __block __weak _ListenerTrampoline_2 weakSelfBlock = nil;
  _ListenerTrampoline_2 strongSelfBlock = [^void(long arg0, id arg1) {
    @autoreleasepool {
      _x86rn5_BlockArgs_1kva9v1* args = [[_x86rn5_BlockArgs_1kva9v1 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      ctx->invokeListenerPortBlock(port, (__bridge_retained void*)args);
    }
  } copy];
  weakSelfBlock = strongSelfBlock;
  return strongSelfBlock;
}

typedef void  (^_BlockingTrampoline_2)(void * waiter, long arg0, id arg1);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_2 _x86rn5_wrapBlockingBlock_1kva9v1(int64_t port, DOBJC_Context* ctx,
    void (*directInvoke)(void*)) NS_RETURNS_RETAINED {
  BLOCKING_BLOCK_IMPL(ctx, _ListenerTrampoline_2, ^void(long arg0, id arg1), {
    @autoreleasepool {
      _x86rn5_BlockArgs_1kva9v1* args = [[_x86rn5_BlockArgs_1kva9v1 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      directInvoke((__bridge_retained void*)args);
    }
  }, {
    @autoreleasepool {
      _x86rn5_BlockArgs_1kva9v1* args = [[_x86rn5_BlockArgs_1kva9v1 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      ctx->invokeBlockingPortBlock(port, (__bridge_retained void*)args, waiter);
    }
  });
}

__attribute__((visibility("default")))
@interface _x86rn5_BlockArgs_6au3i : NSObject
@property (copy) id block;
@property unsigned long arg0;
@property struct GLMapPoint arg1;
@end
@implementation _x86rn5_BlockArgs_6au3i
@end

typedef void  (^_ListenerTrampoline_3)(unsigned long arg0, struct GLMapPoint arg1);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_3 _x86rn5_wrapListenerBlock_6au3i(
    int64_t port, DOBJC_Context* ctx) NS_RETURNS_RETAINED {
  __block __weak _ListenerTrampoline_3 weakSelfBlock = nil;
  _ListenerTrampoline_3 strongSelfBlock = [^void(unsigned long arg0, struct GLMapPoint arg1) {
    @autoreleasepool {
      _x86rn5_BlockArgs_6au3i* args = [[_x86rn5_BlockArgs_6au3i alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      ctx->invokeListenerPortBlock(port, (__bridge_retained void*)args);
    }
  } copy];
  weakSelfBlock = strongSelfBlock;
  return strongSelfBlock;
}

typedef void  (^_BlockingTrampoline_3)(void * waiter, unsigned long arg0, struct GLMapPoint arg1);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_3 _x86rn5_wrapBlockingBlock_6au3i(int64_t port, DOBJC_Context* ctx,
    void (*directInvoke)(void*)) NS_RETURNS_RETAINED {
  BLOCKING_BLOCK_IMPL(ctx, _ListenerTrampoline_3, ^void(unsigned long arg0, struct GLMapPoint arg1), {
    @autoreleasepool {
      _x86rn5_BlockArgs_6au3i* args = [[_x86rn5_BlockArgs_6au3i alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      directInvoke((__bridge_retained void*)args);
    }
  }, {
    @autoreleasepool {
      _x86rn5_BlockArgs_6au3i* args = [[_x86rn5_BlockArgs_6au3i alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      ctx->invokeBlockingPortBlock(port, (__bridge_retained void*)args, waiter);
    }
  });
}

__attribute__((visibility("default")))
@interface _x86rn5_BlockArgs_8y1p00 : NSObject
@property (copy) id block;
@property unsigned long arg0;
@property unsigned long arg1;
@property double arg2;
@end
@implementation _x86rn5_BlockArgs_8y1p00
@end

typedef void  (^_ListenerTrampoline_4)(unsigned long arg0, unsigned long arg1, double arg2);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_4 _x86rn5_wrapListenerBlock_8y1p00(
    int64_t port, DOBJC_Context* ctx) NS_RETURNS_RETAINED {
  __block __weak _ListenerTrampoline_4 weakSelfBlock = nil;
  _ListenerTrampoline_4 strongSelfBlock = [^void(unsigned long arg0, unsigned long arg1, double arg2) {
    @autoreleasepool {
      _x86rn5_BlockArgs_8y1p00* args = [[_x86rn5_BlockArgs_8y1p00 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      args.arg2 = arg2;
      ctx->invokeListenerPortBlock(port, (__bridge_retained void*)args);
    }
  } copy];
  weakSelfBlock = strongSelfBlock;
  return strongSelfBlock;
}

typedef void  (^_BlockingTrampoline_4)(void * waiter, unsigned long arg0, unsigned long arg1, double arg2);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_4 _x86rn5_wrapBlockingBlock_8y1p00(int64_t port, DOBJC_Context* ctx,
    void (*directInvoke)(void*)) NS_RETURNS_RETAINED {
  BLOCKING_BLOCK_IMPL(ctx, _ListenerTrampoline_4, ^void(unsigned long arg0, unsigned long arg1, double arg2), {
    @autoreleasepool {
      _x86rn5_BlockArgs_8y1p00* args = [[_x86rn5_BlockArgs_8y1p00 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      args.arg2 = arg2;
      directInvoke((__bridge_retained void*)args);
    }
  }, {
    @autoreleasepool {
      _x86rn5_BlockArgs_8y1p00* args = [[_x86rn5_BlockArgs_8y1p00 alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      args.arg2 = arg2;
      ctx->invokeBlockingPortBlock(port, (__bridge_retained void*)args, waiter);
    }
  });
}

__attribute__((visibility("default")))
@interface _x86rn5_BlockArgs_16zy7dg : NSObject
@property (copy) id block;
@property uint64_t arg0;
@property (strong) id arg1;
@end
@implementation _x86rn5_BlockArgs_16zy7dg
@end

typedef void  (^_ListenerTrampoline_5)(uint64_t arg0, id arg1);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_5 _x86rn5_wrapListenerBlock_16zy7dg(
    int64_t port, DOBJC_Context* ctx) NS_RETURNS_RETAINED {
  __block __weak _ListenerTrampoline_5 weakSelfBlock = nil;
  _ListenerTrampoline_5 strongSelfBlock = [^void(uint64_t arg0, id arg1) {
    @autoreleasepool {
      _x86rn5_BlockArgs_16zy7dg* args = [[_x86rn5_BlockArgs_16zy7dg alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      ctx->invokeListenerPortBlock(port, (__bridge_retained void*)args);
    }
  } copy];
  weakSelfBlock = strongSelfBlock;
  return strongSelfBlock;
}

typedef void  (^_BlockingTrampoline_5)(void * waiter, uint64_t arg0, id arg1);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_5 _x86rn5_wrapBlockingBlock_16zy7dg(int64_t port, DOBJC_Context* ctx,
    void (*directInvoke)(void*)) NS_RETURNS_RETAINED {
  BLOCKING_BLOCK_IMPL(ctx, _ListenerTrampoline_5, ^void(uint64_t arg0, id arg1), {
    @autoreleasepool {
      _x86rn5_BlockArgs_16zy7dg* args = [[_x86rn5_BlockArgs_16zy7dg alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      directInvoke((__bridge_retained void*)args);
    }
  }, {
    @autoreleasepool {
      _x86rn5_BlockArgs_16zy7dg* args = [[_x86rn5_BlockArgs_16zy7dg alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      args.arg1 = arg1;
      ctx->invokeBlockingPortBlock(port, (__bridge_retained void*)args, waiter);
    }
  });
}

__attribute__((visibility("default")))
@interface _x86rn5_BlockArgs_v5hmet : NSObject
@property (copy) id block;
@property float arg0;
@end
@implementation _x86rn5_BlockArgs_v5hmet
@end

typedef void  (^_ListenerTrampoline_6)(float arg0);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_6 _x86rn5_wrapListenerBlock_v5hmet(
    int64_t port, DOBJC_Context* ctx) NS_RETURNS_RETAINED {
  __block __weak _ListenerTrampoline_6 weakSelfBlock = nil;
  _ListenerTrampoline_6 strongSelfBlock = [^void(float arg0) {
    @autoreleasepool {
      _x86rn5_BlockArgs_v5hmet* args = [[_x86rn5_BlockArgs_v5hmet alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      ctx->invokeListenerPortBlock(port, (__bridge_retained void*)args);
    }
  } copy];
  weakSelfBlock = strongSelfBlock;
  return strongSelfBlock;
}

typedef void  (^_BlockingTrampoline_6)(void * waiter, float arg0);
__attribute__((visibility("default"))) __attribute__((used))
_ListenerTrampoline_6 _x86rn5_wrapBlockingBlock_v5hmet(int64_t port, DOBJC_Context* ctx,
    void (*directInvoke)(void*)) NS_RETURNS_RETAINED {
  BLOCKING_BLOCK_IMPL(ctx, _ListenerTrampoline_6, ^void(float arg0), {
    @autoreleasepool {
      _x86rn5_BlockArgs_v5hmet* args = [[_x86rn5_BlockArgs_v5hmet alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      directInvoke((__bridge_retained void*)args);
    }
  }, {
    @autoreleasepool {
      _x86rn5_BlockArgs_v5hmet* args = [[_x86rn5_BlockArgs_v5hmet alloc] init];
      args.block = weakSelfBlock;
      args.arg0 = arg0;
      ctx->invokeBlockingPortBlock(port, (__bridge_retained void*)args, waiter);
    }
  });
}
#undef BLOCKING_BLOCK_IMPL

#pragma clang diagnostic pop

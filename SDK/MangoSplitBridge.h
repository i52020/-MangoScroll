#pragma once
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

// MangoSplitBridge API v1. Host-side only, in SpringBoard on its main thread.
// No linking against MangoScroll is required; missing MangoScroll is harmless.
#define MANGO_SPLIT_BRIDGE_API 1
#define MANGO_SPLIT_BRIDGE_QUERY @"com.mango.scroll.splitbridge.v1.query"
#define MANGO_SPLIT_BRIDGE_RESULT @"com.mango.scroll.splitbridge.v1.result"

typedef void (^MangoSplitBridgeProvider)(NSMutableArray<NSDictionary *> *records);

// Supply a live host view, not a screenshot, icon, or minimized placeholder.
static inline void MangoSplitBridgeAppend(NSMutableArray<NSDictionary *> *records,
 NSString *sessionID, NSString *bundleID, UIView *hostView, BOOL expanded,
 CFTimeInterval lastInteraction) {
 if(!NSThread.isMainThread||![records isKindOfClass:NSMutableArray.class]||
    !sessionID.length||!bundleID.length||!hostView||records.count>=64)return;
 [records addObject:@{@"api":@(MANGO_SPLIT_BRIDGE_API),@"session":[sessionID copy],
  @"bid":[bundleID copy],@"view":hostView,@"expanded":@(expanded),
  @"focusAt":@(lastInteraction)}];
}

// Provider must respond synchronously; read current host state on every query.
// Retain token, use weak references to your host inside the provider.
static inline id MangoSplitBridgeRegister(MangoSplitBridgeProvider provider) {
 if(!provider||!NSThread.isMainThread)return nil;
 return [[NSNotificationCenter defaultCenter]
   addObserverForName:MANGO_SPLIT_BRIDGE_QUERY object:nil queue:nil
   usingBlock:^(NSNotification *note){
    if(!NSThread.isMainThread||![note.object isKindOfClass:NSMutableArray.class])return;
    if([note.userInfo[@"api"] integerValue]!=MANGO_SPLIT_BRIDGE_API)return;
    provider((NSMutableArray *)note.object);
   }];
}
static inline void MangoSplitBridgeUnregister(id token) {
 if(token)[[NSNotificationCenter defaultCenter] removeObserver:token];
}

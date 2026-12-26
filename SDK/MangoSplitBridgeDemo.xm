// Integration example only; add to your own SpringBoard tweak target.
// Replace the supplied state with your real host lifecycle and interaction events.
#import "MangoSplitBridge.h"
@interface MangoSplitBridgeExample : NSObject
@property(nonatomic,weak) UIView *hostView;
@property(nonatomic,copy) NSString *bundleID;
@property(nonatomic,copy) NSString *sessionID;
@property(nonatomic) BOOL expanded;
@property(nonatomic) CFTimeInterval lastInteraction;
@property(nonatomic,strong) id bridgeToken;
- (void)connect;
- (void)noteActualInteraction;
- (void)disconnect;
@end
@implementation MangoSplitBridgeExample
- (void)connect {
 if(self.bridgeToken||!NSThread.isMainThread)return;
 self.sessionID=NSUUID.UUID.UUIDString;
 __weak typeof(self) weakSelf=self;
 self.bridgeToken=MangoSplitBridgeRegister(^(NSMutableArray<NSDictionary *> *records){
  typeof(self) host=weakSelf;
  if(host)MangoSplitBridgeAppend(records,host.sessionID,host.bundleID,
    host.hostView,host.expanded,host.lastInteraction);
 });
}
- (void)noteActualInteraction { self.lastInteraction=CACurrentMediaTime(); }
- (void)disconnect { MangoSplitBridgeUnregister(self.bridgeToken);self.bridgeToken=nil; }
- (void)dealloc { MangoSplitBridgeUnregister(_bridgeToken); }
@end

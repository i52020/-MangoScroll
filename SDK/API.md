# MangoSplitBridge API V1

This is a host-side, in-process SpringBoard API. It is independent of the MangoScroll package version. A third-party split-screen tweak does not link against the MangoScroll dylib, and works normally when MangoScroll is absent.

## Integration
Copy MangoSplitBridge.h. On the main thread, retain the token from MangoSplitBridgeRegister. The provider block appends one record per actual hosted application by calling MangoSplitBridgeAppend. The query is synchronous and the result is not persisted. Use a stable session ID, true bundle identifier and the attached host UIView (not an icon or screenshot), current expanded flag and actual last interaction timestamp from CACurrentMediaTime(). Update those fields whenever your host expands, collapses, changes app, or receives user interaction. Unregister when the provider is destroyed. See the demo.

## Selection and execution
MangoScroll validates geometry, visible ancestors, scene state, app identity and its own matching app-side recent touch and heartbeat. Real app touch, not provider timestamp alone, authorizes routing. No back gesture is fabricated by this interface. A single split session should receive a touch in its embedded app before using XiaoMang Back. Multiple sessions for the same bundle cannot be distinguished by V1 app-side identity alone; avoid exposing ambiguous instances. Lock screen, app switcher, minimized and detached hosts are excluded. The app-side MangoScroll must be loaded and able to receive commands. The native return engine executes one safe action and checks the result. It does not close the split host or terminate the app.

## Results
Observe MANGO_SPLIT_BRIDGE_RESULT on the SpringBoard main thread. userInfo contains api, bid, id, ok, reason. It is observational and may also report ordinary app returns. No result is guaranteed for an unconfirmed target or transport timeout. Do not retry automatically. An ok result follows the existing MangoScroll result verification; it is not an assertion that a specific third-party controller was closed.

## Compatibility
API version 1 uses local NSNotificationCenter only. No Darwin message registration or shared-file write is required of the third-party host. Provider records must be synchronous, small and use real UIViews. Do not block the query, initiate navigation, mutate UI or retain query arrays. Unknown host implementations are not guaranteed to work automatically. iOS 16+ target; actual third-party integration and device testing are required.

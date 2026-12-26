# MangoScroll

第三方分屏对接请查看 [MangoSplitBridge SDK](SDK/README_CN.md)。

当前发布版本以 `control` 中的 `Version` 为准；构建自动同步源码、设置包和安装回执。

### 2.0.23
- 小芒返回：键盘优先、媒体预览安全关闭、覆盖层父容器关闭、紧凑场景身份校验和事件回执；连续点击最多保留一个待确认返回。
- 小芒关心：单页编辑，默认文案90条（保留原30条，新增60条），同一随机池处理展开/收纳与定时提醒，旧文案保留。
- 全局输入：原生输入上下文刷新、实际可见性诊断、一次受控恢复；键盘宿主及第三方分屏适配仍需实机验证。

### 2.0.22
- 小芒返回：独立原子文件通道、实际触摸焦点、动态应用识别（UIKit 注入范围不变）、连续点击安全合并、页面变化诊断。
- 通用页面解析优先当前覆盖层，支持语义返回/关闭、原生模态和导航栈；抽屉私有接口仍需实机验证。
- 芒果悬浮合并模式在拖动期间维持双区布局；统一用户可见名称为小芒返回。

### 2.0.21
Declare the concrete control window interface before importing the editor UI; use the typed focus restoration method without dynamic selectors.

### 2.0.20
Fix the input-focus restoration call before the window class declaration; retain 2.0.19 behavior.

### 2.0.19 follow-up

- In-place care message and built-in background refresh; preserve actual attachments and care clock.
- Glass countdown settings with compact choice rows and selected-state feedback.
- Separate Douyin current-work clock from raw offset boundary; native table next-row path; 1s confirmed instant-ad label without added dwell.
- Recent app touch for visible XM split host; semantic App Store close and scoped editorial-modal fallback.
- CoreList stable row motion sampling; Flutter visible native descendant and deeper accessibility geometry. Device validation required; no blind scrolling when motion is unverified.


### 2.0.19

- Compact-window geometry and focus diagnostics, explicit top-corner close control, navigation-touch protection. External split-host behavior requires device validation.
- Douyin transient feed boundary rebind and instant-ad HUD suppression; Flutter screen-space motion sampling, CoreList earlier damping stop, scoped ChatGPT media protection.
- Shared bounded seeded deck scatter; explicit expand/collapse reselects random offline backgrounds only, keeps original attachments; local memo sound update without rebuilding list; translucent launcher and bottom diagnostic fallback.
- Device acceptance pending for all fourteen reported issues, including external split navigation, Flutter continuous motion and full visual regression.


### 2.0.6

- Shared mode visibility, card focus and elastic gestures, close on diagnostic copy, foreground container and media ownership checks, improved Kuaishou photo detection, isolated care overlay and shared reminder handoff.

### 2.0.2

- Foreground list/comment routing, Kuaishou ad and moment detection, per-expanded-card randomized offline previews, memo attachment aspect-fit, shared slide gate disabled UI and hint.

### 2.0.1
- 滑动总控与当前 App 的普通滑动允许条件覆盖启动、手势、连续滚动、计时与恢复；已运行广告路径独立保留。
- 右上角小开关与展开箭头独立操作，保留原布局；六项滑动功能按类别控制。
- 设置启用插件与滑动总控分离，关心与备忘录保留；统一开关及展开收纳图标。
- 关心卡片四张起步、紧凑双列及横屏自适应。

### 2.0 正式版

- 定时与倒计时入口整合，紧凑滑动开关及响应式布局。
- 关心计时区分进程重启，新增星河温柔与香槟鎏金卡片。
- SpringBoard 非注入悬浮兜底、微信 Flutter 指针完整性及面板生命周期调整仍需设备验证。

### 1.1beta12.69（历史）
- 小芒关心：SpringBoard 单一计时源，前台 App 共享累计，桌面最多计时 120 秒，锁屏暂停；到期保留待展示状态，实际显示后确认，设置页显示剩余时间及诊断。
- 新增桌面与 App 共用看完/倒计时滑动总开关；已启动的抖音广告识别路径独立保留。连续滑动、备忘录及提醒卡片媒体不改动。
- 实机跨进程及不同越狱环境仍需测试。

Beta12.56: original eight offline photographs retained; expansion deferred, stable card position counters, four-row independent memo list and fixed expand/collapse control, return rail from center to bottom, and foreground direct type-0 video-ad model fallback when a player is visible. Device validation pending.

Beta12.55: hide redundant return rails on root panels and Preferences home; restore full-width content. Memo list has a bounded 4–5 row independent viewport (smaller in landscape) and expand-all mode; preserve reminder and editing controls. Reuse one categorized pink-glass diagnostics page with original full-text copy in desktop, Settings and app panels. Recognize observed type-145 hotspot card markers 1668 and preserve existing 5-second hotspot timer. Device validation pending.

Beta12.54: intrinsic media kind is independent of ad flag; rejected ad candidates resume photo/live classification, including center type-68 with no visible player. Current-feed commercial badge/CTA/accessibility scanning extended; recognized media timers take priority in smart and fixed modes. Edge launcher uses parent-local geometry, orientation-specific position storage and refresh-checked collapse deadline; repositions on rotation. Device validation pending.

Beta12.53: replace fixed top return with a right-side non-overlapping return rail. The vertical position tracks actual scroll progress including deceleration; it is centered only on pages without vertical scroll range or with scrolling disabled. Applies to Mango panels, memo/care settings, timer, system preferences, community and image preview. Native system pickers and dialogs keep their normal navigation. Device validation pending.

Beta12.52: combined app selection, compact memo rows with independent time, confirmed atomic batch deletion, fixed non-overlapping navigation, bottom-only deck expansion, searchable app settings and current-work ad corroboration. Resolved settings/photo page ID collision. Device testing pending.

Beta12.51: dual-column expandable memo deck with visible controls and lazy card contents, 150 memo capacity, explicit duration and independent reminder settings, watch switch row, selected-app floating visibility, collapsible app list, and shared settings entry. Device validation pending.
MIT; original UIScroller copyright retained. Build with Theos and iOS SDK: `make package THEOS_PACKAGE_SCHEME=rootless` or `make package THEOS_PACKAGE_SCHEME=roothide` with a compatible RootHide Theos setup. RootHide package architecture must be iphoneos-arm64e; verify before distribution.

Light swipe starts, touch stops. Per-app settings in PreferenceLoader, with manual bundle ID fallback. Douyin and Xiaohongshu default to timed paging (10 s), other apps continuous. Timed paging uses UIScrollView offsets, not synthetic touches; custom feeds may require dedicated hooks. Timed paging interval: 2–4000 seconds (default 10 seconds). Preferences apply on next swipe. No network code. No device or compiler verification yet.

Regression checklist: compile both schemes; inspect dpkg metadata, dylib architecture, preference bundle load and namespaced paths, version consistency; test swipe/tap, normal fast swipe, page bounds, background/lock, app isolation, all four modes, Douyin/Xiaohongshu feed, nested scroll views, Safari, keyboard, RootHide preference visibility. Do not claim compatibility until tested.

## Beta3
定时翻页模式显示侧边计时图标，点击输入 2–4000 秒，拖动后吸附左右边缘并按 App 保存相对高度。保存后轻滑重新启动。共享偏好写入失败时使用 App 本地间隔，需实机验证设置同步。

## Beta4
Experimental smart video mode (4): visible AVPlayerLayer player only, completion notification or near-end/loop progress detection. Unknown player falls back to configured interval; once a valid player is seen, loss of visibility does not trigger timed paging. Proprietary Douyin player is not verified. Edge menu mode override is local per app; choose follow system settings to remove it. Continuous mode also shows edge button. No compile/device test.

## Beta4.1
Settings compatibility hotfix: use PSViewController and link Preferences.framework; guard LaunchServices app enumeration and malformed stored app preferences. Scrolling hooks unchanged. Requires device verification on iOS 17.0.

## Beta4.2
Rebuilt settings UI with searchable app list, app icons and inline detail view. Removed nested private Settings controller navigation to avoid the suspected iOS 17 app-selection crash. Actual crash cause requires a device log; no device test yet. Scrolling engine unchanged.

## Beta4.3
Reuses the Mango-SilentShortcuts17 brand gradient card, original Mango logo, purple accent, light/dark palette and about section. Retains searchable application list and inline per-app settings from Beta4.2. No changes to the scrolling engine or preference domain. No device verification yet.

## Beta5
Expanded gesture thresholds, defer start until UIKit completes tracking, support read-only UITextView and horizontal paging, remember last touched scrolling surface, and add explicit forward/reverse start from the edge control. Video-player disappearance now permits bounded timed fallback. Custom non-UIScrollView rendering and proprietary player completion are not universally supported. No device verification yet.

## Beta6
Bulk enable/disable all eligible installed applications, per-app list switches, and filter hidden/internal system applications, missing icons, placeholders and nearly solid-white icons. Visible stock apps use a conservative allowlist. Existing explicit app settings are preserved; previously unconfigured apps now default to disabled. Manual Bundle ID entry remains available. Video paging prioritizes a large visible vertical feed, uses native collection-item paging for full-screen cells, and tries accessibility paging when supported. The in-app button can directly start timed or smart video paging. Proprietary video feeds and iOS 17 device behavior still need testing; no synthetic touch injection.

## Beta7
Repair the Beta6 disabled-by-default configuration regression: use a versioned snapshot with explicit CFPreferences domain access and a jailbreak-relative read-only mirror for injected apps. Preserve explicit enabled/disabled selections and legacy configured apps. If the shared configuration is inaccessible, expose a diagnostic and an explicit session-only enable action instead of silently disabling the UI. Include the visible system Settings app while excluding Mango's own preferences panel from scrolling. No new package dependencies. Cross-process configuration and iOS 17.0 runtime behavior require device testing.

## Beta7.1
Regression isolation: restore the Beta5 scrolling engine (chat scrolling previously confirmed by user), retain the app list controls and Settings app entry, restore legacy configuration domain reads/writes, add read-only fallback preference file reads, and discard stale persisted mode overrides. The edge control displays configuration status, offers explicit session-only opt-in if selection data is unavailable, and reports failed scroll startup. The Beta6 experimental collection/accessibility paging changes have been rolled back pending device-specific video investigation. Device validation is still required.

## Beta7.2
Increases default gesture sensitivity from 1.0 to 1.8 and expands the adjustable upper bound to 3.0. A passive touch-end fallback uses the same gesture validation and generation guard as the scroll-view callback; original UIKit touch delivery is preserved. Reintroduces only the native full-screen collection item paging helper from Beta6, not its complete experimental engine. Configuration diagnostics and system Settings support remain. User reported intermittent video and scrolling success on Beta6; Beta7.2 still requires device validation.

## Beta7.3
Ultra-sensitive gesture mode is the default (3.0); the adjustable range is 0.5–5.0. Ultra mode accepts directional movement of 2 pt, or 1.5 pt at sensitivity 4.5 and above, without an upper speed or travel-distance restriction. Existing single-touch, enabled-app, editable-field, and duplicate-trigger protections remain. Older default sensitivity values migrate to 3.0. Device testing is necessary to assess unintended activation.

## Beta7.5
Chinese display name: 芒果自动滑动. Package description: Mango 为大家开发了芒果自动滑动的插件，支持 iOS16 及以上系统. Replaces the in-app button's content-window attachment with a separate non-key touch-through overlay window. The glass-style mango button has a persistent per-process edge position. The SpringBoard-only desktop branch shows a compact edge tab when a visible unlocked home screen is positively identified, expands on tap, and retracts after four seconds. No scrolling hooks are installed in SpringBoard. The desktop detection uses guarded private selectors and a visible-home-view fallback; compatibility and stability require device validation. The package does not claim iOS 26 native Liquid Glass APIs on iOS 16/17.

### Beta7.5 stage 1 (isolation build)
Restores the successfully built Beta7.3 scrolling and in-app window lifecycle, adding only the glass appearance and preserving the current Chinese metadata. The full desktop/independent-window implementation remains in the pre-isolation commit b560fcb232f9b5dbbf8b943cf3c9576d766349cc. Desktop collection and persistent overlay are intentionally disabled until separate build validation.

### 1.1beta7.6
Version metadata update only; retains stage 1 isolation build with the glass button. Independent overlay, desktop collection and third-party gesture improvements require separate validation.

### 1.1beta7.7
Resolve native scrolling surfaces on the currently visible navigation page; capture touch-end coordinates before UIKit dispatch; search only the touched page and swipe location when ancestry is unavailable. Keep the tested glass button and restore the guarded, touch-through SpringBoard desktop edge tab with four-second auto-collapse. The desktop has no scrolling hooks. Device validation is required, particularly for Settings detail pages and WeChat conversations. Version increment distinguishes this build from 1.1beta7.6.

### 1.1beta7.8
Replaces the long in-app alert with a compact adaptive pastel glass card: continuous, timed, or wait-for-video-end, start and close. Long press the title to copy diagnostics. In wait-for-video-end mode, inspect visible AVPlayerLayer players and their current item duration/progress or completion notification; ambiguous or unsupported players remain waiting, never fall back to a fixed timer. Legacy default timed mode for recognized video apps migrates to wait-for-end; explicit new timed selections remain available. Custom third-party players may not expose readable duration or completion; device validation required. Retains 1.1beta7.7 page and desktop changes.

### 1.1beta7.9
General nested-page compatibility: resolve touched controller from responder ancestry, remove strict root-navigation-leaf membership, observe application and window touch dispatch with a shared nesting guard, recover touch target after UIKit dispatch, and use continuous scrolling on explicitly identified chat/message controllers in video apps. Actual third-party custom controllers and playback still require device validation.

### 1.1beta8.0
Targeted follow-up to on-device 1.1beta7.9 testing: Settings native table pan events can start scrolling independently of raw touch filtering; attach to visible Settings controllers on appearance and avoid treating retained background preference controllers as foreground. Video detection searches the actual window and observes public AVPlayer playback/item methods, records completion notifications by item, and supports an unambiguous active video AVPlayer without a visible AVPlayerLayer. No fixed-timer fallback in wait-for-end mode. Proprietary non-AVPlayer engines remain unsupported until validated. Existing UI and working apps retain their previous scrolling logic.

### 1.1beta8.1
Allows the tweak's own Settings table to scroll, retaining editable-control and quick-panel protections. Adds a Douyin-only optional TTVideoEngine adapter based on documented duration/currentPlaybackTime/playerView properties and play, with runtime method-signature checks, weak instance tracking, visible-player selection, endpoint/loop detection, and no fixed-timer fallback. Actual Douyin engine class and selector availability are unverified on device; long-press menu title for AV/TT diagnostics. Other apps retain the existing AVPlayer path.

### 1.1beta8.2
User-provided pastel scroll icon for Preferences entry and settings header. Preserves Mango emoji glass floating button; automatically collapses after four seconds in apps and on home screen, tap to expand then tap to open. Keyboard notification and layout guide avoidance, including drag and no-space hiding. Cross-process overlay ownership via Darwin notify state and optional shared-file exclusive lock; foreground/touch handoff, one instance per process, fail closed if ownership unavailable. Actual cross-process notification permissions, custom split-screen behavior and floating keyboard geometry must be verified on device.

### 1.1beta8.3
Fixes 8.2 icon-path compile error. Telegram/Swiftgram adapter recognizes the hidden ListViewScroller and its borrowed pan recognizer on the visible host, based on Telegram-iOS Display/Source/ListView.swift and ListViewScroller.swift. Only the identified engine bypasses hidden-view rejection; chat scrolls continuously, without synthetic taps. A touch during automatic scrolling stops the driver and cancels its page animation; the same touch cannot restart it. A fresh swipe can restart. Telegram installed binaries and fork variants still need real-device confirmation.

### 1.1beta8.4
Douyin page-aware automatic mode: message, chat, notification and comment screens use continuous scrolling, feed/paging/video surfaces use playback-completion scrolling, and ambiguous custom surfaces conservatively wait. The quick menu shows one automatic mode for Douyin; the preferences keep a native-mode opt-out. A touch still stops the current scroll; a new swipe on another page selects its mode afresh. No fixed-duration fallback. Actual Douyin runtime class names and playback signals require device validation.

### 1.1beta8.5
Douyin-specific native progress observation, using the independently documented AWEPlayInteractionProgressController updateProgressSliderWithTime:totalDuration: selector (public compatibility example: ac54u-mobile/Aweme, DYYY.xm and AwemeHeaders.h). Runtime signature checks, weak per-view samples, visible page selection, playback endpoint or actual loop observation, one advance per identified model, and AV/TT fallback when native samples are unavailable. No fixed timer for unidentified video or animated-image posts. Long press the shortcut title for app version, actual scroll container and callback counters; diagnostic text contains no message or video content. No changes to other apps' scrolling or the overlay implementation. Actual installed Douyin selector and content types need device validation.

### 1.1beta8.6
Douyin-only visible diagnostic button with onscreen report and clipboard copy; separate last start and page-advance result, raw/valid progress counters. Adds conservative static-album detection using visible AWE model albumImages, explicit non-live/non-live-photo flags, no animated image info and no per-image clip video. Confirmed static albums without native/TT progress use the configured reading interval, one advance per item; unknown content retains playback-end waiting. Runtime model properties and navigation must be verified on device. Other apps and overlay unchanged.

### 1.1beta8.7
Targeted Douyin 41.5.0 device diagnostic follow-up. Read TTVideoEngine duration, currentPlaybackTime and playbackState before rejecting the rendering view. Prefer one visible moving player; permit an internal detached/small rendering view only when one engine is playing with measured forward progress and no competing moving unknown-state engine. Detect endpoint or actual loop; prevent reuse until the feed offset advances and a fresh time axis is observed. Report each instance's view attachment, playback state and duration/progress, without content or identifiers. Public TTVideoEngine SDK playbackState Playing=1, timing in seconds. Other apps unchanged. Device selector availability and actual feed advance remain unverified.

### 1.1beta8.8
Douyin 41.5.0 photo/live diagnostic follow-up: center-feed-cell model discovery using known AWE model getters and view/controller relationships; classify confirmed photo/text or live content before TT/AV checks so background players cannot block the timed mode. Live and positively identified static photo/text posts advance using the existing configured interval; ordinary videos retain playback completion. Unknown and animated-video content remain waiting. The center item and model/offset identity prevent repeated advances. Dedicated diagnostics show model count, center cell class, and structural markers, not content. Includes 8.7 TT fixes; installed app model getters and live-room variants still require device verification.

### 1.1beta8.9
Community links immediately after Select All, reused from Mango-SilentShortcuts17 Community.plist. Settings icon uses unique 1x/2x/3x assets in both PreferenceLoader and preference bundle, verified at package time. Package Author display is Mango; original UIScroller by Dega remains credited here and existing source/license notices are retained. Includes 8.8 Douyin changes unchanged; actual Settings icon rendering and community links need device validation.

### 1.1beta9.0
Adds a compact bottom-center pink-purple glass countdown only during active, verified video-completion or confirmed photo/live timed paging. Uses the exact playback/reading sample, not a guessed video timer; hides on missing data, page change, keyboard, background, stop, or lost overlay ownership. Tap pauses the selected current video via AVPlayer or runtime-checked visible TTVideoEngine pause and stops auto-scroll; if the player cannot be safely controlled, the square icon indicates stop-auto-scroll only. Ordinary touches retain click-to-stop behavior. One countdown per current owner, no extra window. Actual rendering, playback pause, and Douyin model/player compatibility require real-device tests.

### 1.1beta9.1
Douyin positively identified animated-image/live-photo posts (isLivePhoto, animatedImageVideoInfo, or an album with a clipVideo) now use the configured reading interval and bottom countdown instead of waiting for a regular video completion event. Other unknown media remain strict wait-for-playback. The HUD tap only stops automatic scrolling; removes direct AVPlayer and TTVideoEngine pause commands. User confirmed existing landscape behavior, so no landscape/scroll geometry changes. Douyin 41.5.0 model recognition still needs device verification.

### 1.1beta9.2
Make the bottom countdown a passive UIView/UILabel with interaction disabled; remove its stop icon, tap target and HUD-specific touch dispatch. Underlying app touches pass through unchanged, including the existing global touch-to-stop behavior. Keep animated-image handling, placement, countdown logic and all other features unchanged.

### 1.1beta9.3
Resolve the center feed item through runtime-checked currentCell/currentAweme on feed controllers and viewController.model on feed cells, based on the publicly dumped TikTok 17.9.0 AWEFeedTableViewCellProtocol and AWEFeedTableViewController headers (older than Douyin 41.5.0). Prefer the current cell model; deduplicate identical item IDs internally, never include IDs in diagnostics. Accept an album-specific rendering view or exact live badge inside the center cell when no model exists. Add read-only currentPlaybackTime/currentPlayingTime + model videoDuration (milliseconds as used in public Aweme tweak code) as a supplemental HUD clock only, requiring actual measured forward progress; no changes to existing ordinary-video advance logic. Diagnostics now show current model source, type, clock and exact HUD visibility reason. Keep countdown passive, unknown content waiting, other apps and horizontal geometry unchanged. Runtime support requires device validation.

### 1.1beta9.4
During Douyin smart scrolling, positively identified current ads (AWEAwemeModel.isAds, as used in public DYYY.xm) advance after a one-second dwell, via the existing paging engine and its consumed/cooldown checks. No ad filtering, networking changes or guessing based on product links. Simplify the passive countdown into a compact numeric label anchored to the content window's safe area instead of the media subview, with a high in-window layer order; retain keyboard hiding, touch-through and existing touch-to-stop behavior. Keep ordinary video, photo, live, animated-image timing and other app logic unchanged. Test the ad flag and actual visibility on device.

### 1.1beta9.5
Restore the countdown's subtle pink-purple glass appearance: ultra-thin dark material at 18% view alpha, 6% black backing, 3.5% pink-purple tint and a faint border. Keep the white numeric label independently legible with a small shadow. Preserve compact dimensions, high in-window z-order, safe-area placement, touch-through, keyboard handling and all 9.4 scrolling/ad logic. Actual caption readability and glass appearance require device testing.

### 1.1beta9.6
Keep the translucent glass countdown and add compact pause/resume and next-work controls. The controls do not call playback pause or play. HUD touches bypass the generic stop-on-touch hook until UIKit completes the control event. Next-work uses the existing paging path, suppressing the previous clock; while paused it advances once and remains paused. Resume re-arms timing from the current work. In Douyin vertical smart mode, a native manual page change resumes the previous automatic session after the actual feed offset advances and the native scroll settles; ordinary taps still stop, and unrelated surfaces/apps keep the previous policy. No synthetic second swipe. Current page, keyboard, foreground and generation guards prevent stale continuation. Test gesture delivery, pause/resume, next and countdown on device.

### 1.1beta9.7
Preserve the running/paused Douyin vertical smart-scroll session across app switching. Stop display-link and hide HUD in the background, retain only weak references to the original feed/window and the previous pause/direction state. After foreground and overlay ownership are restored, rearm on the same visible feed, sample the current work anew and restore the existing HUD (show 读取中 until a verified time is available). Recognize a pending system bottom-edge touch before resign-active; do not restore after ordinary explicit stop or to another page. No changes to glass appearance, controls, ad rules or ordinary content timing; device testing needed.

### 1.1beta9.8
Capture the active Douyin smart feed before the background transition, retaining a short-lived interruption record for a system bottom-edge touch outside the feed or premature scroll-view detachment. Restore only on actual app/scene lifecycle transition, not ordinary taps. Retry original visible feed resolution independently of overlay ownership, allow custom navigation sibling layouts and uniquely recreated same-class feed on the confirmed original page, and restore pause state. Add foreground diagnostics. No changes to existing countdown appearance, button controls, horizontal scrolling, or ad/content classification. Runtime verification required.

### 1.1beta9.9
Decouple the Douyin feed-local countdown HUD from the globally unique edge-launcher owner to avoid disappearance in third-party split screen. Recompute safe-area geometry and independently render on periodic foreground refresh; show 读取中 when no valid sample exists instead of inventing a time. Preserve foreground/page/keyboard guards and actual timing/advance logic. Add an integrated pink glass quick-panel timer page under 开始滑动, with 3/5/8/10/15/20-second presets, validated 2–4000-second custom input, explicit Apply and Back. Save the selected interval in Douyin-local preferences, overriding the shared interval only for that app; it affects confirmed photo/text, animated image and live posts, not ordinary videos or the existing ad rule. On-device layout and split-screen behavior require verification.

### 1.1beta10.0
In Douyin vertical smart mode, continue the running or explicitly paused session only after a confirmed native forward page change (positive content offset). A settled reverse page change stops the session and clears its HUD/foreground continuation state; when idle, a downward finger swipe on a smart video feed cannot start reverse autoplay. A subsequent forward swipe or explicit Start can start autoplay again. Native gestures, message-list scrolling, horizontal scrolling, timer settings, and glass controls remain unchanged. Verify both directions with the actual feed on device.

### 1.1beta10.1
Experimental opt-in 小说阅读 mode for the iOS bundle IDs of 番茄小说, 七猫小说, 起点读书 and QQ阅读. Uses native vertical continuous reading surfaces with recognizable reader context. Wait at the bottom for a unique visible enabled UIButton with exact next-chapter text; count down the app-local 2–4000-second interval, provide pause/resume/next controls, send its native control action once, and continue only after the original reader area is observed back near its top. No coordinate tapping, ad or purchase bypass, retries, or claim of app-specific compatibility. Stops on ambiguous/missing controls, visible purchase prompts or unconfirmed transition. Users must turn off automatic purchase/subscription before opting in. Reader apps may use inaccessible custom views or pagination; actual compatibility requires device tests. Existing Douyin and other app modes are unchanged.

### 1.1beta10.2
New installation receipt notice: postinst writes a package-specific, unique receipt on configure (including reinstall/upgrade/downgrade with supported package), and SpringBoard snapshots it at injection. On confirmed unlocked home screen, display a compact pink glass card with app icon, package version, QQ group link when resource is available, and 3-second manual/automatic close. Consume receipt once; postrm removes on uninstall. Two Mango tweaks coordinate through a process-wide associated-object queue. No forced respring, network requests or notification hooks changed. Rootless and RootHide package script verification is included; actual installation/unlock/UI compatibility needs device testing.

### 1.1beta10.3
修复用户报告安装注销后不弹窗：版本、安装文件标识及可选凭据回退；延迟读取；通过 SpringBoard 设置记录已提示状态，不再依赖删除安装凭据；增加解锁桌面兼容检测、独立非 key 触摸穿透窗口。诊断：/var/mobile/Library/Preferences/com.mango.scroll.install-status.txt。保留原滑动功能，实际根因待真机确认。

### 1.1beta10.4
安装提示移至屏幕底部安全区域上方18pt；倒计时6.6秒，一位小数显示。保留手动关闭、QQ入口、安装去重及双插件顺序显示，不改原滑动功能。实际底部布局与计时需真机确认。

### 1.1beta10.5
安装弹窗使用独立文字 UILabel 显示 7→1 秒整数倒计时，每秒只更新一次。弹窗窗口缩为卡片尺寸，层级改为 UIWindowLevelNormal+2；桌面悬浮按钮窗口降至 UIWindowLevelNormal+1，避免重复设置窗口显隐及相同 frame，降低对系统状态栏窗口合成的潜在干扰。保留非 key 和触摸穿透，不调用状态栏隐藏接口，不修改抖音或其他 App 滑动逻辑。状态栏偶发消失尚未确认归因，需设备隔离测试。

### 1.1beta10.6
抖音智能切换新增实验性分享辅助：默认关闭，每个普通视频、每5/10个或自定义间隔；不设每日上限。仅正向自然播放结束、当前作品模型及ID一致时计数；同一次抖音进程内去重，广告、直播、图文和手动跳过不计入。到达间隔暂停翻页，用户确认打开分享后只尝试匹配唯一可见的原生分享按钮；不能匹配时提示手动点击。好友选择和发送由用户在抖音确认，暂不实现后台自动私信。完成后手动轻滑恢复智能切换。新增诊断，不修改其他应用、横屏或分屏滑动逻辑。须真机验证抖音分享按钮的实际匹配情况。

### 1.1beta10.7
抖音分享辅助新增独立持久化的分享时机：默认播放后（确认自然播放结束）；可选播放前（首次确认进入当前普通视频时提示，可能已由抖音自动播放，不拦截播放器）。两者均沿用每个/每5个/每10个/自定义间隔、进程内作品ID去重、默认关闭及无每日数量上限；用户手动确认好友和发送，分享后轻滑恢复。仅对纵向智能切换的普通视频生效，不修改横屏、分屏或原生播放逻辑。实际抖音 UI 匹配和触发时机需真机验证。

### 1.1beta10.8
根据抖音41.5.0真机诊断（AWEIMTabSkeletonCollectionView 被选为连续滑动容器；可见作品为 AWEFeedViewCell，awemeType 68）修正分享辅助：开启后优先匹配当前点击位置/中心命中的真实可见 feed，排除 IM 骨架作为分享来源；普通视频、图文、动图、文字作品统一通过作品 ID 去重，图文/动图/文字按原阅读倒计时结束触发，保留播放前/后选项。广告和直播仍跳过。仅打开或提示原生分享，好友及发送需用户确认；未实现无人值守自动私信。实际分屏、原生分享入口及纯文字模型匹配仍需设备测试。

### 1.1beta10.9
已开启分享辅助时，按所选时机自动尝试打开唯一且可见的抖音原生分享控件，取消此前额外的“打开分享”确认步骤。严格校验当前作品及前台场景，不匹配时停止而非猜测点击。新增只读兼容诊断（短时、前台、控件类名与 selector，不读取好友昵称、消息、账号或网络数据）。抖音41.5.0尚无经过真机验证的好友身份、发送及成功回调接口，因此暂不实现自动发送；该版本不是完整无人操作方案，实际入口匹配仍需实机测试。

### 1.1beta11.0
增加首次手动分享初始化门槛：升级前保存的分享频率在初始化完成之前不会触发自动打开分享面板；用户须先在抖音自行选择接收对象并手动分享一次，再于芒果面板明确确认。支持重置，清除启用频率与进程内去重状态。初始化仅为用户自报完成，不是抖音送达回执，也不代表已绑定好友或账号。当前仍不自动点选最近分享、分别发送或建群并发送；后续接收对象身份、成功回调均未真机验证，发送需用户手动确认。

### 1.1beta11.1
新增原生分享面板只读入口检测：识别「分享给」「最近分享/最近会话」「分别发送」「建群并发送」准确文字，区分未选好友时分别发送尚未出现的正常阶段；两次稳定且完整扫描后，缺少入口则提示用户手动选择好友或手动发送，保持翻页停止，不猜测点击、不自动建群、不循环重试。短时非交互提示不会挡住原生分享操作。诊断仅记录入口状态与已有控件类名，不存好友昵称。检测依赖当前版本可见 UIKit 标签，缺失和发送成功仍需真机确认；本版本没有自动选择好友或自动发送。

### 1.1beta11.2
针对设置后没有触发的反馈，明确区分保存设置和启动滑动，新增「保存并开始滑动」「测试打开分享面板」及启动模式、触发条件、控件匹配诊断。测试需首次分享初始化且已启用频率，不等待播放结束，仅尝试打开当前已确认作品的原生分享面板，不发送消息。兼容可见 AWEFeedViewCell、唯一可见且明确标注分享的 UIControl 子类；进入作品时使用当前可见作品身份，不依赖上一轮缓存；播放结束仍校验本次作品与结束样本一致。原生控件、真实接收对象和发送回执需真机验证，尚未实现自动发送。

### 1.1beta11.3
真机 11.1 诊断已正确选中 AWEFeedTableView/AWEFeedViewCell，触发分享后报「未匹配分享控件事件」。新增严格匹配的原生分享无障碍动作备选：仅对唯一、可见、明确标注「分享」、具备按钮无障碍属性且实现自身 accessibilityActivate 的入口尝试一次。不猜测私有 selector、不模拟坐标点击、不操作好友或发送控件。诊断记录分享入口类、事件、无障碍动作、手势数量和命中状态，不含好友信息。需要通过 11.2 已加入的「测试打开分享面板」验证，尚未真机验证新动作，也未实现自动发送。


### 1.1beta11.4
修复分享入口未匹配或无响应时提前 stop() 导致动图倒计时、底部 HUD 与自动翻页同时停止的回归。未找到入口直接跳过本次分享；匹配后保留会话，短暂等待确认原生分享面板，确认后才停止翻页；未确认则继续自动切换。待真机验证。


### 1.1beta11.5
抖音领券商品卡：通过当前可见信息流的领券下单、不感兴趣及继续看视频/查看视频/消费券组合标记识别，不依赖播放器时长，固定5秒倒计时后使用现有向上翻页路径。普通挂商品链接的视频不改变播放结束逻辑，商品卡不参与分享辅助。截图对应界面需真机验证控件文本是否可读。


### 1.1beta11.6
抖音41.5.0真机报告明确定位到 AWEFeedVideoButton 分享入口（UIControl事件0、无障碍动作无、手势2、命中是）。新增仅抖音进程内的原生单击手势 target/action 注册记录，唯一可见且明确标注分享的按钮上，只有唯一、可验证的 AWE 单击回调才尝试打开面板。未匹配则继续滑动；诊断增加手势类、目标类、方法名及候选数量。未设置伪造手势状态，若原生回调要求已识别状态仍可能不响应，待真机验证。无自动选好友或发送。


### 1.1beta11.7
商品卡兼容快来买它等购买按钮及运费险/价格组合标记，避免底部HUD遮挡继续看视频标签导致识别失败，仍固定5秒且不点击购买控件。分享：排除已见UITracker埋点回调，补充明确标注分享的无障碍自定义动作及用户手动打开分享按钮时的只读方法和动作分发诊断。尚无确认真实分享入口，不冒用埋点方法，不自动选人或发送。需真机验证。


### 1.1beta11.8
新增24小时精选热点卡组合识别、固定5秒倒计时和现有翻页路径，跳过分享辅助，不点击订阅或购买。根据41.5.0真机日志，对唯一可见且明确标注分享的 AWEFeedVideoButton 增加 _onTouchUpInside 无参void签名验证与单次尝试；分享面板增加可见 ShareContactListView 和联系人单元结构确认。不伪造触摸事件、不调用发送接口；入口是否实际打开仍需真机验证。自动选人/发送未实现。


### 1.1beta11.9
真机反馈11.8已自动打开原生分享面板。新增最近分享导航阶段：仅自动分享会话中、面板稳定且唯一可见的 ShareContactListRecentShareCell，通过其原生无障碍或真实UICollectionView选择回调尝试进入一次；用户触摸即取消待执行导航，无法确认则保持暂停。检测到分别发送时提示核对接收对象；不点击建群或发送，不自动操作其他联系人。当前无法确认最近分享的会话集合是否与用户首次指定好友一致，自动发送仍未实现。保留热点、商品卡5秒倒计时。


### 1.1beta12.2
真机确认11.9已进入最近分享选中界面并识别分别发送。新增精确分别发送控件诊断及用户手动点击原生按钮后的自动恢复逻辑：仅观察真实触摸分发，面板消失、原作品/容器/前台状态一致时尝试恢复，不将关闭面板当作发送回执。不自动发送或建群，接收对象身份尚未验证；待真机测试。


### 1.1beta12.2
扩展商品卡购买按钮（赶快入手等）及店铺销量识别，确认后使用现有固定5秒路径。分享仍需手动确认。标记0的实际视图暴露情况待真机验证。


### 1.1beta12.2
手动分别发送后恢复会话时清除旧HUD触摸及暂停状态，重新挂载倒计时并在原会话内有限次数刷新；保持单实例，用户新手势或停止后不再执行延迟刷新。待真机验证，不增加自动发送。


### 1.1beta12.3
新增单次分享确认：唯一可见且已注册原生事件的「分别发送」控件，需用户核对本次已选好友并点击确认，随后调用原生 UIKit 事件一次；面板消失且原作品一致后恢复倒计时。不自动建群、不自动重试；控件不明确、取消或页面变化时保持暂停。待真机验证。


### 1.1beta12.4
移除芒果额外发送确认弹窗。自动打开分享面板及最近分享后，用户核对本次好友并直接点击抖音原生分别发送，一次操作即可；补充对 UIKit nil event 原生动作的真实触摸关联检测，发送面板关闭后继续原作品倒计时和滑动。无无人值守发送。待真机验证。


### 1.1beta12.5
实验性固定好友自动分享：会话内显式登记，手动分别发送一次后在芒果快捷面板启动。仅接受原生集合选中状态与明确用户标识完全一致的好友集合；不使用昵称、位置猜测身份，不持久化联系人信息。15分钟最多3次，每次至少间隔60秒，前后台切换或触摸取消授权。缺少可验证标识时不会自动发送，待真机确认抖音是否提供所需字段。


### 1.1beta12.6
新增自动发送设置入口：单次授权发送次数 1–3（默认3）、最短发送间隔 60–240 秒（默认60）。保存后下次登记生效，实际会话固定使用登记时的参数；15分钟有效期及原有好友身份校验不变。输入越界不保存，修改设置需要重新登记。


### 1.1beta12.7
自动发送设置新增授权分钟数；分钟、次数、间隔均由用户输入正整数，取消此前15分钟、3次和60–240秒的固定业务限制。仅保留32位正整数输入校验；默认值15/3/60用于未配置时。登记时锁定本次参数；达到任一授权条件后停止自动分享，仍校验固定好友及前台会话，异常不重试，不绕过平台限制。


### 1.1beta12.8
自动发送授权时长改为1–4000秒（默认900秒），次数默认不限（0表示不限，也可填写正整数），发送最短间隔1–60秒（默认60秒）。不限次数仍受授权时长、固定好友验证、前台及原生发送状态约束。次数独立使用不限标记，避免计数归零误判或下溢。旧分钟和次数设置不迁移，间隔合法值保留。


### 1.1beta12.9
按指定设置调整：授权有效期1–120分钟，默认1分钟；发送次数默认不限（0不限，也可填写正整数）；发送最短间隔1–60秒，默认1秒。授权时长及间隔采用新设置键，旧版本的对应值不迁移，既有次数设置保留。授权从登记时起算，原有好友验证、前台约束、异常停止不变。


### 1.1beta12.10
固定好友登记与发送授权分离。登记成功后需在分享辅助内主动点击手动授权，授权从该操作开始计时。到期或次数耗尽即时撤销发送权限、清除待执行最近分享并提示手动续期；同一前台会话仅保留已验证的登记名单，不自动续期。正常滑动启动不能授予发送权限。前后台切换、身份校验失败或发送异常仍清除登记；原有默认设置不变。待真机验证。


### 1.1beta12.11
明确区分普通分享辅助、好友登记及用户主动授权。登记入口直接尝试打开抖音原生分享面板，登记后提示后续授权；显示实际状态和具体未发送原因。保留原有原生发送、接收对象核验和授权到期机制，未放宽校验。待真机验证。


### 1.1beta12.12
芒果自有分享辅助、分享时机、数值设置和倒计时自定义子页采用统一毛玻璃卡片、柔粉按钮、深色适配及滚动布局，替换系统长弹窗。原有操作处理、主动授权及接收对象验证不变。本次为界面更新，不代表此前未发送问题已解决。

编译修正：移除 iOS 15 已弃用的 UIButton.contentEdgeInsets，保留最小高度及多行按钮标题。


### 1.1beta12.13
精简分享设置，统一分享间隔入口（0为关闭），测试分享面板移至运行诊断，登记入口支持重新登记。好友上限调整为15，分离超限和选中索引缺失提示；在同一次手动发送触摸事件分发前捕获已核验选择，仅在动作时选中索引清空时使用该快照。未选联系人不要求身份标识，已选联系人仍须核验。未进行实机验证。


### 1.1beta12.14
授权与运行状态分离。普通触摸、暂停、后台及参数修改保留现有授权，恢复需要明确操作；授权期限使用包含睡眠时间的单调时钟计算，不自动续期或补充次数。发送参数在下次新授权生效。保留独立紧急撤销入口，收件人核验及前台窗口条件不变。进程重启仍需登记和授权，尚未实机验证。


### 1.1beta12.15
本地持久化好友登记、授权截止时间、剩余次数与会话最短间隔；应用进程重启后恢复登记及尚未到期授权，默认暂停，用户主动恢复后才运行。相同启动周期使用连续单调时钟，设备重启时按保存的墙钟截止时间及剩余时间保守恢复，时钟倒退不恢复发送权限。有限次数在原生发送动作前原子写入；写入失败不发送。保留接收对象核验及独立紧急撤销。无账号身份接口，不能声称已验证账号切换；未实机验证。


### 1.1beta12.26
移除运行诊断的测试分享面板按钮，保留正式登记所需内部入口。抖音41.5.0反馈标准UIKit选中索引、单元及无障碍选中均为0；新增只读联系人结构诊断，记录控件类名、相关成员名称及选中计数，不输出个人身份、昵称或模型内容。登记失败回到普通手动分享辅助，避免阻塞滑动；不以未知选中状态作为授权。未实机验证自定义选中数据源。


## 1.1beta12.27
Continuous gentle heart animation, compact single-card care settings and editors; local per-app memo library (10 entries), photo/file picker attachments, safe non-interactive reminders and native share sheet. Defaults: memo off, 10 active minutes, sequential, 5 seconds. No automatic execution of attachments. Runtime verification pending.


## 1.1beta12.28
Scope keyboard avoidance to window geometry and notification transition; separate stopped/paused/running diagnostics from historical video samples. Preserve touch-stop and native swipe continuation. Runtime verification pending.


## 1.1beta12.29
Per-memo one-time wall-clock date/time picker, selectable entries and select-all, sequential test queue, one-time due delivery while the enabled app is foreground (overdue delivered on return), local image thumbnail with original colors and zoomable preview. Previous interval/random settings are ignored; existing memos retain contents and selection and need a reminder date. No system-level background notifications. Existing file import/export retained. Device verification pending.


## 1.1beta12.30
Local generated pink glass file preview image for non-image memo attachments (no underlying file rendering or execution), with type icon, file name, extension, size and user-editable per-memo shared center caption. Preview in the editor before saving; tap a file reminder card to open the native share sheet. Real images retain their original thumbnail and zoom preview. Existing schedule, selection, file storage and passive care banner retained. Device verification pending.

## 1.1beta12.31
Shared one-time reminder date, compact stacked swipeable memo cards, close countdown, attachment browsing. Existing per-item dates ignored; set shared date. Device testing pending.

## 1.1beta12.32
Moving full memo cards with pan and spring, right upper-middle placement, Chinese date picker, local Vision saliency square thumbnails with original image preview. Device testing pending.

## 1.1beta12.33
Right-stacked memo deck, closer edge, countdown reset on page change and preview return, care test inside care settings, compact reminder menu row, animated mango glyph with glass shading. Device testing pending.


## 1.1beta12.52
- 纯文字备忘录标题与正文整体水平、垂直居中，保留附件布局。
- 小芒关心你新增关闭按钮及5秒倒计时，非按钮区域触摸穿透。

## Desktop integration
- SpringBoard desktop memo launcher reads DesktopMemoFloat independently of global scrolling and opens the desktop memo settings. Desktop memo data remains local to SpringBoard.

- 12.36: broaden desktop window selection and remove full-screen dimming and live blur from care/quick settings; test reminder dismisses without animation.

- 12.37: shared local care/memo store and attachments, desktop care/memo menu, child-controller quick panel. Legacy migration imports first available value; device permissions and playback require testing.


### Shared memo storage (12.40)
The optional shared mode uses a single plugin-owned jailbreak-local directory and libSandy for scoped access by injected applications. Diagnostics report real file access rather than local CFPreferences fallback. Local memo mode keeps separate app storage.

### 1.1beta12.52 — beta verification

Memo photo assets use eight CC0 Wikimedia Commons photographs. `tools/prepare_memo_photos.py` downloads and scales them at build time, embeds JPEGs for offline use, and packages the source credits. Runtime does not download images. Device-specific scrolling and playback recognition requires physical-device testing.

### 1.1beta12.52

Adds offline background previews, compact high-contrast controls, refreshed desktop panel, navigation-origin-aware detail handling, Lynx list classification, atomic memo delivery claims, and experimental Kuaishou native table paging and current-cell playback clock probes. App-specific private playback interfaces require on-device validation.

### Beta12.44

Per-memo photo selection and preview; compact two-card desktop panel; stable home overlay handoff; Kuaishou persisted mode selection, explicit playback clock mode and expanded current-cell clock diagnostics. Private playback interfaces remain experimental until verified on-device.

Beta12.57: memo list toolbar contains select/deselect, delete, new and expand/collapse; both modes use an independent list viewport, with outer scrolling only on very short screens. SpringBoard close-all removal is deferred until the current touch dispatch finishes, without touching status-bar or key-window state. Existing eight photographs retained. Device verification pending.

Beta12.58: compact memo list uses a dedicated scroll viewport with explicit content extent, outside the settings scroll view in normal layouts; expand presents a separate memo manager with shared storage, fixed controls and independent scrolling. Close/collapse returns to the refreshed compact settings panel. Extremely short layouts retain outer scrolling for accessibility. Eight existing photographs retained; device validation pending.

Beta12.59: process-wide single memo manager slot, opening/visible/closing lifecycle lock, nonanimated manager presentation and dismissal, recovery for unattached presentations, and bounded process-local runtime diagnostics (100 events, millisecond timestamps, no memo contents). Includes manager lifecycle, scroll geometry and gestures, overlay and keyboard observations, reminder timer transitions and public window/status-bar observations. Device validation pending; process restart clears event history. Original eight images retained.

### 1.1beta12.68
- Reuse the exact 18 existing photo assets; both architectures consume one verified offline resource set.
- Care media categories, immediate no-media return, simplified text library entry, single-icon copy feedback and dynamic floating-edge label.
- WeChat native article/timeline pan fallback and Telegram hidden scroller discovery/diagnostics; device validation pending.

### 1.1beta12.68
- WeChat selection protection and vertical gesture handling; experimental CoreList/Flutter runtime-checked scroll adapter with accessibility paging fallback; device verification required.
- Distinct care card layouts and visual preview; clearer media settings, larger fixed memo actions, video aspect handling.
- Add five CC0 female portrait assets (19–23), preserve 1–18, shared offline prepare job.

### 1.1beta12.68
- First custom scroll step after 120ms, inspect actual CoreList engine runtime signatures and Flutter accessibility scroll nodes; report outcomes. Continuous scrolling is not confirmed on device.
- Return to care settings on successful media selection. Memo list media thumbnails, three shared memo themes (classic, journal, gallery) for regular and expanded reminders; preserve data and interactions.
- Five additional CC0 portraits (24–28); keep all earlier numbered assets.


## 2.0.6
- Free, staggered care cards on a touch-through canvas; persisted card positions during handoff.
- Compact pinned reminder controls and integrated test actions; preserve original reminder functions.
- Kuaishou foreground feed/list priority and native horizontal navigation protection.


## 2.0.6
- Care: compact test label, spring-back dragging, vertical stack gestures.
- Memo: two animated themes, compact previews, media restoration and attachment layout.
- Douyin foreground ownership retry; Kuaishou watch-mode and media type guards; Flutter custom scroll routing.

### 2.0.6
- Unified mode controls, nonmodal hit-testing, single floating entry; ordered memo drag and varied care scatter; ten animated magic themes; shared memo session handoff and care test handoff; gradient edge coverage for file attachments.


### 2.0.7
- 抖音信息流分类和执行方向、快手图文证据、全局编辑及媒体保护、前后台重新启动保护。
- CoreList 位移衰减保护；相册单张浏览页试验性智能切换，默认关闭。
- 关心/备忘录卡片预览统一，展开隐藏倒计时，关心卡片循环与按钮布局。
- 私有页面适配仍需实机验证。


### 2.0.8
- 首轮修复：执行模式显式持久化，手动换页启动诊断，CoreList 可见行无进展保护，Flutter 触摸生命周期调整，卡片布局与拖动、幻雾波浪效果，同场景全局会话及桌面回退优化。
- 跨进程全局面板持续显示、Flutter 实际位移和全部实机兼容性仍需验证；不将接口调用或 CI 成功视为实机验收。


### 2.0.9
- Generalize native interaction protection, including QQ transient menus.
- Douyin native swipe diagnostics and current-feed identity recovery.
- Four-direction native range clamp and stop lock; bounded custom gestures, signed CoreList progress checks; unverifiable custom containers stop conservatively.
- Preserve local control instance on inactive scenes and elapsed shared reminder timing. Cross-process continuous system overlay rendering remains unimplemented.


### 2.0.10
- 抖音：手势起点独立采样、中心索引/作品 ID/同容器偏移验证、原生结束去重及等待稳定，保留首次进入保护。
- SpringBoard 持久非主窗口渲染共享关心和备忘录，本机通知触发测试，前后台不按 App 所有权拆卸。旧独立存储保持原状。悬浮与控制面板仍沿用现有机制；跨场景实际可见性和触摸穿透需实机确认。
- 十款魔法主题：全卡潮汐和多层云雾、主题印记与不同护角纹样、文字样式变化。保留原提醒内容及减少动态效果。
- 保留 Telegram 已实测有效的边界检测和原生交互保护。


### 2.0.11
- 小芒关心：展开、单卡放大和堆叠统一使用首次确定的背景资源，取消展开时随机换图，保留卡片位置记录；既有自定义媒体不被临时照片覆盖。
- 秘境特效：卡片改变尺寸时缩放现有动画层，不重建潮汐、云雾及护角特效；备忘录继续按已解析的图片标识渲染，保留离屏资源回收机制。
- 共享备忘录计时使用 SpringBoard 实际窗口状态及单调时钟，保留展开/交互/预览暂停规则；新增关心实例、全局窗口及倒计时关闭诊断。
- 继承 2.0.10 抖音启动证据、共享提醒持久窗口、边界和原生交互保护。悬浮与控制面板尚未完成全局重构；全部跨场景显示、触摸和视频行为需实机验证。


### 2.0.12
- Distinct per-card built-in photo picks, stable through deck layout; memo random picks avoid duplicates while pool remains.
- Exterior theme ribbons, stronger entrance waves, smaller icons, clearer photos.
- Local per-video sound preferences and styled playback controls; historical videos default muted.
- Avoid whole-panel tap transforms; native hit testing for transparent areas; compact care settings and prominent test buttons.
- Full global panel migration, global return, auto-close and device validation remain pending.


## 2.0.13
- Desktop panel uses a separate non-key SpringBoard control window; switcher eligibility and layer changed; device verification required.
- Added bounded, persistent cross-process diagnostic history, concise output and Settings copy entry; filesystem sharing requires existing carememo access.
- Added home-only panel auto-close timer, presets and custom duration.
- Task video preview uses its existing presenter when available; records missing files and AVPlayer failures. Added local contrast backing for reminder text.
- Full system-wide control-panel migration, quick return and full ten-theme/scroll acceptance remain pending; this build does not claim device validation.


## 2.0.14
- SpringBoard owns the floating launcher and both desktop and app control panel roots; app-specific settings and explicit actions target the app captured on opening, with expiring local commands and acknowledgement. No local App control panel is created. Actual cross-process overlay visibility and keyboard behavior need device tests.
- Added independent native back button for supported injected foreground apps, with safe refusal at root or ambiguous controls, drag and local position. Non-injected apps cannot receive commands; no bypass.
- Added page request/show logs and recovery of parent on failed child presentation, native input key handling, modest card enlargement, stronger waves/halo/burst, and overshoot safety guard. Existing preview, shared diagnostics and panel close timer retained. Full theme visual quality, native navigation coverage and scrolling behavior require device validation.

- Pre-release compile retry: preserve intentionally disabled historical share/owner helpers with unused annotation, add panel main-thread stall watchdog, confirmed IPC acknowledgement, independent return opacity, retained small-deck media, and explicit themed shock/depth transitions. Larger memo decks retain bounded lazy loading. No device validation yet.

- Additional pre-release regression fixes: memo manager keeps its parent visible until successful attachment; media targets the actual panel window; duplicate Douyin begin callbacks preserve captured gesture evidence; explicit scroll start acknowledges the driver's actual return value.


## 2.0.15

- 独立圆形小芒返回窗口、常显、12pt 碰撞避让、独立系统设置开关；锁屏仍隐藏。返回使用独立请求通道、去重、确认及嵌套导航检查。分屏识别以可见且活跃的紧凑 scene 和实际触摸焦点为依据；外部分屏实现若不暴露这些信息仍需适配验证。
- 关心和备忘录标题、内容底色变为 10–13% 透明度，依据照片亮度调整文字，测试按钮改名并增加深浅按压反馈。
- 诊断三项动作成功后关闭面板，去除连续重复悬浮日志；共享锁竞争保留原子文件的稳定读值。
- 抖音首次有效手势确认优化；倒计时在读秒、等待作品切换及键盘避让时尽量持续显示。滑动配置检查节流、减少重复方法扫描。
- 微信 Flutter 独立位移证据采样（真实偏移或可见无障碍节点移动），保留有限未确认行程和停止逻辑，其他容器原阈值不变。Flutter 不暴露可验证位移时仍安全停止，不宣称全场景兼容。
- 需实机验证首次启动、分屏返回、Flutter 位移、60/120Hz 流畅性以及全部界面。


## 2.0.19

- 基于已通过双架构编译的 2.0.15，将小芒返回合并至芒果悬浮：同一 SpringBoard 玻璃外壳，上部打开面板，下部返回上一页；关闭小芒返回后恢复原尺寸与可见规则。
- 合并时收纳 28×72pt，展开 48×84pt，共用拖动、键盘避让和左右位置记忆，独立触控与颜色反馈，不再创建独立返回窗口。
- 保留 2.0.15 微信 Flutter 位移检测、其他容器边界保护、抖音首次启动、读秒、关心/备忘录与诊断修复。仍需实机验证。


### 2.0.19

- Correct the 2.0.18 compiler error in the Douyin grid classifier.
- Global input focus lease, explicit first responder retry and keyboard diagnostics; temporarily elevate only identified native edit-menu windows during owned text editing, then restore their original levels.
- Photos dedicated settings entry, enabled by default unless explicitly disabled, 5s default, verified single-item pager and normal one-up browsing exemption.
- Strengthen WeChat media editor protection and cancel pending slide on protected entry. Device testing required.

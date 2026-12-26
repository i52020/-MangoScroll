# 芒果分屏兼容桥接接口 V1

第三方分屏插件在 SpringBoard 进程主线程调用 SDK，无需链接芒果动态库。未安装芒果时接口不会产生返回动作。

1. 引入 MangoSplitBridge.h，使用 MangoSplitBridgeRegister 注册同步状态提供者，保存返回的 token。
2. 每次查询，通过 MangoSplitBridgeAppend 报告真实宿主 UIView、稳定会话 ID、目标 App Bundle ID、展开状态及实际交互时间。收纳时 expanded 必须为 NO；关闭或销毁时注销，切换应用时立即更新。
3. 用户在展开分屏内实际触摸一次后，使用小芒返回。芒果校验宿主可见性、真实应用触摸焦点、进程心跳及安全返回路径，再由目标 App 执行。
4. 可监听 MANGO_SPLIT_BRIDGE_RESULT 获取已确认的返回结果。不要在第三方回调中自行执行返回或自动重试。
5. 不支持仅依赖截图、桌面图标或后台卡片作为宿主。相同 Bundle ID 的多个实例在 V1 中无法保证区分。目标进程还必须加载芒果插件；对接不等于未经实机测试即可保证所有页面返回。

接口版本与插件版本独立。MangoSplitBridgeDemo.xm 是接入示例，需要接入第三方自己的真实生命周期，不是独立可安装分屏插件。详细约束见 API.md。

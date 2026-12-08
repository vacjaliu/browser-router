# Browser Router

跨平台（Android / iOS / macOS）的默认浏览器路由工具。

把 **Browser Router** 设为系统默认浏览器后，从微信、X 或其他应用点击链接时：
1. **命中域名规则**：原生层零延迟直接拉起对应浏览器打开。
2. **命中「内置解析跳转」**：先在内置 WebView 中打开短链/中转页（如 `t.co`、`bit.ly`），跟随 HTTP 301/302、HTML meta refresh 与 JS 跳转，拿到真实落地 URL 后**自动按域名规则二次路由**到对应浏览器；若落地域名暂无规则，默认自动弹出浏览器选择面板。
3. **未命中规则**：弹出简洁的浏览器选择面板，点选即可打开，并可一键「记住选择」保存为域名规则。

---

## 核心特性

- **系统默认浏览器拦截**：接管外部应用发出的 `http://` / `https://` 链接。
- **灵活的域名规则**：
  - `example.com` / `*.example.com`：匹配该域名及其所有子域名。
  - `news.*.com`：主机名通配符匹配。
  - `x.com/elonmusk`：主机名 + 路径前缀匹配。
  - 多条规则同时命中时，**最长（最具体）的规则优先**。
- **短链解析与二次路由（零硬编码）**：将任意短链域名指向「内置解析跳转」，再为真实目标域名分别配置浏览器即可。
- **规则测试与备份**：支持粘贴链接即时测试规则，以及 JSON 剪贴板导入/导出。
- **分享与快捷指令接入**：支持 Android 系统分享菜单与 iOS `browserrouter://open?url=...`。

---

## 架构设计

项目遵循 **分层架构、依赖倒置（DIP）与开闭原则（OCP）**：

```text
lib/
├── main.dart                                 # 组合根：装配 RouterGateway 与入口 App
└── src/
    ├── core/
    │   ├── gateway/
    │   │   ├── router_gateway.dart           # 平台通信抽象接口（DIP，便于测试与多端扩展）
    │   │   └── method_channel_gateway.dart   # MethodChannel 默认实现
    │   ├── routing/
    │   │   ├── rule_matcher.dart             # PatternStrategy 策略接口 + RuleMatcher 引擎（OCP）
    │   │   └── pattern_utils.dart            # 域名规范化、候选层级生成、URL 提取
    │   └── theme/
    │       ├── app_theme.dart                # 亮/暗双模式设计 Token 与主题
    │       └── browser_brand_registry.dart   # 可扩展的浏览器品牌配色注册表
    ├── models/
    │   └── models.dart                       # Rule / BrowserInfo / CustomBrowser / PlatformInfo
    ├── state/
    │   └── app_state.dart                    # 注入 RouterGateway 的状态管理
    └── ui/
        ├── widgets/                          # 通用设计系统组件（SurfaceCard / IconBadge 等）
        └── features/
            ├── home/                         # 主框架与底部导航
            ├── chooser/                      # 透明选择页与底部弹窗
            ├── rules/                        # 规则列表、测试卡片、规则编辑弹窗
            ├── browsers/                     # 已检测浏览器与 iOS 自定义模板
            └── settings/                     # 默认浏览器状态卡、开关与备份

android/app/src/main/kotlin/com/joesin/browser_router/
├── LinkRouter.kt                 # 独立路由决策器（RouterActivity 与 ResolveBrowserActivity 复用）
├── RuleStore.kt                  # SharedPreferences 持久化 + 原生域名匹配
├── BrowserResolver.kt            # 查询已安装浏览器/图标并拉起目标浏览器
├── RouterActivity.kt             # 无界面默认浏览器入口（命中规则直接转发）
├── ResolveBrowserActivity.kt     # 内置 WebView 短链解析与二次路由
├── ChooserActivity.kt            # 透明 FlutterActivity 承载选择面板
├── MainActivity.kt               # 主界面入口
└── RouterChannel.kt              # MethodChannel 桥接

ios/Runner/
├── LinkRouter.swift              # 独立路由决策器（RouterPlugin 与 InAppBrowserViewController 复用）
├── RuleStore.swift               # UserDefaults 持久化 + 原生域名匹配
├── BrowserCatalog.swift          # URL Scheme 探测 + 自定义模板展开
├── InAppBrowserViewController.swift  # 内置 WKWebView 短链解析与二次路由
├── RouterPlugin.swift            # URL 拦截与 MethodChannel 桥接
└── Runner.entitlements           # com.apple.developer.web-browser 权限模板
```

---

## 构建与运行

### 测试与静态分析
```bash
flutter pub get
flutter analyze
flutter test
```

### Android
```bash
flutter build apk --release
```
安装后在 App 内「设置」→「设为默认浏览器」即可生效。

### macOS（Apple Silicon arm64 / Universal）
```bash
flutter config --enable-macos-desktop
flutter build macos --release
```
- 将编译产物 `build/macos/Build/Products/Release/Browser Router.app` 拖入 `/Applications`，在 App 内「设置」→「设为默认浏览器」即可接管所有外部链接。
- 自动探测系统浏览器及常见指纹浏览器（AdsPower、BitBrowser、Hubstudio、MoreLogin、Dolphin、GoLogin、Octo 等），并支持在「浏览器」页添加自定义 `.app` 路径、URL Scheme 或含 `{url}` 的终端命令/脚本（例如指定 Chrome Profile 或调用指纹浏览器本地 API）。

### iOS
```bash
flutter build ios --no-codesign
```
> **iOS 默认浏览器权限说明**：Apple 要求签名包含 `com.apple.developer.web-browser` Entitlement（模板见 [ios/Runner/Runner.entitlements](ios/Runner/Runner.entitlements)）才能出现在系统的「默认浏览器 App」列表中。向 Apple 申请获批后，在 Xcode 的 `Runner` Target → `Build Settings` 中配置 `Code Signing Entitlements = Runner/Runner.entitlements` 即可。未获批前仍可通过 `browserrouter://open?url=...` 配合「快捷指令」使用。

---

## License

[MIT](LICENSE)

# RouteKit

[English](README.md)

RouteKit 是一个独立的 Swift URL 路由库，提供内置宏注册、路径参数、路由优先级、URL 拦截器、中间件以及同步和异步执行 API。

## 文档

- [在线文档](https://felikslv01.github.io/RouteKit/documentation/routekit/)
- [快速入门](Sources/RouteKit/RouteKit.docc/GettingStarted.md)
- [定义路由](Sources/RouteKit/RouteKit.docc/DefiningRoutes.md)
- [执行路由](Sources/RouteKit/RouteKit.docc/ExecutingRoutes.md)
- [拦截器和中间件](Sources/RouteKit/RouteKit.docc/InterceptorsAndMiddleware.md)
- [安装](Sources/RouteKit/RouteKit.docc/Installation.md)
- [DocC 首页](Sources/RouteKit/RouteKit.docc/RouteKit.md)

README 提供常用功能概览；DocC catalog 包含完整指南和自动生成的 API Reference。可以通过 GitHub Pages 在线阅读，也可以在 Xcode 中打开 package，然后选择 **Product > Build Documentation**。

## 环境要求

- iOS 13.0+
- Mac Catalyst 13.0+
- macOS 10.15+
- Swift 6.0+

iOS 和 Mac Catalyst 的页面路由使用 UIKit，原生 macOS 使用 AppKit。

## Swift Package Manager

在 Xcode 的 Package Dependencies 中添加 RouteKit，或在 `Package.swift` 中声明：

```swift
dependencies: [
    .package(
        url: "https://github.com/FeliksLv01/RouteKit.git",
        from: "0.0.1"
    )
]
```

原生 macOS 请选用已包含 AppKit 支持的提交。0.1.0 及更早版本仅支持 UIKit。

将 `RouteKit` library product 添加到应用 target。SwiftPM 会自动构建库内置的宏 target。

```swift
import RouteKit
```

## 配置

在首次使用前集中配置路由。也可以继续直接设置 `RouterConfig` 的属性。

```swift
Router.configure {
    $0.scheme = "myapp"
}
Router.prepare()
```

可选的 `Router.prepare()` 在主线程同步建表并冻结配置，重复调用不会重新扫描。省略时，首次调用 `open`、`canOpen` 或 `destination` 会自动完成注册。

路由开始工作后，RouteKit 会忽略后续配置变更。首次调用前可设置 `RouterConfig.unhandledErrorHandler` 接收配置和注册错误，此时回调中的 URL 为 `nil`。

RouteKit 会跳过无效声明。同一优先级下，匹配规则相同的路由保留首条注册。例如，`user/:id/detail` 与 `user/:other/detail` 冲突，但可以和 `user/:userId/settings` 共存。

## 页面路由

`RouteViewController` 在 iOS 和 Mac Catalyst 上是 `UIViewController` 的别名，在 macOS 上是 `NSViewController` 的别名。现有 UIKit 路由可以保留原来的方法签名。

UIKit 默认将页面推入当前导航栈。AppKit 默认从键窗口（key window）弹出 sheet，没有键窗口时使用主窗口。没有可用窗口或内容控制器时，默认路由会拒绝请求。窗口已有 sheet 或本身就是 sheet 时，也会拒绝请求。如需自行管理窗口或导航，可在首次路由前配置 `RouterConfig.defaultOpenHandler`。

```swift
import RouteKit

@Route("profile/:id", "user/:id", priority: .high)
struct ProfileRoute: PageRoute {
    func destination(with context: RouteContext) -> RouteViewController? {
        guard let id: Int = context.param("id") else {
            return nil
        }
        return ProfileViewController(id: id)
    }
}
```

单个路径可以写成 `@Route("profile/:id")`。多个路径共用同一优先级。如需分别指定，使用 `@Route(patterns: [.init("profile/:id"), .init("user/:id", priority: .high)])`。

`context.param` 优先读取原类型，也能将字符串解析成 `Int`、`Double`、`Bool` 等类型。参数缺失或解析失败时返回 `nil` 或指定的默认值。

```swift
let page = context.param("page", default: 1)
let animated = context.param("animated", default: true)
```

## 只获取页面

```swift
let page = try await Router.destination("profile/42", params: ["source": "tab"])
```

页面仍经过 URL 拦截器和中间件。RouteKit 只构建页面，不调用页面的 `open` 或默认跳转逻辑。拦截器和中间件自身仍可能弹窗。请求被拦截、匹配到 Action 或页面未创建时返回 `nil`。未匹配到路由或中间件抛错时，错误传给调用方。

## Action 路由

```swift
@Route("session/logout")
struct LogoutRoute: ActionRoute {
    func handle(with context: RouteContext) async throws -> Bool {
        await session.logout()
        return true
    }
}
```

同步入口会立即返回 `RouteExecution`：

```swift
let execution = Router.open("session/logout")
let handled = await execution?.result
execution?.cancel()
```

异步入口会等待路由执行完成：

```swift
let handled = try await Router.open("session/logout")
```

## 路由模式

配置 `RouterConfig.scheme = "myapp"` 后：

| Pattern | Example | Description |
| --- | --- | --- |
| `profile/:id` | `myapp://profile/42` | 命名参数 |
| `docs/*` | `myapp://docs/readme` | 单段通配 |
| `flutter/**` | `myapp://flutter/home/detail` | 多段 catch-all |
| `file/:{name}.json` | `myapp://file/report.json` | 部分参数 |

显式传给 `Router.open(_:params:)` 的参数会覆盖 URL query 和路径参数中的同名值。

## 优先级

```swift
@Route(patterns: [
    .init("profile/*", priority: .low),
    .init("profile/settings", priority: .high),
])
```

匹配顺序为 `high`、`default`、`low`。优先级只决定匹配结果；高优先级 handler 返回 `false` 后，不会继续尝试低优先级 handler。

## 自定义注册

需要动态 pattern 时使用无参宏：

```swift
@Route
struct DynamicRoute: ActionRoute {
    static func register() {
        register(RouteConfiguration.dynamicPattern)
    }

    func handle(with context: RouteContext) async throws -> Bool {
        true
    }
}
```

## 拦截器和中间件

`RouteURLInterceptor` 在路由匹配前执行，可以重写、处理或拒绝 URL。`RouteMiddleware` 在匹配后执行，可以包装全局或单个路由的响应链。

```swift
RouterConfig.urlInterceptors = [LegacyURLInterceptor()]
RouterConfig.middlewares = [AnalyticsMiddleware()]
```

单个路由可以通过 `static var middlewares` 声明自己的中间件。

## License

RouteKit 使用 MIT 许可证。

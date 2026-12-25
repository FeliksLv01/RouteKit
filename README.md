# RouteKit

[简体中文](README.zh-CN.md)

RouteKit is a standalone Swift URL router with built-in macro registration, path parameters, route priorities, URL interceptors, middleware, and synchronous and asynchronous execution APIs.

## Documentation

- [Online documentation](https://felikslv01.github.io/RouteKit/documentation/routekit/)
- [Getting Started](Sources/RouteKit/RouteKit.docc/GettingStarted.md)
- [Defining Routes](Sources/RouteKit/RouteKit.docc/DefiningRoutes.md)
- [Executing Routes](Sources/RouteKit/RouteKit.docc/ExecutingRoutes.md)
- [Interceptors and Middleware](Sources/RouteKit/RouteKit.docc/InterceptorsAndMiddleware.md)
- [Installation](Sources/RouteKit/RouteKit.docc/Installation.md)
- [DocC landing page](Sources/RouteKit/RouteKit.docc/RouteKit.md)

The README is a practical overview. The DocC catalog contains the complete guides and generated API reference. Read it online through GitHub Pages, or open the package in Xcode and choose **Product > Build Documentation**.

## Requirements

- iOS 13.0+
- Mac Catalyst 13.0+
- macOS 10.15+
- Swift 6.0+

Page routes use UIKit on iOS and Mac Catalyst, and AppKit on native macOS.

## Swift Package Manager

Add RouteKit in Xcode under Package Dependencies, or declare it in `Package.swift`:

```swift
dependencies: [
    .package(
        url: "https://github.com/FeliksLv01/RouteKit.git",
        from: "0.0.1"
    )
]
```

For native macOS, select a revision that includes AppKit support. Versions through 0.1.0 support UIKit only.

Add the `RouteKit` library product to your app target. SwiftPM builds the bundled macro target automatically.

```swift
import RouteKit
```

## Configuration

Group settings before first use or set the same properties directly on `RouterConfig`.

```swift
Router.configure {
    $0.scheme = "myapp"
}
Router.prepare()
```

The optional `Router.prepare()` builds the table once on the main actor and freezes configuration. Otherwise the first call to `open`, `canOpen`, or `destination` does this automatically.

RouteKit ignores configuration changes after routing begins. Set `RouterConfig.unhandledErrorHandler` before the first request to receive configuration and registration errors with a `nil` URL.

Invalid patterns are skipped. At the same priority, the first registration for a matching path shape wins. For example, `user/:id/detail` conflicts with `user/:other/detail`, but can coexist with `user/:userId/settings`.

## Page routes

`RouteViewController` is a type alias for `UIViewController` on iOS and Mac Catalyst and `NSViewController` on macOS. Existing UIKit routes can keep their original signatures.

UIKit pushes onto the active navigation stack when available. AppKit presents a sheet from the key window, falling back to the main window when there is no key window. The default route declines the request if there is no host window or content controller, or if the window already has a sheet or is itself a sheet. Set `RouterConfig.defaultOpenHandler` before routing to use your own window or navigation logic.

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

Use `@Route("profile/:id")` for a single path. Aliases share a priority. For different priorities use `@Route(patterns: [.init("profile/:id"), .init("user/:id", priority: .high)])`.

`context.param` preserves typed values and parses strings into types such as `Int`, `Double`, and `Bool`. Missing or invalid values return `nil` or the supplied default.

```swift
let page = context.param("page", default: 1)
let animated = context.param("animated", default: true)
```

## Obtain a page without presenting it

```swift
let page = try await Router.destination("profile/42", params: ["source": "tab"])
```

Page requests run URL interceptors and middleware. RouteKit skips the page's `open` method and the default presenter. Interceptors and middleware can still show their own UI. Intercepted requests, actions, and missing destinations return `nil`. Unmatched routes and middleware errors throw.

## Action routes

```swift
@Route("session/logout")
struct LogoutRoute: ActionRoute {
    func handle(with context: RouteContext) async throws -> Bool {
        await session.logout()
        return true
    }
}
```

The synchronous entry point returns a `RouteExecution` immediately:

```swift
let execution = Router.open("session/logout")
let handled = await execution?.result
execution?.cancel()
```

The asynchronous entry point waits for completion:

```swift
let handled = try await Router.open("session/logout")
```

## Patterns

With `RouterConfig.scheme = "myapp"`:

| Pattern | Example | Description |
| --- | --- | --- |
| `profile/:id` | `myapp://profile/42` | Named parameter |
| `docs/*` | `myapp://docs/readme` | Single-segment wildcard |
| `flutter/**` | `myapp://flutter/home/detail` | Multi-segment catch-all |
| `file/:{name}.json` | `myapp://file/report.json` | Partial parameter |

Parameters passed explicitly to `Router.open(_:params:)` override URL query and path parameters with the same key.

## Priority

```swift
@Route(patterns: [
    .init("profile/*", priority: .low),
    .init("profile/settings", priority: .high),
])
```

Routes are matched in `high`, `default`, then `low` priority order. Priority affects selection only; RouteKit does not fall back to a lower-priority handler when the selected handler returns `false`.

## Custom registration

Use the argument-free macro when a route needs a dynamic pattern:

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

## Interceptors and middleware

`RouteURLInterceptor` runs before route matching and may rewrite, handle, or reject a URL. `RouteMiddleware` runs after matching and can wrap the global or route-specific responder chain.

```swift
RouterConfig.urlInterceptors = [LegacyURLInterceptor()]
RouterConfig.middlewares = [AnalyticsMiddleware()]
```

Individual routes may declare middleware through `static var middlewares`.

## License

RouteKit is available under the MIT license.

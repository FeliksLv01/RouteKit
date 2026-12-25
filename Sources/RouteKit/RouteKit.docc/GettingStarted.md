# Getting Started

Configure RouteKit and create your first page and action routes.

## Configure the router

Set global configuration during application startup, before calling ``Router`` for the
first time:

```swift
import RouteKit

Router.configure {
    $0.scheme = "myapp"
}
Router.prepare()
```

``RouterConfig/scheme`` lets callers use a relative string such as `profile/42`. A fully
qualified URL such as `myapp://profile/42` can be opened without a default scheme.

``Router/prepare()`` performs optional synchronous registration on the main actor.
Repeated calls reuse the table. Configuration freezes on preparation or first use. Configure
the scheme, normalizer, interceptors, middleware, and handlers before that point. Later writes are ignored and reported to
``RouterConfig/unhandledErrorHandler`` with a `nil` URL.

## Declare a page route

Conform a type to ``PageRoute`` and annotate it with `@Route`:

```swift
@Route(patterns: [.init("profile/:id")])
struct ProfileRoute: PageRoute {
    func destination(with context: RouteContext) -> RouteViewController? {
        guard let id = context.urlParams["id"] as? String else {
            return nil
        }
        return ProfileViewController(id: id)
    }
}
```

The macro synthesizes the route initializer and registration code. RouteKit discovers
annotated handlers automatically the first time routing begins.

The ``RouteViewController`` alias resolves to `UIViewController` on iOS and Mac Catalyst
and `NSViewController` on macOS. Existing UIKit routes can keep their original signatures.

UIKit pushes the page onto the active navigation stack when available. AppKit presents
a sheet from the key window's content controller. If there is no key window, it uses
the main window. The built-in AppKit presenter declines the request when there is no
host controller, the window already has a sheet, or the window itself is a sheet.

Set ``RouterConfig/defaultOpenHandler`` during configuration to customize presentation
across routes. To report whether a specific transition succeeded, override
``PageRoute/open(_:context:)`` and return the result.

## Declare an action route

Use ``ActionRoute`` for work that does not require a view controller:

```swift
@Route(patterns: [.init("session/logout")])
struct LogoutRoute: ActionRoute {
    func handle(with context: RouteContext) async throws -> Bool {
        try await session.logout()
        return true
    }
}
```

## Open a route

Await the throwing API when the caller owns error handling:

```swift
let handled = try await Router.open("profile/42")
```

Use the nonthrowing API from synchronous code.

```swift
let execution = Router.open("session/logout")
let handled = await execution?.result
```

Errors from the nonthrowing API are sent to
``RouterConfig/unhandledErrorHandler``. See <doc:ExecutingRoutes> for execution and
cancellation details.

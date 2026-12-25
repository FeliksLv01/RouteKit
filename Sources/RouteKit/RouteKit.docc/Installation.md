# Installation

Integrate RouteKit with Swift Package Manager.

## Requirements

- iOS 13 or later
- Mac Catalyst 13 or later
- macOS 10.15 or later
- Swift 6 or later

Page routes use UIKit on iOS and Mac Catalyst, and AppKit on macOS.
For macOS, select a revision that includes AppKit support. Versions through 0.1.0 support UIKit only.

## Swift Package Manager

Add RouteKit as a package dependency in Xcode, or declare it in `Package.swift`:

```swift
dependencies: [
    .package(
        url: "https://github.com/FeliksLv01/RouteKit.git",
        from: "0.0.1"
    )
]
```

Add the `RouteKit` product to the application target:

```swift
.target(
    name: "MyApp",
    dependencies: ["RouteKit"]
)
```

Swift Package Manager builds the bundled compiler plugin automatically.

## Import the library

```swift
import RouteKit
```

The library exposes both the routing API and the `@Route` macro.

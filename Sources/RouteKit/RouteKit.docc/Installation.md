# Installation

Integrate RouteKit with Swift Package Manager.

## Requirements

- iOS 13 or later
- Mac Catalyst 13 or later
- Swift 6 or later

RouteKit's runtime imports UIKit. Native macOS is not a supported application platform.
The package has a macOS deployment target only because Swift compiler plugins
run on the build host.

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

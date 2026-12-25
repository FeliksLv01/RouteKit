# AGENTS.md

## Project rules

1. RouteKit uses Swift Package Manager. Build the compiler plugin from source in the package.
2. RouteKit is an open-source Swift URL routing library. Source code, tests, and documentation must not reference private applications, internal domains, credentials, or proprietary service dependencies.
3. The runtime supports iOS 13+, Mac Catalyst 13+, and macOS 10.15+. Keep UIKit and AppKit presentation code separate. SwiftPM builds `RouteKitMacros` for the compiler-plugin host.
4. Route handlers use the bundled `@Route` macro. Automatic discovery uses the fixed Mach-O section `__DATA_CONST,__routekit`; keep the macro emission and `RouteSectionReader` in sync.
5. Keep public macro declarations in `Sources/RouteKit` and compiler-plugin implementations in `Sources/RouteKitMacros`, so consumers only import `RouteKit`.
6. Configure `RouterConfig` before the first call to `Router.open` or `Router.canOpen`; configuration is intentionally frozen after routing begins.
7. Changes to matching, registration, priority, interceptors, middleware, or route execution must include corresponding tests in `Tests/RouteKitTests`. Macro behavior changes must include tests in `Tests/RouteKitMacrosTests`.
8. Validate SwiftPM with a generic iOS device build and format xcodebuild output with xcbeautify. Run the iOS suite on an available simulator with `-only-testing:RouteKitTests`. Run `swift test` at the package root for macOS and macro expansion coverage.
9. Do not commit generated Xcode projects, workspaces, DerivedData, or SwiftPM build directories.
10. Do not add file-header comments to new Swift files.
11. Keep `README.md` in English and maintain the equivalent Simplified Chinese documentation in `README.zh-CN.md` when public APIs, requirements, or installation steps change.
12. Document every public API with DocC-compatible comments. Keep the English guides in `Sources/RouteKit/RouteKit.docc` aligned with behavior, and validate documentation changes with an iOS `xcodebuild docbuild`.

## Commits

Use English Conventional Commits, for example:

```text
feat(router): add route middleware
fix(router): preserve explicit URL parameters
```

import Foundation

@MainActor
final class RouterRuntime {
    static let shared = RouterRuntime()

    private enum RegistrationState {
        case idle
        case registering(Registration)
        case registered([RouteTrie<Handler>])
    }

    private typealias Handler = any RouteHandler.Type

    private final class Registration {
        let high = RouteTrieBuilder<Handler>()
        let normal = RouteTrieBuilder<Handler>()
        let low = RouteTrieBuilder<Handler>()
        var errors: [any Error] = []

        func builder(for priority: RoutePriority) -> RouteTrieBuilder<Handler> {
            switch priority {
            case .high: high
            case .default: normal
            case .low: low
            }
        }
    }

    private final class InFlight {
        let handler: any RouteHandler
        var task: Task<Bool, Never>?

        init(handler: any RouteHandler) {
            self.handler = handler
        }
    }

    private var state: RegistrationState = .idle
    private var inFlight: [UUID: InFlight] = [:]
    private var testRouteTypes: [any RouteHandler.Type]?
    private let maxURLInterceptorRewrites = 3

    private init() {}

    func register(pattern: String, priority: RoutePriority, handlerType: any RouteHandler.Type) {
        guard case .registering(let registration) = state else {
            RouterConfig.report(RouteError.registrationFailed)
            return
        }
        do {
            let components = try patternComponents(pattern)
            if let previous = registration.builder(for: priority).register(handlerType, at: components) {
                registration.errors.append(RouteError.duplicatePattern(
                    pattern, existing: previous, rejected: handlerType
                ))
            }
        } catch {
            registration.errors.append(error)
        }
    }

    enum Resolution {
        case route(any RouteHandler.Type, RouteContext)
        case handled(Bool)
    }

    func resolve(_ input: any URLConvertible, params: [String: Any]) throws -> (any RouteHandler.Type, RouteContext) {
        guard case .route(let handlerType, let context) = try resolve(input, params: params, appliesURLInterceptors: false) else {
            throw RouteError.notFound(input.urlValue ?? URL(fileURLWithPath: ""))
        }
        return (handlerType, context)
    }

    func resolve(_ input: any URLConvertible, params: [String: Any], appliesURLInterceptors: Bool) throws -> Resolution {
        try ensureRegistered()
        var url = try routeURL(input)
        var params = params
        if appliesURLInterceptors {
            let intercepted = try applyURLInterceptors(originalURL: url, url: url, params: params, isDryRun: false)
            switch intercepted {
            case .route(let interceptedURL, let interceptedParams):
                url = interceptedURL
                params = interceptedParams
            case .handled(let handled):
                return .handled(handled)
            }
        }
        return try resolve(url: url, params: params)
    }

    private enum URLInterceptorResolution {
        case route(URL, [String: Any])
        case handled(Bool)
    }

    private func applyURLInterceptors(
        originalURL: URL,
        url: URL,
        params: [String: Any],
        isDryRun: Bool
    ) throws -> URLInterceptorResolution {
        guard !RouterConfig.urlInterceptors.isEmpty else {
            return .route(url, params)
        }

        var currentURL = url
        var currentParams = params

        for _ in 0..<maxURLInterceptorRewrites {
            var didRewrite = false
            interceptorLoop: for interceptor in RouterConfig.urlInterceptors {
                let request = RouteURLRequest(originalURL: originalURL, url: currentURL, params: currentParams, isDryRun: isDryRun)
                switch interceptor.intercept(request) {
                case .proceed:
                    continue
                case .rewrite(let rewrittenURL, let rewrittenParams):
                    currentURL = try routeURL(rewrittenURL)
                    if let rewrittenParams {
                        currentParams.merge(rewrittenParams) { _, explicit in explicit }
                    }
                    didRewrite = true
                    break interceptorLoop
                case .handled(let handled):
                    return .handled(handled)
                case .reject:
                    return .handled(false)
                }
            }
            if !didRewrite {
                return .route(currentURL, currentParams)
            }
        }

        throw RouteError.tooManyURLInterceptorRewrites(currentURL)
    }

    private func resolve(url: URL, params: [String: Any]) throws -> Resolution {
        let path = routePath(url)
        guard let (handlerType, captured) = matchedRoute(path: path) else {
            throw RouteError.notFound(url)
        }
        var urlParams: [String: Any] = captured.values
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.forEach { item in
            urlParams[item.name] = item.value ?? ""
        }
        urlParams.merge(params) { _, explicit in explicit }
        return .route(handlerType, RouteContext(url: url, urlParams: urlParams))
    }

    func canResolve(_ input: any URLConvertible) -> Bool {
        do {
            try ensureRegistered()
            let url = try routeURL(input)
            let intercepted = try applyURLInterceptors(originalURL: url, url: url, params: [:], isDryRun: true)
            switch intercepted {
            case .route(let interceptedURL, _):
                return matchedRoute(path: routePath(interceptedURL)) != nil
            case .handled(let handled):
                return handled
            }
        } catch {
            return false
        }
    }

    func start(_ action: any ActionRoute, context: RouteContext) -> RouteExecution {
        let identifier = UUID()
        let record = InFlight(handler: action)
        inFlight[identifier] = record
        let task = Task { @MainActor [action] in
            defer { self.inFlight[identifier] = nil }
            do {
                return try await action.handle(with: context)
            } catch is CancellationError {
                return false
            } catch {
                RouterConfig.unhandledErrorHandler(error, context.url)
                return false
            }
        }
        record.task = task
        return RouteExecution(identifier: identifier, task: task)
    }

    func start(handler: any RouteHandler, operation: @escaping @MainActor () async -> Bool) -> RouteExecution {
        let identifier = UUID()
        let record = InFlight(handler: handler)
        inFlight[identifier] = record
        let task = Task { @MainActor in
            defer { self.inFlight[identifier] = nil }
            return await operation()
        }
        record.task = task
        return RouteExecution(identifier: identifier, task: task)
    }

    func cancel(identifier: UUID) {
        inFlight[identifier]?.task?.cancel()
    }

    func resetForTesting(routeTypes: [any RouteHandler.Type]) {
        inFlight.values.forEach { $0.task?.cancel() }
        inFlight = [:]
        state = .idle
        testRouteTypes = routeTypes
        RouterConfig.resetForTesting()
    }

    private func ensureRegistered() throws {
        switch state {
        case .registered:
            return
        case .registering:
            throw RouteError.registrationReentered
        case .idle:
            break
        }
        let registration = Registration()
        state = .registering(registration)
        RouterConfig.freeze()
        let routeTypes = testRouteTypes ?? RouteSectionReader.routeTypes()
        for routeType in routeTypes { routeType.register() }
        state = .registered([registration.high.build(), registration.normal.build(), registration.low.build()])
        // Publish the complete table before diagnostics can reenter routing.
        for error in registration.errors { RouterConfig.report(error) }
    }

    private func routeURL(_ input: any URLConvertible) throws -> URL {
        guard let inputURL = input.urlValue else { throw RouteError.invalidURL(String(describing: input)) }
        var value = inputURL.absoluteString
        if !value.contains("://") {
            guard let scheme = RouterConfig.scheme, !scheme.isEmpty else { throw RouteError.missingDefaultScheme(value) }
            value = "\(scheme)://\(value.hasPrefix("/") ? String(value.dropFirst()) : value)"
        }
        value = RouterConfig.normalizer?.normalize(value) ?? value
        guard let url = URL(string: value), url.scheme != nil else { throw RouteError.invalidURL(value) }
        return url
    }

    private func patternComponents(_ pattern: String) throws -> [RoutePathComponent] {
        var value = pattern
        if !value.contains("://") {
            guard let scheme = RouterConfig.scheme, !scheme.isEmpty else { throw RouteError.missingDefaultScheme(value) }
            value = "\(scheme)://\(value.hasPrefix("/") ? String(value.dropFirst()) : value)"
        }
        value = RouterConfig.normalizer?.normalize(value) ?? value
        guard let separator = value.range(of: "://") else { throw RouteError.invalidPattern(pattern) }
        let scheme = String(value[..<separator.lowerBound]).lowercased()
        let remainder = value[separator.upperBound...].split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)[0]
        let segments = remainder.split(separator: "/", omittingEmptySubsequences: true)
        guard !scheme.isEmpty, let host = segments.first else { throw RouteError.invalidPattern(pattern) }
        var result: [RoutePathComponent] = [.constant(scheme)]
        for index in segments.indices {
            let value = index == segments.startIndex ? host.lowercased() : String(segments[index])
            let component = try RoutePathComponent(value, pattern: pattern)
            if case .catchall = component, index != segments.index(before: segments.endIndex) {
                throw RouteError.invalidPattern(pattern)
            }
            result.append(component)
        }
        return result
    }

    private func routePath(_ url: URL) -> [String] {
        let path = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath ?? url.path
        return [url.scheme?.lowercased() ?? "", url.host?.lowercased() ?? ""]
            + path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    }

    private func matchedRoute(path: [String]) -> (Handler, RouteMatchParameters)? {
        guard case .registered(let routeTable) = state else { return nil }
        for router in routeTable {
            if let match = router.route(path: path) { return match }
        }
        return nil
    }
}

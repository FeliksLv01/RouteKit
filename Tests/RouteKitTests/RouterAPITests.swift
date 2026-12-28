import XCTest
@testable import RouteKit

@MainActor
final class RouterAPITests: XCTestCase {
    private func configure(allow: Bool = true) {
        Router.resetForTesting(routeTypes: [Detail.self, Delete.self])
        Detail.events = []
        Router.configure {
            $0.scheme = "demo"
            $0.urlInterceptors = [Redirect()]
            $0.middlewares = [Access(allow: allow)]
            $0.defaultOpenHandler = { _, _ in XCTFail("Unexpected presentation") }
        }
    }

    func testConfigureAndPrepareOnce() {
        Router.resetForTesting(routeTypes: [Counter.self])
        Counter.count = 0
        var errors = 0
        Router.configure {
            $0.scheme = "demo"
            $0.unhandledErrorHandler = { error, _ in
                if case RouteError.configurationFrozen = error { errors += 1 }
            }
        }
        XCTAssertEqual(Counter.count, 0)
        Router.prepare()
        XCTAssertEqual(Counter.count, 1)
        Router.prepare()
        Router.configure { $0.scheme = "late" }
        XCTAssertTrue(Router.canOpen("count"))
        XCTAssertEqual(Counter.count, 1)
        XCTAssertEqual(errors, 1)
        XCTAssertEqual(RouterConfig.scheme, "demo")
    }

    func testTypedParameters() throws {
        let object = NSObject()
        let context = RouteContext(url: try XCTUnwrap(URL(string: "demo://detail")), urlParams: [
            "object": object, "id": "42", "rate": "1.5", "active": "TRUE", "hidden": "0", "invalid": "abc"
        ])
        let id: Int? = context.param("id")
        let invalid: Int? = context.param("invalid")
        let passed: NSObject? = context.param("object")
        XCTAssertEqual(id, 42)
        XCTAssertNil(invalid)
        XCTAssertTrue(passed === object)
        XCTAssertEqual(context.param("rate", default: 0.0), 1.5)
        XCTAssertTrue(context.param("active", default: false))
        XCTAssertFalse(context.param("hidden", default: true))
        XCTAssertEqual(context.param("missing", default: 7), 7)
        XCTAssertEqual(context.param("invalid", default: 8), 8)
    }

    func testDestinationUsesAliasesRewriteAndMiddlewareWithoutOpening() async throws {
        configure()
        let page = try await Router.destination("legacy", params: ["page": 3])
        XCTAssertEqual(page?.title, "42/3")
        XCTAssertEqual(Detail.events, ["global", "local", "build"])
        let alias = try await Router.destination("user/7")
        XCTAssertEqual(alias?.title, "7/1")
        XCTAssertTrue(RouteSectionReader.routeTypes().contains { $0 == Detail.self })
    }

    func testDestinationRespectsRejectionAndNeverRunsActions() async throws {
        configure(allow: false)
        let blocked = try await Router.destination("blocked")
        XCTAssertNil(blocked)
        XCTAssertTrue(Detail.events.isEmpty)
        let denied = try await Router.destination("detail/42")
        XCTAssertNil(denied)
        XCTAssertEqual(Detail.events, ["global"])
        configure()
        let action = try await Router.destination("delete")
        XCTAssertNil(action)
        XCTAssertTrue(Detail.events.isEmpty)
        do {
            _ = try await Router.destination("unknown")
            XCTFail("Expected a resolution error")
        } catch RouteError.notFound { }
    }
}

private struct Counter: PageRoute {
    static var count = 0
    static func register() {
        count += 1
        register("count")
    }
}

private struct Redirect: RouteURLInterceptor {
    func intercept(_ request: RouteURLRequest) -> RouteURLInterceptResult {
        switch request.url.host {
        case "legacy": return .rewrite(URL(string: "demo://detail/42?page=2")!)
        case "blocked": return .reject
        default: return .proceed
        }
    }
}

private struct Access: RouteMiddleware {
    let allow: Bool
    var name = "global"

    func respond(to request: RouteRequest, chainingTo next: any RouteResponder) async throws -> RouteResponse {
        Detail.events.append(name)
        guard allow else { return RouteResponse(handled: false) }
        return try await next.respond(to: request)
    }
}

@Route("detail/:id", "user/:id", priority: .high)
@MainActor
private struct Detail: PageRoute {
    static var events: [String] = []
    static var middlewares: [any RouteMiddleware] { [Access(allow: true, name: "local")] }

    func destination(with context: RouteContext) -> RouteViewController? {
        Self.events.append("build")
        guard let id: Int = context.param("id") else { return nil }
        let page = RouteViewController()
        page.title = "\(id)/\(context.param("page", default: 1))"
        return page
    }

    func open(_ page: RouteViewController?, context: RouteContext) -> Bool {
        XCTFail("Unexpected open")
        return false
    }
}

@Route("delete")
@MainActor
private struct Delete: ActionRoute {
    func handle(with context: RouteContext) async throws -> Bool {
        XCTFail("Unexpected action")
        return false
    }
}

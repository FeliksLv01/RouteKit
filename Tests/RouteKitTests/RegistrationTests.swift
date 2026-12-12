import XCTest
@testable import RouteKit

@MainActor
final class RegistrationTests: XCTestCase {
    private func prepare() {
        Router.resetForTesting(routeTypes: [UserRoutes.self, OtherRoutes.self])
        RouterConfig.scheme = "app"
    }

    private func context(_ path: String) throws -> RouteContext {
        try RouterRuntime.shared.resolve(path, params: [:]).1
    }

    func testCapturesBelongToTheWinningRoute() throws {
        prepare()
        XCTAssertEqual(try context("user/42/detail").urlParams as? [String: String], ["id": "42"])
        XCTAssertEqual(try context("user/42/settings").urlParams as? [String: String], ["userId": "42"])
        XCTAssertTrue(try context("user/42/activity").urlParams.isEmpty)
        XCTAssertTrue(try context("user/42/missing").urlParams.isEmpty)
        XCTAssertEqual(try context("user/me/detail").urlParams["id"] as? String, "me")
        XCTAssertTrue(try context("user/me/edit").urlParams.isEmpty)
    }

    func testNestedCapturesSurviveFallbackAndDecodeOnce() throws {
        prepare()
        let fallback = try context("team/a%252Fb/user/42/unknown")
        XCTAssertEqual(fallback.urlParams as? [String: String], ["team": "a%2Fb"])
        let detail = try context("team/a%2Fb/user/42/detail")
        XCTAssertEqual(detail.urlParams as? [String: String], ["team": "a/b", "id": "42"])
    }

    func testDuplicateKeepsFirstHandlerAndReportsBothTypes() throws {
        prepare()
        var diagnostics = 0
        RouterConfig.unhandledErrorHandler = { error, url in
            guard case RouteError.duplicatePattern(let pattern, let existing, let rejected) = error else {
                return XCTFail("Unexpected diagnostic: \(error)")
            }
            diagnostics += 1
            XCTAssertNil(url)
            XCTAssertEqual(pattern, "user/:other/detail")
            XCTAssertTrue(existing == UserRoutes.self)
            XCTAssertTrue(rejected == OtherRoutes.self)
            XCTAssertTrue(Router.canOpen("user/42/settings"))
        }
        let (handler, _) = try RouterRuntime.shared.resolve("user/42/detail", params: [:])
        XCTAssertTrue(handler == UserRoutes.self)
        XCTAssertEqual(diagnostics, 1)
    }

    func testInvalidPatternsDoNotDisableOtherRoutes() {
        Router.resetForTesting(routeTypes: [InvalidRoutes.self])
        RouterConfig.scheme = "app"
        var rejected: [String] = []
        RouterConfig.unhandledErrorHandler = { error, _ in
            if case RouteError.invalidPattern(let pattern) = error { rejected.append(pattern) }
        }
        XCTAssertTrue(Router.canOpen("before"))
        XCTAssertTrue(Router.canOpen("after"))
        XCTAssertFalse(Router.canOpen("bad/path"))
        XCTAssertEqual(rejected, InvalidRoutes.patterns)
    }

    func testFrozenConfigurationIgnoresLateWritesAndReportsOnceWithoutRecursing() {
        Router.resetForTesting(routeTypes: [UserRoutes.self])
        RouterConfig.scheme = "app"
        var diagnostics = 0
        RouterConfig.unhandledErrorHandler = { error, _ in
            guard case RouteError.configurationFrozen = error else { return XCTFail() }
            diagnostics += 1
            RouterConfig.scheme = "recursive"
        }
        XCTAssertTrue(Router.canOpen("user/me/edit"))
        RouterConfig.scheme = "late"
        XCTAssertEqual(RouterConfig.scheme, "app")
        XCTAssertEqual(diagnostics, 1)
        XCTAssertTrue(Router.canOpen("user/me/edit"))
    }

    func testPartialBranchesShareStructureAndRequireFullMatch() throws {
        prepare()
        XCTAssertEqual(try context("file/a.json/info").urlParams["name"] as? String, "a")
        XCTAssertEqual(try context("file/a.json/edit").urlParams["key"] as? String, "a")
        XCTAssertFalse(Router.canOpen("file/a.json.bak/info"))
    }
}

private struct UserRoutes: PageRoute {
    static func register() {
        register("user/:id/detail")
        register("user/me/edit")
        register("user/**")
        register("team/:team/user/:id/detail")
        register("team/:team/user/**")
        register("file/:{name}.json/info")
    }
}

private struct OtherRoutes: PageRoute {
    static func register() {
        register("user/:other/detail")
        register("user/:userId/settings")
        register("user/*/activity")
        register("file/:{key}.json/edit")
    }
}

private struct InvalidRoutes: PageRoute {
    static let patterns = ["bad/**/tail", "bad/:{id", "bad/:{id}.{id}", "bad/:", "bad/:{}"]
    static func register() {
        register("before")
        for pattern in patterns { register(pattern) }
        register("after")
    }
}

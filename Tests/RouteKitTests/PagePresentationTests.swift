import XCTest
@testable import RouteKit
#if os(macOS)
import AppKit
private typealias NativeController = NSViewController
#else
import UIKit
private typealias NativeController = UIViewController
#endif

@MainActor
final class PagePresentationTests: XCTestCase {
    func testNativePageSupportsLookupAndCustomPresentation() async throws {
        Router.resetForTesting(routeTypes: [NativeRoute.self])
        var presented: [NativeController] = []
        RouterConfig.defaultOpenHandler = { (page: NativeController, _) in
            presented.append(page)
        }

        let page: NativeController? = try await Router.destination("demo://native/first")
        XCTAssertEqual(page?.title, "first")
        XCTAssertTrue(presented.isEmpty)

        let handled = try await Router.open("demo://native/second")
        XCTAssertTrue(handled)
        XCTAssertEqual(presented.map(\.title), ["second"])
    }

    #if os(macOS)
    func testSheetNeedsAHostAndCannotPresentItsOwnController() {
        _ = NSApplication.shared
        let presenter = SheetPresenter()
        presenter.view = NSView()
        let window = NSWindow(contentViewController: presenter)
        let page = NSViewController()

        XCTAssertFalse(DefaultPageOpener.presentSheet(page, in: nil))
        XCTAssertFalse(DefaultPageOpener.presentSheet(presenter, in: window))
        XCTAssertNil(presenter.sheet)
        XCTAssertTrue(DefaultPageOpener.presentSheet(page, in: window))
        XCTAssertTrue(presenter.sheet === page)
    }
    #endif
}

private struct NativeRoute: PageRoute {
    static func register() {
        register("demo://native/:id")
    }

    func destination(with context: RouteContext) -> NativeController? {
        let page = NativeController()
        page.title = context.param("id")
        return page
    }
}

#if os(macOS)
private final class SheetPresenter: NSViewController {
    var sheet: NSViewController?

    override func presentAsSheet(_ viewController: NSViewController) {
        sheet = viewController
    }
}
#endif

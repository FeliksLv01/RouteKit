#if os(macOS)
import AppKit

/// The native page controller, `NSViewController` on macOS and `UIViewController` on UIKit platforms.
public typealias RouteViewController = NSViewController

@MainActor
enum DefaultPageOpener {
    static func open(_ page: NSViewController) -> Bool {
        presentSheet(page, in: NSApp?.keyWindow ?? NSApp?.mainWindow)
    }

    static func presentSheet(_ page: NSViewController, in window: NSWindow?) -> Bool {
        guard let window, window.attachedSheet == nil, window.sheetParent == nil,
              let presenter = window.contentViewController, presenter !== page else { return false }
        presenter.presentAsSheet(page)
        return true
    }
}
#else
import UIKit

/// The native page controller, `UIViewController` on UIKit platforms and `NSViewController` on macOS.
public typealias RouteViewController = UIViewController

@MainActor
enum DefaultPageOpener {
    static func open(_ page: UIViewController) -> Bool {
        // UIKit has always accepted a non-nil destination even without a navigation stack.
        pushIfPossible(page)
        return true
    }

    private static func pushIfPossible(_ page: UIViewController) {
        guard let root = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController else { return }
        let top = topViewController(from: root)
        guard let navigationController = (top as? UINavigationController) ?? top.navigationController else { return }
        navigationController.pushViewController(page, animated: true)
    }

    private static func topViewController(from viewController: UIViewController) -> UIViewController {
        if let presented = viewController.presentedViewController {
            return topViewController(from: presented)
        }
        if let navigationController = viewController as? UINavigationController,
           let visible = navigationController.visibleViewController {
            return topViewController(from: visible)
        }
        if let tabBarController = viewController as? UITabBarController,
           let selected = tabBarController.selectedViewController {
            return topViewController(from: selected)
        }
        return viewController
    }
}
#endif

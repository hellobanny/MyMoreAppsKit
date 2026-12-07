import StoreKit
import UIKit

/// 应用内弹出 App Store 页面；失败时退回系统 App Store。
@MainActor
enum MoreAppsStore {

    static func open(_ item: MoreAppsItem) {
        guard let presenter = topViewController() else {
            openExternally(item)
            return
        }

        let controller = SKStoreProductViewController()
        let parameters: [String: Any] = [SKStoreProductParameterITunesItemIdentifier: item.appStoreID]

        controller.loadProduct(withParameters: parameters) { success, _ in
            guard success else {
                Task { @MainActor in
                    controller.dismiss(animated: true)
                    openExternally(item)
                }
                return
            }
        }

        presenter.present(controller, animated: true)
    }

    static func openExternally(_ item: MoreAppsItem) {
        UIApplication.shared.open(item.storeURL)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }

        guard var controller = scene?.windows.first(where: \.isKeyWindow)?.rootViewController else {
            return nil
        }

        while let presented = controller.presentedViewController {
            controller = presented
        }

        // 导航控制器 / Tab 控制器停在容器本身上时往下找可见的子控制器。
        if let navigation = controller as? UINavigationController {
            return deepest(navigation.visibleViewController)
        }
        if let tab = controller as? UITabBarController {
            return deepest(tab.selectedViewController)
        }
        return controller
    }

    private static func deepest(_ controller: UIViewController?) -> UIViewController? {
        guard let controller else { return nil }
        if let navigation = controller as? UINavigationController {
            return deepest(navigation.visibleViewController)
        }
        if let tab = controller as? UITabBarController {
            return deepest(tab.selectedViewController)
        }
        if let presented = controller.presentedViewController {
            return deepest(presented)
        }
        return controller
    }
}
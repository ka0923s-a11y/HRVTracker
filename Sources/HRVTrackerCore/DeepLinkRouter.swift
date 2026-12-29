import Foundation

public enum DeepLinkRouter {
    public static let todayTab = 0
    public static let analyticsTab = 1
    public static let trendsTab = 2
    public static let insightsTab = 3
    public static let settingsTab = 4
    public static let mainTabSelectionKey = "mainTabSelection"
    public static let pendingMainTabSelectionKey = "pendingMainTabSelection"
    public static let pendingMainTabSelectionTokenKey = "pendingMainTabSelectionToken"
    public static let handledMainTabSelectionTokenKey = "handledMainTabSelectionToken"

    public static func requestTab(_ tab: Int, defaults: UserDefaults = .standard) {
        guard (todayTab...settingsTab).contains(tab) else { return }
        defaults.set(tab, forKey: mainTabSelectionKey)
        defaults.set(tab, forKey: pendingMainTabSelectionKey)
        defaults.set(UUID().uuidString, forKey: pendingMainTabSelectionTokenKey)
    }

    public static func consumePendingTab(defaults: UserDefaults = .standard) -> Int? {
        guard let token = defaults.string(forKey: pendingMainTabSelectionTokenKey),
              token != defaults.string(forKey: handledMainTabSelectionTokenKey),
              defaults.object(forKey: pendingMainTabSelectionKey) != nil else { return nil }
        let tab = defaults.integer(forKey: pendingMainTabSelectionKey)
        defaults.set(token, forKey: handledMainTabSelectionTokenKey)
        guard (todayTab...settingsTab).contains(tab) else { return nil }
        return tab
    }

    public static func tabIndex(forURLHost host: String?) -> Int {
        switch host {
        case "analytics": return analyticsTab
        case "trends": return trendsTab
        case "insights": return insightsTab
        case "settings": return settingsTab
        default: return todayTab
        }
    }
}

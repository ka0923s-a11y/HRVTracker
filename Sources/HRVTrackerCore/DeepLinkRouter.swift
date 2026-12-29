import Foundation

public enum DeepLinkRouter {
    public static let todayTab = 0
    public static let analyticsTab = 1
    public static let trendsTab = 2
    public static let insightsTab = 3

    public static func tabIndex(forURLHost host: String?) -> Int {
        switch host {
        case "analytics": return analyticsTab
        case "trends": return trendsTab
        case "insights": return insightsTab
        default: return todayTab
        }
    }
}

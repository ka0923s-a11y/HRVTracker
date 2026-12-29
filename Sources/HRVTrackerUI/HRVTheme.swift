import SwiftUI
import HRVTrackerCore
#if canImport(UIKit)
import UIKit
#endif

public enum HRVTheme {
    public static let mint = adaptiveColor(light: (0.0, 0.52, 0.36), dark: (0.16, 0.86, 0.64))
    public static let cyan = adaptiveColor(light: (0.0, 0.42, 0.76), dark: (0.20, 0.72, 1.0))
    public static let violet = adaptiveColor(light: (0.38, 0.25, 0.78), dark: (0.58, 0.45, 1.0))
    public static let amber = adaptiveColor(light: (0.66, 0.35, 0.0), dark: (1.0, 0.68, 0.20))
    public static let rose = adaptiveColor(light: (0.74, 0.12, 0.23), dark: (1.0, 0.30, 0.42))
    public static let onAccent = adaptiveColor(light: (1, 1, 1), dark: (0, 0, 0))

    public static var appGradient: LinearGradient {
        LinearGradient(
            colors: [
                adaptiveColor(light: (0.91, 0.98, 0.96), dark: (0.03, 0.08, 0.12)),
                adaptiveColor(light: (0.88, 0.95, 1.0), dark: (0.02, 0.15, 0.19))
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static var widgetBackground: Color {
        adaptiveColor(light: (0.93, 0.98, 0.97), dark: (0.04, 0.10, 0.13))
    }

    public static var cardBackground: Color {
        #if os(watchOS)
        Color.white.opacity(0.10)
        #elseif canImport(UIKit)
        Color(.secondarySystemBackground)
        #else
        Color.gray.opacity(0.12)
        #endif
    }

    public static var primaryText: Color {
        #if os(watchOS)
        Color.white
        #else
        Color.primary
        #endif
    }

    public static func scoreColor(_ score: Double) -> Color {
        switch score {
        case 85...: return mint
        case 70..<85: return cyan
        case 50..<70: return violet
        case 35..<50: return amber
        default: return rose
        }
    }

    public static func severityColor(_ severity: Insight.Severity) -> Color {
        switch severity {
        case .positive: return mint
        case .neutral: return cyan
        case .attention: return amber
        case .warning: return rose
        }
    }

    private static func adaptiveColor(light: (red: Double, green: Double, blue: Double), dark: (red: Double, green: Double, blue: Double)) -> Color {
        #if canImport(UIKit)
        Color(uiColor: UIColor { traits in
            let components = traits.userInterfaceStyle == .light ? light : dark
            return UIColor(red: components.red, green: components.green, blue: components.blue, alpha: 1)
        })
        #else
        Color(red: dark.red, green: dark.green, blue: dark.blue)
        #endif
    }
}

public extension View {
    func premiumCard(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
            }
    }

    func compactCard(padding: CGFloat = 12) -> some View {
        self
            .padding(padding)
            .background(HRVTheme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

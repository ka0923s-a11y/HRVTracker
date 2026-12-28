import SwiftUI
import HRVTrackerCore

public enum HRVTheme {
    public static let mint = Color(red: 0.16, green: 0.86, blue: 0.64)
    public static let cyan = Color(red: 0.20, green: 0.72, blue: 1.0)
    public static let violet = Color(red: 0.58, green: 0.45, blue: 1.0)
    public static let amber = Color(red: 1.0, green: 0.68, blue: 0.20)
    public static let rose = Color(red: 1.0, green: 0.30, blue: 0.42)

    public static var appGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.03, green: 0.08, blue: 0.12), Color(red: 0.02, green: 0.15, blue: 0.19)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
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
}

public extension View {
    func premiumCard(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
            }
    }

    func compactCard(padding: CGFloat = 12) -> some View {
        self
            .padding(padding)
            .background(HRVTheme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

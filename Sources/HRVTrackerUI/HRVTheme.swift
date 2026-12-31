import SwiftUI
import HRVTrackerCore
#if canImport(UIKit)
import UIKit
#endif

public enum HRVTheme {
    public static let mint = adaptiveColor(light: (0.0, 0.48, 0.33), dark: (0.16, 0.86, 0.64), lightHighContrast: (0.0, 0.42, 0.29), darkHighContrast: (0.12, 0.94, 0.70))
    public static let cyan = adaptiveColor(light: (0.0, 0.42, 0.76), dark: (0.20, 0.72, 1.0), lightHighContrast: (0.0, 0.34, 0.68), darkHighContrast: (0.36, 0.82, 1.0))
    public static let violet = adaptiveColor(light: (0.38, 0.25, 0.78), dark: (0.58, 0.45, 1.0), lightHighContrast: (0.29, 0.18, 0.68), darkHighContrast: (0.68, 0.58, 1.0))
    public static let amber = adaptiveColor(light: (0.66, 0.35, 0.0), dark: (1.0, 0.68, 0.20), lightHighContrast: (0.56, 0.29, 0.0), darkHighContrast: (1.0, 0.76, 0.28))
    public static let rose = adaptiveColor(light: (0.74, 0.12, 0.23), dark: (1.0, 0.30, 0.42), lightHighContrast: (0.62, 0.06, 0.16), darkHighContrast: (1.0, 0.42, 0.54))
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

    public static var widgetGradient: LinearGradient {
        LinearGradient(
            colors: [
                widgetBackground,
                adaptiveColor(light: (0.87, 0.95, 1.0), dark: (0.02, 0.16, 0.20))
            ],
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

    public static var solidCardBackground: Color {
        #if os(watchOS)
        Color(white: 0.13)
        #elseif canImport(UIKit)
        Color(.secondarySystemBackground)
        #else
        Color(white: 0.16)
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

    private static func adaptiveColor(
        light: (red: Double, green: Double, blue: Double),
        dark: (red: Double, green: Double, blue: Double),
        lightHighContrast: (red: Double, green: Double, blue: Double)? = nil,
        darkHighContrast: (red: Double, green: Double, blue: Double)? = nil
    ) -> Color {
        #if canImport(UIKit) && !os(watchOS)
        Color(uiColor: UIColor { traits in
            let isLight = traits.userInterfaceStyle == .light
            let usesHighContrast = traits.accessibilityContrast == .high
            let components: (red: Double, green: Double, blue: Double)
            if isLight {
                components = usesHighContrast ? (lightHighContrast ?? light) : light
            } else {
                components = usesHighContrast ? (darkHighContrast ?? dark) : dark
            }
            return UIColor(red: components.red, green: components.green, blue: components.blue, alpha: 1)
        })
        #else
        Color(red: dark.red, green: dark.green, blue: dark.blue)
        #endif
    }
}

public extension HRVTheme {
    static let cardCornerRadius: CGFloat = 26
    static let compactCornerRadius: CGFloat = 18
    static let narrowContentMaxWidth: CGFloat = 680
    static let contentMaxWidth: CGFloat = 760
    static let wideContentMaxWidth: CGFloat = 860

    static func accentGradient(for tint: Color) -> LinearGradient {
        LinearGradient(
            colors: [tint, tint.opacity(0.72), cyan.opacity(0.88)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var cardHighlight: LinearGradient {
        LinearGradient(
            colors: [Color.white.opacity(0.16), Color.white.opacity(0.025), Color.clear],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var cardSubtleHighlight: LinearGradient {
        LinearGradient(
            colors: [Color.white.opacity(0.10), Color.white.opacity(0.015), Color.clear],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

public extension View {
    func premiumCard(padding: CGFloat = 16, accent: Color? = nil) -> some View {
        modifier(PremiumCardModifier(padding: padding, accent: accent, compact: false))
    }

    func compactCard(padding: CGFloat = 12, accent: Color? = nil) -> some View {
        modifier(PremiumCardModifier(padding: padding, accent: accent, compact: true))
    }
}

private struct PremiumCardModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    let padding: CGFloat
    let accent: Color?
    let compact: Bool

    func body(content: Content) -> some View {
        let radius = compact ? HRVTheme.compactCornerRadius : HRVTheme.cardCornerRadius
        let material: Material = compact ? .thin : .ultraThin
        return content
            .padding(padding)
            .background {
                if reduceTransparency || increaseContrast {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(HRVTheme.solidCardBackground)
                } else {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(material)
                        .overlay {
                            RoundedRectangle(cornerRadius: radius, style: .continuous)
                                .fill(compact ? HRVTheme.cardSubtleHighlight : HRVTheme.cardHighlight)
                        }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(strokeStyle, lineWidth: increaseContrast ? 1.5 : 1)
            }
            .shadow(color: Color.black.opacity(increaseContrast ? 0.025 : (compact ? 0.07 : 0.11)), radius: compact ? 10 : 18, x: 0, y: compact ? 5 : 10)
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private var strokeStyle: AnyShapeStyle {
        if increaseContrast {
            if let accent {
                return AnyShapeStyle(accent.opacity(compact ? 0.52 : 0.58))
            }
            return AnyShapeStyle(Color.primary.opacity(0.36))
        }
        if let accent {
            if compact {
                return AnyShapeStyle(accent.opacity(0.22))
            }
            return AnyShapeStyle(LinearGradient(colors: [accent.opacity(0.42), Color.primary.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        if compact {
            return AnyShapeStyle(Color.primary.opacity(0.08))
        }
        return AnyShapeStyle(LinearGradient(colors: [Color.white.opacity(0.22), Color.primary.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

public struct HRVPremiumBackground: View {
    public init() {}

    public var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 180)
            let height = max(proxy.size.height, 180)
            let glowRadius = min(width * 0.12, 56)
            ZStack {
                HRVTheme.appGradient
                Circle()
                    .fill(HRVTheme.mint.opacity(0.18))
                    .frame(width: width * 0.86)
                    .blur(radius: glowRadius)
                    .position(x: width * 0.06, y: height * 0.10)
                Circle()
                    .fill(HRVTheme.cyan.opacity(0.16))
                    .frame(width: width * 0.92)
                    .blur(radius: glowRadius * 1.08)
                    .position(x: width * 0.98, y: height * 0.28)
                Circle()
                    .fill(HRVTheme.violet.opacity(0.10))
                    .frame(width: width * 0.78)
                    .blur(radius: glowRadius)
                    .position(x: width * 0.36, y: height * 1.02)
            }
        }
    }
}

public struct PremiumIconBadge: View {
    public let systemImage: String
    public let tint: Color
    public let size: CGFloat

    public init(systemImage: String, tint: Color, size: CGFloat = 34) {
        self.systemImage = systemImage
        self.tint = tint
        self.size = size
    }

    public var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(HRVTheme.onAccent)
            .frame(width: size, height: size)
            .background(HRVTheme.accentGradient(for: tint), in: Circle())
            .overlay {
                Circle().strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
            }
            .shadow(color: tint.opacity(0.26), radius: size * 0.16, x: 0, y: size * 0.07)
            .accessibilityHidden(true)
    }
}

public struct PremiumStatusPill: View {
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    public let title: String
    public let systemImage: String
    public let tint: Color

    public init(_ title: String, systemImage: String, tint: Color) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
    }

    public var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(increaseContrast ? 0.22 : 0.13), in: Capsule())
            .overlay {
                Capsule().strokeBorder(tint.opacity(increaseContrast ? 0.55 : 0.20), lineWidth: increaseContrast ? 1.2 : 0.8)
            }
            .accessibilityElement(children: .combine)
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }
}

public struct PremiumPrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let tint: Color

    public init(tint: Color = HRVTheme.mint) {
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(HRVTheme.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(HRVTheme.accentGradient(for: tint), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
            }
            .shadow(color: tint.opacity(0.24), radius: 12, x: 0, y: 6)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
    }
}

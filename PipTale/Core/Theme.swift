import SwiftUI
import UIKit

enum Theme {
    static let ink = Color(hex: 0x0B0F14)
    static let paper = Color(hex: 0xF6F7F9)
    static let accent = Color(hex: 0x14C8B8)
    static let accentDark = Color(hex: 0x2EE0CF)
    static let accentInk = Color(hex: 0x04211F)
    static let amber = Color(hex: 0xFFB020)
    static let success = Color(hex: 0x22C55E)
    static let danger = Color(hex: 0xEF4444)

    static let background = Color.adaptive(light: 0xF6F7F9, dark: 0x0B0F14)
    static let surface = Color.adaptive(light: 0xFFFFFF, dark: 0x141A21)
    static let surface2 = Color.adaptive(light: 0xEEF0F3, dark: 0x1C242D)
    static let textPrimary = Color.adaptive(light: 0x0B0F14, dark: 0xF2F4F7)
    static let textSecondary = Color.adaptive(light: 0x5B6472, dark: 0x9AA4B2)
    static let border = Color.adaptiveAlpha(light: 0x0B0F14, lightAlpha: 0.10, dark: 0xFFFFFF, darkAlpha: 0.10)
    static let accentFill = Color.adaptive(light: 0x14C8B8, dark: 0x2EE0CF)

    static let cardRadius: CGFloat = 16
    static let controlRadius: CGFloat = 12

    static let titleFont = Font.system(size: 28, weight: .bold, design: .rounded)
    static let sectionFont = Font.system(size: 20, weight: .semibold, design: .rounded)
    static let headlineFont = Font.system(size: 15, weight: .semibold, design: .rounded)
    static let bodyFont = Font.system(size: 14, weight: .regular, design: .rounded)
    static let captionFont = Font.system(size: 12, weight: .regular, design: .rounded)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }

    static func adaptiveAlpha(light: UInt32, lightAlpha: CGFloat, dark: UInt32, darkAlpha: CGFloat) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: dark, alpha: darkAlpha)
                : UIColor(hex: light, alpha: lightAlpha)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headlineFont)
            .foregroundStyle(Theme.accentInk)
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(Theme.accentFill.opacity(configuration.isPressed ? 0.8 : 1), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headlineFont)
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(Theme.surface.opacity(configuration.isPressed ? 0.7 : 1), in: Capsule())
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardBackground(padding: padding))
    }
}

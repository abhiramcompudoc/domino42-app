import SwiftUI

#if canImport(UIKit)
import UIKit
private typealias PlatformColor = UIColor
#elseif canImport(AppKit)
import AppKit
private typealias PlatformColor = NSColor
#endif

/// Original, copyright-safe design system for the app.
/// This intentionally avoids APK-derived palettes/textures and focuses on readability.
enum DesignTheme {

    static func background(highContrast: Bool) -> some View {
        BackgroundView(highContrast: highContrast)
    }

    static func surfaceFill(highContrast: Bool) -> Color {
        // Dynamic system surface that automatically adapts to Light/Dark.
        // High contrast keeps the same surface but relies on stronger strokes.
        return Color(platformSecondaryBackground)
    }

    static func surfaceStroke(highContrast: Bool) -> Color {
        Color.primary.opacity(highContrast ? 0.42 : 0.18)
    }

    static func accent(highContrast: Bool) -> Color {
        highContrast ? Color.primary : Color(red: 0.05, green: 0.55, blue: 0.35)
    }

    static func warning(highContrast: Bool) -> Color {
        highContrast ? Color(red: 1.0, green: 0.25, blue: 0.25) : Color(red: 1.0, green: 0.35, blue: 0.35)
    }

    static func card<Content: View>(highContrast: Bool, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(12)
            .background(surfaceFill(highContrast: highContrast), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(surfaceStroke(highContrast: highContrast), lineWidth: highContrast ? 1.5 : 1)
            )
            .shadow(color: Color.black.opacity(highContrast ? 0.16 : 0.08), radius: 8, x: 0, y: 2)
    }
}

private struct BackgroundView: View {
    let highContrast: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if highContrast {
            Color(platformBackground)
        } else if scheme == .dark {
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.10, blue: 0.12),
                    Color(red: 0.02, green: 0.03, blue: 0.04),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            LinearGradient(
                colors: [
                    Color(red: 0.90, green: 0.92, blue: 0.95),
                    Color(red: 0.78, green: 0.82, blue: 0.88),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

private var platformBackground: PlatformColor {
#if canImport(UIKit)
    return .systemBackground
#else
    return .windowBackgroundColor
#endif
}

private var platformSecondaryBackground: PlatformColor {
#if canImport(UIKit)
    return .secondarySystemBackground
#else
    return .controlBackgroundColor
#endif
}


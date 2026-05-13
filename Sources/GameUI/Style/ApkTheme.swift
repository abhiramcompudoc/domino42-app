import SwiftUI

enum ApkTheme {
    // Colors extracted from decoded APK `res/values/colors.xml`.
    static let maroon = Color(argb: 0xFF500000)
    static let black = Color(argb: 0xFF000000)
    static let silver = Color(argb: 0xFFC0C0C0)
    static let scoreGreen = Color(argb: 0xFF07AA1E)
    static let yellow = Color(argb: 0xFFFFFF00)

    static let boardFill = Color(argb: 0xFF203030)

    static let boardCornerRadius: CGFloat = 8
    static let boardStrokeWidth: CGFloat = 4
    static let scoreStrokeWidth: CGFloat = 1
    static let boxPadding: CGFloat = 7

    static func playBackground() -> some View {
        // Android: rectangle.xml uses a radial gradient maroon -> black with radius 800.
        RadialGradient(
            colors: [maroon, black],
            center: .center,
            startRadius: 0,
            endRadius: 800
        )
    }

    static func scoreBox<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(boxPadding)
            .background(black)
            .overlay(
                RoundedRectangle(cornerRadius: boardCornerRadius)
                    .stroke(silver, lineWidth: scoreStrokeWidth)
            )
            .clipShape(RoundedRectangle(cornerRadius: boardCornerRadius))
    }

    static func board<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(boxPadding)
            .background(boardFill)
            .overlay(
                RoundedRectangle(cornerRadius: boardCornerRadius)
                    .stroke(silver, lineWidth: boardStrokeWidth)
            )
            .clipShape(RoundedRectangle(cornerRadius: boardCornerRadius))
    }
}

private extension Color {
    init(argb: UInt32) {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}


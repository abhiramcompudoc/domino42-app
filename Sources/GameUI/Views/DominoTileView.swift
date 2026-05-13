import SwiftUI
import GameCore

public struct DominoTileView: View {
    public let domino: Domino
    public var pipStyle: PipStyle
    public var showsTrumpMarker: Bool
    public var enhancePips: Bool

    public init(domino: Domino) {
        self.domino = domino
        self.pipStyle = .black
        self.showsTrumpMarker = false
        self.enhancePips = true
    }

    public init(domino: Domino, pipStyle: PipStyle = .colored, showsTrumpMarker: Bool = false, enhancePips: Bool = true) {
        self.domino = domino
        self.pipStyle = pipStyle
        self.showsTrumpMarker = showsTrumpMarker
        self.enhancePips = enhancePips
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let corner = max(6.0, min(12.0, min(w, h) * 0.08))
            let stroke = max(1.0, min(2.0, min(w, h) * 0.018))
            // Center divider: thicker + higher-contrast for legibility.
            let midStroke = max(2.0, stroke * 1.35)

            ZStack {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Color(white: 0.97))
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .stroke(Color.black.opacity(0.28), lineWidth: stroke)
                    )
                    .shadow(color: .black.opacity(0.18), radius: 2.5, x: 0, y: 1.5)

                // Divider line
                Rectangle()
                    .fill(Color.black.opacity(0.55))
                    .frame(width: midStroke)
                    .overlay {
                        Rectangle()
                            .fill(Color.white.opacity(0.35))
                            .frame(width: max(1.0, midStroke * 0.28))
                    }

                pipCluster(pips: domino.a, side: .left, size: geo.size)
                    .modifier(pipEnhancement)
                pipCluster(pips: domino.b, side: .right, size: geo.size)
                    .modifier(pipEnhancement)

                if showsTrumpMarker {
                    RoundedRectangle(cornerRadius: corner * 0.55, style: .continuous)
                        .stroke(Color(red: 0.15, green: 0.65, blue: 0.35), lineWidth: stroke * 1.4)
                        .padding(stroke * 0.9)
                        .accessibilityHidden(true)
                }
            }
        }
        .aspectRatio(324.0 / 164.0, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Domino \(domino.a)-\(domino.b)")
    }

    public enum PipStyle: Sendable {
        case black
        case colored
    }

    private var pipEnhancement: some ViewModifier {
        PipEnhancement(enabled: enhancePips, style: pipStyle)
    }

    private enum Side { case left, right }

    @ViewBuilder
    private func pipCluster(pips: Int, side: Side, size: CGSize) -> some View {
        if pips == 0 { EmptyView() }
        else {
            let positions = pipPositions(pips: pips)
            let color: Color = switch pipStyle {
            case .black:
                .black.opacity(0.95)
            case .colored:
                pipColor(pips: pips)
            }

            let halfW = size.width / 2.0
            // Slightly larger insets so bigger pips don’t collide at 6-pip layouts.
            let insetX = halfW * 0.18
            let insetY = size.height * 0.18
            let areaW = halfW - insetX * 2
            let areaH = size.height - insetY * 2

            // Dot size scales with tile size and stays chunky for older eyes.
            // User request: keep tile size the same, make pips ~50% larger.
            let dot = max(6.8, min(18.0, min(areaW, areaH) * 0.40))

            ZStack {
                ForEach(Array(positions.enumerated()), id: \.offset) { _, pt in
                    Circle()
                        .fill(color)
                        .shadow(color: .black.opacity(0.10), radius: 0.8, x: 0, y: 0.6)
                        .frame(width: dot, height: dot)
                        .position(
                            x: (side == .left ? 0 : halfW) + insetX + pt.x * areaW,
                            y: insetY + pt.y * areaH
                        )
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func pipColor(pips: Int) -> Color {
        // Original palette: stable, readable, not APK-derived.
        switch pips {
        case 1: return Color(red: 0.15, green: 0.55, blue: 0.95) // blue
        case 2: return Color(red: 0.10, green: 0.78, blue: 0.45) // green
        case 3: return Color(red: 0.95, green: 0.45, blue: 0.25) // orange
        case 4: return Color(red: 0.72, green: 0.30, blue: 0.92) // purple
        case 5: return Color(red: 0.95, green: 0.25, blue: 0.45) // pink/red
        case 6: return Color(red: 0.18, green: 0.78, blue: 0.78) // teal
        default: return Color.black.opacity(0.85)
        }
    }

    /// Normalized pip layout in a 3x3 grid with coordinates in 0..1.
    private func pipPositions(pips: Int) -> [CGPoint] {
        let tl = CGPoint(x: 0.0, y: 0.0)
        let tr = CGPoint(x: 1.0, y: 0.0)
        let ml = CGPoint(x: 0.0, y: 0.5)
        let mr = CGPoint(x: 1.0, y: 0.5)
        let bl = CGPoint(x: 0.0, y: 1.0)
        let br = CGPoint(x: 1.0, y: 1.0)
        let c = CGPoint(x: 0.5, y: 0.5)

        switch pips {
        case 1: return [c]
        case 2: return [tl, br]
        case 3: return [tl, c, br]
        case 4: return [tl, tr, bl, br]
        case 5: return [tl, tr, c, bl, br]
        case 6: return [tl, ml, bl, tr, mr, br]
        default: return []
        }
    }
}

private struct PipEnhancement: ViewModifier {
    let enabled: Bool
    let style: DominoTileView.PipStyle
    typealias Body = AnyView

    func body(content: Content) -> AnyView {
        guard enabled else { return AnyView(content) }
        switch style {
        case .black:
            // Black pips already read well; keep this extremely subtle.
            return AnyView(content.shadow(color: .white.opacity(0.08), radius: 0.6, x: 0, y: 0.5))
        case .colored:
            // Make colored pips feel more “premium”: a crisp shadow + a subtle glossy highlight.
            return AnyView(
                content
                    .saturation(1.18)
                    .contrast(1.15)
                    .shadow(color: .black.opacity(0.38), radius: 1.4, x: 0, y: 1.2)
                    .overlay {
                        LinearGradient(
                            colors: [Color.white.opacity(0.55), Color.white.opacity(0.0)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .blendMode(.screen)
                        .mask(content.blur(radius: 0.2))
                        .opacity(0.75)
                    }
            )
        }
    }
}


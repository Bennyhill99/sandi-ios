import SwiftUI
import UIKit

// Visual language from the Lovable designs: near-black gradient, mint accent,
// soft sage "charm" sphere, rounded cards with hairline borders.

extension Color {
    static let sandiMint = Color(red: 0.706, green: 0.902, blue: 0.855)        // #B4E6DA
    static let sandiBackgroundTop = Color(red: 0.141, green: 0.169, blue: 0.161) // #242B29
    static let sandiBackgroundBottom = Color(red: 0.02, green: 0.02, blue: 0.02)
    static let sandiCard = Color(red: 0.078, green: 0.078, blue: 0.078)         // #141414
    static let sandiCardBorder = Color.white.opacity(0.12)
    static let sandiSecondary = Color.white.opacity(0.62)
    static let sandiTertiary = Color.white.opacity(0.38)
    static let sandiAlert = Color(red: 0.93, green: 0.30, blue: 0.30)
    static let sandiRed = sandiAlert
}

struct SandiBackground: View {
    var glow: Color? = nil

    var body: some View {
        ZStack {
            LinearGradient(colors: [.sandiBackgroundTop, .sandiBackgroundBottom],
                           startPoint: .top, endPoint: .center)
            if let glow {
                RadialGradient(colors: [glow.opacity(0.35), .clear], center: .center, startRadius: 0, endRadius: 320)
                    .offset(y: -120)
            }
        }
        .ignoresSafeArea()
    }
}

extension Font {
    static let sandiDisplay = Font.system(size: 38, weight: .semibold)
    static let sandiTitle = Font.system(size: 32, weight: .semibold)
    static let sandiBody = Font.system(size: 17)
    static let sandiCardTitle = Font.system(size: 17, weight: .semibold)
}

/// Mint capsule button used for every primary action.
struct SandiPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Color.sandiMint.opacity(configuration.isPressed ? 0.75 : 1), in: Capsule())
    }
}

extension ButtonStyle where Self == SandiPrimaryButtonStyle {
    static var sandiPrimary: SandiPrimaryButtonStyle { SandiPrimaryButtonStyle() }
}

/// The SANDI mark: two open arcs, each the other rotated half a turn.
struct SandiLogoMark: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height)
        let r = s * 0.34
        var path = Path()
        func arc(cx: CGFloat, cy: CGFloat, from a0: Double, to a1: Double) {
            let steps = 60
            for i in 0...steps {
                let a = (a0 + (a1 - a0) * Double(i) / Double(steps)) * .pi / 180
                let p = CGPoint(x: rect.minX + cx + r * cos(a), y: rect.minY + cy + r * sin(a))
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
        }
        arc(cx: s * 0.42, cy: s * 0.56, from: 30, to: 300)
        arc(cx: s * 0.58, cy: s * 0.44, from: 210, to: 480)
        return path
    }
}

struct SandiLogo: View {
    var markSize: CGFloat = 96
    var showWordmark = true

    var body: some View {
        VStack(spacing: markSize * 0.35) {
            SandiLogoMark()
                .stroke(.white, style: StrokeStyle(lineWidth: markSize * 0.045, lineCap: .round))
                .frame(width: markSize, height: markSize)
            if showWordmark {
                Text("SANDI")
                    .font(.system(size: markSize * 0.62, weight: .ultraLight))
                    .tracking(markSize * 0.2)
                    .foregroundStyle(.white)
            }
        }
    }
}

/// The sage sphere that stands for the user's SANDI charm.
struct CharmView: View {
    var size: CGFloat = 220
    var tint: Color = Color(red: 0.47, green: 0.55, blue: 0.52)
    var pulsing = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(0.12))
                .frame(width: size * 1.5, height: size * 1.5)
                .scaleEffect(pulsing && pulse ? 1.12 : 1)
                .opacity(pulsing && pulse ? 0.5 : 1)
            Circle()
                .fill(RadialGradient(colors: [tint.blended(with: .white, by: 0.25), tint.blended(with: .black, by: 0.35)],
                                     center: .topLeading, startRadius: size * 0.1, endRadius: size * 1.1))
                .overlay(Circle().stroke(.white.opacity(0.15), lineWidth: 1))
                .frame(width: size, height: size)
                .shadow(color: tint.opacity(0.4), radius: size * 0.15)
            SandiLogoMark()
                .stroke(.black, style: StrokeStyle(lineWidth: max(1.5, size * 0.016), lineCap: .round))
                .frame(width: size * 0.42, height: size * 0.42)
        }
        .onAppear {
            guard pulsing else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

/// Small charm plus a three-segment progress bar, as at the top of each setup step.
struct SetupProgressHeader: View {
    let step: Int  // 1...total
    var total = 4
    var body: some View {
        HStack(spacing: 12) {
            CharmView(size: 30)
                .frame(width: 44, height: 44)
            ForEach(1...total, id: \.self) { i in
                Capsule()
                    .fill(i <= step ? Color.sandiMint : Color.white.opacity(0.12))
                    .frame(height: 6)
            }
        }
    }
}

/// Rounded dark card with a hairline border; highlighted cards get a mint border.
struct SandiCard<Content: View>: View {
    var highlighted = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.sandiCard, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(highlighted ? Color.sandiMint.opacity(0.45) : Color.sandiCardBorder, lineWidth: 1)
            )
    }
}

/// Round icon badge: mint when active, dim when not.
struct IconBadge: View {
    let systemName: String
    var active = true
    var size: CGFloat = 52

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.4, weight: .medium))
            .foregroundStyle(active ? Color.black : Color.white.opacity(0.5))
            .frame(width: size, height: size)
            .background(active ? Color.sandiMint : Color.white.opacity(0.08), in: Circle())
    }
}

/// A feature card with a toggle, as on the "Now let's get you set up" screen.
struct FeatureToggleCard: View {
    let icon: String
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        SandiCard(highlighted: isOn) {
            HStack(spacing: 16) {
                IconBadge(systemName: icon, active: isOn)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.sandiCardTitle).foregroundStyle(.white)
                    Text(subtitle).font(.subheadline).foregroundStyle(Color.sandiSecondary)
                }
                Spacer(minLength: 8)
                Toggle("", isOn: $isOn)
                    .labelsHidden()
                    .tint(.sandiMint)
            }
        }
    }
}

/// Screen heading + subtitle in the design's left-aligned style.
struct SandiHeading: View {
    let title: String
    let subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.sandiTitle).foregroundStyle(.white)
            if let subtitle {
                Text(subtitle).font(.sandiBody).foregroundStyle(Color.sandiSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Color {
    /// Linear blend towards another colour (Color.mix needs iOS 18).
    func blended(with other: Color, by amount: CGFloat) -> Color {
        var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        UIColor(self).getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        UIColor(other).getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = min(max(amount, 0), 1)
        return Color(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t,
                     opacity: a1 + (a2 - a1) * t)
    }
}

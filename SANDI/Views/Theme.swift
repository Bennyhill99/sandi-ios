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

/// The SANDI logo from the brand files: the stacked logo (symbol over the wordmark),
/// or the symbol on its own.
struct SandiLogo: View {
    var markSize: CGFloat = 96
    var showWordmark = true

    var body: some View {
        Image(showWordmark ? "SandiLogoStacked" : "SandiMark")
            .resizable()
            .scaledToFit()
            .frame(height: showWordmark ? markSize * 1.6 : markSize * 0.8)
            .accessibilityLabel("SANDI")
    }
}

/// The round SANDI symbol that stands for the user's charm, with a soft glow that
/// can pulse. White when linked, grey when not.
struct CharmView: View {
    var size: CGFloat = 220
    var tint: Color = .sandiMint
    var pulsing = false
    var dimmed = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(tint.opacity(dimmed ? 0.05 : 0.12))
                .frame(width: size * 1.35, height: size * 1.35)
                .scaleEffect(pulsing && pulse ? 1.12 : 1)
                .opacity(pulsing && pulse ? 0.45 : 1)
            Circle()
                .fill(RadialGradient(colors: [tint.opacity(dimmed ? 0.06 : 0.18), .black.opacity(0.6)],
                                     center: .center, startRadius: 0, endRadius: size * 0.6))
                .frame(width: size, height: size)
                .shadow(color: tint.opacity(dimmed ? 0 : 0.35), radius: size * 0.12)
            Image(dimmed ? "SandiRoundGrey" : "SandiRoundWhite")
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        }
        .frame(width: size * 1.35, height: size * 1.35)
        .accessibilityHidden(true)
        .onAppear { startPulse() }
        .onChange(of: pulsing) { _, _ in startPulse() }
    }

    private func startPulse() {
        guard pulsing else { pulse = false; return }
        withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
    }
}

/// Small charm plus a three-segment progress bar, as at the top of each setup step.
struct SetupProgressHeader: View {
    let step: Int  // 1...total
    var total = 5
    var body: some View {
        HStack(spacing: 12) {
            CharmView(size: 32)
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

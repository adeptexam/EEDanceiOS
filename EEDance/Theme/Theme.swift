import SwiftUI

extension Color {
    static let studioBackground = Color(hex: "F6F9FB")
    static let studioForeground = Color(hex: "0C121A")
    static let studioCard = Color.white
    static let studioPrimary = Color(hex: "124686")
    static let studioPrimaryForeground = Color(hex: "FAFCFE")
    static let studioSecondary = Color(hex: "E7F0F8")
    static let studioSecondaryForeground = Color(hex: "0C3C75")
    static let studioMuted = Color(hex: "EBEFF4")
    static let studioMutedForeground = Color(hex: "4D5663")
    static let studioAccentSoft = Color(hex: "FFF1E6")
    static let studioGold = Color(hex: "E15F0A")
    static let studioDestructive = Color(hex: "CC2827")
    static let studioBorder = Color(hex: "0C3164").opacity(0.14)
    static let navyBackground = Color(hex: "0C3164")
    static let navyCard = Color(hex: "173C70")
    static let navyGold = Color(hex: "FF9B50")
    static let navyMuted = Color(hex: "C7D2DE")
    static let gradientGoldStart = Color(hex: "FB9437")
    static let gradientGoldEnd = Color(hex: "ED5F18")

    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }
}

struct BrandLogoView: View {
    var size: CGFloat = 36

    var body: some View {
        Image("BrandLogo")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .padding(size * 0.1)
            .frame(width: size, height: size)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .stroke(Color.studioBorder, lineWidth: 1)
            )
    }
}

struct GoldButton: View {
    let title: String
    var isBusy: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isBusy { ProgressView().tint(.white) }
                Text(title)
                    .font(.headline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(.white)
            .background(
                LinearGradient(
                    colors: [Color.gradientGoldStart, Color.gradientGoldEnd],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
    }
}

struct StudioCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.studioCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.studioBorder, lineWidth: 1))
    }
}

struct AccessBadge: View {
    let requirement: AccessRequirement
    let unlocked: Bool

    var body: some View {
        Text(unlocked ? "Unlocked" : requirement.label)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(unlocked ? Color.studioSecondary : Color.studioAccentSoft)
            .foregroundStyle(unlocked ? Color.studioSecondaryForeground : Color.studioGold)
            .clipShape(Capsule())
    }
}

struct TierBadge: View {
    let tier: CustomerTier
    var onDark = false

    var body: some View {
        Text(tier.displayName)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background((onDark ? Color.navyGold : color).opacity(onDark ? 0.18 : 0.14))
            .foregroundStyle(onDark ? Color.navyGold : color)
            .clipShape(Capsule())
    }

    private var color: Color {
        switch tier {
        case .free: return Color.studioPrimary
        case .member: return Color.studioGold
        case .paid: return Color.studioDestructive
        }
    }
}

struct RemoteImage: View {
    let urlString: String?
    var height: CGFloat = 180

    var body: some View {
        Group {
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        Color.studioMuted
                    }
                }
            } else {
                Color.studioMuted
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
    }
}

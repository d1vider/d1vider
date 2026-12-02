import ProtocolAcademyCore
import SwiftUI

/// Visual constants. Everything resolves through semantic system colours so light
/// mode, dark mode, and increased contrast all work without extra asset variants.
enum Theme {
    enum Metrics {
        static let card: CGFloat = 18
        static let chip: CGFloat = 11
        static let padding: CGFloat = 16
        static let section: CGFloat = 24
    }

    static let accent = Color("AccentColor")
    static let gradientStart = Color("BrandGradientStart")
    static let gradientEnd = Color("BrandGradientEnd")

    static var brand: LinearGradient {
        LinearGradient(colors: [gradientStart, gradientEnd],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func tint(_ category: SecurityProtocol.Category) -> Color {
        switch category {
        case .transport: .blue
        case .network: .teal
        case .identity: .indigo
        case .wireless: .orange
        case .messaging: .pink
        case .infrastructure: .green
        }
    }

    static func tint(_ difficulty: Difficulty) -> Color {
        switch difficulty {
        case .foundational: .green
        case .core: .blue
        case .advanced: .purple
        }
    }
}

// MARK: - Containers

struct CardBackground: ViewModifier {
    var tint: Color = .clear

    func body(content: Content) -> some View {
        content
            .padding(Theme.Metrics.padding)
            .background {
                RoundedRectangle(cornerRadius: Theme.Metrics.card, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Metrics.card, style: .continuous)
                            .strokeBorder(tint.opacity(0.18), lineWidth: 1)
                    }
            }
    }
}

extension View {
    func cardStyle(tint: Color = .clear) -> some View { modifier(CardBackground(tint: tint)) }

    /// Standard screen background.
    func screenBackground() -> some View { background(Color(.systemGroupedBackground)) }
}

// MARK: - Pieces

struct TagChip: View {
    let text: String
    var systemImage: String?
    var tint: Color = .secondary

    var body: some View {
        Label {
            Text(text)
        } icon: {
            if let systemImage { Image(systemName: systemImage) }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background {
            RoundedRectangle(cornerRadius: Theme.Metrics.chip, style: .continuous)
                .fill(tint.opacity(0.14))
        }
    }
}

struct SectionHeading: View {
    let title: String
    var systemImage: String?
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Label {
                Text(title)
            } icon: {
                if let systemImage { Image(systemName: systemImage) }
            }
            .font(.headline)
            Spacer()
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityAddTraits(.isHeader)
    }
}

struct BulletRow: View {
    let text: String
    var symbol: String
    var tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(tint)
                .frame(width: 18)
                .padding(.top, 3)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

struct ProgressBar: View {
    let value: Double
    var tint: Color = Theme.accent
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(.tertiarySystemFill))
                Capsule().fill(tint).frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((value * 100).rounded())) percent")
    }
}

/// Primary call-to-action used across the app.
struct PrimaryButton: View {
    let title: String
    var systemImage: String?
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                if let systemImage { Image(systemName: systemImage) }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                isEnabled ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Color(.tertiarySystemFill)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

/// Wrapping row of chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var rowHeight: CGFloat = 0
        var total: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                total += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth == .infinity ? x : maxWidth, height: total + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var origin = bounds.origin
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if origin.x + size.width > bounds.maxX, origin.x > bounds.minX {
                origin.x = bounds.minX
                origin.y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: origin, proposal: ProposedViewSize(size))
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

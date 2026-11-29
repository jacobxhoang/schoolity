import SwiftUI

/// The signed-in canvas: the system's grouped background, which follows Light,
/// Dark and Increase Contrast without a value of the app's own.
struct SchoolityBackdrop: View {
    var body: some View {
        SchoolityPalette.canvas.ignoresSafeArea()
    }
}

/// A panel card: one surface level above the canvas, with the system's own
/// corner radius and no border or shadow of its own.
struct SchoolityCardSurface: ViewModifier {
    var padding: CGFloat = SchoolitySpace.s3
    var radius: CGFloat = SchoolityRadius.card

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SchoolityPalette.panel, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// A section heading with the website's small count badge, drawn at the size a
/// grouped list gives its own headers.
struct SectionHeading: View {
    let title: String
    var count: Int? = nil

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(SchoolityText.sectionHeader)
                .foregroundStyle(SchoolityPalette.muted)
                .accessibilityAddTraits(.isHeader)
            if let count { CountBadge(count: count) }
            Spacer(minLength: 0)
        }
    }
}

struct CountBadge: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(SchoolityText.caption.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(SchoolityPalette.muted)
            .padding(.horizontal, 7)
            .padding(.vertical, 1)
            .background(SchoolityPalette.field, in: Capsule())
            .accessibilityLabel(count == 1 ? "1 item" : "\(count) items")
    }
}

/// The website's small chip for a category, letter grade, or status.
struct SchoolityTag: View {
    let text: String
    var emphasis = false

    var body: some View {
        Text(text)
            .font(SchoolityText.caption.weight(emphasis ? .semibold : .medium))
            .foregroundStyle(emphasis ? SchoolityPalette.ink : SchoolityPalette.muted)
            .padding(.horizontal, 7)
            .padding(.vertical, 1)
            .background(SchoolityPalette.field, in: Capsule())
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct HairlineDivider: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Rectangle()
            .fill(SchoolityPalette.line)
            .frame(height: 1 / max(displayScale, 1))
    }
}

/// The website's subject and record icon tile, filled by the system.
struct IconTile: View {
    enum Background: Equatable { case field, soft, ink }

    let symbol: String
    var size: CGFloat = 44
    var background: Background = .field

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(background == .ink ? SchoolityPalette.onInk : SchoolityPalette.ink)
            .frame(width: size, height: size)
            .background(fill, in: RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }

    private var fill: Color {
        switch background {
        case .field: return SchoolityPalette.field
        case .soft: return SchoolityPalette.soft
        case .ink: return SchoolityPalette.ink
        }
    }
}

/// A quiet progress line that uses the reader's grade color.
struct SchoolityBar: View {
    let value: Double
    var tint: Color = SchoolityPalette.ink
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(SchoolityPalette.soft)
                Capsule()
                    .fill(tint)
                    .frame(width: geometry.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

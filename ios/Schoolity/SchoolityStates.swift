import SwiftUI

/// The system's unavailable state: a symbol, a title and one sentence, in the
/// placement iOS uses for an empty list.
struct SchoolityEmptyState: View {
    let title: String
    let description: String
    var symbol: String = "books.vertical"

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(description)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Loading placeholders reserve the card's space while a section loads.
struct SkeletonBlock: View {
    var width: CGFloat? = nil
    var height: CGFloat = 12

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(SchoolityPalette.soft)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .accessibilityHidden(true)
    }
}

struct FailureRow: View {
    let message: String
    var dismiss: (() -> Void)? = nil
    var retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(message)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(SchoolityPalette.muted)
            }
            .font(SchoolityText.body)
            .foregroundStyle(SchoolityPalette.ink)
            Text("Check your connection. If it keeps failing, sign out and sign in again.")
                .font(SchoolityText.meta)
                .foregroundStyle(SchoolityPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Button("Try again", action: retry)
                    .buttonStyle(SchoolityPrimaryButtonStyle())
                if let dismiss {
                    Button("Dismiss", action: dismiss)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(SchoolityPalette.muted)
                        .frame(minHeight: 44)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A failure that floats above the section it covers, so a refresh that fails
/// while stale grades are on screen still says so.
struct FailureCard: View {
    let message: String
    var dismiss: (() -> Void)? = nil
    var retry: () -> Void

    var body: some View {
        FailureRow(message: message, dismiss: dismiss, retry: retry)
            .schoolityFloatingPanel(padding: 16)
    }
}

/// Section footer text for the time a section last loaded from the district.
struct LastUpdatedText: View {
    let date: Date?

    var body: some View {
        if let date {
            Text("Last updated \(date.formatted(date: .omitted, time: .shortened))")
        }
    }
}

/// A plain trailing freshness line for screens built as cards.
struct LastUpdatedFooter: View {
    let date: Date?

    var body: some View {
        if let date {
            HStack {
                Spacer(minLength: 0)
                Label("Last updated \(date.formatted(date: .omitted, time: .shortened))", systemImage: "clock")
                    .font(SchoolityText.caption)
                    .foregroundStyle(SchoolityPalette.faint)
                Spacer(minLength: 0)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }
}

/// Shared icon treatment for signed-in information and destination rows.
struct InformationIcon: View {
    let symbol: String

    var body: some View {
        IconTile(symbol: symbol, size: 36, background: .field)
    }
}

struct InformationRow: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            InformationIcon(symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                Text(value)
                    .font(SchoolityText.body)
                    .foregroundStyle(SchoolityPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

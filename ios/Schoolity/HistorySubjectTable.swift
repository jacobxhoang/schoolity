import SwiftUI

/// Keep district columns and formatted values intact, including credit precision.
struct HistorySubjectTable: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let columns: [String]
    let rows: [[String]]

    private var headers: [String] {
        let count = max(columns.count, rows.map(\.count).max() ?? 0)
        return (0..<count).map { $0 < columns.count ? columns[$0] : "Column \($0 + 1)" }
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                accessibleRows
            } else {
                ViewThatFits(in: .horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    HistoryColumnsLayout(weights: headers.map(weight)) {
                        ForEach(headers.indices, id: \.self) { index in
                            Text(headers[index])
                                .font(SchoolityText.caption.weight(.semibold))
                                .foregroundStyle(SchoolityPalette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 4).padding(.vertical, 10)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                    .background(SchoolityPalette.field)
                    HairlineDivider()
                    ForEach(Array(rows.enumerated()), id: \.element) { _, row in
                        HistoryColumnsLayout(weights: headers.map(weight)) {
                            ForEach(headers.indices, id: \.self) { index in
                                Text(value(row, at: index))
                                    .font(SchoolityText.caption)
                                    .foregroundStyle(SchoolityPalette.ink)
                                    .monospacedDigit()
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.horizontal, 4).padding(.vertical, 10)
                                    .textSelection(.enabled)
                                    .accessibilityLabel("\(headers[index]): \(value(row, at: index))")
                            }
                        }
                        .background(SchoolityPalette.panel)
                        HairlineDivider()
                    }
                }
                .accessibilityElement(children: .contain)
                .frame(minWidth: 560)
                compactRows
                }
            }
        }
        .accessibilityIdentifier("history-subject-table")
    }

    // Full-width course titles on phones leave enough room for the district's
    // credit labels and values without squeezing five columns into a dropdown.
    private var compactRows: some View {
        let titleIndex = headers.firstIndex { $0.lowercased().contains("course") || $0.lowercased().contains("title") }
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element) { offset, row in
                if offset > 0 { Divider().padding(.vertical, 16) }
                VStack(alignment: .leading, spacing: 14) {
                    if let titleIndex {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(headers[titleIndex]).font(SchoolityText.caption).foregroundStyle(SchoolityPalette.muted)
                            Text(value(row, at: titleIndex))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(SchoolityPalette.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 14) {
                        ForEach(headers.indices.filter { $0 != titleIndex }, id: \.self) { index in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(headers[index]).font(SchoolityText.caption).foregroundStyle(SchoolityPalette.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(value(row, at: index)).font(.subheadline.weight(.medium)).foregroundStyle(SchoolityPalette.ink).monospacedDigit()
                                    .textSelection(.enabled)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var accessibleRows: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(headers.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(headers[index]).font(SchoolityText.caption).foregroundStyle(SchoolityPalette.muted)
                            Text(value(row, at: index)).font(.body).foregroundStyle(SchoolityPalette.ink).textSelection(.enabled)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(SchoolityPalette.field, in: RoundedRectangle(cornerRadius: SchoolityRadius.chip, style: .continuous))
            }
        }
    }

    private func value(_ row: [String], at index: Int) -> String {
        index < row.count && !row[index].isEmpty ? row[index] : "—"
    }

    private func weight(_ header: String) -> CGFloat {
        let key = header.lowercased()
        if key.contains("course") || key.contains("title") { return 1.8 }
        if key.contains("credit") { return 1.3 }
        if key.contains("mark") || key == "grade" { return 0.8 }
        return 1
    }
}

/// Header and data rows share proportional widths and grow vertically as text wraps.
private struct HistoryColumnsLayout: Layout {
    let weights: [CGFloat]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let total = max(weights.reduce(0, +), 1)
        var height: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            let cellWidth = width * weights[index] / total
            height = max(height, view.sizeThatFits(ProposedViewSize(width: cellWidth, height: nil)).height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let total = max(weights.reduce(0, +), 1)
        var x = bounds.minX
        for (index, view) in subviews.enumerated() {
            let width = bounds.width * weights[index] / total
            view.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                       proposal: ProposedViewSize(width: width, height: nil))
            x += width
        }
    }
}

#if DEBUG
#Preview("Course History category – dark") {
    List {
        HistorySubjectTable(
            columns: ["Term", "Course Title (ID)", "Mark", "Credit Attempted", "Credit Completed"],
            rows: [["2025 - T1", "Sample Civics (CIV101)", "A", "0.50", "0.50"]])
    }.preferredColorScheme(.dark)
}
#endif

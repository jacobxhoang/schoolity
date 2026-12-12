import SwiftUI
import Charts

struct GradeFigure: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(SchoolityText.meta)
                .foregroundStyle(SchoolityPalette.muted)
            Text(value)
                .font(.system(.title, weight: .semibold))
                .tracking(-0.5)
                .foregroundStyle(SchoolityPalette.ink)
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GradeHistoryView: View, Equatable {
    @Environment(CustomizationStore.self) private var customization
    let course: Course
    /// The district's course the scenario started from: the estimate moves its
    /// totals only by the points the student changes.
    let baseline: Course

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.course == rhs.course && lhs.baseline == rhs.baseline
    }

    var body: some View {
        let points = GradeMath.trend(course, baseline: baseline)
        VStack(alignment: .leading, spacing: 10) {
            Text("Grade history")
                .font(SchoolityText.cardTitle)
                .foregroundStyle(SchoolityPalette.ink)
            if points.isEmpty {
                Text("Your graph appears when assignments are graded.")
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                    .frame(minHeight: 100)
            } else {
                Chart(points) { point in
                    LineMark(x: .value("Graded assignment", point.id), y: .value("Grade", point.score))
                        .foregroundStyle(SchoolityPalette.ink.opacity(0.55))
                    PointMark(x: .value("Graded assignment", point.id), y: .value("Grade", point.score))
                        .foregroundStyle(customization.gradeColor(point.score))
                        .symbolSize(points.count > 30 ? 6 : 18)
                        .accessibilityLabel("Graded assignment \(point.title.isEmpty ? "assignment \(point.id)" : point.title)")
                        .accessibilityValue("\(GradeMath.percent(point.score)), due \(point.due.isEmpty ? "unknown" : GradeMath.shortDate(point.due))")
                }
                .chartYScale(domain: min(0, points.map(\.score).min() ?? 0)...max(100, points.map(\.score).max() ?? 100))
                .chartXAxis(.hidden)
                .frame(height: 160)
                .accessibilityLabel("Calculated grade history")
                .accessibilityValue("\(points.count) graded assignments. Latest estimate \(GradeMath.percent(points.last?.score)).")
            }
        }
    }
}

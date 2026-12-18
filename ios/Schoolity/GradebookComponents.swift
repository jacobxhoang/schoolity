import SwiftUI

/// The website's term line: the reporting period as a native menu, so a choice
/// opens the platform's own list.
struct TermLine: View {
    let book: Gradebook
    let isLoading: Bool
    let select: (Int) -> Void

    /// Built outside the body so the row only reads a value and reports a choice.
    private var term: Binding<Int> {
        Binding(get: { book.currentTerm }, set: select)
    }

    var body: some View {
        Picker("Reporting period", selection: term) {
            ForEach(book.terms) { reportingTerm in
                Text(reportingTerm.name).tag(reportingTerm.id)
            }
        }
        .pickerStyle(.menu)
        .disabled(isLoading)
        // Choosing a reporting period is the reader's own action, so it lands
        // with a tap. A load nobody asked for stays silent.
        .sensoryFeedback(.selection, trigger: book.currentTerm)
    }
}

/// The website's summary: a panel with the course average and the course count.
/// The average keeps the ring and exact figure from the app's own summary.
struct GradebookStatsCard: View {
    @Environment(CustomizationStore.self) private var customization
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    let average: Double?
    let courses: Int

    private var tint: Color { customization.gradeColor(average) }
    private var coursesText: String { courses == 1 ? "1 course" : "\(courses) courses" }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 16) {
                    averageStat
                    HairlineDivider()
                    coursesStat
                }
            } else {
                HStack(alignment: .center, spacing: 18) {
                    averageStat
                    Rectangle()
                        .fill(SchoolityPalette.line)
                        .frame(width: 1, height: 56)
                        .accessibilityHidden(true)
                    coursesStat
                        .frame(width: 72, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Course average \(GradeMath.percent(average)) across \(coursesText)")
    }

    private var averageStat: some View {
        HStack(spacing: 14) {
            GradeAverageRing(score: average, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Course average")
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                Text(GradeMath.percent(average))
                    .font(SchoolityText.stat)
                    .tracking(-1)
                    .foregroundStyle(SchoolityPalette.ink)
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .contentTransition(.numericText(value: average ?? 0))
                    .animation(SchoolityMotion.calm(SchoolityMotion.value, reduceMotion: reduceMotion), value: average)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var coursesStat: some View {
        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
            Text("Courses")
                .font(SchoolityText.meta)
                .foregroundStyle(SchoolityPalette.muted)
            Text("\(courses)")
                .font(SchoolityText.stat)
                .tracking(-1)
                .foregroundStyle(SchoolityPalette.ink)
                .monospacedDigit()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .contentTransition(.numericText(value: Double(courses)))
        }
        .animation(SchoolityMotion.calm(SchoolityMotion.value, reduceMotion: reduceMotion), value: courses)
        .frame(maxWidth: .infinity, alignment: typeSize.isAccessibilitySize ? .leading : .trailing)
    }
}

/// A ring that fills to the average, with the letter grade resting in the middle.
struct GradeAverageRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let score: Double?
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.16), lineWidth: 6)
            if let score {
                Circle()
                    .trim(from: 0, to: max(0.03, min(1, score / 100)))
                    .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(GradeMath.letter(score))
                    .font(.system(.headline, weight: .bold))
                    .foregroundStyle(tint)
                    .contentTransition(.numericText())
            } else {
                Text("—")
                    .font(SchoolityText.cardTitle)
                    .foregroundStyle(SchoolityPalette.muted)
            }
        }
        .frame(width: 56, height: 56)
        .animation(SchoolityMotion.calm(SchoolityMotion.shape, reduceMotion: reduceMotion), value: score)
        .accessibilityHidden(true)
    }
}

struct RecentAssignmentRow: View {
    let item: RecentAssignment

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.assignment.title.isEmpty ? "Untitled assignment" : item.assignment.title)
                .font(SchoolityText.meta.weight(.semibold))
                .foregroundStyle(SchoolityPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(item.course.name)
                .font(SchoolityText.caption)
                .foregroundStyle(SchoolityPalette.muted)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(dueLabel)
                    .font(SchoolityText.caption)
                    .foregroundStyle(SchoolityPalette.muted)
                Spacer(minLength: 8)
                Text(scoreLabel)
                    .font(SchoolityText.caption.weight(.medium))
                    .foregroundStyle(SchoolityPalette.ink)
                    .monospacedDigit()
            }
            .padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var dueLabel: String {
        item.assignment.due.isEmpty ? "No due date" : GradeMath.shortDate(item.assignment.due)
    }

    private var scoreLabel: String {
        let assignment = item.assignment
        if assignment.excluded == true { return "Not for grading" }
        if assignment.notCounted == true { return "Not counted" }
        if assignment.hidden == true { return "Hidden" }
        guard let earned = assignment.earned else {
            let possible = assignment.possible
            guard possible.isFinite, possible > 0 else { return "Not graded" }
            return "\(GradeMath.points(possible)) \(possible == 1 ? "point" : "points") possible"
        }
        if assignment.possible <= 0 && assignment.notCounted != true { return "Extra credit" }
        return "\(GradeMath.points(earned)) / \(GradeMath.points(assignment.possible))"
    }
}

/// The website's loading cards: quiet placeholders instead of a spinner while the
/// first gradebook loads. Static on purpose, so the UI tests never wait on motion.
struct SkeletonCourseCard: View {
    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(SchoolityPalette.soft)
                .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 9) {
                SkeletonBlock(width: 150, height: 14)
                SkeletonBlock(width: 190, height: 11)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }
}

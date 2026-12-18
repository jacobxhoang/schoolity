import SwiftUI

struct GradeCategoryBreakdown: View {
    let course: Course

    private var categories: [GradeCategory] {
        // A category the district weights is listed as it is; an assignment
        // whose category the district omitted still keeps its points here.
        var categories = course.categories
        var known = Set(categories.map(\.name))
        for task in course.assignments where !task.category.isEmpty && known.insert(task.category).inserted {
            categories.append(GradeCategory(name: task.category, weight: 0))
        }
        return categories
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if categories.isEmpty {
                Text("No categories provided.")
                    .font(SchoolityText.body)
                    .foregroundStyle(SchoolityPalette.muted)
                    .padding(.vertical, 14)
            } else {
                ForEach(Array(categories.enumerated()), id: \.element.name) { index, category in
                    if index > 0 { HairlineDivider() }
                    CategoryGradeRow(category: category, assignments: course.assignments)
                }
                HairlineDivider()
                CategoryTotalRow(categories: categories, assignments: course.assignments)
            }
        }
    }
}

/// The breakdown's last row: the district's total points across the categories.
/// It sums the same points each category shows, so the figures add up.
private struct CategoryTotalRow: View {
    let categories: [GradeCategory]
    let assignments: [Assignment]

    var body: some View {
        let values = categories.map { category in
            let counted = assignments.filter {
                $0.category == category.name && $0.excluded != true
                    && $0.possible.isFinite && $0.possible >= 0
            }
            return (
                category.points ?? counted.filter { $0.earned?.isFinite == true }
                    .reduce(0.0) { $0 + ($1.earned ?? 0) },
                category.possible ?? counted.reduce(0.0) { $0 + $1.possible }
            )
        }
        let earned = values.reduce(0.0) { $0 + $1.0 }
        let possible = values.reduce(0.0) { $0 + $1.1 }
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Total")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SchoolityPalette.ink)
            if !categories.isEmpty {
                SchoolityTag(text: "\(GradeMath.points(categories.reduce(0.0) { $0 + $1.weight }))% weight")
            }
            Spacer(minLength: 8)
            Text("\(GradeMath.districtPoints(earned)) / \(GradeMath.districtPoints(possible)) points")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(SchoolityPalette.ink)
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

private struct CategoryGradeRow: View {
    @Environment(CustomizationStore.self) private var customization
    let category: GradeCategory
    let assignments: [Assignment]

    var body: some View {
        let active = assignments.filter {
            $0.category == category.name && $0.excluded != true && $0.hidden != true
                && $0.earned?.isFinite == true && $0.possible.isFinite && $0.possible >= 0
        }
        let gradedEarned = active.reduce(0.0) { $0 + ($1.earned ?? 0) }
        // The points figure counts every assignment the district counts in the
        // category, graded, ungraded or hidden, so it matches the district's
        // gradebook. The percentage counts graded, published work only.
        let counted = assignments.filter {
            $0.category == category.name && $0.excluded != true
                && $0.possible.isFinite && $0.possible >= 0
        }
        // The district's own category totals win when its gradebook calculation
        // summary sends them, so the points match the district exactly.
        let earned = category.points ?? counted.filter { $0.earned?.isFinite == true }
            .reduce(0.0) { $0 + ($1.earned ?? 0) }
        let possible = category.possible ?? counted.reduce(0.0) { $0 + $1.possible }
        // The percentage is the category's own points divided by its points
        // possible, so it agrees with the figures printed beneath it and the
        // estimate is the weight average of these percentages.
        let score: Double? = possible > 0 ? earned / possible * 100 : nil

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(category.name.isEmpty ? "Assignments" : category.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SchoolityPalette.ink)
                if category.weight > 0 {
                    SchoolityTag(text: "\(GradeMath.points(category.weight))% weight")
                }
                Spacer(minLength: 8)
                Text(GradeMath.percent(score))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(SchoolityPalette.ink)
            }
            if let score {
                SchoolityBar(value: score / 100, tint: customization.gradeColor(score), height: 5)
            }
            Text("\(GradeMath.districtPoints(earned)) / \(GradeMath.districtPoints(possible)) points")
                .font(SchoolityText.caption)
                .foregroundStyle(SchoolityPalette.muted)
                .monospacedDigit()
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

struct AssignmentDetailRow: View {
    let assignment: Assignment
    @Binding var isExpanded: Bool
    let edit: () -> Void
    var remove: (() -> Void)? = nil

    private var score: Double? {
        guard assignment.excluded != true, assignment.hidden != true,
              let earned = assignment.earned, assignment.possible > 0 else { return nil }
        return earned / assignment.possible * 100
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 12) {
                    AssignmentScoreIndicator(score: score)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(assignment.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(SchoolityPalette.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            Text(points)
                                .font(SchoolityText.caption)
                                .foregroundStyle(SchoolityPalette.muted)
                                .monospacedDigit()
                            if !assignment.category.isEmpty {
                                SchoolityTag(text: assignment.category)
                            }
                            if assignment.hypothetical == true {
                                SchoolityTag(text: "Hypothetical", emphasis: true)
                            }
                            if assignment.notCounted == true {
                                SchoolityTag(text: "Not counted")
                            } else if assignment.hidden == true {
                                SchoolityTag(text: "Hidden")
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(SchoolityText.caption.weight(.semibold))
                        .foregroundStyle(SchoolityPalette.muted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            SchoolityReveal(isExpanded: isExpanded) {
                VStack(alignment: .leading, spacing: 10) {
                    detail("Category", assignment.category)
                    if !assignment.due.isEmpty { detail("Due", GradeMath.shortDate(assignment.due)) }
                    if let score { detail("Score", GradeMath.percent(score)) }
                    else if assignment.earned != nil && assignment.possible <= 0
                        && assignment.notCounted != true { detail("Score", "Extra credit") }
                    if assignment.excluded == true {
                        Text("Not for grading")
                            .font(SchoolityText.meta)
                            .foregroundStyle(SchoolityPalette.muted)
                    }
                    if assignment.hypothetical == true {
                        SchoolityTag(text: "Hypothetical", emphasis: true)
                    }
                    HStack(spacing: 18) {
                        Button("Edit hypothetical score", systemImage: "pencil", action: edit)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(SchoolityPalette.ink)
                            .frame(minHeight: 44)
                        if let remove {
                            Button(role: .destructive, action: remove) {
                                Label("Remove", systemImage: "trash")
                                    .font(.subheadline.weight(.medium))
                                    .frame(minHeight: 44)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 2)
                }
                .padding(.vertical, 8)
            }
        }
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(SchoolityText.meta)
                .foregroundStyle(SchoolityPalette.muted)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline)
                .foregroundStyle(SchoolityPalette.ink)
                .multilineTextAlignment(.trailing)
        }
    }

    private var points: String {
        // Work the district counts less of carries negative points, so its row
        // takes the list back down to the district's totals.
        if assignment.notCounted == true {
            return "\(GradeMath.points(assignment.earned ?? 0)) / \(GradeMath.points(assignment.possible))"
        }
        // A hidden assignment is the district's unpublished work: its points are
        // its earned figure against no possible points, like extra credit.
        if assignment.hidden == true {
            return "\(GradeMath.points(assignment.earned ?? 0)) / 0"
        }
        guard let earned = assignment.earned else {
            let possible = assignment.possible
            guard possible.isFinite, possible > 0 else { return "Not graded" }
            return "\(GradeMath.points(possible)) \(possible == 1 ? "point" : "points") possible"
        }
        if assignment.possible <= 0 { return "Extra credit · \(GradeMath.points(earned)) points" }
        return "\(GradeMath.points(earned)) / \(GradeMath.points(assignment.possible))"
    }
}

private struct AssignmentScoreIndicator: View {
    @Environment(CustomizationStore.self) private var customization
    let score: Double?

    var body: some View {
        ZStack {
            Circle().stroke(SchoolityPalette.soft, lineWidth: 3)
            if let score {
                Circle()
                    .trim(from: 0, to: CGFloat(min(1, max(0, score / 100))))
                    .stroke(customization.gradeColor(score), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }
}

#if DEBUG
private enum CoursePreviewData {
    static let course = Course(id: "preview", name: "Algebra II", teacher: "Sample Teacher", room: "102", period: "1",
                               official: 92, categories: [GradeCategory(name: "Practice", weight: 100)], assignments: [
                                Assignment(id: "one", title: "Functions and transformations", category: "Practice", earned: 18, possible: 20, due: "10/1/2026")
                               ])
}

#Preview("Course rows") {
    NavigationStack {
        List {
            CourseRow(course: CoursePreviewData.course)
                .schoolityPageRow()
            GradeCategoryBreakdown(course: CoursePreviewData.course)
                .schoolityCardRow()
            AssignmentDetailRow(assignment: CoursePreviewData.course.assignments[0],
                                isExpanded: .constant(false),
                                edit: {})
                .schoolityCardRow()
        }
        .schoolityPageList()
        .navigationTitle("Gradebook")
        .schoolityNavigationChrome()
    }
    .tint(SchoolityPalette.ink)
    .environment(CustomizationStore())
}

#Preview("Course rows – large text, dark") {
    List {
        CourseRow(course: CoursePreviewData.course)
            .schoolityPageRow()
        InformationRow(title: "Home address", value: "101 Sample Road\nExample, MN 00000", symbol: "house.fill")
            .schoolityCardRow()
    }
    .schoolityPageList()
    .environment(\.dynamicTypeSize, .accessibility3)
    .preferredColorScheme(.dark)
    .environment(CustomizationStore())
}
#endif

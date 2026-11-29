import SwiftUI

struct GraduationRequirementSummary: View {
    let requirement: GraduationRequirement

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(requirement.subject)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SchoolityPalette.ink)
                .multilineTextAlignment(.leading)
                .accessibilityIdentifier("history-subject-title-\(requirement.id)")
            if let required = requirement.required, required > 0, let completed = requirement.completed {
                GraduationProgressBar(
                    required: required,
                    completed: completed,
                    inProgress: requirement.inProgress
                )
                Text("\(max(0, completed / required * 100).formatted(.number.precision(.fractionLength(1)).locale(SchoolityNumber.locale)))% · \(StudentRecordFormat.credit(completed)) of \(StudentRecordFormat.credit(required)) credits")
                    .font(SchoolityText.caption)
                    .foregroundStyle(SchoolityPalette.muted)
                    .monospacedDigit()
            } else {
                Text("Progress not provided")
                    .font(SchoolityText.caption)
                    .foregroundStyle(SchoolityPalette.muted)
            }
        }
        .padding(.vertical, 10)
    }
}

struct GraduationLegend: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { entries }
            VStack(alignment: .leading, spacing: 4) { entries }
        }
        .font(SchoolityText.caption)
        .foregroundStyle(SchoolityPalette.muted)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress legend: completed, in progress, remaining")
        .accessibilityIdentifier("graduation-legend")
    }

    @ViewBuilder private var entries: some View {
        legendItem("Completed", color: SchoolityPalette.ink)
        legendItem("In progress", color: SchoolityPalette.muted.opacity(0.55))
        legendItem("Remaining", color: SchoolityPalette.field)
    }

    private func legendItem(_ label: String, color: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 12, height: 12)
                .overlay {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(SchoolityPalette.lineStrong, lineWidth: 1)
                }
            Text(label)
        }
    }
}

struct GraduationProgressBar: View {
    let required: Double
    let completed: Double
    let inProgress: Double?

    var body: some View {
        let done = min(max(completed / required, 0), 1)
        let active = min(max((inProgress ?? 0) / required, 0), 1 - done)
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(SchoolityPalette.field)
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(SchoolityPalette.muted.opacity(0.55))
                    .frame(width: geometry.size.width * active)
                    .offset(x: geometry.size.width * done)
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(SchoolityPalette.ink)
                    .frame(width: geometry.size.width * done)
            }
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(SchoolityPalette.lineStrong, lineWidth: 1)
            }
        }
        .frame(height: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Credits completed")
        .accessibilityValue(
            "\(StudentRecordFormat.credit(completed)) of \(StudentRecordFormat.credit(required)) credits, \(StudentRecordFormat.credit(inProgress)) in progress"
        )
    }
}

struct GraduationRequirementDetail: View {
    let key: String
    let requirement: GraduationRequirement
    let details: [String: SubjectDetails]
    let loading: Set<String>
    let errors: [String: String]
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 5) {
                GridRow {
                    Text("Required").foregroundStyle(SchoolityPalette.muted)
                    Text(StudentRecordFormat.credit(requirement.required))
                }
                GridRow {
                    Text("Completed").foregroundStyle(SchoolityPalette.muted)
                    Text(StudentRecordFormat.credit(requirement.completed))
                }
                GridRow {
                    Text("In progress").foregroundStyle(SchoolityPalette.muted)
                    Text(StudentRecordFormat.credit(requirement.inProgress))
                }
                GridRow {
                    Text("Remaining").foregroundStyle(SchoolityPalette.muted)
                    Text(StudentRecordFormat.credit(requirement.remaining))
                }
            }
            .font(SchoolityText.caption)
            .monospacedDigit()

            if loading.contains(key) {
                ProgressView("Loading classes…")
                    .font(SchoolityText.meta)
            }
            if let error = errors[key] {
                FailureRow(message: error, retry: retry)
            }
            if let detail = details[key] {
                SubjectDetailGroup(label: "Completed", detail: detail, rows: detail.completed)
                if !detail.inProgress.isEmpty {
                    SubjectDetailGroup(label: "In progress", detail: detail, rows: detail.inProgress)
                }
            }
        }
        .padding(.vertical, 10)
    }
}

struct SubjectDetailGroup: View {
    let label: String
    let detail: SubjectDetails
    let rows: [[String]]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(SchoolityText.meta.weight(.semibold))
                .foregroundStyle(SchoolityPalette.ink)
            if rows.isEmpty {
                Text("No \(label.lowercased()) classes were returned for this subject.")
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
            } else {
                HistorySubjectTable(columns: detail.columns, rows: rows)
            }
        }
    }
}

struct CourseHistoryRow: View {
    let course: HistoryCourse

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(course.title.isEmpty ? "Untitled course" : course.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SchoolityPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(course.mark.isEmpty ? "—" : course.mark)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SchoolityPalette.ink)
                    .monospacedDigit()
            }
            if !course.code.isEmpty {
                Text(course.code)
                    .font(SchoolityText.caption)
                    .foregroundStyle(SchoolityPalette.faint)
            }
            let place = [course.school, [course.year, course.term].filter { !$0.isEmpty }.joined(separator: " · ")]
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
            if !place.isEmpty {
                Text(place)
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
            }
            VStack(alignment: .leading, spacing: 2) {
                if !course.grade.isEmpty {
                    Text("Grade level \(course.grade)")
                }
                Text("\(StudentRecordFormat.credit(course.attempted)) attempted · \(StudentRecordFormat.credit(course.completed)) completed")
            }
            .font(SchoolityText.caption)
            .foregroundStyle(SchoolityPalette.muted)
            .monospacedDigit()
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

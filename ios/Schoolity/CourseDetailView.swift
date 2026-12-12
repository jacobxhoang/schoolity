import SwiftUI

struct CourseDetailView: View {
    @Environment(CustomizationStore.self) private var customization
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let original: Course
    private let revealsAssignment: String?
    @State private var course: Course
    @State private var sheet: Sheet?
    @State private var showReset = false
    @State private var detailSection: DetailSection = .assignments
    @State private var expandedAssignmentIDs: Set<String> = []

    private enum DetailSection: String, CaseIterable {
        case assignments = "Assignments"
        case breakdown = "Breakdown"
    }

    /// One sheet per course screen: the score editor and the class appearance
    /// editor never open together, so they share a state.
    private enum Sheet: Identifiable {
        case score(Assignment)
        case appearance

        var id: String {
            switch self {
            case .score(let assignment):
                return "score-\(assignment.id)"
            case .appearance:
                return "appearance"
            }
        }
    }

    init(course: Course, reveal assignmentID: String? = nil) {
        original = course
        revealsAssignment = assignmentID
        _course = State(initialValue: course)
        _expandedAssignmentIDs = State(initialValue: assignmentID.map { [$0] } ?? [])
    }

    private var changed: Bool { course != original }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    VStack(alignment: .leading, spacing: 18) {
                        gradeComparison
                        GradeHistoryView(course: course, baseline: original).equatable()
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    Picker("Section", selection: $detailSection) {
                        ForEach(DetailSection.allCases, id: \.self) { section in
                            Text(section.rawValue).tag(section)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                if detailSection == .assignments {
                    assignmentsSection
                } else {
                    breakdownSection
                }
            }
            .schoolityList()
            .navigationTitle(customization.name(for: course.name))
            .schoolityNavigationChrome()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Customize class", systemImage: "paintbrush") { sheet = .appearance }
                        .labelStyle(.iconOnly)
                }
            }
            .sheet(item: $sheet) { item in
                switch item {
                case .score(let assignment):
                    ScoreEditor(
                        assignment: assignment,
                        categories: categoryNames,
                        save: saveAssignment
                    )
                case .appearance:
                    ClassAppearanceSheet(title: course.name)
                }
            }
            .confirmationDialog("Reset all hypothetical changes?", isPresented: $showReset, titleVisibility: .visible) {
                Button("Reset changes", role: .destructive) { course = original }
            }
            // The recent list opens this screen for one assignment: let the
            // list lay out, then bring that row into view, already expanded.
            .task {
                guard let revealsAssignment else { return }
                try? await Task.sleep(for: .milliseconds(120))
                withAnimation(reduceMotion ? nil : SchoolityMotion.reveal) {
                    proxy.scrollTo(revealsAssignment, anchor: .center)
                }
            }
        }
    }

    @ViewBuilder private var gradeComparison: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 16) {
                schoolGradeFigure
                HairlineDivider()
                estimateFigure
            }
        } else {
            HStack(alignment: .top, spacing: 18) {
                schoolGradeFigure
                Rectangle()
                    .fill(SchoolityPalette.line)
                    .frame(width: 1, height: 64)
                    .accessibilityHidden(true)
                estimateFigure
            }
        }
    }

    private var schoolGradeFigure: some View {
        GradeFigure(
            label: "School grade",
            value: GradeMath.districtPercent(original.official)
        )
    }

    private var estimateFigure: some View {
        GradeFigure(
            label: changed ? "Hypothetical estimate" : "Schoolity estimate",
            value: GradeMath.percent(GradeMath.calculate(course, baseline: original))
        )
        .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private var assignmentsSection: some View {
        Section {
            Button {
                sheet = .score(Assignment(
                    id: UUID().uuidString,
                    title: "",
                    category: categoryNames.first ?? "Assignments",
                    earned: nil,
                    possible: 0,
                    due: "",
                    hypothetical: true
                ))
            } label: {
                Label("Add hypothetical score", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SchoolityPrimaryButtonStyle())
            .accessibilityHint("Try a new assignment without changing school records")

            if course.assignments.isEmpty {
                SchoolityEmptyState(
                    title: "No assignments yet",
                    description: "Assignments show here once the district posts them.",
                    symbol: "list.bullet.rectangle"
                )
            } else {
                ForEach(course.assignments) { assignment in
                    AssignmentDetailRow(
                        assignment: assignment,
                        isExpanded: Binding(
                            get: { expandedAssignmentIDs.contains(assignment.id) },
                            set: { isExpanded in
                                if isExpanded {
                                    expandedAssignmentIDs.insert(assignment.id)
                                } else {
                                    expandedAssignmentIDs.remove(assignment.id)
                                }
                            }
                        ),
                        edit: { sheet = .score(assignment) },
                        remove: removable(assignment) ? { course.assignments.removeAll { $0.id == assignment.id } } : nil
                    )
                    .id(assignment.id)
                }
            }
        } header: {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                SectionHeading(title: "Assignments", count: course.assignments.count)
                if changed {
                    Button("Reset changes", role: .destructive) { showReset = true }
                        .font(SchoolityText.meta.weight(.medium))
                        .frame(minHeight: 44)
                        .accessibilityHint("Restore the district's assignments and scores")
                }
            }
        }
    }

    private var breakdownSection: some View {
        Section {
            GradeCategoryBreakdown(course: course)
        } header: {
            SectionHeading(title: "Category breakdown")
        }
    }

    private func removable(_ assignment: Assignment) -> Bool {
        assignment.hypothetical == true && !original.assignments.contains(where: { $0.id == assignment.id })
    }

    private func saveAssignment(_ edited: Assignment) {
        if let index = course.assignments.firstIndex(where: { $0.id == edited.id }) {
            course.assignments[index] = edited
        } else {
            course.assignments.insert(edited, at: 0)
        }
    }

    private var categoryNames: [String] {
        let names = course.categories.map(\.name) + course.assignments.map(\.category)
        var seen = Set<String>()
        let unique = names.filter { !$0.isEmpty && seen.insert($0).inserted }
        return unique.isEmpty ? ["Assignments"] : unique
    }
}

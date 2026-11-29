import SwiftUI

struct CourseHistoryView: View {
    @Environment(AppStore.self) private var store
    @State private var detailRevision = UUID()
    @State private var year = ""
    @State private var school = ""
    @State private var openRequirements: Set<String> = []
    @State private var details: [String: SubjectDetails] = [:]
    @State private var detailLoading: Set<String> = []
    @State private var detailErrors: [String: String] = [:]
    @State private var courseRecordsExpanded: Bool?

    var body: some View {
        // A `ScrollView` keeps every tapped category where it is: expanding or
        // collapsing a card only adds or removes content below it, and no list
        // row is re-measured, so nothing above the tap can move.
        ScrollView {
            VStack(spacing: 0) {
                if let page = store.courseHistory {
                    if page.requirements.isEmpty && page.courses.isEmpty {
                        SchoolityEmptyState(
                            title: "No course history",
                            description: "Your district did not return graduation progress or course records.",
                            symbol: "clock.arrow.circlepath"
                        )
                        .padding(.bottom, 12)
                    }

                    graduationCard(page)
                        .padding(.top, 8)
                        .padding(.bottom, 14)

                    courseRecordsCard(page)
                        .padding(.bottom, 14)
                } else if store.loadingRecords.contains(.history) {
                    ForEach(0..<2, id: \.self) { _ in
                        StudentInfoSkeleton()
                            .schoolityCard(padding: 18)
                            .padding(.bottom, 10)
                    }
                } else if store.recordErrors[.history] == nil {
                    SchoolityEmptyState(
                        title: "No course history",
                        description: "Refresh to load graduation progress and course records.",
                        symbol: "clock.arrow.circlepath"
                    )
                    .padding(.bottom, 12)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let error = store.recordErrors[.history] {
                FailureCard(message: error, dismiss: { store.recordErrors[.history] = nil }) {
                    Task { await store.loadRecord(.history, refresh: true) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 8)
            }
        }
        .background { SchoolityBackdrop() }
        .navigationTitle("Course History")
        .schoolityNavigationChrome()
        .task { await store.loadRecord(.history) }
        .refreshable {
            await store.loadRecord(.history, refresh: true)
        }
        .onChange(of: store.lastUpdated["history"]) { _, _ in
            detailRevision = UUID()
            openRequirements.removeAll()
            details = [:]
            detailLoading = []
            detailErrors = [:]
        }
    }

    private func graduationCard(_ page: CourseHistoryPage) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Graduation status")
                    .font(SchoolityText.sectionTitle)
                    .tracking(-0.4)
                    .foregroundStyle(SchoolityPalette.ink)
                if !page.classOf.isEmpty {
                    Text("Class of \(page.classOf)")
                        .font(SchoolityText.meta)
                        .foregroundStyle(SchoolityPalette.muted)
                }
                Spacer(minLength: 0)
            }

            if page.requirements.isEmpty {
                Text("Your district did not return graduation progress.")
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                    .padding(.top, 12)
            } else {
                if page.requirements.contains(where: { ($0.required ?? 0) > 0 && $0.completed != nil }) {
                    GraduationLegend()
                        .padding(.top, 12)
                }
                ForEach(page.requirements) { requirement in
                    let key = requirementKey(requirement.id, requirement)
                    HairlineDivider().padding(.top, 12)
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            toggleRequirement(key, requirement)
                        } label: {
                            HStack(spacing: 12) {
                                GraduationRequirementSummary(requirement: requirement)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "chevron.down")
                                    .font(SchoolityText.caption.weight(.semibold))
                                    .rotationEffect(.degrees(openRequirements.contains(key) ? 180 : 0))
                                    .accessibilityHidden(true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(openRequirements.contains(key) ? "Expanded" : "Collapsed")

                        SchoolityReveal(isExpanded: openRequirements.contains(key)) {
                            GraduationRequirementDetail(
                                key: key,
                                requirement: requirement,
                                details: details,
                                loading: detailLoading,
                                errors: detailErrors,
                                retry: { Task { await loadSubject(key, requirement) } }
                            )
                        }
                    }
                    .tint(SchoolityPalette.muted)
                }
            }
        }
        .schoolityCard(padding: 18)
    }

    private func courseRecordsCard(_ page: CourseHistoryPage) -> some View {
        let expanded = courseRecordsExpanded ?? page.requirements.isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                courseRecordsExpanded = !expanded
            } label: {
                HStack(spacing: 12) {
                    Text("Course records")
                        .font(SchoolityText.sectionTitle)
                        .tracking(-0.4)
                        .foregroundStyle(SchoolityPalette.ink)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(SchoolityText.caption.weight(.semibold))
                        .foregroundStyle(SchoolityPalette.muted)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("history-course-records")
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")

            SchoolityReveal(isExpanded: expanded) {
                VStack(alignment: .leading, spacing: 12) {
                    HairlineDivider().padding(.top, 12)
                    if page.courses.isEmpty {
                        Text("No course history was returned by your district.")
                            .font(SchoolityText.meta)
                            .foregroundStyle(SchoolityPalette.muted)
                    } else {
                        VStack(spacing: 8) {
                            Picker("Year", selection: $year) {
                                Text("All years").tag("")
                                ForEach(years(page), id: \.self) { choice in
                                    Text(choice).tag(choice)
                                }
                            }
                            .pickerStyle(.menu)
                            Picker("School", selection: $school) {
                                Text("All schools").tag("")
                                ForEach(schools(page), id: \.self) { choice in
                                    Text(choice).tag(choice)
                                }
                            }
                            .pickerStyle(.menu)
                        }

                        Text("\(shownCourses(page).count) \(shownCourses(page).count == 1 ? "course" : "courses")")
                            .font(SchoolityText.caption)
                            .foregroundStyle(SchoolityPalette.faint)

                        if shownCourses(page).isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("No courses match these filters.")
                                    .font(SchoolityText.meta)
                                    .foregroundStyle(SchoolityPalette.muted)
                                Button("Clear filters") {
                                    year = ""
                                    school = ""
                                }
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(SchoolityPalette.ink)
                                .frame(minHeight: 44)
                            }
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(shownCourses(page).enumerated()), id: \.element.id) { index, course in
                                    if index > 0 { HairlineDivider() }
                                    CourseHistoryRow(course: course)
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, 4)
            }
        }
        .schoolityCard(padding: 18)
    }

    private func requirementKey(_ id: String, _ requirement: GraduationRequirement) -> String {
        "\(id)-\(requirement.subject)"
    }

    private func toggleRequirement(_ key: String, _ requirement: GraduationRequirement) {
        if openRequirements.contains(key) {
            openRequirements.remove(key)
            return
        }
        openRequirements.insert(key)
        if details[key] == nil && !detailLoading.contains(key) {
            if let cached = store.cachedHistorySubject(id: requirement.id) {
                details[key] = cached
            } else {
                Task { await loadSubject(key, requirement) }
            }
        }
    }

    @MainActor
    private func loadSubject(_ key: String, _ requirement: GraduationRequirement) async {
        guard details[key] == nil, !detailLoading.contains(key) else { return }
        guard !requirement.id.isEmpty else {
            detailErrors[key] = "Your district did not provide a subject identifier. Refresh course history and try again."
            return
        }
        detailLoading.insert(key)
        let revision = detailRevision
        detailErrors[key] = nil
        defer { if revision == detailRevision { detailLoading.remove(key) } }
        do {
            let result = try await store.historySubject(id: requirement.id)
            guard revision == detailRevision else { return }
            details[key] = result
        } catch {
            guard revision == detailRevision else { return }
            guard !PortalFailure.isCancellation(error) else { return }
            detailErrors[key] = error.localizedDescription
        }
    }

    private func years(_ page: CourseHistoryPage) -> [String] {
        Array(Set(page.courses.map(\.year).filter { !$0.isEmpty })).sorted(by: >)
    }

    private func schools(_ page: CourseHistoryPage) -> [String] {
        Array(Set(page.courses.map(\.school).filter { !$0.isEmpty })).sorted()
    }

    private func shownCourses(_ page: CourseHistoryPage) -> [HistoryCourse] {
        page.courses.filter { course in
            (year.isEmpty || course.year == year) && (school.isEmpty || course.school == school)
        }
    }
}

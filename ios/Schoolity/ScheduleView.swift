import SwiftUI

struct ScheduleView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedTerm: Int?

    var body: some View {
        List {
            if let schedule = store.schedule {
                if schedule.terms.isEmpty {
                    Section {
                        SchoolityEmptyState(
                            title: "No schedule",
                            description: "No schedule was returned. Refresh to try again.",
                            symbol: "calendar"
                        )
                    }
                } else {
                    if schedule.terms.count > 1 {
                        Section {
                            termLine(schedule)
                        }
                    }
                    if let term = visibleTerm(in: schedule) {
                        Section {
                            if term.classes.isEmpty {
                                SchoolityEmptyState(
                                    title: "No classes",
                                    description: "No classes were returned for this term.",
                                    symbol: "calendar"
                                )
                            } else {
                                ForEach(term.classes) { course in
                                    ScheduleClassRow(course: course)
                                }
                            }
                        } header: {
                            SectionHeading(title: term.name, count: term.classes.count)
                        }
                    }
                }
            } else if store.isLoadingSchedule {
                Section {
                    ForEach(0..<3, id: \.self) { _ in
                        ScheduleSkeletonRow()
                    }
                }
            }
        }
        .schoolityList()
        // A failed refresh keeps the last schedule on screen, so the failure is
        // pinned above the list instead of sitting below rows nobody scrolls to.
        .safeAreaInset(edge: .top, spacing: 0) {
            if let error = store.scheduleError {
                FailureCard(message: error, dismiss: { store.scheduleError = nil }) {
                    Task { await store.loadSchedule(refresh: true) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle("Schedule")
        .schoolityNavigationChrome()
        .task { await store.loadSchedule() }
        .refreshable { await store.loadSchedule(refresh: true) }
        .onChange(of: store.schedule?.currentTerm) { _, value in
            guard let value, let schedule = store.schedule else { return }
            if !schedule.terms.contains(where: { $0.id == selectedTerm }) {
                selectedTerm = value
            }
        }
    }

    private func termLine(_ schedule: ScheduleData) -> some View {
        Picker("Term", selection: Binding(get: { termID(schedule) }, set: { selectedTerm = $0 })) {
            ForEach(schedule.terms) { term in
                Text(term.name).tag(term.id)
            }
        }
        .pickerStyle(.menu)
    }

    private func visibleTerm(in schedule: ScheduleData) -> ScheduleTerm? {
        schedule.terms.first(where: { $0.id == termID(schedule) }) ?? schedule.terms.first
    }

    private func termID(_ schedule: ScheduleData) -> Int {
        if let selectedTerm, schedule.terms.contains(where: { $0.id == selectedTerm }) {
            return selectedTerm
        }
        if schedule.terms.contains(where: { $0.id == schedule.currentTerm }) {
            return schedule.currentTerm
        }
        return schedule.terms.first?.id ?? schedule.currentTerm
    }
}

private struct ScheduleClassRow: View {
    @Environment(CustomizationStore.self) private var customization
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var customizing = false
    let course: ScheduleClass

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if !typeSize.isAccessibilitySize {
                IconTile(symbol: customization.symbol(for: course.title), size: 40, background: .soft)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(customization.name(for: course.title))
                    .font(SchoolityText.cardTitle)
                    .foregroundStyle(SchoolityPalette.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                let people = [course.teacher, course.room.isEmpty ? "" : "Room \(course.room)"]
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                if !people.isEmpty {
                    Text(people)
                        .font(SchoolityText.meta)
                        .foregroundStyle(SchoolityPalette.muted)
                        .multilineTextAlignment(.leading)
                }
                if let meetingDays = course.meetingDays, !meetingDays.isEmpty {
                    Text(meetingDays)
                        .font(SchoolityText.caption)
                        .foregroundStyle(SchoolityPalette.faint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 4)
            if !course.period.isEmpty {
                Text(course.period)
                    .font(.system(.subheadline, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(SchoolityPalette.ink)
                    .frame(minWidth: 36, minHeight: 36)
                    .background(SchoolityPalette.field, in: Circle())
                    .accessibilityLabel("Period \(course.period)")
                    .accessibilityIdentifier("schedule-period-\(course.id)")
            }
        }
        .padding(.vertical, 2)
        // Pressing and holding a class lifts the row and offers Customize class,
        // the same native menu the gradebook's course rows show. The course
        // screen's toolbar keeps the discoverable path, and VoiceOver reaches
        // this action from the row.
        .contentShape(Rectangle())
        .contextMenu {
            Button("Customize class", systemImage: "paintbrush") { customizing = true }
        }
        .accessibilityAction(named: "Customize class") { customizing = true }
        .sheet(isPresented: $customizing) { ClassAppearanceSheet(title: course.title) }
    }
}

private struct ScheduleSkeletonRow: View {
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(SchoolityPalette.soft)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 9) {
                SkeletonBlock(width: 168, height: 14)
                SkeletonBlock(width: 120, height: 11)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }
}

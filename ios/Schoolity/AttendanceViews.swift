import SwiftUI

struct AttendanceView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            if let page = store.attendance {
                if !page.totals.isEmpty {
                    Section {
                        AttendanceTotalsRow(totals: page.totals)
                    }
                }

                if page.days.isEmpty {
                    Section {
                        SchoolityEmptyState(
                            title: "No attendance records",
                            description: "Your district did not return any absences or tardies.",
                            symbol: "checkmark.circle"
                        )
                    }
                } else {
                    Section {
                        ForEach(page.days, id: \.date) { day in
                            AttendanceDayCard(day: day)
                        }
                    }
                }
            } else if store.loadingRecords.contains(.attendance) {
                Section {
                    ForEach(0..<2, id: \.self) { _ in
                        StudentInfoSkeleton()
                    }
                }
            } else if store.recordErrors[.attendance] == nil {
                Section {
                    SchoolityEmptyState(
                        title: "No attendance records",
                        description: "Refresh to load district attendance records.",
                        symbol: "checkmark.circle"
                    )
                }
            }
        }
        .schoolityList()
        .safeAreaInset(edge: .top, spacing: 0) {
            if let error = store.recordErrors[.attendance] {
                FailureCard(message: error, dismiss: { store.recordErrors[.attendance] = nil }) {
                    Task { await store.loadRecord(.attendance, refresh: true) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle("Attendance")
        .schoolityNavigationChrome()
        .task { await store.loadRecord(.attendance) }
        .refreshable { await store.loadRecord(.attendance, refresh: true) }
    }
}

struct AttendanceTotalsRow: View {
    let totals: [AttendanceTotal]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 28) {
                ForEach(totals) { total in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(total.label)
                            .font(SchoolityText.meta)
                            .foregroundStyle(SchoolityPalette.muted)
                        Text("\(total.value)")
                            .font(.system(.title2, weight: .semibold))
                            .tracking(-0.5)
                            .foregroundStyle(SchoolityPalette.ink)
                            .monospacedDigit()
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }
}

struct AttendanceDayCard: View {
    let day: AttendanceDay

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(StudentRecordFormat.date(day.date))
                    .font(.system(.headline, weight: .semibold))
                    .foregroundStyle(SchoolityPalette.ink)
                Spacer(minLength: 8)
                if !day.reason.isEmpty {
                    SchoolityTag(text: day.reason, emphasis: true)
                }
            }

            if !day.note.isEmpty {
                Text(day.note)
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }

            if day.periods.isEmpty && day.reason.isEmpty && day.note.isEmpty {
                Text("No period details were provided.")
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                    .padding(.top, 8)
            }

            ForEach(day.periods, id: \.period) { period in
                HairlineDivider().padding(.top, 12)
                AttendancePeriodRow(period: period)
            }
        }
        .padding(.vertical, 4)
    }
}

struct AttendancePeriodRow: View {
    let period: AttendancePeriod

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(period.period.isEmpty ? "Period not provided" : "Period \(period.period)")
                    .font(SchoolityText.caption)
                    .foregroundStyle(SchoolityPalette.muted)
                Spacer(minLength: 8)
                if !period.status.isEmpty {
                    Text(period.status)
                        .font(SchoolityText.meta.weight(.semibold))
                        .foregroundStyle(SchoolityPalette.ink)
                        .multilineTextAlignment(.trailing)
                }
            }
            Text(period.course.isEmpty ? "Course not provided" : period.course)
                .font(.subheadline)
                .foregroundStyle(SchoolityPalette.ink)
            let detail = [period.teacher, period.reason].filter { !$0.isEmpty }.joined(separator: " · ")
            if !detail.isEmpty {
                Text(detail)
                    .font(SchoolityText.caption)
                    .foregroundStyle(SchoolityPalette.muted)
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

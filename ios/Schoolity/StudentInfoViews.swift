import SwiftUI

struct StudentInfoView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        // A `ScrollView`, as on course history: opening a disclosure never
        // re-measures a list row, so the header that was tapped stays put
        // instead of being lifted and dropped back by the list's cell layout.
        ScrollView {
            VStack(spacing: 0) {
                NavigationLink(value: RecordRoute.studentID) {
                    HStack(spacing: 12) {
                        IconTile(symbol: "barcode", size: 40, background: .field)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Student ID")
                                .font(SchoolityText.cardTitle)
                                .foregroundStyle(SchoolityPalette.ink)
                            Text(store.profile?.studentId ?? "View your district ID")
                                .font(SchoolityText.meta)
                                .foregroundStyle(SchoolityPalette.muted)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(SchoolityText.caption.weight(.semibold))
                            .foregroundStyle(SchoolityPalette.faint)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .schoolityCard(padding: 14)
                .padding(.bottom, 14)

                if let page = store.studentInfo {
                    if let notice = page.notice, !notice.isEmpty {
                        Label {
                            Text(notice)
                        } icon: {
                            Image(systemName: "info.circle")
                        }
                        .font(SchoolityText.meta)
                        .foregroundStyle(SchoolityPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                        .padding(.bottom, 14)
                    }

                    if page.sections.isEmpty {
                        SchoolityEmptyState(
                            title: "No student information",
                            description: "Your district did not return any readable sections.",
                            symbol: "person.text.rectangle"
                        )
                        .padding(.bottom, 12)
                    }

                    ForEach(page.sections, id: \.title) { section in
                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeading(title: section.title)
                                .padding(.horizontal, 16)
                            SectionContent(section: section)
                                .schoolityCard(padding: 16)
                        }
                        .padding(.bottom, 16)
                    }
                } else if store.loadingRecords.contains(.student) {
                    ForEach(0..<2, id: \.self) { _ in
                        StudentInfoSkeleton()
                            .schoolityCard(padding: 18)
                            .padding(.bottom, 10)
                    }
                } else if store.recordErrors[.student] == nil {
                    SchoolityEmptyState(
                        title: "No student information",
                        description: "Refresh to load district student information.",
                        symbol: "person.text.rectangle"
                    )
                    .padding(.bottom, 12)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .background { SchoolityBackdrop() }
        // A failed refresh keeps the last record on screen, so the failure is
        // pinned above the list instead of below rows nobody scrolls to.
        .safeAreaInset(edge: .top, spacing: 0) {
            if let error = store.recordErrors[.student] {
                FailureCard(message: error, dismiss: { store.recordErrors[.student] = nil }) {
                    Task { await store.loadRecord(.student, refresh: true) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle("Student Info")
        .schoolityNavigationChrome()
        .task { await store.loadRecord(.student) }
        .refreshable { await store.loadRecord(.student, refresh: true) }
    }
}

struct StudentIDPage: View {
    var body: some View {
        List {
            StudentIDSection()
        }
        .schoolityList()
        .navigationTitle("Student ID")
        .schoolityNavigationChrome()
    }
}

struct StudentInfoSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SkeletonBlock(width: 150, height: 16)
            SkeletonBlock(width: 220, height: 12)
            SkeletonBlock(width: 180, height: 12)
        }
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }
}

struct SectionContent: View {
    let section: InfoSection

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !section.fields.isEmpty {
                fields(section.fields)
            }

            ForEach(section.groups ?? [], id: \.title) { group in
                StudentInfoDisclosure(group.title) {
                    fields(group.fields)
                }
            }

            if let table = section.table {
                StudentInfoDisclosure("\(table.rows.count) \(table.rows.count == 1 ? "row" : "rows")") {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(table.rows.enumerated()), id: \.element) { index, row in
                            if index > 0 { HairlineDivider() }
                            StudentInfoTableRow(table: table, row: row)
                        }
                    }
                }
            }

            if let note = section.note, !note.isEmpty {
                Text(note)
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 4)
    }

    private func fields(_ fields: [InfoField]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(fields, id: \.label) { field in
                StudentInfoFieldRow(field: field)
            }
        }
    }
}

/// A disclosure row that the whole header opens, not just its label. The stock
/// `DisclosureGroup` only responds inside the label's frame, which is easy to
/// miss on a card.
struct StudentInfoDisclosure<Content: View>: View {
    let title: String
    @State private var isExpanded: Bool
    private let content: Content

    init(
        _ title: String,
        initiallyExpanded: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        _isExpanded = State(initialValue: initiallyExpanded)
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SchoolityPalette.ink)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(SchoolityText.caption.weight(.semibold))
                        .foregroundStyle(SchoolityPalette.muted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            SchoolityReveal(isExpanded: isExpanded) {
                content
                    .padding(.top, 10)
            }
        }
    }
}

struct StudentInfoFieldRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let field: InfoField

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(SchoolityPalette.muted)
                .frame(width: 28, height: 28)
                .background(SchoolityPalette.field, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    label
                    value
                }
            } else {
                LabeledContent(field.label) {
                    value
                        .multilineTextAlignment(.trailing)
                }
                .padding(.top, 3)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 2)
    }

    private var label: some View {
        Text(field.label)
            .font(SchoolityText.meta)
            .foregroundStyle(SchoolityPalette.muted)
    }

    private var value: some View {
        Text(StudentRecordFormat.value(field.value))
            .font(.subheadline)
            .foregroundStyle(SchoolityPalette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    private var symbol: String {
        let label = field.label.lowercased()
        if label.contains("mail") { return "envelope.fill" }
        if label.contains("phone") { return "phone.fill" }
        if label.contains("address") || label.contains("stop") { return "house.fill" }
        if label.contains("birth") || label.contains("date") { return "calendar" }
        if label.contains("grade") || label.contains("school") { return "graduationcap.fill" }
        if label.contains("bus") { return "bus.fill" }
        if label.contains("room") || label.contains("locker") { return "door.left.hand.closed" }
        if label.contains("physician") || label.contains("dentist") || label.contains("hospital") { return "cross.case.fill" }
        if label.contains("id") { return "person.text.rectangle" }
        return "person.fill"
    }
}

struct StudentInfoTableRow: View {
    let table: InfoTable
    let row: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(table.columns.indices), id: \.self) { index in
                if index < row.count {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(table.columns[index])
                            .font(SchoolityText.caption)
                            .foregroundStyle(SchoolityPalette.muted)
                        Text(StudentRecordFormat.value(row[index]))
                            .font(.subheadline)
                            .foregroundStyle(SchoolityPalette.ink)
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .padding(.vertical, 10)
    }
}

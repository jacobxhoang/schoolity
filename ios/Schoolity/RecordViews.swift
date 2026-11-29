import SwiftUI

enum RecordRoute: Hashable {
    case studentInfo, studentID, attendance, courseHistory, documents
}

struct RecordsView: View {
    var body: some View {
        List {
            Section {
                NavigationLink(value: RecordRoute.studentInfo) {
                    RecordDestinationRow(title: "Student Info", detail: "School, contacts, and transportation", symbol: "person.text.rectangle")
                }
                NavigationLink(value: RecordRoute.attendance) {
                    RecordDestinationRow(title: "Attendance", detail: "Absences and period details", symbol: "checkmark.circle")
                }
                NavigationLink(value: RecordRoute.courseHistory) {
                    RecordDestinationRow(title: "Course History", detail: "Credits and graduation progress", symbol: "clock.arrow.circlepath")
                }
                NavigationLink(value: RecordRoute.documents) {
                    RecordDestinationRow(title: "Documents", detail: "Reports and school files", symbol: "doc")
                }
            }
        }
        .schoolityList()
        .navigationTitle("Records")
        .schoolityNavigationChrome()
        .navigationDestination(for: RecordRoute.self) { route in
            switch route {
            case .studentInfo: StudentInfoView()
            case .studentID: StudentIDPage()
            case .attendance: AttendanceView()
            case .courseHistory: CourseHistoryView()
            case .documents: ResourceView(resource: .documents)
            }
        }
    }
}

private struct RecordDestinationRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol, size: 40, background: .field)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(SchoolityText.cardTitle)
                    .foregroundStyle(SchoolityPalette.ink)
                if !typeSize.isAccessibilitySize {
                    Text(detail)
                        .font(SchoolityText.meta)
                        .foregroundStyle(SchoolityPalette.muted)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 48)
        .accessibilityHint(detail)
    }
}

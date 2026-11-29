import SwiftUI

struct GradebookView: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        GradebookContent(book: store.gradebook, isLoading: store.isLoading,
                         error: store.gradeError, updated: store.lastUpdated["grades"],
                         refresh: { await store.refreshGrades(term: $0) },
                         dismiss: { store.gradeError = nil })
            .equatable()
    }
}

private struct GradebookContent: View, Equatable {
    @State private var customizingCourse: Course?
    @State private var recentAssignments: [RecentAssignment] = []
    let book: Gradebook?
    let isLoading: Bool
    let error: String?
    let updated: Date?
    let refresh: (Int?) async -> Void
    let dismiss: () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.book == rhs.book && lhs.isLoading == rhs.isLoading && lhs.error == rhs.error && lhs.updated == rhs.updated
    }

    var body: some View {
        List {
            if let book {
                Section {
                    GradebookStatsCard(average: book.calculatedAverage, courses: book.courses.count)
                }

                Section {
                    if !book.terms.isEmpty {
                        TermLine(book: book, isLoading: isLoading) { term in
                            Task { await refresh(term) }
                        }
                    }

                    if book.courses.isEmpty {
                        if isLoading {
                            ForEach(0..<3, id: \.self) { _ in
                                SkeletonCourseCard()
                            }
                        } else {
                            SchoolityEmptyState(
                                title: "No courses yet",
                                description: "No courses are available for this reporting period. Try another period or refresh.",
                                symbol: "books.vertical"
                            )
                        }
                    } else {
                        ForEach(book.courses) { course in
                            NavigationLink(value: course) {
                                CourseRow(course: course)
                            }
                            .accessibilityIdentifier("course-\(course.id)")
                            .simultaneousGesture(
                                LongPressGesture(minimumDuration: 0.4)
                                    .onEnded { _ in customizingCourse = course }
                            )
                        }
                    }
                } header: {
                    SectionHeading(title: "Your courses")
                }

                Section {
                    if recentAssignments.isEmpty {
                        Text("No assignments in this reporting period.")
                            .font(SchoolityText.meta)
                            .foregroundStyle(SchoolityPalette.muted)
                    } else {
                        ForEach(recentAssignments) { item in
                            NavigationLink(value: item) {
                                RecentAssignmentRow(item: item)
                            }
                            .accessibilityIdentifier("recent-\(item.id)")
                        }
                    }
                } header: {
                    SectionHeading(title: "Recent assignments")
                }
            } else if isLoading {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        SkeletonBlock(width: 180, height: 18)
                        SkeletonBlock(width: 120, height: 12)
                    }
                    ForEach(0..<3, id: \.self) { _ in
                        SkeletonCourseCard()
                    }
                }
            }
        }
        .schoolityList()
        // A failed refresh keeps the last grades on screen, so the failure is
        // pinned above the list instead of below rows nobody scrolls to.
        .safeAreaInset(edge: .top, spacing: 0) {
            if let error {
                FailureCard(message: error, dismiss: dismiss) {
                    Task { await refresh(nil) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 8)
            }
        }
        .onChange(of: book, initial: true) { _, next in
            recentAssignments = next?.recentAssignments ?? []
        }
        .animation(nil, value: book)
        .navigationTitle("Gradebook")
        .schoolityNavigationChrome()
        .navigationDestination(for: Course.self) { course in
            CourseDetailView(course: course)
        }
        .navigationDestination(for: RecentAssignment.self) { item in
            CourseDetailView(course: item.course, reveal: item.assignment.id)
        }
        .sheet(item: $customizingCourse) { course in
            ClassAppearanceSheet(title: course.name)
        }
        .refreshable { await refresh(nil) }
    }
}

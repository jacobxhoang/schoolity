import Foundation

struct Assignment: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var title: String
    var category: String
    var earned: Double?
    var possible: Double
    var due: String
    var excluded: Bool?
    var hypothetical: Bool?
    /// The district hides this assignment's score until it publishes it.
    var hidden: Bool?
    /// The district's grade calculation counts less than this work, so the
    /// row that accounts for the difference is shown as not counted.
    var notCounted: Bool?
}

struct GradeCategory: Codable, Equatable, Hashable {
    var name: String
    var weight: Double
    /// The district's own points for this category, when its gradebook
    /// calculation summary sends them; the app otherwise sums assignments.
    var points: Double? = nil
    var possible: Double? = nil
}

struct Course: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var name: String
    var teacher: String
    var room: String
    var period: String
    var official: Double?
    var categories: [GradeCategory]
    var assignments: [Assignment]
}

struct ReportingTerm: Codable, Identifiable, Equatable {
    var id: Int
    var name: String
}

struct Gradebook: Codable, Equatable {
    var courses: [Course]
    var terms: [ReportingTerm]
    var currentTerm: Int
}

struct StudentProfile: Codable {
    var name: String
    var school: String
    var grade: String
    var studentId: String?
}

struct MailAttachment: Codable, Identifiable, Hashable {
    var id: String
    var filename: String
}

/// A link the district wrote into a message. The bundled parser keeps a
/// message's words but not its addresses, so the app pairs the addresses it
/// reads from the district's HTML with the words the message screen shows.
struct MessageLink: Codable, Hashable, Identifiable {
    var id: String { href }
    /// The words the message shows where the link sits.
    var title: String
    /// The address as the district wrote it, so a target this app cannot open
    /// is still shown instead of dropped.
    var href: String

    /// The address only when it points at the web; a relative or scripted
    /// target is listed by its text and never opened.
    var url: URL? {
        let trimmed = href.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 2048,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }
}

struct MessageBodyPart: Codable, Hashable {
    var text: String
    var href: String?
}

struct SchoolEvent: Codable, Hashable {
    var bodyParts: [MessageBodyPart]?
    var id: String?
    var filename: String?
    var author: String?
    var attachments: [MailAttachment]?
    var title: String
    var detail: String
    var date: String
    /// Filled in after decoding; the district payload has no key for it.
    var links: [MessageLink]?
}

enum SchoolResource: String, CaseIterable {
    case mail, documents
    var title: String {
        switch self {
        case .mail: return "Inbox"
        case .documents: return "Documents"
        }
    }
    var symbol: String {
        switch self {
        case .mail: return "tray"
        case .documents: return "doc"
        }
    }
}

enum GradeMath {
    /// The assignments that count in an estimate: graded, not excluded and not
    /// hidden, because a hidden score is not published yet.
    private static func graded(_ course: Course) -> [Assignment] {
        course.assignments.filter {
            $0.excluded != true && $0.hidden != true && $0.earned?.isFinite == true
                && $0.possible.isFinite && $0.possible >= 0
        }
    }

    /// Each category's counted points, summed from the assignments.
    private static func sums(_ assignments: [Assignment]) -> [String: (earned: Double, possible: Double)] {
        var totals: [String: (earned: Double, possible: Double)] = [:]
        for task in assignments {
            let current = totals[task.category] ?? (0, 0)
            totals[task.category] = (current.earned + (task.earned ?? 0), current.possible + task.possible)
        }
        return totals
    }

    static func calculate(_ course: Course, baseline: Course? = nil) -> Double? {
        let active = graded(course)
        if !course.categories.contains(where: { $0.weight > 0 }) {
            let possible = active.reduce(0) { $0 + $1.possible }
            return possible > 0 ? active.reduce(0) { $0 + ($1.earned ?? 0) } / possible * 100 : nil
        }
        // A district total already counts its baseline, so a scenario moves it
        // by the points the student changes, category by category.
        let start = sums(graded(baseline ?? course))
        let after = sums(active)
        var result = 0.0
        var weight = 0.0
        for category in course.categories where category.weight > 0 && category.weight.isFinite {
            let before = start[category.name] ?? (0, 0)
            let current = after[category.name] ?? (0, 0)
            let points: (earned: Double, possible: Double)
            if let district = category.points, let possible = category.possible,
               possible.isFinite, possible > 0 {
                // A district total counts work this list cannot see, such as
                // hidden or dropped assignments, so it is the base the
                // scenario moves from.
                points = (earned: district + current.earned - before.earned,
                          possible: possible + current.possible - before.possible)
            } else {
                points = (earned: current.earned, possible: current.possible)
            }
            if points.possible > 0 {
                result += points.earned / points.possible * category.weight
                weight += category.weight
            }
        }
        return weight > 0 ? result / weight * 100 : nil
    }

    struct Point: Identifiable {
        let id: Int
        let title: String
        let due: String
        let score: Double
    }

    static func trend(_ course: Course, baseline: Course? = nil) -> [Point] {
        // Keep formatters local to this calculation, but reuse them across rows.
        // Creating Foundation formatters per assignment stalls course navigation.
        let iso = ISO8601DateFormatter()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        var ordered: [(assignment: Assignment, index: Int, date: Date)] = []
        for (index, assignment) in course.assignments.enumerated() {
            guard assignment.excluded != true, assignment.hidden != true,
                  assignment.earned?.isFinite == true else { continue }
            let due = date(assignment.due, iso: iso, formatter: formatter) ?? Date.distantFuture
            ordered.append((assignment: assignment, index: index, date: due))
        }
        ordered.sort { left, right in
            if left.date == right.date { return left.index < right.index }
            return left.date < right.date
        }
        let weighted = course.categories.contains { $0.weight > 0 }
        let start = sums(graded(baseline ?? course))
        var totals: [String: (earned: Double, possible: Double)] = [:]
        var earned = 0.0
        var possible = 0.0
        return ordered.enumerated().compactMap { index, assignment -> Point? in
            let task = assignment.assignment
            if task.possible.isFinite && task.possible >= 0 {
                earned += task.earned ?? 0
                possible += task.possible
                let old = totals[task.category] ?? (0, 0)
                totals[task.category] = (old.earned + (task.earned ?? 0), old.possible + task.possible)
            }
            if !weighted {
                return possible > 0 ? Point(id: index + 1, title: task.title, due: task.due, score: earned / possible * 100) : nil
            }
            var result = 0.0
            var weight = 0.0
            for category in course.categories where category.weight > 0 && category.weight.isFinite {
                let before = start[category.name] ?? (0, 0)
                let current = totals[category.name] ?? (0, 0)
                let points: (earned: Double, possible: Double)
                if let district = category.points, let total = category.possible,
                   total.isFinite, total > 0 {
                    points = (earned: district + current.earned - before.earned,
                              possible: total + current.possible - before.possible)
                } else {
                    points = (earned: current.earned, possible: current.possible)
                }
                if points.possible > 0 {
                    result += points.earned / points.possible * category.weight
                    weight += category.weight
                }
            }
            return weight > 0 ? Point(id: index + 1, title: task.title, due: task.due, score: result / weight * 100) : nil
        }
    }

    static func date(_ value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return date(value, iso: ISO8601DateFormatter(), formatter: formatter)
    }

    fileprivate static func date(_ value: String, iso: ISO8601DateFormatter, formatter: DateFormatter) -> Date? {
        if let date = iso.date(from: value) { return date }
        for pattern in ["M/d/yyyy", "M/d/yyyy h:mm:ss a", "yyyy-MM-dd", "yyyy-MM-dd'T'HH:mm:ss", "MMM d, yyyy"] {
            formatter.dateFormat = pattern
            if let date = formatter.date(from: value) { return date }
        }
        return nil
    }

    static func percent(_ score: Double?) -> String {
        guard let score, score.isFinite else { return "—" }
        // Two decimals, matching the website's grade labels, always with a
        // period before them.
        return "\(score.formatted(.number.precision(.fractionLength(2)).locale(SchoolityNumber.locale)))%"
    }

    /// A district grade, printed with the precision the district reports: a
    /// whole number has no decimals, one decimal keeps one, and a district
    /// figure never carries more than two. The estimate beside it stays at the
    /// website's two decimals.
    static func districtPercent(_ score: Double?) -> String {
        guard let score, score.isFinite else { return "—" }
        let digits = districtDecimals(score)
        return "\(score.formatted(.number.precision(.fractionLength(digits)).locale(SchoolityNumber.locale)))%"
    }

    /// The fewest decimals, up to two, that write the score exactly.
    static func districtDecimals(_ score: Double) -> Int {
        guard score.isFinite else { return 2 }
        for digits in 0...2 {
            let scaled = score * pow(10.0, Double(digits))
            if abs(scaled - scaled.rounded()) < 0.000000001 { return digits }
        }
        return 2
    }

    static func shortDate(_ value: String) -> String {
        guard let parsed = date(value) else { return value }
        return parsed.formatted(.dateTime.month(.abbreviated).day())
    }

    static func points(_ score: Double) -> String {
        score.formatted(.number.precision(.fractionLength(0...2)).locale(SchoolityNumber.locale))
    }

    /// A district category total, always with the two decimals its gradebook
    /// calculation summary prints (`343.50 / 342.00`).
    static func districtPoints(_ score: Double) -> String {
        score.formatted(.number.precision(.fractionLength(2)).locale(SchoolityNumber.locale))
    }

    static func input(_ score: Double) -> String {
        score.formatted(.number.grouping(.never).precision(.fractionLength(0...8)).locale(Locale(identifier: "en_US_POSIX")))
    }

    static func letter(_ score: Double?) -> String {
        guard let score, score.isFinite else { return "—" }
        switch score {
        case 90...: return "A"
        case 80..<90: return "B"
        case 70..<80: return "C"
        case 60..<70: return "D"
        default: return "F"
        }
    }
}

/// One assignment in the gradebook-wide recent list, tied to its course so the
/// row can open the same course screen the gradebook uses, revealing that
/// assignment's details.
struct RecentAssignment: Identifiable, Equatable, Hashable {
    let id: String
    let course: Course
    let assignment: Assignment
}

extension Gradebook {
    /// The gradebook summary shown above the courses, matching the website's
    /// unweighted average of Schoolity estimates. District grades stay separate.
    var calculatedAverage: Double? {
        let scores = courses.compactMap { GradeMath.calculate($0) }
        guard !scores.isEmpty else { return nil }
        return scores.reduce(0, +) / Double(scores.count)
    }

    /// Latest due dates across every course in the selected reporting period.
    /// Ties keep the district's course and assignment order.
    var recentAssignments: [RecentAssignment] {
        let iso = ISO8601DateFormatter()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        var dates: [String: TimeInterval] = [:]
        var entries: [(index: Int, due: TimeInterval, item: RecentAssignment)] = []
        for course in courses {
            for assignment in course.assignments {
                let due: TimeInterval
                if let cached = dates[assignment.due] { due = cached }
                else {
                    due = GradeMath.date(assignment.due, iso: iso, formatter: formatter)?.timeIntervalSince1970 ?? 0
                    dates[assignment.due] = due
                }
                entries.append((entries.count, due, RecentAssignment(
                    id: "\(course.id)|\(assignment.id)", course: course, assignment: assignment)))
            }
        }
        entries.sort { left, right in
            if left.due == right.due { return left.index < right.index }
            return left.due > right.due
        }
        return entries.prefix(8).map { $0.item }
    }
}

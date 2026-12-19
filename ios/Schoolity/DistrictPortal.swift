import Foundation
import LocalAuthentication
import CryptoKit

private final class DistrictRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor
final class DistrictPortal: SchoolPortal {
    static let baseURL = URL(string: "https://synergyportal.anoka.k12.mn.us")!
    private var token: SavedSession?
    private var identity = UUID()
    private var memoryEpoch = UUID()
    private var historyCache: (overview: Any, fetched: Date)?
    var savedSignIn: SavedSessionInfo? { SessionVault.info() }
    private let session: URLSession
    private let redirects = DistrictRedirects()

    init(configuration: URLSessionConfiguration = .ephemeral) {
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 40
        session = URLSession(configuration: configuration, delegate: redirects, delegateQueue: nil)
    }

    func clear() { identity = UUID(); forgetSession(); SessionVault.clear() }
    func forgetSession() { token = nil; memoryEpoch = UUID(); historyCache = nil }

    /// The saved session's account identifier: a hash, never the username.
    private static func hash(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    private func expireSession() {
        token = nil
        if let info = savedSignIn, !info.legacy, info.canRenew == false { SessionVault.clear() }
    }

    func restoreSession(context: LAContext?, requiresUnlock: Bool) throws -> Bool {
        guard var saved = try SessionVault.load(context: context) else { clear(); return false }
        if saved.accountID == nil, let username = saved.username {
            saved.accountID = Self.hash(username.lowercased())
            try SessionVault.save(saved, requiresUnlock: requiresUnlock)
        }
        if let info = savedSignIn, info.legacy || (requiresUnlock && !info.requiresUnlock) {
            try SessionVault.save(saved, requiresUnlock: requiresUnlock)
        }
        // An old Vercel cookie must never be sent to the district as a token.
        token = saved.district == true && saved.isValid ? saved.withoutCredentials : nil
        return saved.district == true || saved.canRenew
    }

    func renewSession(context: LAContext) async throws -> Bool {
        let ticket = identity
        guard let saved = try SessionVault.load(context: context), saved.canRenew,
              let username = saved.username, let password = saved.password else { return false }
        do {
            try await signIn(username: username, password: password, protectSession: true)
            return true
        } catch PortalFailure.credentialsRejected {
            if ticket == identity { clear() }
            throw PortalFailure.credentialsRejected
        }
    }

    private func request(path: String, body: [String: Any]? = nil,
                         authorization: String? = nil, web: Bool = false,
                         login: Bool = false) async throws -> (Data, HTTPURLResponse) {
        try Task.checkCancellation()
        let account = identity, epoch = memoryEpoch, activeToken = token?.value
        guard let url = URL(string: path, relativeTo: Self.baseURL)?.absoluteURL,
              url.scheme == "https", url.host == Self.baseURL.host else {
            throw PortalFailure.message("Unsupported district address.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        request.setValue(body == nil ? "text/html" : "application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        if let authorization { request.setValue(authorization, forHTTPHeaderField: "Authorization") }
        if web {
            guard let cookie = token?.webCookie, !cookie.isEmpty else {
                throw PortalFailure.message("This page needs to reconnect to StudentVUE. Your other pages are still available.")
            }
            request.setValue(cookie, forHTTPHeaderField: "Cookie")
            request.setValue(Self.baseURL.absoluteString, forHTTPHeaderField: "Origin")
            request.setValue("0", forHTTPHeaderField: "AGU")
        }
        let (data, raw) = try await session.data(for: request)
        try Task.checkCancellation()
        guard account == identity, epoch == memoryEpoch,
              login || activeToken == token?.value else { throw CancellationError() }
        guard let response = raw as? HTTPURLResponse else { throw PortalFailure.message("The district returned an invalid response.") }
        guard data.count <= 12_000_000 else { throw PortalFailure.message("The district response exceeded the size limit.") }
        if [401, 403, 302, 301, 303, 307, 308].contains(response.statusCode) {
            if web { throw PortalFailure.message("This page needs to reconnect to StudentVUE. Your other pages are still available.") }
            if !login { expireSession() }
            throw login ? PortalFailure.credentialsRejected : PortalFailure.signedOut
        }
        guard response.statusCode == 200 else {
            throw PortalFailure.message("The district returned HTTP \(response.statusCode). Try again.")
        }
        return (data, response)
    }

    private func exchange(_ method: String, parameters: [String: Any] = [:], basic: String? = nil) async throws -> (Data, HTTPURLResponse) {
        if basic == nil, token?.isValid != true { throw PortalFailure.signedOut }
        let encoded = try JSONSerialization.data(withJSONObject: parameters)
        return try await request(path: "api/v1/mobile/PXPWebServices/\(method)", body: [
            "arguments": ["request": String(decoding: encoded, as: UTF8.self)]
        ], authorization: basic.map { "Basic \($0)" } ?? "Bearer \(token?.value ?? "")", login: basic != nil)
    }

    func connected() async throws -> Bool {
        guard token?.isValid == true else { expireSession(); return false }
        // Confirm district validity; no Schoolity session service is involved.
        _ = try await rawResource("profile", term: nil)
        return true
    }

    func signIn(username: String, password: String, protectSession: Bool) async throws {
        let account = identity, epoch = memoryEpoch
        let auth = Data("\(username):\(password)".utf8).base64EncodedString()
        let (data, response) = try await exchange("AttemptLogin", parameters: [
            "userID": NSNull(), "password": NSNull(), "userType": "Student", "DeviceModel": "Schoolity iOS",
            "LoginClientData": "POST:/api/v1/mobile/PXPWebServices/AttemptLogin:\(Int(Date.now.timeIntervalSince1970 * 1000)):\(UUID().uuidString)"
        ], basic: auth)
        let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let value = payload?["access_token"] as? String, !value.isEmpty else { throw PortalFailure.credentialsRejected }
        let seconds = Double(String(describing: payload?["expires_in"] ?? "")) ?? 1800
        let lifetime = seconds.isFinite && seconds >= 1 ? min(seconds.rounded(.down), 30 * 86400) : 1800
        let fields = response.allHeaderFields.reduce(into: [String: String]()) { $0[String(describing: $1.key)] = String(describing: $1.value) }
        let cookies = HTTPCookie.cookies(withResponseHeaderFields: fields, for: Self.baseURL)
            .filter { Self.baseURL.host == $0.domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")) || Self.baseURL.host?.hasSuffix("." + $0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) == true }
            .map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
        let saved = SavedSession(value: value, expires: Date.now.addingTimeInterval(lifetime),
                                 username: protectSession ? username : nil, password: protectSession ? password : nil,
                                 district: true, webCookie: cookies.isEmpty ? nil : cookies,
                                 accountID: Self.hash(username.lowercased()))
        guard account == identity, epoch == memoryEpoch else { throw CancellationError() }
        try SessionVault.save(saved, requiresUnlock: protectSession)
        historyCache = nil
        token = saved.withoutCredentials
    }

    func signOut() async throws {
        // Discard all local district secrets. No Schoolity session to revoke.
        clear()
    }

    private func parse(_ operation: String, _ arguments: [String: Any]) async throws -> Data {
        let account = identity, epoch = memoryEpoch
        let result = try await DistrictParser.parse(operation, arguments: JSONSerialization.data(withJSONObject: arguments))
        try Task.checkCancellation()
        guard account == identity, epoch == memoryEpoch else { throw CancellationError() }
        return result
    }

    private func rawResource(_ resource: String, term: Int?) async throws -> Any {
        var parameters: [String: Any] = ["childIntID": 0, "languageCode": "1"]
        let method: String
        switch resource {
        case "grades":
            method = "Gradebook"; parameters["concurrentSchOrgYearGU"] = ""
            if let term {
                guard (0...100).contains(term) else { throw PortalFailure.message("Invalid reporting period.") }
                parameters["ReportPeriod"] = term; parameters["reportPeriod"] = term
            }
        case "profile", "student": method = "GetStudentInfoData"
        case "attendance": method = "GetStudentAttendanceList"
        case "schedule-terms":
            method = "StudentClassList"
            parameters.merge(["loadAllTerms": true, "conSchOrgYearGU": "", "conSchTermIndex": "-1", "termIndex": "-1"]) { _, new in new }
        case "documents": method = "GetStudentDocuments"
        case "mail":
            method = "GetSynergyMailMessage"
            parameters.merge(["folderGU": "Inbox", "loadMessageBody": "true", "skip": "0", "take": "50"]) { _, new in new }
        default: throw PortalFailure.message("That resource is unavailable.")
        }
        let (response, _) = try await exchange(method, parameters: parameters)
        let payload = try await parse("payload", ["resource": resource, "response": JSONSerialization.jsonObject(with: response)])
        return try JSONSerialization.jsonObject(with: payload, options: .fragmentsAllowed)
    }

    private func historyOverview() async throws -> Any {
        let (data, _) = try await request(path: "PXP2_CourseHistory.aspx?AGU=0", web: true)
        let parsed = try await parse("history", ["html": String(decoding: data, as: UTF8.self)])
        let overview = try JSONSerialization.jsonObject(with: parsed)
        historyCache = (overview, Date())
        return overview
    }

    // Subject details re-validate their identifier against the course-history
    // overview. Reusing a just-loaded copy keeps a preload from downloading the
    // district page once per subject area. A history refresh re-reads and
    // replaces this copy immediately.
    private func cachedHistoryOverview() async throws -> Any {
        if let cache = historyCache, Date.now.timeIntervalSince(cache.fetched) < 120 { return cache.overview }
        return try await historyOverview()
    }

    func read<T: Decodable>(_ resource: String, term: Int? = nil) async throws -> T {
        var payload: Any
        if resource == "history" { payload = try await historyOverview() }
        else { payload = try await rawResource(resource, term: term) }
        if resource == "student" {
            let profile = payload
            do {
                let (data, _) = try await request(path: "PXP2_Student.aspx?AGU=0", web: true)
                let parsed = try await parse("student", ["profile": profile, "html": String(decoding: data, as: UTF8.self)])
                payload = try JSONSerialization.jsonObject(with: parsed)
            } catch {
                if PortalFailure.isCancellation(error) { throw error }
                payload = ["studentInfo": profile, "studentInfoNotice": "Additional StudentVUE information could not be loaded. Refresh to try again."]
            }
        }
        let normalized = try await parse("normalize", ["resource": resource, "payload": payload])
        if resource == "mail" {
            var messages = try JSONDecoder().decode([SchoolEvent].self, from: normalized)
            let found = Self.messageLinks(in: payload)
            if !found.isEmpty {
                for index in messages.indices {
                    let id = messages[index].id?.lowercased() ?? ""
                    let title = messages[index].title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if let match = found.first(where: { !id.isEmpty && $0.id == id }) {
                        messages[index].links = match.links
                    } else if let match = found.first(where: { !title.isEmpty && $0.title == title }) {
                        messages[index].links = match.links
                    } else if found.count == messages.count {
                        // The listing and the decoded messages share the
                        // district's order, so a message whose id the parser
                        // rewrote still finds the links that belong to it.
                        messages[index].links = found[index].links
                    }
                }
            }
            guard let value = messages as? T else {
                throw PortalFailure.message("Schoolity couldn’t read the district’s messages.")
            }
            return value
        }
        if resource == "grades" {
            var book = try JSONDecoder().decode(Gradebook.self, from: normalized)
            let hidden = Self.hiddenAssignments(in: payload)
            if hidden.count == book.courses.count {
                for index in book.courses.indices {
                    let positions = Set(hidden[index])
                    guard !positions.isEmpty else { continue }
                    for task in book.courses[index].assignments.indices
                    where positions.contains(task) {
                        book.courses[index].assignments[task].hidden = true
                    }
                }
            }
            let totals = Self.categoryTotals(in: payload)
            if !totals.isEmpty {
                for courseIndex in book.courses.indices {
                    for categoryIndex in book.courses[courseIndex].categories.indices {
                        let category = book.courses[courseIndex].categories[categoryIndex]
                        guard let total = totals[category.name.lowercased()] else { continue }
                        // The district's summary counts hidden work the list
                        // omits. When it counts less than the list, the
                        // summary is behind the list's scores, so the listed
                        // work stands and the figures add up on their own.
                        let listed = Self.listedPoints(in: book.courses[courseIndex], category: category.name)
                        guard total.points >= listed.points - 0.005,
                              total.possible >= listed.possible - 0.005 else { continue }
                        book.courses[courseIndex].categories[categoryIndex].points = total.points
                        book.courses[courseIndex].categories[categoryIndex].possible = total.possible
                    }
                    Self.appendHiddenAssignments(to: &book.courses[courseIndex])
                }
            }
            guard let value = book as? T else {
                throw PortalFailure.message("Schoolity couldn’t read the district’s gradebook.")
            }
            return value
        }
        return try JSONDecoder().decode(T.self, from: normalized)
    }

    /// The listed assignments' points in a category, counted the way the
    /// district's gradebook counts them: excluded work does not count.
    nonisolated static func listedPoints(in course: Course, category: String) -> (points: Double, possible: Double) {
        var points = 0.0
        var possible = 0.0
        for task in course.assignments
        where task.category == category && task.excluded != true
            && task.possible.isFinite && task.possible >= 0 {
            let earned = task.earned?.isFinite == true ? (task.earned ?? 0) : 0
            points += earned
            possible += task.possible
        }
        return (points, possible)
    }

    /// Points the district's summary counts but its assignment list omits become
    /// one "Hidden Assignment X / 0" row per category, so the category totals
    /// add up and the hidden work is visible instead of silently missing.
    nonisolated static func appendHiddenAssignments(to course: inout Course) {
        var sums: [String: (earned: Double, possible: Double)] = [:]
        for task in course.assignments
        where task.excluded != true && task.possible.isFinite && task.possible >= 0 {
            let current = sums[task.category] ?? (0, 0)
            let earned = task.earned?.isFinite == true ? (task.earned ?? 0) : 0
            sums[task.category] = (current.earned + earned, current.possible + task.possible)
        }
        var hidden: [Assignment] = []
        for category in course.categories {
            guard let points = category.points, let possible = category.possible else { continue }
            let current = sums[category.name] ?? (0, 0)
            let earnedGap = points - current.earned
            let possibleGap = possible - current.possible
            guard earnedGap > 0.0001 || possibleGap > 0.0001 else { continue }
            hidden.append(Assignment(
                id: "hidden-\(course.id)-\(category.name)",
                title: "Hidden Assignment",
                category: category.name,
                earned: max(0, earnedGap),
                possible: max(0, possibleGap),
                due: "",
                hidden: true
            ))
        }
        // The district hides this work, so it heads the list in the district's
        // category order, where the student notices it before the published
        // assignments.
        course.assignments.insert(contentsOf: hidden, at: 0)
    }

    /// The district's own totals for each category, from its gradebook
    /// calculation summary. A hidden assignment is not in the mobile
    /// assignment list, so these totals are the only way its points match.
    nonisolated static func categoryTotals(in payload: Any) -> [String: (points: Double, possible: Double)] {
        let object = payload as? [String: Any] ?? [:]
        let gradebook = object["traditionalGradebook"] as? [String: Any] ?? object
        var totals: [String: (points: Double, possible: Double)] = [:]
        for course in rows(in: gradebook["courses"]) {
            guard let mark = rows(in: course["marks"]).first else { continue }
            for summary in rows(in: mark["gradeCalculationSummary"]) {
                let name = (summary["type"] as? String ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty, name.uppercased() != "TOTAL" else { continue }
                guard let points = total(in: summary, keys: ["points", "pointsEarned", "earned", "score"]),
                      let possible = total(in: summary, keys: ["pointsPossible", "possiblePoints", "possible"])
                else { continue }
                totals[name.lowercased()] = (points, possible)
            }
        }
        return totals
    }

    /// A district total: a number or a string with a period before its decimals.
    nonisolated static func total(in row: [String: Any], keys: [String]) -> Double? {
        for key in keys {
            switch row[key] {
            case let number as NSNumber:
                return number.doubleValue
            case let text as String:
                let cleaned = text.replacingOccurrences(of: ",", with: ".")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if let value = Double(cleaned) { return value }
            default:
                continue
            }
        }
        return nil
    }

    /// The hidden assignments of each course, in the district's course and
    /// assignment order. The parser keeps a course's scores but not the
    /// district's visibility markers, so read them from its payload.
    nonisolated static func hiddenAssignments(in payload: Any) -> [[Int]] {
        let object = payload as? [String: Any] ?? [:]
        let gradebook = object["traditionalGradebook"] as? [String: Any] ?? object
        return rows(in: gradebook["courses"]).map { course in
            let marks = rows(in: course["marks"])
            let assignments = marks.first.map { rows(in: $0["assignments"]) } ?? []
            return assignments.enumerated().compactMap { index, assignment in
                isHidden(assignment) ? index : nil
            }
        }
    }

    /// A district assignment is hidden when a visibility field says so or its
    /// note marks it hidden.
    nonisolated static func isHidden(_ assignment: [String: Any]) -> Bool {
        if let notes = assignment["notes"] as? String,
           notes.range(of: "hidden", options: .caseInsensitive) != nil { return true }
        for key in ["hidden", "isHidden", "hideScore", "hideFromStudent", "hiddenFromStudent"] {
            switch assignment[key] {
            case let flag as Bool where flag: return true
            case let text as String where text.lowercased() == "true": return true
            case let number as NSNumber where number.boolValue: return true
            default: continue
            }
        }
        return false
    }

    /// One row or an array of rows, whichever the district sends.
    nonisolated static func rows(in value: Any?) -> [[String: Any]] {
        switch value {
        case let rows as [[String: Any]]: return rows
        case let row as [String: Any]: return [row]
        default: return []
        }
    }

    /// The links of each district message, kept with the message's id and
    /// subject so the decoded message can claim its own.
    nonisolated static func messageLinks(in payload: Any) -> [(id: String, title: String, links: [MessageLink])] {
        return listingRows(in: payload).compactMap { listing in
            var found: [MessageLink] = []
            for value in listing.values {
                guard let text = value as? String else { continue }
                found += links(inText: text)
            }
            var seen = Set<String>()
            let distinct = found.filter { seen.insert($0.href).inserted }
            guard !distinct.isEmpty else { return nil }
            let id = (listing["smMessageGU"] as? String ?? listing["smMsgPersonGU"] as? String ?? "").lowercased()
            let title = plainText(listing["subject"] as? String ?? "").lowercased()
            return (id: id, title: title, links: distinct)
        }
    }

    /// The message rows, wherever the district nests them.
    nonisolated static func listingRows(in payload: Any) -> [[String: Any]] {
        if let object = payload as? [String: Any] {
            if let rows = object["inboxItemListings"] as? [[String: Any]] { return rows }
            if let row = object["inboxItemListings"] as? [String: Any] { return [row] }
            for value in object.values {
                let found = listingRows(in: value)
                if !found.isEmpty { return found }
            }
        } else if let array = payload as? [Any] {
            for value in array {
                let found = listingRows(in: value)
                if !found.isEmpty { return found }
            }
        }
        return []
    }

    /// The links of one message, read from the district's own message body.
    /// The listing's text keeps a message's words but can arrive without the
    /// addresses, so the screen asks for the body when it has none.
    func messageLinks(id: String) async throws -> [MessageLink] {
        guard !id.isEmpty else { return [] }
        let (data, _) = try await exchange("GetSynergyMailIGetMessageBody", parameters: [
            "smMessageGU": id, "messageGU": id, "smMsgPersonGU": id,
            "childIntID": 0, "languageCode": "1"
        ])
        guard let object = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) else { return [] }
        return Self.links(inJSON: object)
    }

    /// Links found anywhere in a district body envelope, in reading order.
    nonisolated static func links(inJSON value: Any) -> [MessageLink] {
        var found: [MessageLink] = []
        if let text = value as? String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if (trimmed.hasPrefix("{") || trimmed.hasPrefix("[")),
               let nested = try? JSONSerialization.jsonObject(with: Data(trimmed.utf8)) {
                return links(inJSON: nested)
            }
            found = links(inText: text)
        } else if let array = value as? [Any] {
            for child in array { found += links(inJSON: child) }
        } else if let object = value as? [String: Any] {
            for child in object.values { found += links(inJSON: child) }
        }
        var seen = Set<String>()
        return found.filter { seen.insert($0.href).inserted }
    }

    /// A district string as markup, whether the district sends it as markup or
    /// escaped inside another string.
    nonisolated static func links(inText text: String) -> [MessageLink] {
        let decoded = decodeEntities(text)
        var found: [MessageLink] = []
        if text.range(of: "<a", options: .caseInsensitive) != nil { found += links(inHTML: text) }
        if decoded != text, decoded.range(of: "<a", options: .caseInsensitive) != nil {
            found += links(inHTML: decoded)
        }
        var seen = Set<String>()
        return found.filter { seen.insert($0.href).inserted }
    }

    /// The anchors of a district message, in the order the message writes them,
    /// with any web address the markup carries but does not anchor.
    nonisolated static func links(inHTML html: String) -> [MessageLink] {
        guard let anchor = try? NSRegularExpression(
            pattern: "<a\\b[^>]*?href\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s>\"']+))[^>]*>(.*?)</a\\s*>",
            options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
        let source = decodeEntities(html) as NSString
        var links: [MessageLink] = []
        var seen = Set<String>()
        for match in anchor.matches(in: source as String, range: NSRange(location: 0, length: source.length)) {
            guard match.numberOfRanges > 4 else { continue }
            let href = plainText((1...3).lazy
                .map { match.range(at: $0) }
                .first { $0.location != NSNotFound }
                .map { source.substring(with: $0) } ?? "")
            guard !href.isEmpty, seen.insert(href).inserted else { continue }
            let label = plainText(source.substring(with: match.range(at: 4)))
            links.append(MessageLink(title: label.isEmpty ? href : label, href: href))
        }
        if links.isEmpty, let urls = try? NSRegularExpression(pattern: "https?://[^\\s\"'<>]+", options: [.caseInsensitive]) {
            let text = source as String
            for match in urls.matches(in: text, range: NSRange(location: 0, length: source.length)) {
                let href = source.substring(with: match.range)
                    .trimmingCharacters(in: CharacterSet(charactersIn: ".,;:)"))
                guard !href.isEmpty, seen.insert(href).inserted else { continue }
                links.append(MessageLink(title: "", href: href))
            }
        }
        return links
    }

    /// The entities a district fragment uses, decoded once.
    nonisolated static func decodeEntities(_ value: String) -> String {
        let entities = [("&nbsp;", " "), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"),
                        ("&lt;", "<"), ("&gt;", ">"), ("&#x27;", "'"), ("&amp;", "&")]
        var text = value
        for (entity, replacement) in entities {
            text = text.replacingOccurrences(of: entity, with: replacement, options: .caseInsensitive)
        }
        return text
    }

    /// The words of a district fragment: tags removed, the entities the
    /// district writes decoded, and runs of space collapsed.
    nonisolated static func plainText(_ value: String) -> String {
        var text = decodeEntities(value)
        if let tags = try? NSRegularExpression(pattern: "<[^>]*>", options: [.dotMatchesLineSeparators]) {
            text = tags.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length),
                                                 withTemplate: "")
        }
        return text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    func readHistorySubject(_ id: String) async throws -> SubjectDetails {
        let overview = try await cachedHistoryOverview()
        let normalized = try await parse("normalize", ["resource": "history", "payload": overview])
        let history = try JSONDecoder().decode(CourseHistoryPage.self, from: normalized)
        guard history.requirements.contains(where: { $0.id == id && !id.isEmpty }) else {
            throw PortalFailure.message("This subject is unavailable for your account. Refresh course history.")
        }
        let (data, _) = try await request(path: "service/PXP2Communication.asmx/GetCourseHistoryDetails", body: ["agu": "0", "itemGU": id], web: true)
        let parsed = try await parse("subject", ["text": String(decoding: data, as: UTF8.self)])
        return try JSONDecoder().decode(SubjectDetails.self, from: parsed)
    }

    func download(id: String, filename: String, messageID: String? = nil) async throws -> URL {
        let epoch = memoryEpoch
        let listing: [SchoolEvent] = try await read(messageID == nil ? "documents" : "mail")
        let own: Bool
        var parameters: [String: Any] = ["childIntID": 0, "languageCode": "1"]
        let method: String
        if let messageID {
            own = listing.contains { $0.id?.lowercased() == messageID.lowercased() && $0.attachments?.contains(where: { $0.id.lowercased() == id.lowercased() }) == true }
            method = "GetSynergyMailGetAttachment"
            parameters.merge(["smMessageGU": messageID, "smAttachmentGU": id, "attachmentGU": id]) { _, new in new }
        } else {
            own = listing.contains { $0.id?.lowercased() == id.lowercased() }
            method = "GetStudentDocumentContent"; parameters["documentGU"] = id
        }
        guard !id.isEmpty, own else { throw PortalFailure.message("This file is no longer available for your account. Refresh the list.") }
        let (response, _) = try await exchange(method, parameters: parameters)
        let parsed = try await parse("download", ["response": JSONSerialization.jsonObject(with: response), "mail": messageID != nil])
        let base64 = try JSONDecoder().decode(String.self, from: parsed)
        guard epoch == memoryEpoch else { throw CancellationError() }
        guard let bytes = Data(base64Encoded: base64), !bytes.isEmpty else { throw PortalFailure.message("The district returned an empty file.") }
        let folder = Self.downloadDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(Self.safeFilename(filename))
        try bytes.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    static var downloadDirectory: URL { FileManager.default.temporaryDirectory.appendingPathComponent("SchoolityDownloads", isDirectory: true) }
    static func clearDownloads() { try? FileManager.default.removeItem(at: downloadDirectory) }
    nonisolated static func safeFilename(_ name: String) -> String {
        let forbidden = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/\\:"))
        let result = name.components(separatedBy: forbidden).joined(separator: "_").trimmingCharacters(in: .whitespacesAndNewlines)
        if result.isEmpty || result == "." || result == ".." { return "Document" }
        let clipped = String(result.suffix(180))
        return clipped.hasPrefix(".") ? "Document\(clipped)" : clipped
    }
}

typealias PortalClient = DistrictPortal

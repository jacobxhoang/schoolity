import XCTest
import Vision

final class SchoolityUITests: XCTestCase {
    @discardableResult
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, towardTop: Bool = false,
                        aboveTabBar: Bool = false, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        // Most pages are lists (collection views); Course History scrolls in a
        // plain scroll view so a category never moves the content above it.
        let list = app.collectionViews.firstMatch.exists ? app.collectionViews.firstMatch : app.scrollViews.firstMatch
        let tabBar = app.tabBars.firstMatch
        func isVisible() -> Bool {
            guard element.exists, element.isHittable else { return false }
            // iOS 26 can report a list row as hittable behind the floating tab bar.
            return !aboveTabBar || !tabBar.exists || element.frame.midY < tabBar.frame.minY
        }

        // Short drags keep a small row from being skipped by a full-screen fling.
        for _ in 0..<16 {
            if isVisible() { return true }
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardTop ? 0.4 : 0.65))
            let end = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: towardTop ? 0.65 : 0.4))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        let visible = aboveTabBar ? isVisible() : element.waitForExistence(timeout: 5)
        XCTAssertTrue(visible, "Could not reveal \(element)", file: file, line: line)
        return visible
    }

    private func studentName(in app: XCUIApplication) -> XCUIElement {
        // LabeledContent groups its label/value at standard sizes; accessibility
        // text sizes use the stacked value text. Both must contain the real value.
        app.staticTexts.matching(NSPredicate(format: "label == %@ OR label == %@", "Name, Sample Student", "Sample Student")).firstMatch
    }

    private func capture(_ name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    private func backToRecords(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons["Records"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.staticTexts["Student Info"].waitForExistence(timeout: 5))
    }

    func testLoginHasNoAnonymousEntry() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-login"]
        app.launch()
        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["login.submit"].isEnabled)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        capture("login")
    }

    func testLoginFieldsRemainUsableWithKeyboard() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-login"]
        app.launch()
        let username = app.textFields["login.username"]
        XCTAssertTrue(username.waitForExistence(timeout: 10))
        username.tap()
        username.typeText("sample")
        let password = app.secureTextFields["login.password"]
        password.tap()
        password.typeText("synthetic-only")
        XCTAssertTrue(app.buttons["login.submit"].isEnabled)
        capture("login-keyboard")
    }

    func testGradebookWhatIfAndCollapsedInbox() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Grades"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Grades"].tap()
        let course = app.descendants(matching: .any)["course-sample-math"]
        XCTAssertTrue(course.waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.buttons["Home"].exists)
        XCTAssertEqual(app.tabBars.buttons.count, 5)
        capture("gradebook")
        course.tap()
        reveal(app.staticTexts["Grade history"], in: app)
        capture("course")
        let addScore = app.buttons["Add hypothetical score"]
        let assignmentTitle = app.textFields["Assignment title"]
        guard reveal(addScore, in: app, aboveTabBar: true) else { return }
        capture("hypothetical-action")
        addScore.tap()
        guard assignmentTitle.waitForExistence(timeout: 5) else {
            XCTFail("The hypothetical score editor did not open")
            return
        }
        assignmentTitle.tap()
        assignmentTitle.typeText("Future quiz")
        app.textFields["Points earned"].tap()
        app.textFields["Points earned"].typeText("9")
        app.buttons["Save"].tap()
        XCTAssertTrue(assignmentTitle.waitForNonExistence(timeout: 5))
        guard reveal(addScore, in: app, aboveTabBar: true) else { return }
        addScore.tap()
        guard assignmentTitle.waitForExistence(timeout: 5) else {
            XCTFail("The hypothetical score editor did not reopen after saving")
            return
        }
        app.buttons["Cancel"].tap()
        XCTAssertTrue(assignmentTitle.waitForNonExistence(timeout: 5))
        // Verify cancelling the second editor preserved the first saved estimate.
        reveal(app.staticTexts["Hypothetical estimate"], in: app, towardTop: true)
        app.tabBars.buttons["Inbox"].tap()
        XCTAssertTrue(app.staticTexts["Next week’s review"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Sample Teacher"].exists)
        XCTAssertFalse(app.staticTexts["Bring your practice problems on Monday. We’ll review chapters 4 & 5 together."].exists)
        capture("inbox-collapsed")
        app.staticTexts["Next week’s review"].tap()
        XCTAssertTrue(app.staticTexts["Bring your practice problems on Monday. We’ll review chapters 4 & 5 together."].waitForExistence(timeout: 5))
        capture("inbox-expanded")
    }

    func testCourseBreakdownAndExpandableAssignments() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        let course = app.descendants(matching: .any)["course-sample-math"]
        XCTAssertTrue(course.waitForExistence(timeout: 10))
        course.tap()
        let picker = app.segmentedControls.firstMatch
        reveal(picker, in: app)
        picker.buttons["Breakdown"].tap()
        reveal(app.staticTexts["Category breakdown"], in: app)
        XCTAssertFalse(app.buttons["Add hypothetical score"].exists)
        capture("course-breakdown")
        reveal(picker, in: app, towardTop: true)
        picker.buttons["Assignments"].tap()
        let assignment = app.buttons.containing(.staticText, identifier: "Functions").firstMatch
        reveal(assignment, in: app)
        assignment.tap()
        let edit = app.buttons["Edit hypothetical score"].firstMatch
        reveal(edit, in: app)
        edit.tap()
        XCTAssertTrue(app.textFields["Assignment title"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
    }

    func testReturningFromHomeKeepsTheOpenCourse() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        let course = app.descendants(matching: .any)["course-sample-math"]
        XCTAssertTrue(course.waitForExistence(timeout: 10))
        course.tap()
        XCTAssertTrue(app.navigationBars["Algebra II"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.navigationBars["Algebra II"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.tabBars.buttons["Grades"].isSelected)
        XCTAssertFalse(app.buttons["login.unlock"].exists)
        XCTAssertFalse(app.textFields["login.username"].exists)
    }

    func testCustomizationSettingsAndSavingGradeColors() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Account"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.tabBars.buttons.element(boundBy: 4).label, "Account")
        app.tabBars.buttons["Account"].tap()
        XCTAssertTrue(app.navigationBars["Account"].waitForExistence(timeout: 5))
        app.staticTexts["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Grade Colors"].exists)
        XCTAssertTrue(app.staticTexts["Class Names and Icons"].exists)
        XCTAssertTrue(app.staticTexts["Accent Color"].exists)
        capture("customization-settings")
        reveal(app.staticTexts["Grade Colors"], in: app, towardTop: true)
        app.staticTexts["Grade Colors"].tap()
        let enabled = app.switches["Use custom grade colors"]
        XCTAssertTrue(enabled.waitForExistence(timeout: 5))
        XCTAssertEqual(enabled.value as? String, "0")
        // SwiftUI can expose both the labeled List row and its native switch.
        // Tap the control at its accessibility hit point once navigation settles.
        let innerSwitch = enabled.switches.firstMatch
        let control = innerSwitch.exists ? innerSwitch : enabled
        let hittable = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [hittable], timeout: 5), .completed)
        control.tap()
        let turnedOn = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "1"), object: enabled)
        XCTAssertEqual(XCTWaiter.wait(for: [turnedOn], timeout: 5), .completed)
        XCTAssertTrue(app.buttons["Save"].isEnabled)
        app.buttons["Save"].tap()
        XCTAssertEqual(enabled.value as? String, "1")
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        capture("grade-colors")
    }

    func testCourseHistoryCategoryUsesCreditColumns() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Records"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Records"].tap()
        app.staticTexts["Course History"].tap()
        let category = app.staticTexts["history-subject-title-math"]
        reveal(category, in: app)
        category.tap()
        let table = app.otherElements["history-subject-table"].firstMatch
        reveal(app.staticTexts["Term"], in: app)
        XCTAssertTrue(table.exists)
        XCTAssertTrue(app.staticTexts["Term"].exists)
        XCTAssertTrue(app.staticTexts["Course Title (ID)"].exists)
        capture("history-category-columns")
        XCTAssertTrue(app.staticTexts["Credit Completed"].exists)
        capture("history-category-credit-columns")
    }

    func testAccessibilityGradebookAndCourse() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Grades"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Grades"].tap()
        let course = app.descendants(matching: .any)["course-sample-math"]
        capture("accessible-gradebook")
        for _ in 0..<4 where !course.exists {
            app.swipeUp()
        }
        XCTAssertTrue(course.waitForExistence(timeout: 5))
        capture("accessible-gradebook-row")
        if !course.isHittable { app.swipeUp() }
        course.tap()
        XCTAssertTrue(app.staticTexts["School grade"].waitForExistence(timeout: 5))
        capture("accessible-course")
    }

    func testScheduleDocumentsAndAccount() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Schedule"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Schedule"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["schedule-period-sample-math"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["M,T,W,Th,F"].exists)
        capture("schedule")
        XCTAssertFalse(app.tabBars.buttons["Documents"].exists)
        app.tabBars.buttons["Records"].tap()
        let documents = app.staticTexts["Documents"]
        reveal(documents, in: app)
        documents.tap()
        XCTAssertTrue(app.buttons.containing(.staticText, identifier: "Sample report").firstMatch.waitForExistence(timeout: 5))
        capture("documents")
        XCTAssertFalse(app.navigationBars.buttons["Account"].exists)
        app.tabBars.buttons["Account"].tap()
        XCTAssertTrue(app.navigationBars["Account"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Sample Student"].waitForExistence(timeout: 5))
        if !app.staticTexts["studentID.number"].isHittable { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["studentID.number"].isHittable)
        capture("account")
        if !app.buttons["Sign out"].isHittable { app.swipeUp() }
        XCTAssertTrue(app.buttons["Sign out"].isHittable)
    }

    func testRecordsExposeStudentInformation() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Records"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Records"].tap()
        XCTAssertTrue(app.staticTexts["Student Info"].waitForExistence(timeout: 5))
        app.staticTexts["Student Info"].tap()
        XCTAssertTrue(studentName(in: app).waitForExistence(timeout: 5))
        capture("student-info")
    }

    func testScheduleAndRecordsScreenshots() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()

        XCTAssertTrue(app.tabBars.buttons["Schedule"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Schedule"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["schedule-period-sample-math"].waitForExistence(timeout: 5))
        capture("parity-schedule")

        app.tabBars.buttons["Records"].tap()
        XCTAssertTrue(app.staticTexts["Student Info"].waitForExistence(timeout: 5))
        capture("parity-records")

        app.staticTexts["Student Info"].tap()
        XCTAssertTrue(studentName(in: app).waitForExistence(timeout: 5))
        capture("parity-student-info")
        backToRecords(app)

        app.staticTexts["Attendance"].tap()
        XCTAssertTrue(app.staticTexts["Excused periods"].waitForExistence(timeout: 5))
        capture("parity-attendance")
        backToRecords(app)

        app.staticTexts["Course History"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["graduation-legend"].waitForExistence(timeout: 5))
        capture("parity-course-history")

        let courseRecords = app.descendants(matching: .any)["history-course-records"]
        for _ in 0..<6 where !courseRecords.isHittable { app.swipeUp() }
        XCTAssertTrue(courseRecords.waitForExistence(timeout: 5))
        XCTAssertTrue(courseRecords.isHittable)
        courseRecords.tap()
        let courseRow = app.staticTexts["Algebra I"]
        for _ in 0..<6 where !courseRow.isHittable { app.swipeUp() }
        XCTAssertTrue(courseRow.waitForExistence(timeout: 5))
        capture("parity-course-records")
    }

    func testSavedSignInCanUnlock() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-locked", "--ui-unlock-success"]
        app.launch()
        XCTAssertTrue(app.buttons["login.unlock"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertEqual(app.buttons["login.unlock"].label, "Sign in")
        capture("saved-sign-in")
        app.buttons["login.unlock"].tap()
        XCTAssertTrue(app.tabBars.buttons["Grades"].waitForExistence(timeout: 5))
    }

    func testSavedSignInOpensGradesAutomatically() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-locked", "--ui-unlock-success", "--ui-auto-unlock"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Algebra II"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["login.unlock"].exists)
        XCTAssertEqual(app.tabBars.buttons.count, 5)
        capture("automatic-sign-in")
    }

    func testCancelledUnlockKeepsRetryAndPasswordAvailable() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-locked"]
        app.launch()
        XCTAssertTrue(app.buttons["login.unlock"].waitForExistence(timeout: 10))
        app.buttons["login.unlock"].tap()
        XCTAssertTrue(app.staticTexts["Unlock cancelled. You can try again."].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["login.unlock"].isEnabled)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        capture("saved-sign-in-cancelled")
        app.buttons["login.usePassword"].tap()
        XCTAssertTrue(app.textFields["login.username"].waitForExistence(timeout: 5))
    }

    func testStudentIDShowsBarcodeAndDistrictNumber() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Account"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Account"].tap()
        XCTAssertTrue(app.staticTexts["Sample Student"].waitForExistence(timeout: 5))

        let number = app.staticTexts["studentID.number"]
        XCTAssertTrue(number.waitForExistence(timeout: 5))
        XCTAssertEqual(number.label, "Student ID, 00012345")

        // The card must sit clear of the navigation bar and the floating tab
        // bar; a row scrolled under either clips the barcode in the screenshot.
        let card = app.descendants(matching: .any).matching(identifier: "studentID.card").firstMatch
        let list = app.collectionViews.firstMatch
        let navBar = app.navigationBars.firstMatch
        let tabBar = app.tabBars.firstMatch
        func fits() -> Bool {
            guard card.exists else { return false }
            let frame = card.frame
            return !frame.isEmpty && frame.minY >= navBar.frame.maxY - 1 && frame.maxY <= tabBar.frame.minY + 1
        }
        // Short drags keep a fling from carrying the barcode past the top.
        for _ in 0..<12 where !fits() {
            let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            start.press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        XCTAssertTrue(fits(), "The student ID card is not fully on screen")

        let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        let request = VNDetectBarcodesRequest()
        request.revision = VNDetectBarcodesRequestRevision1
        request.usesCPUOnly = true
        request.symbologies = [.code128]
        try VNImageRequestHandler(cgImage: image).perform([request])
        XCTAssertTrue(request.results?.contains(where: { $0.payloadStringValue == "00012345" }) == true)
        capture("student-id")
    }

    func testMissingStudentIDDoesNotCreateAFakeCard() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-no-student-id"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Account"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Account"].tap()
        XCTAssertTrue(app.staticTexts["Student ID unavailable"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["studentID.number"].exists)
        capture("student-id-unavailable")
    }
}

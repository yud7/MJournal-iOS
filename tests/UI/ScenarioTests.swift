import XCTest

final class ScenarioTests: XCTestCase {
    let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["-ui-testing", "-reset-fixture", "-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU"]
        app.launch()
    }

    private func tap(_ key: String, file: StaticString = #filePath, line: UInt = #line) {
        let control = app.buttons[key].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 6), "Кнопка \(key) не найдена", file: file, line: line)
        control.tap()
    }

    private func snap(_ name: String) {
        let proof = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        proof.name = name
        proof.lifetime = .keepAlways
        add(proof)
    }

    private func value(_ key: String, contains text: String, file: StaticString = #filePath, line: UInt = #line) {
        let control = app.buttons[key].firstMatch
        let expected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", text), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [expected], timeout: 5), .completed, file: file, line: line)
    }

    private func enterJournal() {
        tap("enter")
        tap("squad-101")
    }

    func testMainPathAndError() {
        XCTAssertTrue(app.buttons["enter"].waitForExistence(timeout: 8))
        snap("01-entry")
        tap("enter")
        XCTAssertTrue(app.buttons["squad-101"].waitForExistence(timeout: 5))
        snap("02-squads")
        tap("squad-101")
        value("grade-1", contains: "3,50")
        snap("03-journal")
        tap("grade-1")
        tap("mark-5")
        snap("04-edit")
        tap("saveGrade")
        value("grade-1", contains: "4,00")
        snap("05-saved")
        app.terminate()
        app.launchArguments.removeAll { $0 == "-reset-fixture" }
        app.launch()
        enterJournal()
        value("grade-1", contains: "оценка 5")
        value("grade-1", contains: "4,00")
        snap("06-reopened")
        tap("grade-3")
        XCTAssertTrue(app.alerts["Оценка недоступна"].waitForExistence(timeout: 4))
        snap("07-blocked")
        tap("Понятно")
        value("grade-3", contains: "оценка нет")
        tap("Состав")
        let search = app.textFields["search"]
        XCTAssertTrue(search.waitForExistence(timeout: 4))
        search.tap()
        search.typeText("01")
        XCTAssertFalse(app.buttons["student-2"].exists)
        tap("student-1")
        XCTAssertTrue(app.staticTexts["mean-Информатика"].waitForExistence(timeout: 4))
        XCTAssertEqual(app.staticTexts["mean-Информатика"].label, "4,00")
        snap("08-student")
    }

    func testAttendanceAndReport() {
        enterJournal()
        tap("grade-1")
        tap("mark-5")
        tap("saveGrade")
        value("grade-1", contains: "4,00")
        tap("Посещаемость")
        value("status-1", contains: "Прибыл")
        snap("09-attendance")
        tap("status-1")
        tap("pick-ill")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 4))
        snap("10-confirm")
        app.alerts.buttons["Отмена"].tap()
        tap("cancelStatus")
        value("status-1", contains: "Прибыл")
        tap("status-1")
        tap("pick-ill")
        tap("Подтвердить")
        value("status-1", contains: "Болезнь")
        tap("Журнал")
        value("grade-1", contains: "3,50")
        tap("Статистика")
        XCTAssertTrue(app.staticTexts["daysCount"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["daysCount"].label.hasSuffix("3"))
        snap("11-statistics")
        tap("lastDay")
        XCTAssertTrue(app.staticTexts["daysCount"].label.hasSuffix("1"))
        snap("12-period")
        tap("allDays")
        XCTAssertTrue(app.staticTexts["daysCount"].label.hasSuffix("3"))
    }

    func testCorrectionAndReset() {
        enterJournal()
        tap("grade-1")
        tap("mark-5")
        tap("saveGrade")
        value("grade-1", contains: "4,00")
        tap("grade-1")
        tap("mark-2")
        tap("saveGrade")
        value("grade-1", contains: "3,00")
        tap("grade-1")
        tap("clearGrade")
        value("grade-1", contains: "3,50")
        tap("day-0")
        value("grade-1", contains: "оценка 4")
        tap("grade-1")
        tap("mark-1")
        tap("cancelEdit")
        value("grade-1", contains: "оценка 4")
        tap("subject")
        tap("Математика")
        value("grade-1", contains: "оценка 4")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tap("squad-102")
        value("grade-1", contains: "оценка 3")
        tap("grade-1")
        tap("mark-5")
        tap("saveGrade")
        value("grade-1", contains: "оценка 5")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tap("settings")
        tap("logout")
        tap("enter")
        tap("squad-102")
        value("grade-1", contains: "оценка 5")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tap("settings")
        tap("reset")
        tap("Сбросить")
        tap("done")
        tap("squad-102")
        value("grade-1", contains: "оценка 3")
    }
}

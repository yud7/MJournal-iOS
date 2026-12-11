import Foundation
import XCTest
@testable import MJournalCore

final class JournalTests: XCTestCase {
    var book = Journal.demo()
    private var first: Student { book.squads[0].students[0] }

    private func grade(_ value: Int?, student: Int = 1, subject: Subject = .informatics) throws {
        try book.setGrade(value, squad: 101, student: student, subject: subject, day: .third)
    }

    func testDemoMatchesRubric() throws {
        try book.validate()
        XCTAssertEqual(book.squads.map { $0.students.count }, [8, 6])
        XCTAssertEqual(first.marks(.informatics), [4, 3])
        XCTAssertEqual(first.average(.informatics), 3.5)
    }

    func testGradeReplacementAndRemoval() throws {
        let math = first.marks(.mathematics)
        try grade(5)
        XCTAssertEqual(first.average(.informatics), 4)
        try grade(2)
        XCTAssertEqual(first.marks(.informatics), [4, 3, 2])
        XCTAssertEqual(first.average(.informatics), 3)
        try grade(nil)
        XCTAssertEqual(first.average(.informatics), 3.5)
        XCTAssertEqual(first.marks(.mathematics), math)
    }

    func testNoGradesHasNoAverage() {
        XCTAssertNil(book.squads[0].students[7].average(.informatics))
    }

    func testLimitsAndInvalidGrade() throws {
        try grade(1)
        try grade(5)
        let before = book
        for invalid in [-1, 0, 6, 55] {
            XCTAssertThrowsError(try grade(invalid)) { XCTAssertEqual($0 as? JournalError, .invalidGrade) }
            XCTAssertEqual(book, before)
        }
    }

    func testAbsentCannotReceiveGrade() {
        let before = book
        XCTAssertThrowsError(try grade(5, student: 3)) {
            XCTAssertEqual($0 as? JournalError, .blocked(.absent))
        }
        XCTAssertEqual(book, before)
    }

    func testLateIsGradable() throws {
        try grade(4, student: 5)
        XCTAssertEqual(book.squads[0].students[4].grade(.informatics, .third), 4)
    }

    func testEveryRestrictedStatus() throws {
        for status in [Status.duty, .ill, .absent, .unmarked] {
            try book.setAttendance(status, squad: 101, student: 1, day: .third, confirmRemoval: true)
            XCTAssertThrowsError(try grade(3)) { XCTAssertEqual($0 as? JournalError, .blocked(status)) }
        }
    }

    func testDutyCountsAsPresentButBlocksGrades() {
        XCTAssertTrue(Status.duty.countsAsPresent)
        XCTAssertFalse(Status.duty.allowsGrade)
        XCTAssertEqual(book.squads[0].summary(.informatics, days: [.second]).present, 8)
    }

    func testConfirmationProtectsAllSubjects() throws {
        try grade(5)
        let before = book
        XCTAssertThrowsError(try book.setAttendance(.ill, squad: 101, student: 1, day: .third)) {
            XCTAssertEqual($0 as? JournalError, .needsConfirmation(2))
        }
        XCTAssertEqual(book, before)
        try book.setAttendance(.ill, squad: 101, student: 1, day: .third, confirmRemoval: true)
        XCTAssertTrue(first.record(.third).grades.isEmpty)
        XCTAssertEqual(first.average(.informatics), 3.5)
        XCTAssertEqual(first.record(.first), before.squads[0].students[0].record(.first))
        try book.setAttendance(.present, squad: 101, student: 1, day: .third)
        XCTAssertTrue(first.record(.third).grades.isEmpty)
    }

    func testInvalidStudentAndSquad() {
        XCTAssertThrowsError(try grade(4, student: 9))
        XCTAssertThrowsError(try book.setAttendance(.late, squad: 999, student: 1, day: .first))
        XCTAssertThrowsError(try book.setGrade(4, squad: 102, student: 8, subject: .mathematics, day: .third))
    }

    func testIsolationBySquad() throws {
        let before = book.squads[1]
        try grade(5)
        XCTAssertEqual(book.squads[1], before)
    }

    func testPeriodIncludesBothDatesAndSingleDay() {
        XCTAssertEqual(Summary.days(from: LessonDay.first.date, to: LessonDay.third.date), LessonDay.allCases)
        XCTAssertEqual(Summary.days(from: LessonDay.second.date, to: LessonDay.second.date), [.second])
        let earlier = LessonDay.first.date.addingTimeInterval(-86400)
        XCTAssertTrue(Summary.days(from: earlier, to: earlier).isEmpty)
        XCTAssertTrue(Summary.days(from: LessonDay.third.date, to: LessonDay.first.date).isEmpty)
    }

    func testSummaryUsesRawMarksAndCountsStudentDays() {
        let result = book.squads[0].summary(.informatics, days: [.third])
        XCTAssertEqual(result.statuses.count, 8)
        XCTAssertEqual(result.present, 7)
        XCTAssertEqual(result.percentage, 88)
        XCTAssertEqual(result.grades.count, 5)
        XCTAssertNil(book.squads[0].summary(.mathematics, days: []).percentage)
    }

    func testPersistReopenAndReset() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FileJournalStore(url: folder.appendingPathComponent("journal.json"))
        let service = JournalService(store: store)
        _ = try await service.load()
        _ = try await service.commit {
            try $0.setGrade(5, squad: 101, student: 1, subject: .informatics, day: .third)
            try $0.setAttendance(.late, squad: 101, student: 1, day: .third)
        }
        let reopened = JournalService(store: store)
        let loaded = try await reopened.load()
        XCTAssertEqual(loaded.squads[0].students[0].average(.informatics), 4)
        XCTAssertEqual(loaded.squads[0].students[0].record(.third).status, .late)
        _ = try await reopened.reset()
        XCTAssertEqual(try store.load(), .demo())
    }

    func testCorruptFileIsNotSilentlyReplaced() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let bytes = Data("invalid".utf8)
        try bytes.write(to: url)
        XCTAssertThrowsError(try FileJournalStore(url: url).load())
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testFailedSaveDoesNotPublishChanges() async throws {
        final class TestStore: JournalStore {
            var attempts = 0
            func load() throws -> Journal { .demo() }
            func save(_ journal: Journal) throws {
                attempts += 1
                if attempts == 1 { throw CocoaError(.fileWriteOutOfSpace) }
            }
        }
        let service = JournalService(store: TestStore())
        _ = try await service.load()
        do {
            _ = try await service.commit {
                try $0.setGrade(5, squad: 101, student: 1, subject: .informatics, day: .third)
            }
            XCTFail("Ошибка записи должна вернуться вызывающему коду")
        } catch { XCTAssertEqual((error as? CocoaError)?.code, .fileWriteOutOfSpace) }
        let next = try await service.commit { _ in }
        XCTAssertEqual(next, .demo())
    }
}

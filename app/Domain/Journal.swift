import Foundation

enum Subject: String, CaseIterable, Codable, Identifiable {
    case informatics = "Информатика"
    case mathematics = "Математика"
    var id: Self { self }

    func topic(_ day: LessonDay) -> String {
        switch self {
        case .informatics: return ["Модели данных", "Алгоритмы", "Структуры данных"][day.index]
        case .mathematics: return ["Матрицы", "Производные", "Интегралы"][day.index]
        }
    }
}

enum LessonDay: String, CaseIterable, Identifiable, Codable {
    case first = "2026-11-28", second = "2026-12-05", third = "2026-12-12"
    var id: Self { self }
    var index: Int { Self.allCases.firstIndex(of: self)! }
    var short: String { ["28 ноя", "5 дек", "12 дек"][index] }
    var label: String { ["28 ноября", "5 декабря", "12 декабря"][index] }
    var date: Date {
        let parts = rawValue.split(separator: "-").compactMap { Int($0) }
        return Calendar(identifier: .gregorian).date(from: DateComponents(
            year: parts[0], month: parts[1], day: parts[2], hour: 12
        ))!
    }
}

enum Status: String, Codable, CaseIterable, Identifiable {
    case present, late, duty, ill, absent, unmarked
    var id: Self { self }

    var label: String {
        switch self {
        case .present: return "Прибыл"
        case .late: return "Опоздал"
        case .duty: return "Дежурство"
        case .ill: return "Болезнь"
        case .absent: return "Отсутствует"
        case .unmarked: return "Нет отметки"
        }
    }
    var countsAsPresent: Bool { self == .present || self == .late || self == .duty }
    var allowsGrade: Bool { self == .present || self == .late }

    var explanation: String {
        switch self {
        case .duty: return "Курсант в дежурстве по ВУЦ. Он учтён в составе, но не участвует в занятии."
        case .unmarked: return "За этот день нет отметки о прибытии."
        case .ill: return "Курсант отсутствует по болезни."
        case .absent: return "Курсант отсутствует на занятии."
        default: return ""
        }
    }
}

enum JournalError: LocalizedError, Equatable {
    case invalidCell, invalidGrade, blocked(Status), needsConfirmation(Int), invalidData

    var errorDescription: String? {
        switch self {
        case .invalidCell: return "В этом взводе нет такого курсанта."
        case .invalidGrade: return "Выберите одну оценку от 1 до 5."
        case .blocked(let status): return status.explanation + " Проверьте раздел «Посещаемость»."
        case .needsConfirmation(let count): return "Будут удалены оценки за день по всем дисциплинам (\(count))."
        case .invalidData: return "Не удалось прочитать данные этой версии журнала."
        }
    }
}

struct DayRecord: Codable, Equatable {
    fileprivate(set) var status: Status = .present
    fileprivate(set) var grades: [Subject: Int] = [:]
}

struct Student: Identifiable, Codable, Equatable {
    let id: Int
    var name: String { String(format: "Курсант %02d", id) }
    fileprivate var records: [LessonDay: DayRecord]

    func record(_ day: LessonDay) -> DayRecord { records[day] ?? DayRecord(status: .unmarked) }
    func grade(_ subject: Subject, _ day: LessonDay) -> Int? { record(day).grades[subject] }
    func marks(_ subject: Subject, days: [LessonDay] = LessonDay.allCases) -> [Int] {
        days.compactMap { grade(subject, $0) }
    }
    func average(_ subject: Subject) -> Double? { marks(subject).mean }
}

extension Array where Element == Int {
    var mean: Double? { isEmpty ? nil : Double(reduce(0, +)) / Double(count) }
}

struct Squad: Identifiable, Codable, Equatable {
    let id: Int
    fileprivate(set) var students: [Student]
    var name: String { "Взвод \(id)" }

    func summary(_ subject: Subject, days: [LessonDay] = LessonDay.allCases) -> Summary {
        Summary(grades: students.flatMap { $0.marks(subject, days: days) },
                statuses: students.flatMap { person in days.map { person.record($0).status } })
    }
}

struct Summary {
    let grades: [Int]
    let statuses: [Status]
    var present: Int { statuses.filter(\.countsAsPresent).count }
    var percentage: Int? {
        statuses.isEmpty ? nil : Int((100 * Double(present) / Double(statuses.count)).rounded())
    }
    static func days(from start: Date, to end: Date) -> [LessonDay] {
        let cal = Calendar(identifier: .gregorian)
        let first = cal.startOfDay(for: start), last = cal.startOfDay(for: end)
        return LessonDay.allCases.filter { cal.startOfDay(for: $0.date) >= first && cal.startOfDay(for: $0.date) <= last }
    }
}

struct Journal: Codable, Equatable {
    private(set) var version = 1
    private(set) var squads: [Squad]

    private mutating func update(_ squad: Int, _ student: Int, _ day: LessonDay,
                                 _ edit: (inout DayRecord) throws -> Void) throws {
        guard let i = squads.firstIndex(where: { $0.id == squad }),
              let j = squads[i].students.firstIndex(where: { $0.id == student }),
              var record = squads[i].students[j].records[day] else { throw JournalError.invalidCell }
        try edit(&record)
        squads[i].students[j].records[day] = record
    }

    mutating func setGrade(_ value: Int?, squad: Int, student: Int, subject: Subject, day: LessonDay) throws {
        try update(squad, student, day) { record in
            if let value {
                guard (1...5).contains(value) else { throw JournalError.invalidGrade }
                guard record.status.allowsGrade else { throw JournalError.blocked(record.status) }
            }
            record.grades[subject] = value
        }
    }

    mutating func setAttendance(_ status: Status, squad: Int, student: Int, day: LessonDay,
                                confirmRemoval: Bool = false) throws {
        try update(squad, student, day) { record in
            if !status.allowsGrade && !record.grades.isEmpty {
                guard confirmRemoval else { throw JournalError.needsConfirmation(record.grades.count) }
                record.grades.removeAll()
            }
            record.status = status
        }
    }

    func validate() throws {
        guard version == 1, squads.map(\.id) == [101, 102] else { throw JournalError.invalidData }
        for squad in squads {
            guard squad.students.map(\.id) == Array(1...(squad.id == 101 ? 8 : 6)) else {
                throw JournalError.invalidData
            }
            for student in squad.students {
                guard student.records.count == LessonDay.allCases.count else { throw JournalError.invalidData }
                for record in student.records.values {
                    guard record.grades.isEmpty || record.status.allowsGrade,
                          record.grades.values.allSatisfy({ (1...5).contains($0) }) else {
                        throw JournalError.invalidData
                    }
                }
            }
        }
    }

    static func demo() -> Journal {
        let squads = [101, 102].map { number -> Squad in
            let people = (1...(number == 101 ? 8 : 6)).map { id -> Student in
                var records: [LessonDay: DayRecord] = [:]
                for day in LessonDay.allCases {
                    var status: Status = .present
                    switch (id, day) {
                    case (3, .third): status = .absent
                    case (5, .third): status = .late
                    case (6, .second): status = .duty
                    case (2, .first): status = .ill
                    case (4, .first): status = .unmarked
                    default: break
                    }
                    var grades: [Subject: Int] = [:]
                    if status.allowsGrade && id != 8 {
                        if id == 1 && number == 101 {
                            grades[.informatics] = [4, 3, nil][day.index]
                        } else {
                            grades[.informatics] = 3 + (number + id + day.index) % 3
                        }
                        grades[.mathematics] = 3 + (id + 2 * day.index) % 3
                    }
                    records[day] = DayRecord(status: status, grades: grades)
                }
                return Student(id: id, records: records)
            }
            return Squad(id: number, students: people)
        }
        return Journal(squads: squads)
    }
}

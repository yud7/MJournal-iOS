import SwiftUI

struct SquadView: View {
    let id: Int
    @ObservedObject var model: JournalModel
    @State var tab = 0
    @State private var subject = Subject.informatics
    @State private var day = LessonDay.third
    @State private var gradeStudent: Student?
    @State private var statusStudent: Student?
    @State private var blocked: Status?

    var body: some View {
        if let squad = model.journal?.squads.first(where: { $0.id == id }) {
            TabView(selection: $tab) {
                roster(squad, attendance: false)
                    .tabItem { Label("Журнал", systemImage: "book.closed.fill") }.tag(0)
                roster(squad, attendance: true)
                    .tabItem { Label("Посещаемость", systemImage: "checkmark.circle.fill") }.tag(1)
                StudentsView(squad: squad)
                    .tabItem { Label("Состав", systemImage: "person.2.fill") }.tag(2)
                StatsView(squad: squad, subject: $subject)
                    .tabItem { Label("Статистика", systemImage: "chart.bar.fill") }.tag(3)
            }
            #if SIMULATOR_CHECK
            .task { await runScenario(squad) }
            #endif
            .navigationTitle(squad.name)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $gradeStudent) { person in
                GradeEditor(person: person, squad: id, subject: subject, day: day, model: model)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $statusStudent) { person in
                StatusEditor(person: person, squad: id, day: day, model: model)
                    .presentationDetents([.height(515), .large])
                    .presentationDragIndicator(.visible)
            }
            .alert("Оценка недоступна", isPresented: Binding(
                get: { blocked != nil }, set: { if !$0 { blocked = nil } }
            )) {
                Button("Понятно") { blocked = nil }
            } message: { Text(blocked.map { JournalError.blocked($0).localizedDescription } ?? "") }
        }
    }

    func openRecord(_ person: Student, attendance: Bool) {
        let status = person.record(day).status
        if attendance { statusStudent = person }
        else if !status.allowsGrade { blocked = status }
        else { gradeStudent = person }
    }

    private func roster(_ squad: Squad, attendance: Bool) -> some View {
        let summary = squad.summary(subject, days: [day])
        return ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                if attendance {
                    Text("Посещаемость").font(.title2.bold()).frame(minHeight: 44)
                } else {
                    SubjectMenu(subject: $subject)
                }
                DayPicker(day: $day)
                if attendance {
                    HStack {
                        Metric(value: "\(summary.present)/\(squad.students.count)", label: "В строю")
                        Metric(value: "\(summary.statuses.filter { $0 == .late }.count)", label: "Опоздали")
                        Metric(value: "\(summary.statuses.filter { $0 == .ill || $0 == .absent }.count)", label: "Отсутствуют")
                    }.panel()
                } else {
                    HStack(spacing: 12) {
                        Badge(symbol: "bookmark.fill")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(subject.topic(day)).font(.headline)
                            Text("Занятие \(day.index + 1)  ·  \(day.label) 2026").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.panel(13)
                }
                SectionHeading(text: "Курсанты", hint: attendance ? "Статус за день" : "Средняя   /   Оценка")
                VStack(spacing: 0) {
                    ForEach(squad.students) { person in
                        let status = person.record(day).status
                        Button {
                            openRecord(person, attendance: attendance)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(person.name).font(.body.weight(.medium))
                                    if !attendance { StatusText(status: status) }
                                }
                                Spacer(minLength: 4)
                                if attendance {
                                    StatusText(status: status)
                                    Image(systemName: "chevron.down").font(.caption2.bold()).foregroundStyle(.secondary)
                                } else {
                                    Text(decimal(person.average(subject))).monospacedDigit()
                                        .font(.subheadline).foregroundStyle(.secondary)
                                    if status.allowsGrade {
                                        GradeBadge(grade: person.grade(subject, day), empty: "+")
                                    } else {
                                        Image(systemName: "lock.fill").frame(width: 36, height: 36).foregroundStyle(.tertiary)
                                    }
                                }
                            }.padding(.vertical, 11).frame(minHeight: 56).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                            .accessibilityLabel(person.name + ", " + status.label)
                            .accessibilityValue(attendance ? status.label :
                                "Средняя \(decimal(person.average(subject))), оценка \(person.grade(subject, day).map(String.init) ?? "нет")")
                            .accessibilityIdentifier("\(attendance ? "status" : "grade")-\(person.id)")
                        if person.id != squad.students.last?.id { Divider() }
                    }
                }.padding(.horizontal, 15).panel(0)
                Text(attendance ? "Нажмите на строку, чтобы изменить статус сразу для всех занятий за день." :
                    "Выберите курсанта для правки. Средняя рассчитана по дисциплине за все занятия.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.page()
        }.background(Color.paper)
    }
}

struct GradeEditor: View {
    let person: Student
    let squad: Int
    let subject: Subject
    let day: LessonDay
    @State private var selected: Int?
    @State private var error: String?
    @ObservedObject var model: JournalModel
    @Environment(\.dismiss) private var dismiss

    init(person: Student, squad: Int, subject: Subject, day: LessonDay, model: JournalModel) {
        self.model = model
        self.person = person
        self.squad = squad
        self.subject = subject
        self.day = day
        _selected = State(initialValue: person.grade(subject, day))
    }

    var body: some View {
        let existing = person.grade(subject, day)
        let rest = person.marks(subject, days: LessonDay.allCases.filter { $0 != day })
        let projected = (rest + [selected].compactMap { $0 }).mean
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(person.name).font(.title2.bold())
                    Spacer()
                    Button("Отмена") { dismiss() }.accessibilityIdentifier("cancelEdit")
                }
                Text("\(subject.rawValue)  ·  \(day.label)").foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    ForEach(1...5, id: \.self) { mark in
                        Button {
                            selected = mark
                        } label: {
                            Text("\(mark)").font(.system(.title2, design: .rounded, weight: .bold))
                                .frame(maxWidth: .infinity, minHeight: 55)
                                .foregroundStyle(selected == mark ? Color.white : Color.mark(mark))
                                .background(selected == mark ? Color.mark(mark) : Color.mark(mark).opacity(0.10),
                                            in: RoundedRectangle(cornerRadius: 15))
                        }.accessibilityIdentifier("mark-\(mark)")
                            .accessibilityAddTraits(selected == mark ? .isSelected : [])
                    }
                }
                HStack {
                    Text("Средний балл").foregroundStyle(.secondary)
                    Spacer()
                    Text(decimal(person.average(subject)))
                    Image(systemName: "arrow.right").font(.caption)
                    Text(decimal(projected)).bold().foregroundStyle(Color.brand)
                }.monospacedDigit()
                if let error { Text(error).font(.footnote).foregroundStyle(Color.coral) }
                Button { save(selected) } label: {
                    Text("Сохранить").primaryAction()
                }.disabled(selected == nil || existing == selected)
                    .opacity(selected == nil || existing == selected ? 0.45 : 1)
                    .accessibilityIdentifier("saveGrade")
                if existing != nil {
                    Button("Убрать оценку", role: .destructive) { save(nil) }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("clearGrade")
                }
            }.page().padding(.top, 16)
        }.disabled(model.busy).interactiveDismissDisabled(model.busy)
    }

    private func save(_ value: Int?) {
        let id = person.id, unit = squad, course = subject, date = day
        Task {
            do {
                try await model.save {
                    try $0.setGrade(value, squad: unit, student: id, subject: course, day: date)
                }
                dismiss()
            } catch let reason as JournalError { error = reason.localizedDescription }
            catch { self.error = "Не удалось записать оценку. Повторите попытку." }
        }
    }
}

struct StatusEditor: View {
    let person: Student
    let squad: Int
    let day: LessonDay
    @State private var pending: Status?
    @State private var error: String?
    @ObservedObject var model: JournalModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let entry = person.record(day)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(person.name).font(.title2.bold())
                    Spacer()
                    Button("Отмена") { dismiss() }.accessibilityIdentifier("cancelStatus")
                }
                Text("Посещаемость  ·  \(day.label)").foregroundStyle(.secondary)
                ForEach(Status.allCases) { status in
                    Button {
                        if status == entry.status { dismiss() }
                        else if !status.allowsGrade && !entry.grades.isEmpty { pending = status }
                        else { apply(status, confirmed: false) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: status.symbol).foregroundStyle(status.color).frame(width: 26)
                            Text(status.label).foregroundStyle(.primary)
                            Spacer()
                            if entry.status == status { Image(systemName: "checkmark").bold().foregroundStyle(Color.brand) }
                        }.padding(.horizontal).frame(minHeight: 47)
                            .background(status.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    }.buttonStyle(.plain).accessibilityIdentifier("pick-\(status.rawValue)")
                }
                if let error { Text(error).font(.footnote).foregroundStyle(Color.coral) }
            }.page().padding(.top, 15)
        }.disabled(model.busy).interactiveDismissDisabled(model.busy)
            .alert("Изменить статус и убрать оценки?", isPresented: Binding(
                get: { pending != nil }, set: { if !$0 { pending = nil } }
            ), presenting: pending) { next in
                Button("Отмена", role: .cancel) {}
                Button("Подтвердить", role: .destructive) { apply(next, confirmed: true) }
            } message: { next in
                Text("Статус «\(next.label)» исключает оценивание. За \(day.label) будут удалены оценки по всем дисциплинам (\(entry.grades.count)).")
            }
    }

    private func apply(_ value: Status, confirmed: Bool) {
        let id = person.id, unit = squad, date = day
        Task {
            do {
                try await model.save {
                    try $0.setAttendance(value, squad: unit, student: id, day: date, confirmRemoval: confirmed)
                }
                dismiss()
            } catch { self.error = "Статус не сохранён. Повторите попытку." }
        }
    }
}

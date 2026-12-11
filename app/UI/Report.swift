import SwiftUI
import Charts

struct StudentsView: View {
    let squad: Squad
    @State private var search = ""
    var body: some View {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = squad.students.filter { term.isEmpty || $0.name.localizedCaseInsensitiveContains(term) }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Состав взвода").font(.title2.bold())
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Имя или номер", text: $search)
                        .autocorrectionDisabled().accessibilityIdentifier("search")
                    if !search.isEmpty {
                        Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .accessibilityLabel("Очистить поиск")
                    }
                }.panel(13)
                if filtered.isEmpty {
                    ContentUnavailableView("Курсант не найден", systemImage: "magnifyingglass", description: Text("Попробуйте другой номер."))
                }
                VStack(spacing: 0) {
                    ForEach(filtered) { person in
                        NavigationLink {
                            StudentCard(person: person, squad: squad.id)
                        } label: {
                            HStack(spacing: 12) {
                                Badge(symbol: "person.fill")
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(person.name).fontWeight(.medium)
                                    Text("В строю · \(LessonDay.allCases.filter { person.record($0).status.countsAsPresent }.count) из 3 дней")
                                        .foregroundStyle(.secondary).font(.caption)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                            }.padding(.vertical, 11).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("student-\(person.id)")
                        if person.id != filtered.last?.id { Divider() }
                    }
                }.padding(.horizontal, 14).panel(0)
            }.page()
        }.scrollDismissesKeyboard(.immediately).background(Color.paper)
    }
}

struct StudentCard: View {
    let person: Student
    let squad: Int
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Badge(symbol: "person.fill")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(person.name).font(.title2.bold())
                        Text("Взвод \(squad)").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                }.padding(.vertical, 6)
                SectionHeading(text: "Успеваемость", hint: "Средняя")
                ForEach(Subject.allCases) { subject in
                    VStack(spacing: 12) {
                        HStack {
                            Text(subject.rawValue).font(.headline)
                            Spacer()
                            Text(decimal(person.average(subject))).font(.title3.bold()).monospacedDigit()
                                .foregroundStyle(Color.brand).accessibilityIdentifier("mean-\(subject.id.rawValue)")
                        }
                        HStack {
                            ForEach(LessonDay.allCases) { day in
                                VStack(spacing: 6) {
                                    GradeBadge(grade: person.grade(subject, day))
                                    Text(day.short).font(.caption).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity)
                            }
                        }
                    }.panel()
                }
                SectionHeading(text: "Посещаемость")
                VStack(spacing: 14) {
                    ForEach(LessonDay.allCases.reversed()) { day in
                        HStack {
                            Text(day.label)
                            Spacer()
                            StatusText(status: person.record(day).status)
                        }
                    }
                }.panel()
            }.page()
        }.background(Color.paper).navigationTitle("Карточка курсанта")
    }
}

struct StatsView: View {
    let squad: Squad
    @Binding var subject: Subject
    @State private var start = LessonDay.first.date
    @State private var end = LessonDay.third.date
    private var days: [LessonDay] { Summary.days(from: start, to: end) }

    var body: some View {
        let data = squad.summary(subject, days: days)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SubjectMenu(subject: $subject)
                VStack(spacing: 9) {
                    HStack {
                        Text("Период").font(.headline)
                        Spacer()
                        Button("Все занятия") {
                            start = LessonDay.first.date
                            end = LessonDay.third.date
                        }.font(.subheadline).accessibilityIdentifier("allDays")
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack { rangeFields }
                        VStack { rangeFields }
                    }
                    HStack {
                        Text("Занятий в периоде · \(days.count)").font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("daysCount")
                        Spacer()
                        Button("12 декабря") { start = LessonDay.third.date; end = start }
                            .font(.subheadline).accessibilityIdentifier("lastDay")
                    }.frame(minHeight: 34)
                }.panel()
                if days.isEmpty {
                    ContentUnavailableView("Занятий нет", systemImage: "calendar.badge.exclamationmark",
                                           description: Text("Измените даты или выберите «Все занятия»."))
                } else {
                    HStack {
                        Metric(value: decimal(data.grades.mean), label: "Средний балл")
                        Metric(value: "\(data.grades.count)", label: "Оценок")
                        Metric(value: data.percentage.map { "\($0)%" } ?? "—", label: "В строю")
                    }.panel()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Распределение оценок").font(.headline)
                        Chart(1...5, id: \.self) { mark in
                            let count = data.grades.filter { $0 == mark }.count
                            BarMark(x: .value("Оценка", String(mark)), y: .value("Количество", count), width: .ratio(0.55))
                                .foregroundStyle(Color.mark(mark)).cornerRadius(6)
                                .annotation(position: .top) { Text("\(count)").font(.caption.bold()) }
                        }
                        .chartYScale(domain: 0...max(2, (1...5).map { mark in data.grades.filter { $0 == mark }.count }.max()! + 1))
                        .chartYAxis(.hidden)
                        .chartXAxis { AxisMarks { value in AxisValueLabel { Text(value.as(String.self) ?? "").font(.subheadline.bold()) } } }
                        .frame(height: 145)
                    }.panel()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Посещаемость по дням").font(.headline)
                        ForEach(days) { day in
                            let one = squad.summary(subject, days: [day])
                            HStack(spacing: 10) {
                                Text(day.short).font(.subheadline).frame(minWidth: 55, alignment: .leading)
                                ProgressView(value: Double(one.present), total: Double(one.statuses.count)).tint(Color.pine)
                                Text("\(one.present) из \(one.statuses.count)").font(.caption.bold()).monospacedDigit()
                            }
                        }
                    }.panel()
                    Text("Среднее учитывает все выставленные оценки по предмету. Посещаемость общая для всех дисциплин. Опоздавшие и дежурные входят в число присутствующих.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.page()
        }.background(Color.paper)
    }

    @ViewBuilder private var rangeFields: some View {
        HStack {
            Text("С").foregroundStyle(.secondary)
            DatePicker("С даты", selection: $start, in: ...end, displayedComponents: .date)
                .labelsHidden().accessibilityIdentifier("from")
        }.fixedSize()
        Spacer(minLength: 4)
        HStack {
            Text("По").foregroundStyle(.secondary)
            DatePicker("По дату", selection: $end, in: start..., displayedComponents: .date)
                .labelsHidden().accessibilityIdentifier("to")
        }.fixedSize()
    }
}

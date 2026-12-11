import SwiftUI

struct WelcomeView: View {
    @ObservedObject var model: JournalModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [.navy, .brand], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "book.pages.fill")
                        .resizable().scaledToFit().frame(width: 240)
                        .rotationEffect(.degrees(-16)).foregroundStyle(.white.opacity(0.09))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .offset(x: 46, y: -16).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 9) {
                        Image(systemName: "book.closed.fill").font(.system(size: 36))
                            .foregroundStyle(Color(red: 0.58, green: 0.91, blue: 0.93))
                        Spacer(minLength: 40)
                        Text("MJournal").font(.system(size: 40, weight: .bold, design: .rounded))
                        Text("Электронный журнал ВУЦ").font(.headline)
                    }.padding(25).foregroundStyle(.white)
                }.frame(minHeight: 254).clipShape(RoundedRectangle(cornerRadius: 28))
                VStack(alignment: .leading, spacing: 16) {
                    Text("Учебный профиль").font(.title2.bold())
                    HStack(spacing: 13) {
                        Badge(symbol: "person.crop.circle.fill")
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Преподаватель").font(.headline)
                            Text("Взводы 101 и 102").foregroundStyle(.secondary).font(.subheadline)
                        }
                        Spacer()
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.brand)
                    }.panel()
                    Text("Демонстрационные данные хранятся на этом устройстве. Сервер и пароль для входа не требуются.")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Button { model.entered = true } label: {
                    Label("Войти в журнал", systemImage: "arrow.right.circle.fill").primaryAction()
                }.accessibilityIdentifier("enter")
            }.page().padding(.top, 22)
        }.background(Color.paper)
    }
}

struct HomeView: View {
    @ObservedObject var model: JournalModel
    @State private var settings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let journal = model.journal {
                    let statuses = journal.squads.flatMap { $0.summary(.informatics, days: [.third]).statuses }
                    let count = statuses.filter(\.countsAsPresent).count
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Label("12 декабря 2026", systemImage: "calendar").font(.subheadline.weight(.medium))
                                Spacer()
                                Text("ДЕМО").font(.caption2.bold()).tracking(1)
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(.white.opacity(0.16), in: Capsule())
                            }
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(count) из \(statuses.count)").font(.system(size: 34, weight: .bold, design: .rounded))
                                Text("в строю").foregroundStyle(.white.opacity(0.86))
                            }
                            HStack(spacing: 4) {
                                ForEach(statuses.indices, id: \.self) { i in
                                    Capsule().fill(statuses[i].countsAsPresent ?
                                        Color(red: 0.48, green: 0.89, blue: 0.87) : .white.opacity(0.24))
                                        .frame(height: 8)
                                }
                            }.accessibilityHidden(true)
                            Text("Вне строя \(statuses.count - count)  ·  Опоздали \(statuses.filter { $0 == .late }.count)")
                                .font(.subheadline)
                        }.padding(21).foregroundStyle(.white)
                            .background(LinearGradient(colors: [.navy, .brand], startPoint: .topLeading,
                                                       endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 23))
                        SectionHeading(text: "Мои взводы", hint: "Преподаватель")
                        ForEach(journal.squads) { squad in
                            let result = squad.summary(.informatics, days: [.third])
                            NavigationLink {
                                SquadView(id: squad.id, model: model)
                            } label: {
                                VStack(spacing: 14) {
                                    HStack(spacing: 12) {
                                        Badge(symbol: "person.3.fill", color: squad.id == 101 ? .brand : .pine)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(squad.name).font(.title3.bold())
                                            Text("\(squad.students.count) курсантов").font(.subheadline).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(.tertiary)
                                    }
                                    Divider()
                                    HStack {
                                        Label("В строю", systemImage: "checkmark.circle.fill").foregroundStyle(Color.pine)
                                        Spacer()
                                        Text("\(result.present) из \(result.statuses.count)").fontWeight(.semibold)
                                    }.font(.subheadline)
                                }.panel()
                            }.buttonStyle(.plain).accessibilityIdentifier("squad-\(squad.id)")
                        }
                    }.page()
                }
            }.background(Color.paper)
                .navigationTitle("Взводы")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { settings = true } label: { Image(systemName: "gearshape") }
                            .accessibilityLabel("Настройки").accessibilityIdentifier("settings")
                    }
                }
                .sheet(isPresented: $settings) { SettingsView(model: model) }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var model: JournalModel
    @Environment(\.dismiss) var dismiss
    @State private var confirm = false

    var body: some View {
        NavigationStack {
            List {
                Section("Профиль") {
                    Label("Преподаватель", systemImage: "person.crop.circle")
                    LabeledContent("Режим", value: "Локальное демо")
                    LabeledContent("MJournal", value: "1.0.0")
                }
                Section {
                    Button("Сбросить демо", role: .destructive) { confirm = true }
                        .accessibilityIdentifier("reset")
                } footer: {
                    Text("Сброс восстанавливает оценки и посещаемость обоих взводов. Выход из профиля сохраняет изменения.")
                }
                Button("Выйти из профиля") { dismiss(); model.entered = false }
                    .accessibilityIdentifier("logout")
            }
            .navigationTitle("Настройки")
            .toolbar { Button("Готово") { dismiss() }.accessibilityIdentifier("done") }
            .modifier(ResetPrompt(model: model, showing: $confirm))
            .disabled(model.busy)
        }
    }
}

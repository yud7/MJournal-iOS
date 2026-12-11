import SwiftUI

#if !SIMULATOR_CHECK
@main
struct MJournalApp: App {
    @StateObject private var model = JournalModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .environment(\.locale, Locale(identifier: "ru_RU"))
                .tint(.brand)
                #if targetEnvironment(macCatalyst)
                .preferredColorScheme(.light)
                #endif
        }
        #if targetEnvironment(macCatalyst)
        .defaultSize(width: 580, height: 900)
        #endif
    }
}

#endif

@MainActor
final class JournalModel: ObservableObject {
    @Published private(set) var journal: Journal?
    @Published private(set) var busy = false
    @Published var problem: String?
    @Published var entered = false
    private let service: JournalService

    init() {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var file = "journal-v1.json"
        #if DEBUG
        // UI tests run on a separate fixture. They never reset a user's demonstration.
        if ProcessInfo.processInfo.arguments.contains("-ui-testing") { file = "journal-test.json" }
        #endif
        service = JournalService(store: FileJournalStore(url: directory.appendingPathComponent(file)))
    }

    func load() async {
        guard journal == nil, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-reset-fixture"),
               ProcessInfo.processInfo.arguments.contains("-ui-testing") {
                journal = try await service.reset()
                return
            }
            #endif
            journal = try await service.load()
        } catch { problem = "Не удалось открыть журнал. Данные не перезаписаны." }
    }

    func reset() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do { journal = try await service.reset() }
        catch { problem = "Не удалось записать демонстрационные данные." }
    }

    func save(_ edit: @escaping @Sendable (inout Journal) throws -> Void) async throws {
        guard !busy else { throw JournalError.invalidData }
        busy = true
        defer { busy = false }
        journal = try await service.commit(edit)
    }
}

struct RootView: View {
    @ObservedObject var model: JournalModel
    @State private var confirm = false

    var body: some View {
        Group {
            if model.journal != nil {
                if model.entered { HomeView(model: model) } else { WelcomeView(model: model) }
            } else if model.busy {
                ProgressView("Открываем журнал")
            } else {
                ContentUnavailableView {
                    Label("Журнал недоступен", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("Повторите попытку или восстановите начальные данные.")
                } actions: {
                    Button("Повторить") { Task { await model.load() } }
                    Button("Сбросить демо", role: .destructive) { confirm = true }
                }
            }
        }
        .task { await model.load() }
        .alert("Не удалось выполнить действие", isPresented: Binding(
            get: { model.problem != nil }, set: { if !$0 { model.problem = nil } }
        )) { Button("Закрыть") { model.problem = nil } } message: { Text(model.problem ?? "") }
        .modifier(ResetPrompt(model: model, showing: $confirm))
    }
}

struct ResetPrompt: ViewModifier {
    @ObservedObject var model: JournalModel
    @Binding var showing: Bool
    func body(content: Content) -> some View {
        content.alert("Вернуть начальные данные?", isPresented: $showing) {
            Button("Отмена", role: .cancel) {}
            Button("Сбросить", role: .destructive) { Task { await model.reset() } }
        } message: {
            Text("Ваши изменения в обоих учебных взводах будут удалены.")
        }
    }
}

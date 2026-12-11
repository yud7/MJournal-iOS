import SwiftUI

// A headless integration check. This entry point exists only in the separate
// ru.mjournal.demo.check bundle. It drives the model and navigation state,
// never injects touches and never writes to the user-facing app container.
@main
struct CheckApp: App {
    @StateObject private var model = JournalModel()
    var body: some Scene {
        WindowGroup {
            CheckRoot(model: model)
                .environment(\.locale, Locale(identifier: "ru_RU"))
                .tint(.brand)
        }
    }
}

enum Run {
    static let stage = ProcessInfo.processInfo.arguments.last ?? "start"
    static let report = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("result.txt")

    static func finish(_ message: String) async {
        try? await Task.sleep(nanoseconds: 950_000_000)
        try? "\(stage) \(message)".write(to: report, atomically: true, encoding: .utf8)
    }
}

struct CheckRoot: View {
    @ObservedObject var model: JournalModel
    @State private var route: [Int] = []

    var body: some View {
        Group {
            if let squad = model.journal?.squads.first {
                if Run.stage == "start" {
                    WelcomeView(model: model)
                } else if Run.stage == "squads" {
                    HomeView(model: model)
                } else {
                    NavigationStack(path: $route) {
                        Color.paper.navigationTitle("Взводы")
                            .navigationDestination(for: Int.self) { target in
                                if target == 1 {
                                    StudentCard(person: squad.students[0], squad: squad.id)
                                        .navigationBarTitleDisplayMode(.inline)
                                } else {
                                    SquadView(id: squad.id, model: model)
                                }
                            }
                    }
                }
            } else { ProgressView() }
        }
        .task {
            if Run.stage == "start" { await model.reset() } else { await model.load() }
            guard let squad = model.journal?.squads.first else { await Run.finish("FAIL load"); return }
            if Run.stage == "start" || Run.stage == "squads" {
                await Run.finish("PASS")
            } else if Run.stage == "card" {
                route = [1]
                await Run.finish(squad.students[0].marks(.informatics) == [4, 3, 5] ? "PASS grades=4,3,5" : "FAIL card")
            } else {
                route = [squad.id]
            }
        }
    }
}

extension SquadView {
    @MainActor func runScenario(_ squad: Squad) async {
        do {
            try await Task.sleep(nanoseconds: 650_000_000)
            let first = squad.students[0]
            let initial = first.average(.informatics)
            var detail = ""
            switch Run.stage {
            case "initial", "editor":
                guard initial == 3.5, first.grade(.informatics, .third) == nil else {
                    await Run.finish("FAIL initial"); return
                }
                if Run.stage == "editor" { openRecord(first, attendance: false) }
                detail = "mean=3.50"
            case "saved", "reopened":
                if Run.stage == "saved" {
                    try await model.save {
                        try $0.setGrade(5, squad: 101, student: 1, subject: .informatics, day: .third)
                    }
                }
                let person = model.journal?.squads.first?.students.first
                guard person?.average(.informatics) == 4, person?.grade(.informatics, .third) == 5 else {
                    await Run.finish("FAIL save"); return
                }
                detail = "mark=5 mean=4.00"
            case "blocked":
                do {
                    try await model.save {
                        try $0.setGrade(5, squad: 101, student: 3, subject: .informatics, day: .third)
                    }
                    await Run.finish("FAIL accepted"); return
                } catch JournalError.blocked(.absent) {
                    guard model.journal?.squads.first == squad else { await Run.finish("FAIL mutated"); return }
                    openRecord(squad.students[2], attendance: false)
                    detail = "absent rejected; unchanged"
                }
            case "attendance": tab = 1
            case "roster": tab = 2
            case "stats": tab = 3
            default: await Run.finish("FAIL unknown step"); return
            }
            await Run.finish("PASS " + detail)
        } catch { await Run.finish("FAIL operation") }
    }
}

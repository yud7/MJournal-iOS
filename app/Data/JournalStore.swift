import Foundation

protocol JournalStore {
    func load() throws -> Journal
    func save(_ journal: Journal) throws
}

struct FileJournalStore: JournalStore {
    let url: URL

    func load() throws -> Journal {
        guard FileManager.default.fileExists(atPath: url.path) else { return .demo() }
        let decoded = try JSONDecoder().decode(Journal.self, from: Data(contentsOf: url))
        try decoded.validate()
        return decoded
    }

    func save(_ journal: Journal) throws {
        try journal.validate()
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(journal)
        #if os(iOS)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
    }
}

/// Keep disk I/O off the UI thread. One actor serializes every write.
actor JournalService {
    private let store: JournalStore
    private var current: Journal?

    init(store: JournalStore) { self.store = store }

    func load() throws -> Journal {
        let journal = try store.load()
        current = journal
        return journal
    }

    func commit(_ edit: @Sendable (inout Journal) throws -> Void) throws -> Journal {
        guard var next = current else { throw JournalError.invalidData }
        try edit(&next)
        try store.save(next)
        current = next
        return next
    }

    func reset() throws -> Journal {
        let demo = Journal.demo()
        try store.save(demo)
        current = demo
        return demo
    }
}

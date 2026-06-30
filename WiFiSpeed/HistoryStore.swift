import Foundation
import Combine

/// A single saved speed-test result.
struct SpeedResult: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let downloadMbps: Double
    let uploadMbps: Double
    let pingMs: Double
    let jitterMs: Double
    let connection: String

    init(id: UUID = UUID(), date: Date, downloadMbps: Double, uploadMbps: Double,
         pingMs: Double, jitterMs: Double, connection: String) {
        self.id = id
        self.date = date
        self.downloadMbps = downloadMbps
        self.uploadMbps = uploadMbps
        self.pingMs = pingMs
        self.jitterMs = jitterMs
        self.connection = connection
    }
}

/// Persists the test history to a JSON file in the app's Documents directory,
/// so results survive app restarts and are kept in device backups.
@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var results: [SpeedResult] = []

    private let fileURL: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("speed_history.json")
    }()

    init() {
        load()
    }

    func add(_ result: SpeedResult) {
        results.insert(result, at: 0)   // newest first
        save()
    }

    func delete(_ result: SpeedResult) {
        results.removeAll { $0.id == result.id }
        save()
    }

    func clear() {
        results.removeAll()
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([SpeedResult].self, from: data) else {
            return
        }
        results = decoded
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(results)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Failed to save history: \(error)")
        }
    }
}

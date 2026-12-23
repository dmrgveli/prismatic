import Foundation
import Observation

private actor BenchDecisionWriter {
    func write(_ decisions: [BenchDecision], to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(decisions).write(to: url, options: .atomic)
    }
}

/// Persists the Bench Decision Log at `~/Library/Application Support/MayhemCompanion/bench_decisions_v1.json`.
/// Kept apart from the match archive so neither file can damage the other.
@MainActor
@Observable
public final class BenchDecisionStore {
    public private(set) var decisions: [BenchDecision] = []
    public private(set) var revision: Int = 0

    @ObservationIgnored private var draft = BenchDecisionDraft()
    /// The decision whose match is currently being played and may still receive its game ID.
    @ObservationIgnored private var activeDecisionId: UUID?
    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let writer = BenchDecisionWriter()
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    public init(directory: URL? = nil) {
        let base = directory ?? (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory()))
            .appendingPathComponent("MayhemCompanion", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.fileURL = base.appendingPathComponent("bench_decisions_v1.json")
    }

    public func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? decoder.decode([BenchDecision].self, from: data) {
            decisions = decoded
            revision &+= 1
        } else {
            // Set an unreadable log aside instead of letting the next save overwrite it.
            let aside = fileURL.deletingPathExtension()
                .appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: aside)
        }
    }

    // MARK: - Recording

    public func observe(_ session: ChampSelectSession) {
        draft.observe(
            pickedChampionId: session.localPlayer?.championId ?? 0,
            benchChampionIds: session.activeBench.map(\.championId)
        )
    }

    /// Champ select ended without a game (dodge, or back to lobby).
    public func discardDraft() {
        draft = BenchDecisionDraft()
        activeDecisionId = nil
    }

    /// Logs the draft once the game starts. Safe to call for every in-game phase: the draft is consumed the first time.
    public func commitDraft(accountPuuid: String, queueId: Int, gameMode: String, at date: Date = Date()) {
        defer { draft = BenchDecisionDraft() }
        guard let decision = draft.finalize(
            accountPuuid: accountPuuid,
            decidedAt: date,
            queueId: queueId,
            gameMode: gameMode
        ) else { return }
        decisions.append(decision)
        activeDecisionId = decision.id
        didChange()
    }

    public func attachLiveGame(gameId: Int64, queueId: Int, gameMode: String) {
        guard gameId > 0,
              let activeDecisionId,
              let index = decisions.firstIndex(where: { $0.id == activeDecisionId }),
              decisions[index].gameId == nil else { return }
        decisions[index].gameId = gameId
        if queueId > 0 { decisions[index].queueId = queueId }
        if !gameMode.isEmpty { decisions[index].gameMode = gameMode }
        didChange()
    }

    /// Waits for the pending write, if any.
    public func flush() async {
        await saveTask?.value
    }

    private func didChange() {
        revision &+= 1
        let snapshot = decisions
        let previous = saveTask
        saveTask = Task { [writer, fileURL] in
            await previous?.value
            try? await writer.write(snapshot, to: fileURL)
        }
    }
}

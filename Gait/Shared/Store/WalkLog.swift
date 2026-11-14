import Foundation

/// Finished walks, and the one walk under way, kept in the App Group.
///
/// Gait keeps a week of walks, the same ceiling as its iPhone's pedometer
/// history, so the free/Pro line stays the platform's rather than an arbitrary
/// cut. Gait Pro keeps every walk.
///
/// Walks are pedometer data (steps, distance, minutes), never a Health
/// measurement, so they may sit beside today's count. See `SharedStore`.
nonisolated enum WalkLog {

    private static let recordsKey = "walkRecords"
    private static let activeKey = "activeWalk"

    /// How many days of walks the free app keeps; nil keeps everything.
    static var keepDays: Int? {
        #if GAITPRO
        nil
        #else
        7
        #endif
    }

    /// Newest first.
    static func records(now: Date = .now) -> [WalkRecord] {
        guard let data = SharedStore.defaults.data(forKey: recordsKey),
              let decoded = try? JSONDecoder().decode([WalkRecord].self, from: data) else { return [] }
        return trim(decoded, now: now)
    }

    static func append(_ record: WalkRecord, now: Date = .now) {
        var all = records(now: now)
        all.removeAll { $0.id == record.id }
        all.insert(record, at: 0)
        save(trim(all, now: now))
    }

    static var latest: WalkRecord? { records().first }

    private static func trim(_ records: [WalkRecord], now: Date) -> [WalkRecord] {
        let sorted = records.sorted { $0.start > $1.start }
        guard let keepDays,
              let cutoff = Calendar.current.date(byAdding: .day, value: -keepDays, to: now) else { return sorted }
        return sorted.filter { $0.start >= cutoff }
    }

    private static func save(_ records: [WalkRecord]) {
        guard let data = try? JSONEncoder().encode(records) else { return }
        SharedStore.defaults.set(data, forKey: recordsKey)
    }

    // MARK: - The walk under way

    /// What survives the app being killed mid-walk: enough to finish the walk
    /// properly on the next launch, from the pedometer's own record.
    nonisolated struct Active: Codable, Equatable, Sendable {
        var plan: WalkPlan
        var start: Date
    }

    static var active: Active? {
        get {
            guard let data = SharedStore.defaults.data(forKey: activeKey) else { return nil }
            return try? JSONDecoder().decode(Active.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                SharedStore.defaults.set(data, forKey: activeKey)
            } else {
                SharedStore.defaults.removeObject(forKey: activeKey)
            }
        }
    }
}

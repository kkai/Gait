// Pro-only. See the note at the top of `HistoryView.swift`.
#if GAITPRO
import CoreTransferable
import UniformTypeIdentifiers

/// The guided walks as a CSV file, for the share sheet.
///
/// Pedometer numbers only, the same ones the walk summary shows: steps,
/// distance, minutes. Like `StepsCSV`, it never carries a Health mobility
/// value. Built up front so only a `String` crosses into the `@Sendable`
/// representation closure.
struct WalksCSV: Transferable {

    let text: String
    let fileName: String

    init(walks: [WalkRecord]) {
        let stamp = Date.ISO8601FormatStyle(timeZone: .current)
        let day = Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
        let header = [
            "start", "plan", "planned_minutes", "actual_minutes", "completed",
            "steps", "distance_m", "minutes_at_\(WalkPlan.briskCadence)_plus_steps_per_min",
            "brisk_avg_steps_per_min",
        ].joined(separator: ",")

        let rows = walks
            .sorted { $0.start < $1.start }
            .map { walk in
                [
                    walk.start.formatted(stamp),
                    Self.field(walk.plan.title),
                    String(Int((walk.plan.duration / 60).rounded())),
                    String(walk.minutes),
                    walk.completed ? "yes" : "no",
                    String(walk.steps),
                    walk.distance.map { String(Int($0.rounded())) } ?? "",
                    String(walk.minutesAtCadence),
                    walk.briskCadence.map(String.init) ?? "",
                ].joined(separator: ",")
            }
        text = ([header] + rows).joined(separator: "\n") + "\n"

        let last = walks.map(\.start).max() ?? .now
        fileName = "gait-walks-\(last.formatted(day)).csv"
    }

    /// Quotes a text field when it holds a comma, quote or line break.
    private static func field(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            Data(csv.text.utf8)
        }
        .suggestedFileName { $0.fileName }
    }
}
#endif

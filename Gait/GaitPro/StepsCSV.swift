// Pro-only. See the note at the top of `HistoryView.swift`.
#if GAITPRO
import CoreTransferable
import UniformTypeIdentifiers

/// The loaded history as a CSV file, for the share sheet.
///
/// Steps only. Mobility values stay out of the file on purpose: a daily step
/// total is something people already paste into spreadsheets, while exporting
/// health measurements is a different promise and a different privacy answer.
///
/// The text is built up front rather than in the representation's closure, so
/// what crosses into that `@Sendable` closure is a `String` and not `[Step]`.
struct StepsCSV: Transferable {

    let text: String
    let fileName: String

    init(steps: [Step], goal: Int) {
        let day = Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
        let rows = steps
            .sorted { $0.date < $1.date }
            .map { "\($0.date.formatted(day)),\($0.count),\(goal),\($0.count >= goal ? "yes" : "no")" }
        text = (["date,steps,goal,goal_reached"] + rows).joined(separator: "\n") + "\n"

        let last = steps.map(\.date).max() ?? .now
        fileName = "gait-steps-\(last.formatted(day)).csv"
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            Data(csv.text.utf8)
        }
        .suggestedFileName { $0.fileName }
    }
}
#endif

import AppIntents

/// The Siri and Spotlight phrases for `StartWalkIntent`.
///
/// App targets only: an `AppShortcutsProvider` in the widget extension as well
/// would be a second provider for the same app, which the system rejects. The
/// intent itself is in `Common/StartWalkIntent.swift`, shared with the widgets.
nonisolated struct WalkShortcuts: AppShortcutsProvider {

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartWalkIntent(),
            phrases: [
                "Start a walk in \(.applicationName)",
                "Start a guided walk in \(.applicationName)",
                "Start an interval walk in \(.applicationName)",
                "Start \(\.$walk) in \(.applicationName)",
                "\(.applicationName) walk",
            ],
            shortTitle: "Guided Walk",
            systemImageName: "figure.walk"
        )
    }

    static let shortcutTileColor: ShortcutTileColor = .blue
}

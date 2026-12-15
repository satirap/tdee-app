import AppIntents
import WidgetKit

/// Tap-to-refresh on the widget itself. Interactive widgets (macOS 14+) run a
/// `Button(intent:)` through an AppIntent; here it just asks WidgetKit to pull
/// a fresh timeline (which re-fetches from Firestore). Hidden from Shortcuts/Siri.
struct RefreshIntent: AppIntent {
    static var title: LocalizedStringResource = "รีเฟรช TDEE"
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

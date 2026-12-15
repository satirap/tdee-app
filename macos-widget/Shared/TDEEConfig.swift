import Foundation

/// Static config. The Firebase web API key and project id are public
/// (see firebase-config.js — "safe to commit: access is controlled by
/// firestore.rules, not by hiding this file"), so they live in the repo.
///
/// The PIN is the real secret and is NEVER committed: it is injected at
/// build time from `Local.xcconfig` (gitignored) into each target's
/// Info.plist as `TDEEPin`, and read back here at runtime.
enum TDEEConfig {
    static let projectId = "tdee-521a9"
    static let apiKey = "AIzaSyBXOOV51yppPxAFITv9aHAoLK8jauyzbBA"

    /// PIN from Info.plist (via Local.xcconfig). nil/empty/placeholder → not configured.
    static var pin: String? {
        guard let v = info("TDEEPin"), !v.isEmpty, v != "YOUR_PIN" else { return nil }
        return v
    }

    /// Which person's doc to read (default "ton").
    static var person: String {
        let v = info("TDEEPerson") ?? ""
        return v.isEmpty ? "ton" : v
    }

    static var isConfigured: Bool { pin != nil }

    private static func info(_ key: String) -> String? {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

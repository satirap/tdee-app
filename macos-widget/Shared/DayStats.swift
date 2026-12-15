import Foundation

/// Today's numbers for one person, mirroring what the web app stores/shows.
/// `kcal` / `target` come straight from `vault/{pin}/people/{id}.days[today]`
/// (so they match the app exactly); `proteinG` is computed from today's log
/// items with the same `eff()` rule the web app uses.
struct DayStats: Equatable {
    let date: String        // "yyyy-MM-dd" (local, same as the app's todayStr())
    let kcal: Int           // eaten today
    let target: Int         // today's calorie target
    let proteinG: Double    // protein grams eaten today

    var remaining: Int { target - kcal }
    var overTarget: Bool { target > 0 && kcal > target }
    /// 0…1 while under target; >1 once over (used for the overshoot lap).
    var fraction: Double { target > 0 ? Double(kcal) / Double(target) : 0 }

    static let sample = DayStats(date: "2026-12-15", kcal: 1781, target: 2094, proteinG: 94.2)
}

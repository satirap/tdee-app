import Foundation

enum TDEEError: Error, LocalizedError {
    case notConfigured
    case http(Int)
    case server(String)
    case parse
    case network(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "ยังไม่ได้ตั้ง PIN"
        case .http(let c):   return "เซิร์ฟเวอร์ตอบ \(c)"
        case .server(let m): return m
        case .parse:         return "อ่านข้อมูลไม่ได้"
        case .network(let m): return m
        }
    }
}

/// Read-only Firestore REST client. Fetches ONLY what the widget needs via a
/// field mask (`days` + today's `log`), so the payload is ~40 KB instead of
/// the ~2 MB whole document. Never writes.
struct TDEEClient {

    // MARK: today (local date, identical to the web app's todayStr())
    static func todayString(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func makeURL(pin: String, person: String, today: String) -> URL {
        var c = URLComponents(string:
            "https://firestore.googleapis.com/v1/projects/\(TDEEConfig.projectId)/databases/(default)/documents/vault/\(pin)/people/\(person)")!
        c.queryItems = [
            URLQueryItem(name: "key", value: TDEEConfig.apiKey),
            URLQueryItem(name: "mask.fieldPaths", value: "days"),
            URLQueryItem(name: "mask.fieldPaths", value: "log.`\(today)`"),
        ]
        return c.url!
    }

    static func fetch() async throws -> DayStats {
        guard let pin = TDEEConfig.pin else { throw TDEEError.notConfigured }
        let today = todayString()
        let url = makeURL(pin: pin, person: TDEEConfig.person, today: today)

        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: req) }
        catch { throw TDEEError.network(error.localizedDescription) }

        if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
            if let msg = Self.serverMessage(data) { throw TDEEError.server(msg) }
            throw TDEEError.http(http.statusCode)
        }
        return try parse(data: data, today: today)
    }

    // MARK: - Parsing (unit-testable, no network / no Bundle)

    static func parse(data: Data, today: String) throws -> DayStats {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw TDEEError.parse }
        if let msg = serverMessage(data) { throw TDEEError.server(msg) }
        guard let fields = root["fields"] as? [String: Any] else { throw TDEEError.parse }

        let days = mapFields(fields["days"])
        let todayDay = mapFields(days[today])
        let storedKcal = Int(num(todayDay["kcal"]))
        let storedTarget = Int(num(todayDay["target"]))

        // Protein (and a fallback kcal) from today's log, using the app's eff() rule.
        var protein = 0.0
        var kcalCalc = 0.0
        for item in arrayVals(mapFields(fields["log"])[today]) {
            let it = mapFields(item)
            if bool(it["plan"]) { continue }                       // planned lines don't count
            let qty = numOr(it["qty"], 1)
            let pct = numOr(it["pct"], 100)
            let adj = mapFields(it["adj"])
            func keep(_ k: String) -> Double { adj[k] == nil ? 1 : numOr(adj[k], 100) / 100 }
            let q = qty * pct / 100
            let bp = num(it["p"]) * q, bc = num(it["c"]) * q, bf = num(it["f"]) * q
            let cut = bp * (1 - keep("p")) * 4 + bc * (1 - keep("c")) * 4 + bf * (1 - keep("f")) * 9
            protein += bp * keep("p")
            kcalCalc += max(0, num(it["kcal"]) * q - cut)
        }

        let kcal = storedKcal > 0 ? storedKcal : Int(kcalCalc.rounded())
        let target = storedTarget > 0 ? storedTarget : latestTarget(days)
        return DayStats(date: today,
                        kcal: kcal,
                        target: target,
                        proteinG: (protein * 10).rounded() / 10)
    }

    /// Most recent day (<= any) that has a target, used when today has none yet.
    private static func latestTarget(_ days: [String: Any]) -> Int {
        var best = ""
        var val = 0
        for (d, v) in days {
            let t = Int(num(mapFields(v)["target"]))
            if t > 0 && d > best { best = d; val = t }
        }
        return val
    }

    private static func serverMessage(_ data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let err = root["error"] as? [String: Any],
              let msg = err["message"] as? String else { return nil }
        return msg
    }

    // MARK: - Firestore typed-value helpers

    /// Fields dict inside a `{ mapValue: { fields: {...} } }` wrapper.
    static func mapFields(_ v: Any?) -> [String: Any] {
        (((v as? [String: Any])?["mapValue"] as? [String: Any])?["fields"] as? [String: Any]) ?? [:]
    }

    /// Element value-wrappers inside an `{ arrayValue: { values: [...] } }` wrapper.
    static func arrayVals(_ v: Any?) -> [Any] {
        (((v as? [String: Any])?["arrayValue"] as? [String: Any])?["values"] as? [Any]) ?? []
    }

    /// Numeric value from `{ integerValue: "182" }` (REST sends ints as strings) or `{ doubleValue: 6.8 }`.
    static func num(_ v: Any?) -> Double {
        guard let d = v as? [String: Any] else { return 0 }
        if let i = d["integerValue"] {
            if let s = i as? String { return Double(s) ?? 0 }
            if let n = i as? NSNumber { return n.doubleValue }
        }
        if let x = d["doubleValue"] as? NSNumber { return x.doubleValue }
        return 0
    }

    static func numOr(_ v: Any?, _ fallback: Double) -> Double {
        v == nil ? fallback : num(v)
    }

    static func bool(_ v: Any?) -> Bool {
        ((v as? [String: Any])?["booleanValue"] as? Bool) ?? false
    }
}

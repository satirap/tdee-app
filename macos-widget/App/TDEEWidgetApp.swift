import SwiftUI
import WidgetKit

@main
struct TDEEWidgetApp: App {
    var body: some Scene {
        Window("TDEE Widget", id: "main") {
            StatusView()
                .frame(width: 420, height: 440)
        }
        .windowResizability(.contentSize)
    }
}

struct StatusView: View {
    @State private var stats: DayStats?
    @State private var error: String?
    @State private var loading = true

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 2) {
                Text("TDEE Widget").font(.system(size: 22, weight: .bold))
                Text("ต้น · \(TDEEConfig.person)").font(.system(size: 13)).foregroundStyle(.secondary)
            }

            Group {
                if loading {
                    ProgressView("กำลังโหลด…")
                } else if let s = stats {
                    VStack(spacing: 6) {
                        Text("\(s.kcal) / \(s.target) kcal")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                        Text(s.overTarget ? "เกินเป้า \(s.kcal - s.target) kcal" : "เหลือ \(s.remaining) kcal")
                            .foregroundStyle(.secondary)
                        Text("โปรตีนวันนี้ \(s.proteinG == s.proteinG.rounded() ? String(Int(s.proteinG)) : String(format: "%.1f", s.proteinG)) ก.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.orange)
                        Text(error ?? "ไม่มีข้อมูล").multilineTextAlignment(.center)
                        if !TDEEConfig.isConfigured {
                            Text("ตั้ง TDEE_PIN ใน Local.xcconfig แล้ว build ใหม่")
                                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)

            VStack(spacing: 4) {
                Text("เพิ่มวิดเจ็ตได้ที่ศูนย์การแจ้งเตือน (คลิกวันที่/เวลามุมขวาบน) → แก้ไขวิดเจ็ต → ค้นหา \u{201C}TDEE ต้น\u{201D}")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button("โหลดใหม่") { Task { await reload() } }
            }

            Text("v\(BuildInfo.version) · build \(BuildInfo.build)")
                .font(.system(size: 11)).foregroundStyle(.tertiary)
        }
        .padding(20)
        .task { await reload() }
    }

    private func reload() async {
        loading = true; error = nil
        do { stats = try await TDEEClient.fetch(); error = nil }
        catch {
            stats = nil
            self.error = (error as? TDEEError)?.errorDescription ?? error.localizedDescription
        }
        loading = false
        WidgetCenter.shared.reloadAllTimelines()
    }
}

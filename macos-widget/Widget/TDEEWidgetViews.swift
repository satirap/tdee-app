import WidgetKit
import SwiftUI

// Colour wording follows the app: within target = green ("ยังลดอยู่"),
// over target = amber (never red; "พักลด"/"ยังลดอยู่").
private let inTarget = Color(red: 0.20, green: 0.70, blue: 0.42)
private let over = Color(red: 0.95, green: 0.62, blue: 0.16)
private let proteinColor = Color(red: 0.36, green: 0.52, blue: 0.95)

struct TDEEWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TDEEEntry

    var body: some View {
        if let stats = entry.stats {
            switch family {
            case .systemMedium: MediumView(stats: stats, date: entry.date)
            default:            SmallView(stats: stats)
            }
        } else {
            MessageView(text: entry.errorText ?? "ไม่มีข้อมูล")
        }
    }
}

// MARK: - Refresh button (interactive widget, macOS 14+)

private struct RefreshButton: View {
    var labelled = false
    var body: some View {
        Button(intent: RefreshIntent()) {
            if labelled {
                Label("ลองใหม่", systemImage: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
            } else {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Ring

private struct CalorieRing: View {
    let stats: DayStats
    var lineWidth: CGFloat = 12

    var body: some View {
        let frac = stats.fraction
        ZStack {
            Circle().stroke(Color.primary.opacity(0.12), lineWidth: lineWidth)
            // main lap (green), up to the target
            Circle()
                .trim(from: 0, to: min(frac, 1))
                .stroke(inTarget, style: .init(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            // overshoot lap (amber) once over target
            if frac > 1 {
                Circle()
                    .trim(from: 0, to: min(frac - 1, 1))
                    .stroke(over, style: .init(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
    }
}

// MARK: - Small

private struct SmallView: View {
    let stats: DayStats

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                CalorieRing(stats: stats)
                VStack(spacing: 0) {
                    Text("\(stats.kcal)")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.6).lineLimit(1)
                    Text("/ \(stats.target)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            RemainingLabel(stats: stats)
            HStack(spacing: 4) {
                Circle().fill(proteinColor).frame(width: 7, height: 7)
                Text("โปรตีน \(gram(stats.proteinG)) ก.")
                    .font(.system(size: 12, weight: .semibold))
            }
        }
        .padding(4)
        .overlay(alignment: .topTrailing) { RefreshButton().padding(2) }
    }
}

// MARK: - Medium

private struct MediumView: View {
    let stats: DayStats
    let date: Date

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                CalorieRing(stats: stats, lineWidth: 14)
                VStack(spacing: 0) {
                    Text("\(stats.kcal)")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.6).lineLimit(1)
                    Text("kcal").font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            .frame(width: 112, height: 112)

            VStack(alignment: .leading, spacing: 8) {
                Text("ต้น · วันนี้").font(.system(size: 13, weight: .bold))
                Row(label: "เป้าหมาย", value: "\(stats.target) kcal", color: .primary)
                RemainingLabel(stats: stats)
                Row(label: "โปรตีน", value: "\(gram(stats.proteinG)) ก.", color: proteinColor)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Text("อัปเดต \(timeString(date))")
                        .font(.system(size: 10)).foregroundStyle(.tertiary)
                    RefreshButton()
                }
            }
            Spacer(minLength: 0)
        }
        .padding(4)
    }
}

// MARK: - Bits

private struct Row: View {
    let label: String
    let value: String
    let color: Color
    var body: some View {
        HStack {
            Text(label).font(.system(size: 12)).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.system(size: 13, weight: .semibold)).foregroundStyle(color)
        }
    }
}

private struct RemainingLabel: View {
    let stats: DayStats
    var body: some View {
        if stats.overTarget {
            Text("เกินเป้า \(stats.kcal - stats.target) kcal")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(over)
        } else {
            Text("เหลือ \(stats.remaining) kcal")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(inTarget)
        }
    }
}

private struct MessageView: View {
    let text: String
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "fork.knife.circle").font(.system(size: 26)).foregroundStyle(.secondary)
            Text(text).font(.system(size: 12)).multilineTextAlignment(.center).foregroundStyle(.secondary)
            RefreshButton(labelled: true)
        }.padding(8)
    }
}

// MARK: - Format helpers

private func gram(_ g: Double) -> String {
    g == g.rounded() ? String(Int(g)) : String(format: "%.1f", g)
}

private func timeString(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "th_TH"); f.dateFormat = "HH:mm"
    return f.string(from: d)
}

#Preview(as: .systemSmall) { TDEEWidget() } timeline: {
    TDEEEntry(date: .now, stats: .sample, errorText: nil)
    TDEEEntry(date: .now, stats: DayStats(date: "2026-12-15", kcal: 2260, target: 2094, proteinG: 120), errorText: nil)
}

#Preview(as: .systemMedium) { TDEEWidget() } timeline: {
    TDEEEntry(date: .now, stats: .sample, errorText: nil)
}

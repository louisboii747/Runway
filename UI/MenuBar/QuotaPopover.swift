import SwiftUI
import Core
import Services

extension TelemetryStore {
    var dataLabel: String { isDemo ? "Demo data" : "Local telemetry" }
}

extension AgentUsage {
    var percentage: String {
        if remaining > 0 && remaining < 0.1 { return "<0.1" }
        return remaining.formatted(.number.precision(.fractionLength(0...1)))
    }

    func isFast(at now: Date) -> Bool {
        BurnPaceCalculator.estimate(self, at: now)?.runsOutEarly == true
    }
}

@MainActor struct QuotaCards: View {
    let store: TelemetryStore

    var body: some View {
        if store.usages.isEmpty {
            VStack(spacing: 5) {
                Text(store.sources.first?.status.rawValue ?? "Checking for quota data…")
                if !store.isDemo {
                    Text("Run a local agent to update quota data.")
                    if store.mode == .automatic {
                        Text("Demo data is available in the dashboard.")
                    }
                }
            }.frame(maxWidth: .infinity).foregroundStyle(.secondary)
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(store.usages) { row in
                        QuotaCard(row: row, now: store.now)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct QuotaCard: View {
    let row: AgentUsage
    let now: Date

    var body: some View {
        let pace = BurnPaceCalculator.estimate(row, at: now)
        let fast = pace?.runsOutEarly == true
        let tint: Color = fast ? .orange : .teal
        VStack(spacing: 9) {
            Text(row.agent).font(.headline)
            Text(row.window == "7d" ? "Weekly · 7d" : "\(row.window) window").foregroundStyle(.secondary)
            ZStack {
                Circle().stroke(tint.opacity(0.15), lineWidth: 6)
                Circle().trim(from: 0, to: CGFloat(row.remaining / 100))
                    .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(row.percentage)%").font(.title3.bold())
                    Text("left").foregroundStyle(.secondary)
                }
            }.frame(width: 74, height: 74).padding(.vertical, 5)
            Text("Reset in \(row.countdown(at: now))")
            if let pace {
                Text("\(pace.pointsPerHour, specifier: "%.1f") pts/h").fontWeight(.medium)
                Text(fast ? "May run out" : "On pace").foregroundStyle(tint)
            } else {
                Text("Measuring…").frame(height: 36)
            }
        }
        .font(.caption).monospacedDigit()
        .frame(width: 132).padding(.vertical, 14)
        .background(tint.opacity(0.075), in: RoundedRectangle(cornerRadius: 14))
    }
}

@MainActor struct QuotaPopover: View {
    let store: TelemetryStore
    let openDashboard: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Label("Runway", systemImage: "gauge.with.dots.needle.67percent").font(.headline)
                Spacer()
                Text(store.dataLabel).foregroundStyle(.secondary)
            }
            QuotaCards(store: store)
            if let updated = store.updated {
                Text("Updated \(updated, style: .relative) ago").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Button("Open Dashboard", action: openDashboard).buttonStyle(.borderedProminent)
                Spacer()
                Button("Quit Runway") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }.padding(18).frame(width: 458)
    }
}

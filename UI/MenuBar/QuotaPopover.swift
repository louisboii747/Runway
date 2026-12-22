import SwiftUI
import Core
import Services

extension AgentUsage {
    func isFast(at now: Date) -> Bool {
        BurnPaceCalculator.estimate(self, at: now)?.runsOutEarly == true
    }
}

@MainActor struct QuotaCards: View {
    let store: TelemetryStore

    var body: some View {
        if store.usages.isEmpty {
            Text("Waiting for quota data…").foregroundStyle(.secondary)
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
            Text("\(row.window) window").foregroundStyle(.secondary)
            ZStack {
                Circle().stroke(tint.opacity(0.15), lineWidth: 6)
                Circle().trim(from: 0, to: CGFloat(row.remaining / 100))
                    .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(Int(row.remaining))%").font(.title3.bold())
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
                Text("Demo data").foregroundStyle(.secondary)
            }
            QuotaCards(store: store)
            Divider()
            HStack {
                Button("Open Dashboard", action: openDashboard).buttonStyle(.borderedProminent)
                Spacer()
                Button("Quit Runway") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }.padding(18).frame(width: 458)
    }
}

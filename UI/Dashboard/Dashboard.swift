import Charts
import SwiftUI
import Core
import Services

private enum Page: String, CaseIterable, Identifiable {
    case overview = "Overview", audit = "Waste Audit", history = "History", settings = "Settings"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .audit: "magnifyingglass"
        case .history: "chart.xyaxis.line"
        case .settings: "gearshape"
        }
    }
}

@MainActor struct Dashboard: View {
    let store: TelemetryStore
    let refresh: () -> Void
    @State private var selection: Page? = .overview

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $selection) { page in
                Label(page.rawValue, systemImage: page.icon).tag(page)
            }.navigationSplitViewColumnWidth(175)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text((selection ?? .overview).rawValue).font(.largeTitle.bold())
                        Spacer()
                        Text(store.dataLabel).foregroundStyle(.secondary)
                    }
                    switch selection ?? .overview {
                    case .overview:
                        QuotaCards(store: store)
                        if store.usages.contains(where: { BurnPaceCalculator.estimate($0, at: store.now) != nil }) {
                            Text("Burn pace · percentage points per hour").font(.headline)
                            Chart(store.usages) { row in
                                if let pace = BurnPaceCalculator.estimate(row, at: store.now) {
                                    BarMark(x: .value("Points per hour", pace.pointsPerHour),
                                            y: .value("Window", row.id))
                                        .foregroundStyle(pace.runsOutEarly ? Color.orange : Color.teal)
                                }
                            }.frame(height: 120)
                        }
                        sourceHealth
                    case .audit:
                        if store.isDemo {
                            Text("Review contexts over 100k tokens or more than 20k repeated tokens. These are demo heuristics.")
                                .foregroundStyle(.secondary)
                            ForEach(store.usages) { row in
                                if let metric = row.waste {
                                    let flagged = metric.contextTokens > 100000 || metric.repeatedTokens > 20000
                                    GroupBox {
                                        LabeledContent("Context tokens") { Text(metric.contextTokens.formatted()) }
                                        LabeledContent("Repeated tokens") { Text(metric.repeatedTokens.formatted()) }
                                    } label: {
                                        Label(row.agent, systemImage: flagged ? "exclamationmark.triangle" : "checkmark.circle")
                                            .foregroundStyle(flagged ? Color.orange : Color.teal)
                                    }
                                }
                            }
                        } else {
                            ContentUnavailableView("No waste metrics", systemImage: "magnifyingglass",
                                                   description: Text("Local quota reports do not provide waste measurements."))
                        }
                    case .history:
                        Text("Quota used (%) · current reset cycle").font(.headline)
                        Chart {
                            ForEach(store.usages) { row in
                                ForEach(row.history, id: \.time) { sample in
                                    LineMark(x: .value("Time", sample.time), y: .value("Used", sample.used))
                                        .foregroundStyle(by: .value("Window", row.id))
                                }
                            }
                        }.chartYScale(domain: 0...100).frame(height: 310)
                    case .settings:
                        AlertSettings()
                        sourceHealth
                    }
                }.padding(26)
            }
        }.frame(minWidth: 720, minHeight: 480)
    }

    private var sourceHealth: some View {
        GroupBox("Source health") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Picker("Data source", selection: Binding(get: { store.mode }, set: { mode in
                        store.select(mode)
                        refresh()
                    })) {
                        ForEach(SourceMode.allCases, id: \.self) { Text($0.rawValue) }
                    }.pickerStyle(.segmented)
                    Button("Refresh Now", action: refresh)
                }
                ForEach(store.sources) { source in
                    LabeledContent(source.id, value: source.status.rawValue)
                    if let date = source.updated {
                        LabeledContent("Last successful update", value: date.formatted())
                    }
                    if !source.windows.isEmpty {
                        LabeledContent("Detected windows", value: source.windows.joined(separator: " · "))
                    }
                }
                if store.isDemo {
                    Text("Local agent readers are inactive in demo mode.").foregroundStyle(.secondary)
                }
            }.padding(6)
        }
    }
}

private struct AlertSettings: View {
    @AppStorage("resetReady") private var resetReady = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Alert preferences").font(.headline)
            ForEach(AlertThreshold.allCases) { threshold in
                ThresholdToggle(threshold: threshold)
            }
            Toggle("Reset ready", isOn: $resetReady)
            Text("Preferences are saved locally. Notification delivery is disabled in this build.")
                .foregroundStyle(.secondary)
            Divider()
            Toggle("Read-only JSON on \(LocalHTTPServer.host) · coming later", isOn: .constant(false))
                .disabled(true)
        }
    }
}

private struct ThresholdToggle: View {
    let threshold: AlertThreshold
    @AppStorage private var enabled: Bool

    init(threshold: AlertThreshold) {
        self.threshold = threshold
        _enabled = AppStorage(wrappedValue: true, "alert.\(threshold.rawValue)")
    }

    var body: some View {
        Toggle("\(threshold.rawValue)% used", isOn: $enabled)
    }
}

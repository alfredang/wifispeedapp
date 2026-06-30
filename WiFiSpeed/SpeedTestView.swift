import SwiftUI

/// The main speed-test screen: connection badge, live gauge, result cards, and
/// the start button. Saves each completed run to the shared HistoryStore.
struct SpeedTestView: View {
    @ObservedObject var tester: SpeedTester
    @ObservedObject var network: NetworkMonitor
    @ObservedObject var history: HistoryStore

    private var accent: Color {
        switch tester.phase {
        case .upload:   return .green
        case .failed:   return .red
        default:        return .cyan
        }
    }

    private var gaugeValue: Double {
        if tester.isRunning { return tester.liveMbps }
        return tester.downloadMbps ?? 0
    }

    private var gaugeLabel: String {
        switch tester.phase {
        case .download: return "Download"
        case .upload:   return "Upload"
        default:        return tester.phase.label
        }
    }

    var body: some View {
        ZStack {
            backgroundGradient

            VStack(spacing: 28) {
                header

                SpeedGauge(value: gaugeValue, label: gaugeLabel, accent: accent)
                    .padding(.top, 4)

                resultsRow

                if case .failed(let msg) = tester.phase {
                    Text(msg)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Spacer()

                startButton
            }
            .padding()
        }
    }

    private var backgroundGradient: some View {
        LinearGradient(colors: [Color(red: 0.04, green: 0.05, blue: 0.10),
                                Color(red: 0.02, green: 0.02, blue: 0.04)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 10) {
            Text("WiFi Speed")
                .font(.largeTitle.bold())

            HStack(spacing: 8) {
                Image(systemName: network.connection.symbol)
                Text(network.connection.rawValue)
                if network.isExpensive {
                    Text("· metered")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
            .foregroundStyle(network.connection == .none ? .red : .primary)
        }
    }

    // MARK: - Results

    private var resultsRow: some View {
        HStack(spacing: 12) {
            ResultCard(title: "Download", value: tester.downloadMbps,
                       unit: "Mbps", symbol: "arrow.down", tint: .cyan,
                       active: tester.phase == .download)
            ResultCard(title: "Upload", value: tester.uploadMbps,
                       unit: "Mbps", symbol: "arrow.up", tint: .green,
                       active: tester.phase == .upload)
            ResultCard(title: "Ping", value: tester.pingMs,
                       unit: "ms", symbol: "timer", tint: .orange,
                       active: tester.phase == .latency)
        }
    }

    // MARK: - Button

    private var startButton: some View {
        Button {
            Task {
                await tester.start()
                if case .finished = tester.phase {
                    history.add(SpeedResult(
                        date: Date(),
                        downloadMbps: tester.downloadMbps ?? 0,
                        uploadMbps: tester.uploadMbps ?? 0,
                        pingMs: tester.pingMs ?? 0,
                        jitterMs: tester.jitterMs ?? 0,
                        connection: network.connection.rawValue))
                }
            }
        } label: {
            HStack {
                if tester.isRunning {
                    ProgressView().tint(.white)
                    Text(tester.phase.label)
                } else {
                    Image(systemName: tester.hasResults ? "arrow.clockwise" : "play.fill")
                    Text(tester.hasResults ? "Test Again" : "Start Test")
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(network.connection == .none ? AnyShapeStyle(Color.gray)
                                                     : AnyShapeStyle(accent.gradient),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .foregroundStyle(.black)
        }
        .disabled(tester.isRunning || network.connection == .none)
        .padding(.bottom, 8)
    }
}

/// Compact metric card shown in the results row.
struct ResultCard: View {
    let title: String
    let value: Double?
    let unit: String
    let symbol: String
    let tint: Color
    let active: Bool

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(tint)
            Text(value.map { String(format: $0 >= 100 ? "%.0f" : "%.1f", $0) } ?? "—")
                .font(.title3.bold().monospacedDigit())
            Text("\(title) · \(unit)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(active ? tint : .clear, lineWidth: 1.5)
        )
    }
}

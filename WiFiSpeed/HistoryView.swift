import SwiftUI

/// Lists previously saved speed-test results from local storage.
struct HistoryView: View {
    @ObservedObject var history: HistoryStore

    var body: some View {
        NavigationStack {
            Group {
                if history.results.isEmpty {
                    ContentUnavailableView("No Tests Yet",
                                           systemImage: "clock.arrow.circlepath",
                                           description: Text("Run a speed test and it will be saved here."))
                } else {
                    List {
                        ForEach(history.results) { result in
                            HistoryRow(result: result)
                        }
                        .onDelete { offsets in
                            offsets.map { history.results[$0] }.forEach(history.delete)
                        }
                    }
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !history.results.isEmpty {
                        Button("Clear", role: .destructive) { history.clear() }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct HistoryRow: View {
    let result: SpeedResult

    private static let dateFormat: Date.FormatStyle =
        .dateTime.month().day().hour().minute()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(result.date, format: HistoryRow.dateFormat)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Label(result.connection, systemImage: "wifi")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 18) {
                metric("arrow.down", result.downloadMbps, "Mbps", .cyan)
                metric("arrow.up", result.uploadMbps, "Mbps", .green)
                metric("timer", result.pingMs, "ms", .orange)
            }
        }
        .padding(.vertical, 4)
    }

    private func metric(_ symbol: String, _ value: Double, _ unit: String, _ tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).foregroundStyle(tint).font(.caption)
            Text(String(format: value >= 100 ? "%.0f" : "%.1f", value))
                .font(.subheadline.bold().monospacedDigit())
            Text(unit).font(.caption2).foregroundStyle(.secondary)
        }
    }
}

import SwiftUI

/// About tab — app description, developer card (Tertiary Infotech), and version.
struct AboutView: View {
    @Environment(\.openURL) private var openURL

    private let developer = "Tertiary Infotech Academy Pte. Ltd."
    private let developerURL = URL(string: "https://www.tertiaryinfotech.com")!

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("WiFi Speed")
                            .font(.title2.bold())
                        Text("Measure your Wi-Fi and cellular download, upload, and ping using Cloudflare's global speed-test network. Every result is saved locally on your device.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("Developer") {
                    Button {
                        openURL(developerURL)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(developer)
                                    .foregroundStyle(.primary)
                                Text("tertiaryinfotech.com")
                                    .font(.caption)
                                    .foregroundStyle(.cyan)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Data Source") {
                    Button {
                        openURL(URL(string: "https://speed.cloudflare.com")!)
                    } label: {
                        HStack {
                            Text("Cloudflare Speed Test")
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.right.square")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(version).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("About")
        }
        .preferredColorScheme(.dark)
    }
}

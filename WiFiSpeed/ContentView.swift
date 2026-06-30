import SwiftUI

/// Root container: a bottom tab bar hosting Test, History, Feedback, and About.
struct ContentView: View {
    @StateObject private var tester = SpeedTester()
    @StateObject private var network = NetworkMonitor()
    @StateObject private var history = HistoryStore()

    var body: some View {
        TabView {
            SpeedTestView(tester: tester, network: network, history: history)
                .tabItem { Label("Test", systemImage: "speedometer") }

            HistoryView(history: history)
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }

            FeedbackView()
                .tabItem { Label("Feedback", systemImage: "bubble.left.and.bubble.right") }

            AboutView()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .tint(.cyan)
    }
}

#Preview {
    ContentView().preferredColorScheme(.dark)
}

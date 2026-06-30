import SwiftUI

/// Feedback tab — a Title and Message field plus a button that opens WhatsApp
/// to the Tertiary Infotech number with the composed text pre-filled.
struct FeedbackView: View {
    @Environment(\.openURL) private var openURL
    @State private var title = ""
    @State private var message = ""

    private let whatsAppNumber = "6588666375"   // +65 8866 6375

    private var canSend: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("We'd love your feedback")
                        .font(.title3.bold())
                        .listRowBackground(Color.clear)
                }

                Section("Title") {
                    TextField("Subject", text: $title)
                }

                Section("Message") {
                    TextField("Tell us what you think…", text: $message, axis: .vertical)
                        .lineLimit(4...8)
                }

                Section {
                    Button(action: send) {
                        Label("Send via WhatsApp", systemImage: "paperplane.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!canSend)
                }
            }
            .navigationTitle("Feedback")
        }
        .preferredColorScheme(.dark)
    }

    private func send() {
        var body = ""
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let m = message.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { body += "*\(t)*\n" }
        body += m

        let encoded = body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "https://wa.me/\(whatsAppNumber)?text=\(encoded)") {
            openURL(url)
        }
    }
}

import SwiftUI

/// A circular speedometer-style gauge that maps a Mbps value onto a 270° arc
/// using a perceptual (square-root) scale so low speeds remain readable.
struct SpeedGauge: View {
    var value: Double          // current Mbps
    var maxValue: Double = 300 // arc full-scale
    var label: String
    var accent: Color

    private let span: Double = 0.75   // fraction of circle used (270°)

    private var fraction: Double {
        guard maxValue > 0 else { return 0 }
        let f = sqrt(min(value, maxValue) / maxValue)   // perceptual scaling
        return max(0, min(1, f))
    }

    var body: some View {
        ZStack {
            // Track
            Circle()
                .trim(from: 0, to: span)
                .stroke(Color.white.opacity(0.08),
                        style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .rotationEffect(.degrees(135))

            // Progress
            Circle()
                .trim(from: 0, to: span * fraction)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [accent.opacity(0.6), accent]),
                        center: .center,
                        startAngle: .degrees(135),
                        endAngle: .degrees(135 + 270 * fraction)
                    ),
                    style: StrokeStyle(lineWidth: 18, lineCap: .round)
                )
                .rotationEffect(.degrees(135))
                .shadow(color: accent.opacity(0.5), radius: 8)
                .animation(.easeOut(duration: 0.15), value: fraction)

            VStack(spacing: 2) {
                Text(value, format: .number.precision(.fractionLength(value >= 100 ? 0 : 1)))
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: value))
                Text("Mbps")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Text(label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(accent)
                    .padding(.top, 4)
            }
        }
        .frame(width: 260, height: 260)
    }
}

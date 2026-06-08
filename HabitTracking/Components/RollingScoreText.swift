import SwiftUI

/// Animated number counter that "rolls" from the previous value to the new one.
/// Mirrors the Android `RollingScoreText` composable used in the top scoreboard.
struct RollingScoreText: View {
    let value: Int
    var font: Font = .system(size: 26, weight: .bold)
    var color: Color = .white

    @State private var displayed: Int = 0
    @State private var animTask: Task<Void, Never>? = nil

    var body: some View {
        Text("\(displayed)")
            .font(font)
            .foregroundColor(color)
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(displayed)))
            .onAppear { displayed = value }
            .onChange(of: value) { _, newValue in
                animate(to: newValue)
            }
    }

    private func animate(to target: Int) {
        animTask?.cancel()
        animTask = Task { @MainActor in
            let start = displayed
            guard target != start else { return }
            let diff = abs(target - start)
            let steps = max(8, min(24, diff / 3))
            let stepDelay: UInt64 = 30_000_000 // 30 ms
            for i in 1...steps {
                if Task.isCancelled { return }
                let p = Double(i) / Double(steps)
                let interp = Int(Double(start) + (Double(target) - Double(start)) * p)
                withAnimation(.easeOut(duration: 0.03)) {
                    displayed = interp
                }
                try? await Task.sleep(nanoseconds: stepDelay)
            }
            displayed = target
        }
    }
}

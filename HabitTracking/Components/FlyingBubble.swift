import SwiftUI

/// One "+N" bubble flying from a start position toward the scoreboard.
struct FlyingBubbleData: Identifiable {
    let id = UUID()
    let value: Int
    let startPos: CGPoint
    let targetPos: CGPoint
    /// Called once the bubble arrives at the target. The host should apply
    /// the visible score bump here so the counter "lands" the bubble.
    let onArrive: () -> Void
}

struct FlyingBubble: View {
    let data: FlyingBubbleData
    var onDismiss: () -> Void

    @State private var progress: Double = 0

    var body: some View {
        let x = lerp(data.startPos.x, data.targetPos.x, progress)
        let y = lerp(data.startPos.y, data.targetPos.y, progress)
        let scale: CGFloat = progress < 0.5 ? 1.0 : 1.0 - (CGFloat(progress) - 0.5) * 0.6
        let opacity: Double = progress < 0.75 ? 1.0 : max(0, 1 - (progress - 0.75) / 0.25)

        Text("+\(data.value)")
            .font(.system(size: 16, weight: .heavy))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Capsule().fill(LinearGradient.primaryHorizontal))
            .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
            .scaleEffect(scale)
            .opacity(opacity)
            .position(x: x, y: y)
            .task {
                withAnimation(.easeIn(duration: 0.65)) { progress = 1.0 }
                try? await Task.sleep(nanoseconds: 600_000_000)
                data.onArrive()
                try? await Task.sleep(nanoseconds: 150_000_000)
                onDismiss()
            }
    }
}

private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: Double) -> CGFloat {
    a + (b - a) * CGFloat(t)
}

// MARK: - Scoreboard position propagation

/// PreferenceKey for the global-coordinate center of the points counter.
/// Read by the parent so the FlyingBubble has a target to fly to.
struct ScoreboardPositionKey: PreferenceKey {
    static var defaultValue: CGPoint = .zero
    static func reduce(value: inout CGPoint, nextValue: () -> CGPoint) {
        let v = nextValue()
        if v != .zero { value = v }
    }
}

/// PreferenceKey for the bubble container's frame, in the same global space as
/// [ScoreboardPositionKey] — the bubble's start point and its fallback target
/// are derived from this frame, so the two must be measured alike.
struct ContainerFrameKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let v = nextValue()
        if v != .zero { value = v }
    }
}

extension View {
    /// Attach to the root container so its global frame propagates up. Measured
    /// rather than taken from the screen, so it stays correct wherever the app
    /// does not own the whole display.
    func reportingContainerFrame() -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: ContainerFrameKey.self,
                    value: proxy.frame(in: .global)
                )
            }
        )
    }

    /// Attach to the points counter so its position propagates up via preference.
    func reportingScoreboardPosition() -> some View {
        background(
            GeometryReader { proxy in
                let frame = proxy.frame(in: .global)
                Color.clear.preference(
                    key: ScoreboardPositionKey.self,
                    value: CGPoint(x: frame.midX, y: frame.midY)
                )
            }
        )
    }
}

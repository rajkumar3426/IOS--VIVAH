import SwiftUI

/// Bottom-floating, auto-dismissing message overlay. SwiftUI equivalent of
/// Android's `Toast.makeText(...).show()` — used for transient validation and
/// failure messages that shouldn't block the user with a modal alert.
struct ToastModifier: ViewModifier {
    @Binding var message: String?
    var duration: TimeInterval = 2.3

    func body(content: Content) -> some View {
        ZStack(alignment: .bottom) {
            content
            if let t = message {
                Text(t)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Capsule().fill(Color.black.opacity(0.85)))
                    .padding(.bottom, 32)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: t) {
                        try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
                        withAnimation(.easeOut(duration: 0.25)) { message = nil }
                    }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: message)
    }
}

extension View {
    func toast(message: Binding<String?>, duration: TimeInterval = 2.3) -> some View {
        modifier(ToastModifier(message: message, duration: duration))
    }
}

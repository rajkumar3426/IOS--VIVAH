import SwiftUI

private let useGreen      = Color(red: 0x2E / 255.0, green: 0x7D / 255.0, blue: 0x32 / 255.0)
private let useGreenLight = Color(red: 0x66 / 255.0, green: 0xBB / 255.0, blue: 0x6A / 255.0)
private let cancelRed     = Color(red: 0xD3 / 255.0, green: 0x2F / 255.0, blue: 0x2F / 255.0)
private let cancelRedLight = Color(red: 0xEF / 255.0, green: 0x53 / 255.0, blue: 0x50 / 255.0)

/// Confirmation popup shown when the server reports the user has missed days.
/// Cannot be dismissed by tap-outside or back.
///
/// When availableLifeLine > 0, user must explicitly choose Use or Cancel.
/// When availableLifeLine == 0, a "Streak Missed / contact administrator"
/// variant is shown with no buttons (admin must intervene server-side).
struct LifelineConfirmDialog: View {
    let data: LifelinePopupData
    var onUse: () -> Void
    var onCancel: () -> Void

    @State private var pulse: Bool = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()

            VStack(spacing: 0) {
                // Header band with a pulsing heart
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 1.0, green: 0.92, blue: 0.93),
                            Color(red: 0.99, green: 0.89, blue: 0.93)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    Image(systemName: "heart.fill")
                        .resizable()
                        .frame(width: 56, height: 56)
                        .foregroundColor(cancelRed)
                        .scaleEffect(pulse ? 1.10 : 0.85)
                        .animation(
                            .easeInOut(duration: 0.55).repeatForever(autoreverses: true),
                            value: pulse
                        )
                }
                .frame(maxWidth: .infinity)
                .frame(height: 96)

                if data.availableLifeLine > 0 {
                    VStack(spacing: 12) {
                        Text("Don't break your streak!")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Color(white: 0.13))

                        Text("You missed \(data.daysMissed) day(s) since your last submission on \(data.lastSubmitDate).")
                            .font(.system(size: 14))
                            .foregroundColor(Color(white: 0.33))
                            .multilineTextAlignment(.center)

                        HStack(spacing: 8) {
                            Image(systemName: "heart.fill")
                                .resizable()
                                .frame(width: 18, height: 18)
                                .foregroundColor(useGreen)
                            Text("Lifelines available: \(data.availableLifeLine)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(useGreen)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color(red: 0.94, green: 0.97, blue: 0.91)))

                        Text("Will you use a lifeline to keep your streak alive? Otherwise, your strike will restart from 0.")
                            .font(.system(size: 14))
                            .foregroundColor(Color(white: 0.20))
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)

                        HStack(spacing: 12) {
                            Button(action: onCancel) {
                                HStack(spacing: 8) {
                                    Image(systemName: "heart.slash.fill")
                                        .resizable().frame(width: 18, height: 18)
                                        .foregroundColor(cancelRed)
                                    Text("Cancel")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(cancelRed)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(cancelRed.opacity(0.6), lineWidth: 1.2)
                                )
                            }

                            Button(action: onUse) {
                                HStack(spacing: 8) {
                                    Image(systemName: "heart.fill")
                                        .resizable().frame(width: 18, height: 18)
                                        .foregroundColor(.white)
                                    Text("Use")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(useGreen)
                                )
                            }
                        }
                        .padding(.top, 8)
                    }
                    .padding(24)
                } else {
                    VStack(spacing: 12) {
                        Text("Streak Missed")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Color(white: 0.13))

                        Text("You missed your streak and you don't have any lifelines left. Please contact the administrator to continue.")
                            .font(.system(size: 14))
                            .foregroundColor(Color(white: 0.33))
                            .multilineTextAlignment(.center)
                    }
                    .padding(24)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 24).fill(Color.white)
            )
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
            .padding(.horizontal, 24)
            .onAppear { pulse = true }
        }
    }
}

/// Full-screen overlay that plays a one-shot heart animation and then invokes
/// `onFinished`. The host should remove this overlay when `onFinished` fires.
struct HeartResultOverlay: View {
    let success: Bool
    var onFinished: () -> Void

    @State private var scale: CGFloat = 0
    @State private var rotation: Double = 0
    @State private var alphaVal: Double = 1

    private var tint: Color { success ? useGreen : cancelRed }
    private var icon: String { success ? "heart.fill" : "heart.slash.fill" }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55 * alphaVal).ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.10 * alphaVal))
                        .frame(width: 160, height: 160)
                    Image(systemName: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 110, height: 110)
                        .foregroundColor(tint)
                        .scaleEffect(scale)
                        .rotationEffect(.degrees(rotation))
                        .opacity(alphaVal)
                }
                Text(success ? "Streak saved!" : "Streak lost")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white.opacity(alphaVal))
            }
        }
        // Swallow taps
        .contentShape(Rectangle())
        .onTapGesture { }
        .task { await runSequence() }
    }

    @MainActor
    private func runSequence() async {
        // Phase 1: pop in
        scale = 0
        rotation = 0
        alphaVal = 1
        withAnimation(.interpolatingSpring(stiffness: 80, damping: 8)) {
            scale = 1.4
        }
        try? await Task.sleep(nanoseconds: 280_000_000)

        if success {
            withAnimation(.easeInOut(duration: 0.22)) { scale = 1.1 }
        } else {
            // Shake: small alternating rotation
            for r in [-15.0, 15.0, -10.0, 10.0, 0.0] {
                withAnimation(.easeInOut(duration: 0.08)) { rotation = r }
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
            withAnimation(.easeInOut(duration: 0.22)) { scale = 1.0 }
        }
        try? await Task.sleep(nanoseconds: 450_000_000)

        // Phase 3: fade out
        withAnimation(.easeOut(duration: 0.28)) { alphaVal = 0 }
        try? await Task.sleep(nanoseconds: 290_000_000)

        onFinished()
    }
}

import SwiftUI

/// Full-screen overlay that plays the `habit` GIF while a submission is in flight.
/// Mirrors the Android submit-progress dialog (R.drawable.habit + "Submitting Proof…").
struct SubmittingOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()

            VStack(spacing: 0) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .scaleEffect(1.6)
                    .frame(width: 180, height: 180)

                Spacer().frame(height: 24)

                Text("Submitting Proof...")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(.white)

                Text("Please wait a moment")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.7))
                    .padding(.top, 8)
                    .multilineTextAlignment(.center)
            }
            .padding(32)
        }
        // Swallow all touches so the user can't dismiss or tap behind.
        .contentShape(Rectangle())
        .onTapGesture { /* swallow */ }
        .transition(.opacity)
    }
}

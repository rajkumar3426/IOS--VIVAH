import SwiftUI

/// Sits between login and the task grid: the user picks Daily or Weekly, and the
/// matching list is fetched here so the task screen opens with data already in
/// hand rather than an empty grid. The spinner covers that fetch.
struct TaskModeScreen: View {
    var onModeReady: () -> Void

    @State private var repo = Repository.shared
    @State private var loadingMode: TaskMode?
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                Text("Hello, \(repo.cachedProfile?.userName ?? repo.loggedInUser?.userName ?? "")")
                    .font(.system(size: 15))
                    .foregroundColor(.secondary)

                Spacer().frame(height: 6)

                Text("What would you like to see?")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(.darkBlue)
                    .multilineTextAlignment(.center)

                Spacer().frame(height: 32)

                ModeCard(
                    title: "Daily Tasks",
                    subtitle: "Wake up, walking, to-do, learning — today's habits",
                    systemImage: "arrow.clockwise",
                    isLoading: loadingMode == .daily,
                    isEnabled: loadingMode == nil
                ) {
                    choose(.daily)
                }

                Spacer().frame(height: 18)

                ModeCard(
                    title: "Weekly Tasks",
                    subtitle: "Public speaking, rider & racer — this week's habits",
                    systemImage: "calendar",
                    isLoading: loadingMode == .weekly,
                    isEnabled: loadingMode == nil
                ) {
                    choose(.weekly)
                }

                if let errorMessage = errorMessage {
                    Spacer().frame(height: 20)
                    Text(errorMessage)
                        .font(.system(size: 13))
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                }

                Spacer()
            }
            .padding(.horizontal, 24)
        }
    }

    private func choose(_ mode: TaskMode) {
        guard loadingMode == nil, let user = repo.loggedInUser else { return }
        loadingMode = mode
        errorMessage = nil

        Task { @MainActor in
            repo.taskMode = mode
            let (profile, tasks) = await repo.fetchApiData(
                userName: user.userName,
                password: user.password
            )
            loadingMode = nil
            if tasks.isEmpty && profile == nil {
                errorMessage = "Could not load the task list. Please try again."
            } else {
                onModeReady()
            }
        }
    }
}

private struct ModeCard: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let isLoading: Bool
    let isEnabled: Bool
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(LinearGradient.primaryHorizontal)
                        .frame(width: 52, height: 52)
                        .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                    if isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: systemImage)
                            .resizable().scaledToFit()
                            .frame(width: 26, height: 26)
                            .foregroundColor(.white)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundColor(.primary)
                    Text(isLoading ? "Loading…" : subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primaryBlue)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.primaryBlue.opacity(0.15), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled || isLoading ? 1 : 0.45)
        .animation(.easeInOut(duration: 0.2), value: isEnabled)
    }
}

#Preview {
    TaskModeScreen(onModeReady: {})
}

import SwiftUI

struct ContentView: View {
    /// Login -> Daily/Weekly picker -> task grid. The picker is its own phase so
    /// backing out of the grid returns there instead of dropping the user out to
    /// the login form.
    private enum Phase {
        case auth, mode, tasks
    }

    @State private var repo = Repository.shared
    @State private var phase: Phase = .auth

    var body: some View {
        Group {
            switch phase {
            case .auth:
                AuthScreen(onLoginSuccess: { go(to: .mode) })
                    .transition(.opacity)
            case .mode:
                TaskModeScreen(onModeReady: { go(to: .tasks) })
                    .transition(.opacity)
            case .tasks:
                UserScreen(
                    onLogout: {
                        repo.logout()
                        go(to: .auth)
                    },
                    onSwitchMode: { go(to: .mode) }
                )
                .transition(.opacity)
            }
        }
        .onAppear {
            if repo.loggedInUser != nil { phase = .mode }
        }
    }

    private func go(to next: Phase) {
        withAnimation(.easeInOut(duration: 0.25)) { phase = next }
    }
}

#Preview {
    ContentView()
}

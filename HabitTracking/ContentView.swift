import SwiftUI

struct ContentView: View {
    @State private var repo = Repository.shared
    @State private var isLoggedIn = false

    var body: some View {
        Group {
            if isLoggedIn {
                UserScreen(onLogout: {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        isLoggedIn = false
                    }
                })
                .transition(.opacity)
            } else {
                AuthScreen(onLoginSuccess: {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        isLoggedIn = true
                    }
                })
                .transition(.opacity)
            }
        }
        .onAppear {
            isLoggedIn = (repo.loggedInUser != nil)
        }
    }
}

#Preview {
    ContentView()
}

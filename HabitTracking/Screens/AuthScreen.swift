import SwiftUI

struct AuthScreen: View {
    var onLoginSuccess: () -> Void

    @State private var username: String = ""
    @State private var password: String = ""
    @State private var passwordVisible: Bool = false
    @State private var isLoading: Bool = false
    @State private var toastMessage: String?

    @State private var repo = Repository.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            backgroundView.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    Image("logo_vibha")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .frame(height: 120)
                        .padding(.bottom, 16)

                    Text("Welcome Back")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(colorScheme == .dark ? .white : .black)
                        .padding(.bottom, 16)

                    TextField("Username", text: $username)
                        .textContentType(.username)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                        )

                    HStack {
                        Group {
                            if passwordVisible {
                                TextField("Password", text: $password)
                            } else {
                                SecureField("Password", text: $password)
                            }
                        }
                        .textContentType(.password)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)

                        Button {
                            passwordVisible.toggle()
                        } label: {
                            Image(systemName: passwordVisible ? "eye" : "eye.slash")
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                    )

                    Button(action: doLogin) {
                        ZStack {
                            LinearGradient.primaryHorizontal
                                .cornerRadius(16)
                            if isLoading {
                                ProgressView().tint(.white)
                            } else {
                                Text("LOGIN")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(height: 56)
                    }
                    .disabled(isLoading)
                    .padding(.top, 16)

                    Text("Don't have an account? Contact Administrator")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .padding(.top, 8)
                        .lineLimit(1)
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 32)
                        .fill(colorScheme == .dark ? Color(white: 0.12) : Color.white)
                        .shadow(color: .black.opacity(0.08), radius: 16, x: 0, y: 6)
                )
                .padding(.horizontal, 24)
                .padding(.vertical, 48)
            }
        }
        .toast(message: $toastMessage)
    }

    @ViewBuilder
    private var backgroundView: some View {
        if colorScheme == .dark {
            LinearGradient.darkBackground
        } else {
            Color(uiColor: .systemBackground)
        }
    }

    private func doLogin() {
        guard !isLoading else { return }
        isLoading = true

        let u = username.trimmingCharacters(in: .whitespaces)
        let p = password.trimmingCharacters(in: .whitespaces)

        Task {
            let resp = await repo.performLogin(userName: u, password: p)
            isLoading = false
            if resp.status == 0 {
                onLoginSuccess()
            } else {
                toastMessage = resp.message
            }
        }
    }
}

#Preview {
    AuthScreen(onLoginSuccess: {})
}

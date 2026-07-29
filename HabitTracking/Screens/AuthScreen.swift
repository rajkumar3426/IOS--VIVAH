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

    @FocusState private var usernameFocused: Bool
    @FocusState private var passwordFocused: Bool

    var body: some View {
        ZStack {
            backgroundView.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    Image("logo_vibha")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .frame(height: 96)
                        .padding(.bottom, 8)

                    Text("Welcome Back")
                        .font(.system(size: 26, weight: .heavy))
                        .foregroundColor(colorScheme == .dark ? .white : .black)

                    Text("Sign in to continue your journey")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .padding(.bottom, 8)

                    HStack(spacing: 10) {
                        Image(systemName: "person.fill")
                            .foregroundColor(usernameFocused ? .primaryBlue : .gray)
                            .frame(width: 20)

                        TextField("Username", text: $username)
                            .textContentType(.username)
                            .autocorrectionDisabled(true)
                            .textInputAutocapitalization(.never)
                            .focused($usernameFocused)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                usernameFocused ? Color.primaryBlue : Color.gray.opacity(0.4),
                                lineWidth: usernameFocused ? 1.5 : 1
                            )
                    )

                    HStack(spacing: 10) {
                        Image(systemName: "lock.fill")
                            .foregroundColor(passwordFocused ? .primaryBlue : .gray)
                            .frame(width: 20)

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
                        .focused($passwordFocused)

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
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                passwordFocused ? Color.primaryBlue : Color.gray.opacity(0.4),
                                lineWidth: passwordFocused ? 1.5 : 1
                            )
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
                    .padding(.top, 8)

                    HStack(spacing: 0) {
                        Text("Don't have an account? ")
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                        Text("Contact Administrator")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.primaryBlue)
                    }
                    .lineLimit(1)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 32)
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

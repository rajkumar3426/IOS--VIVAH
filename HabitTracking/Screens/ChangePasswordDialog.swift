import SwiftUI

/// Change-password form. Mirrors Android `ChangePasswordDialog`.
///
/// The current password is collected for confirmation only — the server does
/// not verify it (see `Repository.changePassword`), so it is validated locally
/// against the new value and never sent.
struct ChangePasswordDialog: View {
    let userName: String
    var onDismiss: () -> Void

    @State private var repo = Repository.shared

    @State private var current: String = ""
    @State private var newPass: String = ""
    @State private var confirm: String = ""
    @State private var currentVisible: Bool = false
    @State private var newVisible: Bool = false
    @State private var isSubmitting: Bool = false
    @State private var error: String?
    @State private var toastMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(spacing: 12) {
                    PasswordField(
                        value: $current,
                        label: "Current Password",
                        visible: $currentVisible
                    )
                    PasswordField(
                        value: $newPass,
                        label: "New Password",
                        visible: $newVisible
                    )
                    PasswordField(
                        value: $confirm,
                        label: "Confirm New Password",
                        visible: $newVisible
                    )

                    if let error {
                        Text(error)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(red: 0xE5 / 255.0, green: 0x39 / 255.0, blue: 0x35 / 255.0))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Spacer().frame(height: 8)

                    HStack(spacing: 12) {
                        Button {
                            guard !isSubmitting else { return }
                            onDismiss()
                        } label: {
                            Text("Cancel")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)

                        Button(action: submit) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.primaryBlue)
                                if isSubmitting {
                                    ProgressView().tint(.white)
                                } else {
                                    Text("Update")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.white)
                                }
                            }
                            .frame(height: 48)
                        }
                        .buttonStyle(.plain)
                        .disabled(isSubmitting)
                    }
                }
                .padding(24)
            }
        }
        .interactiveDismissDisabled(isSubmitting)
        .toast(message: $toastMessage)
    }

    // MARK: - Header band

    @ViewBuilder
    private var header: some View {
        ZStack {
            LinearGradient.primaryHorizontal

            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.2))
                        .frame(width: 56, height: 56)
                    Image(systemName: "lock.fill")
                        .resizable().scaledToFit()
                        .frame(width: 28, height: 28)
                        .foregroundColor(.white)
                }
                Text("Change Password")
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundColor(.white)
            }
            .padding(.vertical, 22)
        }
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Submit

    private func submit() {
        error = {
            if current.isEmpty || newPass.isEmpty || confirm.isEmpty {
                return "Please fill in all fields"
            }
            if newPass.count < 4 {
                return "New password must be at least 4 characters"
            }
            if newPass != confirm {
                return "New passwords do not match"
            }
            if newPass == current {
                return "New password must be different"
            }
            return nil
        }()

        guard error == nil else { return }

        isSubmitting = true
        Task {
            let res = await repo.changePassword(userName: userName, newPassword: newPass)
            isSubmitting = false
            if res.status == 0 {
                toastMessage = res.message.nonBlank ?? "Password changed successfully"
                // Let the toast land before the sheet slides away.
                try? await Task.sleep(nanoseconds: 900_000_000)
                onDismiss()
            } else {
                error = res.message.nonBlank ?? "Could not change password"
            }
        }
    }
}

// MARK: - PasswordField

private struct PasswordField: View {
    @Binding var value: String
    let label: String
    @Binding var visible: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .foregroundColor(.primaryBlue)
                .frame(width: 20)

            Group {
                if visible {
                    TextField(label, text: $value)
                } else {
                    SecureField(label, text: $value)
                }
            }
            .autocorrectionDisabled(true)
            .textInputAutocapitalization(.never)

            Button {
                visible.toggle()
            } label: {
                Image(systemName: visible ? "eye" : "eye.slash")
                    .foregroundColor(.gray)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.gray.opacity(0.4), lineWidth: 1)
        )
    }
}

#Preview {
    ChangePasswordDialog(userName: "sathya", onDismiss: {})
}

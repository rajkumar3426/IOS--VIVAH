import SwiftUI

/// Profile tab — avatar + name + level badge + email, Personal Information
/// card, and an Account & Security card (change password / logout).
struct ProfileTab: View {
    let profile: LoginData
    var onLogout: () -> Void = {}

    @State private var repo = Repository.shared
    @State private var showChangePassword: Bool = false
    @State private var showLogoutConfirm: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                Spacer().frame(height: 10)
                personalInfoCard
                Spacer().frame(height: 16)
                accountSecurityCard
                Spacer().frame(height: 32)
            }
        }
        .alert("Logout", isPresented: $showLogoutConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Logout", role: .destructive) {
                // Notify the server (action = logout) and clear the local
                // session before returning to auth. We omit loginUserId since
                // the app tracks member id, not tbl_login_users id — the
                // server still destroys its session and returns success.
                Task {
                    await repo.logoutRemote()
                    onLogout()
                }
            }
        } message: {
            Text("Are you sure you want to sign out?")
        }
        .sheet(isPresented: $showChangePassword) {
            ChangePasswordDialog(userName: profile.userName) {
                showChangePassword = false
            }
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: - Hero header

    @ViewBuilder
    private var hero: some View {
        VStack(spacing: 0) {
            // Avatar
            ZStack {
                Circle()
                    .fill(Color.white)
                    .frame(width: 124, height: 124)
                    .overlay(
                        Circle()
                            .strokeBorder(LinearGradient.primaryHorizontal, lineWidth: 3)
                    )
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                ZStack {
                    Circle()
                        .fill(LinearGradient.primaryHorizontal)
                        .frame(width: 110, height: 110)
                    Text(String(profile.userName.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
                        .font(.system(size: 52, weight: .heavy))
                        .foregroundColor(.white)
                }
            }

            Spacer().frame(height: 14)

            Text(profile.userName)
                .font(.system(size: 24, weight: .heavy))
                .multilineTextAlignment(.center)

            Spacer().frame(height: 8)

            HStack(spacing: 6) {
                Image(systemName: "star.fill")
                    .resizable().scaledToFit().frame(width: 14, height: 14)
                    .foregroundColor(.primaryBlue)
                Text("Level \(profile.levelNumber)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.primaryBlue)
            }
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(Capsule().fill(Color.primaryBlue.opacity(0.12)))

            if !profile.email.isEmpty {
                Spacer().frame(height: 8)
                Text(profile.email)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(.top, 24)
        .padding(.bottom, 28)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [
                    Color.primaryBlue.opacity(0.18),
                    Color.primaryBlue.opacity(0.04),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    // MARK: - Personal info card

    @ViewBuilder
    private var personalInfoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "person.fill")
                    .foregroundColor(.primaryBlue)
                    .frame(width: 20, height: 20)
                Text("Personal Information")
                    .font(.system(size: 16, weight: .heavy))
            }
            .padding(.bottom, 14)

            InfoChipRow(
                label: "Mobile",
                value: profile.mobileNumber,
                systemImage: "phone.fill",
                accent: .primaryBlue
            )
            Spacer().frame(height: 10)
            InfoChipRow(
                label: "Email",
                value: profile.email,
                systemImage: "envelope.fill",
                accent: .primaryBlue
            )
            Spacer().frame(height: 10)
            InfoChipRow(
                label: "Date of Birth",
                value: profile.dob,
                systemImage: "calendar",
                accent: .primaryBlue
            )
            Spacer().frame(height: 10)
            InfoChipRow(
                label: "Blood Group",
                value: profile.bloodGroup,
                systemImage: "drop.fill",
                accent: .primaryBlue
            )
            Spacer().frame(height: 10)
            InfoChipRow(
                label: "Coach ID",
                value: profile.coachId,
                systemImage: "wrench.and.screwdriver.fill",
                accent: .primaryBlue
            )
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
        .padding(.horizontal, 20)
    }

    // MARK: - Account & Security card

    private static let logoutRed = Color(red: 0xE5 / 255.0, green: 0x39 / 255.0, blue: 0x35 / 255.0)

    @ViewBuilder
    private var accountSecurityCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .foregroundColor(.primaryBlue)
                    .frame(width: 20, height: 20)
                Text("Account & Security")
                    .font(.system(size: 16, weight: .heavy))
            }
            .padding(.bottom, 14)

            ActionRow(
                title: "Change Password",
                subtitle: "Update your account password",
                systemImage: "lock.fill",
                accent: .primaryBlue
            ) {
                showChangePassword = true
            }

            Spacer().frame(height: 10)

            ActionRow(
                title: "Logout",
                subtitle: "Sign out of your account",
                systemImage: "rectangle.portrait.and.arrow.right",
                accent: Self.logoutRed,
                titleColor: Self.logoutRed
            ) {
                showLogoutConfirm = true
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
        .padding(.horizontal, 20)
    }
}

// MARK: - ActionRow

private struct ActionRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let accent: Color
    var titleColor: Color?
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(accent.opacity(0.15))
                        .frame(width: 40, height: 40)
                    Image(systemName: systemImage)
                        .resizable().scaledToFit()
                        .frame(width: 20, height: 20)
                        .foregroundColor(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(titleColor ?? .primary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(titleColor.map { $0.opacity(0.6) } ?? .grayLight)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(accent.opacity(0.06))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - InfoChipRow

struct InfoChipRow: View {
    let label: String
    let value: String
    let systemImage: String
    let accent: Color

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(accent.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: systemImage)
                    .resizable().scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundColor(accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.gray)
                Text(value.isEmpty ? "—" : value)
                    .font(.system(size: 15, weight: .bold))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(accent.opacity(0.05))
        )
    }
}

#Preview {
    ProfileTab(profile: LoginData(
        userId: "U-001", userName: "sathya", mobileNumber: "+91 98765 43210",
        email: "sathya@example.com", dob: "2000-01-15", bloodGroup: "O+",
        coachId: "C-1", levelId: 8, lifeLinePass: 3,
        todayTotalPoints: 40, totalPoints: 200, totalStrikePoints: 7,
        levelName: "Level 8",
        lifelinePopup: nil
    ))
}

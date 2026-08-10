import SwiftUI

/// Profile tab — avatar + name + level badge + email, Personal Information
/// card, and an Account & Security card (change password / logout).
struct ProfileTab: View {
    let profile: LoginData
    var onLogout: () -> Void = {}

    @State private var repo = Repository.shared
    @State private var showChangePassword: Bool = false
    @State private var showLogoutConfirm: Bool = false

    /// Team 4 has no level ladder and login.php serves no personal details, so
    /// their profile shows the habit streak and what the API does give instead.
    private var isTeam4: Bool { profile.teamId == 4 }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                Spacer().frame(height: 10)
                if isTeam4 {
                    standingCard
                    Spacer().frame(height: 14)
                    userInfoCard
                } else {
                    personalInfoCard
                }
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

            /* Team 4 has no level ladder — the badge under the name carries the
               run they are on right now, in days. The lifetime figure sits on
               the User Information card below. */
            if isTeam4 {
                /* Driven by `today_habit_count` — habits completed today, not
                   `streak_count`. The unit still reads "day", which does not
                   match a habit count; the wording is the open question, not
                   the source. */
                StreakBadge(
                    systemImage: "heart.fill",
                    label: "Streak",
                    value: "\(profile.todayHabitCount) day\(profile.todayHabitCount == 1 ? "" : "s")"
                )
            } else {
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
            }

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

    // MARK: - User info card (Team 4)

    /// The three figures a member actually checks, on their own card. Listed
    /// among the identity rows they read as trivia; a rank is the one number on
    /// this screen that changes day to day, so it gets the size to match.
    @ViewBuilder
    private var standingCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardHeader("chart.bar.fill", "Your Standing")

            HStack(spacing: 10) {
                standingTile(
                    systemImage: "rosette",
                    value: rankDisplay(profile.teamRank),
                    caption: "Team Rank"
                )
                standingTile(
                    systemImage: "trophy.fill",
                    value: rankDisplay(profile.overallRank),
                    caption: "Overall Rank"
                )
                // Lifetime figure — the badge under the avatar already carries
                // the run they are on right now.
                standingTile(
                    systemImage: "star.fill",
                    value: "\(profile.totalStreak)",
                    caption: "Total Streak"
                )
            }
        }
        .profileCard()
    }

    /// A rank as the server sends it: a place once one has been computed, and a
    /// literal "-" before that, which reads better as an em dash.
    private func rankDisplay(_ raw: String) -> String {
        guard let place = Int(raw.trimmingCharacters(in: .whitespaces)) else { return "—" }
        return "\(place)"
    }

    @ViewBuilder
    private func standingTile(
        systemImage: String,
        value: String,
        caption: String
    ) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .resizable().scaledToFit()
                .frame(width: 18, height: 18)
                .foregroundColor(.primaryBlue)
            Text(value)
                .font(.system(size: 24, weight: .heavy))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(caption)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.gray)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.primaryBlue.opacity(0.12),
                            Color.primaryBlue.opacity(0.04)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.primaryBlue.opacity(0.15), lineWidth: 1)
        )
    }

    // MARK: - User info card (Team 4)

    /// login.php returns no mobile/email/dob, so a personal-details card would
    /// be nothing but empty rows. Show what the API does give — as a compact
    /// label/value list, since none of it ever changes and an icon tile per row
    /// gave four unchanging facts the weight of a dashboard.
    @ViewBuilder
    private var userInfoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardHeader("person.fill", "User Information")

            let rows = infoRows
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                detailRow(row.label, row.value, isLast: index == rows.count - 1)
            }
        }
        .profileCard()
    }

    private var infoRows: [(label: String, value: String)] {
        var rows: [(label: String, value: String)] = [
            ("Name", profile.userName),
            ("Username", profile.userId),
            ("Team", "Team \(profile.teamId)")
        ]
        // The coach by name, not the id — the id means nothing to the member
        // reading this screen.
        if !profile.coachName.isEmpty {
            rows.append(("Coach", profile.coachName))
        }
        return rows
    }

    @ViewBuilder
    private func detailRow(_ label: String, _ value: String, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(label)
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
                Spacer(minLength: 8)
                Text(value.isEmpty ? "—" : value)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.vertical, 11)

            if !isLast {
                Divider().opacity(0.4)
            }
        }
    }

    // MARK: - Card chrome

    @ViewBuilder
    private func cardHeader(_ systemImage: String, _ title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .foregroundColor(.primaryBlue)
                .frame(width: 20, height: 20)
            Text(title)
                .font(.system(size: 16, weight: .heavy))
        }
        .padding(.bottom, 14)
    }

    // MARK: - Personal info card

    @ViewBuilder
    private var personalInfoCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardHeader("person.fill", "Personal Information")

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
        .profileCard()
    }

    // MARK: - Account & Security card

    private static let logoutRed = Color(red: 0xE5 / 255.0, green: 0x39 / 255.0, blue: 0x35 / 255.0)

    @ViewBuilder
    private var accountSecurityCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardHeader("lock.fill", "Account & Security")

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
        .profileCard()
    }
}

private extension View {
    /// The chrome every card on this screen shares.
    func profileCard() -> some View {
        padding(20)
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

// MARK: - StreakBadge

private struct StreakBadge: View {
    let systemImage: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .resizable().scaledToFit().frame(width: 14, height: 14)
                .foregroundColor(.primaryBlue)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.primaryBlue.opacity(0.75))
            Text(value)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.primaryBlue)
        }
        .padding(.horizontal, 12).padding(.vertical, 5)
        .background(Capsule().fill(Color.primaryBlue.opacity(0.12)))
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

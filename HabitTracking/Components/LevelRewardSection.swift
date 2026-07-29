import SwiftUI

// ---------------------------------------------------------------------------
// Level / Medal / Reward section — driven entirely by the server `data` block
// (levelName, medalName, medalImage, rewardName, rewardImage). When the server
// has nothing to show yet (empty strings), we fall back to an encouraging
// "in progress" placeholder instead of the old hardcoded milestone tree.
// Mirrors Android `LevelRewardSection`.
// ---------------------------------------------------------------------------

struct LevelRewardSection: View {
    let profile: LoginData

    private var hasMedal: Bool  { !profile.medalName.isEmpty  || !profile.medalImage.isEmpty }
    private var hasReward: Bool { !profile.rewardName.isEmpty || !profile.rewardImage.isEmpty }
    private var hasAny: Bool    { hasMedal || hasReward || !profile.levelName.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header
            HStack(spacing: 8) {
                Image(systemName: "star.fill")
                    .foregroundColor(.primaryBlue)
                    .frame(width: 20, height: 20)
                Text("Level & Rewards")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(.darkBlue)
            }
            .padding(.leading, 4)
            .padding(.bottom, 12)

            if hasAny {
                // Current level name (if the server named this level)
                if !profile.levelName.isEmpty {
                    levelNameCard
                    Spacer().frame(height: 14)
                }

                // Medal + Reward tiles (only the ones the server actually sent)
                if hasMedal {
                    RewardBadge(
                        label: "Medal Earned",
                        name: profile.medalName,
                        imageUrl: profile.medalImage,
                        fallbackEmoji: "🏅",
                        accent: Color(red: 0xFB / 255.0, green: 0x8C / 255.0, blue: 0x00 / 255.0)
                    )
                    if hasReward { Spacer().frame(height: 12) }
                }
                if hasReward {
                    RewardBadge(
                        label: "Reward Unlocked",
                        name: profile.rewardName,
                        imageUrl: profile.rewardImage,
                        fallbackEmoji: "🎁",
                        accent: .primaryBlue
                    )
                }
            } else {
                emptyStateCard
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Current level card

    @ViewBuilder
    private var levelNameCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.primaryBlue.opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: "star.fill")
                    .resizable().scaledToFit()
                    .frame(width: 24, height: 24)
                    .foregroundColor(.primaryBlue)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Current Level Name")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                Text(profile.levelName)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundColor(.darkBlue)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.primaryBlue.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.primaryBlue.opacity(0.2), lineWidth: 1)
        )
    }

    // MARK: - Placeholder

    /// Shown while the server has no medal / reward for this user yet
    /// (all fields empty).
    @ViewBuilder
    private var emptyStateCard: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(Color.primaryBlue.opacity(0.12))
                    .frame(width: 72, height: 72)
                Text("🏅").font(.system(size: 34))
            }

            Spacer().frame(height: 14)

            Text("No rewards yet")
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(.darkBlue)

            Spacer().frame(height: 6)

            Text("Keep completing your daily tasks to level up and earn medals and rewards.")
                .font(.system(size: 13))
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .lineSpacing(4)

            Spacer().frame(height: 16)

            Text("\(profile.totalPoints) pts earned so far")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.primaryBlue)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.primaryBlue.opacity(0.12))
                )
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.primaryBlue.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.primaryBlue.opacity(0.15), lineWidth: 1)
        )
    }
}

// MARK: - RewardBadge

private struct RewardBadge: View {
    let label: String
    let name: String
    let imageUrl: String
    let fallbackEmoji: String
    let accent: Color

    /// Medal / reward images are served as bare filenames from the server
    /// (e.g. "1782275528_medal_4.jpg"). Resolve them against the levels upload
    /// folder; absolute URLs and local URIs pass through unchanged so
    /// already-resolved values still work.
    private var resolvedImageUrl: URL? {
        let raw = imageUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") ||
            raw.hasPrefix("file://") || raw.hasPrefix("content://") {
            return URL(string: raw)
        }
        let trimmed = raw.hasPrefix("/") ? String(raw.dropFirst()) : raw
        return URL(string: "https://habit.shadowws.in/admin/uploads/levels/" + trimmed)
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.15))
                    .frame(width: 56, height: 56)

                if let url = resolvedImageUrl {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        case .empty:
                            ProgressView().tint(accent)
                        default:
                            Text(fallbackEmoji).font(.system(size: 28))
                        }
                    }
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
                } else {
                    Text(fallbackEmoji).font(.system(size: 28))
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
                Text(name.isEmpty ? "—" : name)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundColor(.darkBlue)
            }

            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(accent.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(accent.opacity(0.25), lineWidth: 1)
        )
    }
}

#Preview {
    LevelRewardSection(profile: LoginData(
        userId: "1", userName: "sathya", mobileNumber: "9999",
        email: "s@x.com", dob: "2000-01-01", bloodGroup: "O+",
        coachId: "C-1", levelId: 3, lifeLinePass: 3,
        todayTotalPoints: 40, totalPoints: 200, totalStrikePoints: 7,
        levelName: "Level 3", medalName: "Bronze Medal", medalImage: "",
        rewardName: "Profile Frame", rewardImage: "",
        lifelinePopup: nil
    ))
    .padding()
}

import SwiftUI

/// Level tab — gradient hero with Total Points + Level + Strike Points,
/// then LifelineStatCard, then MilestonesSection.
struct LevelTab: View {
    let profile: LoginData

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                heroCard
                Spacer().frame(height: 12)
                LifelineStatCard(count: profile.lifeLinePass)
                Spacer().frame(height: 24)
                MilestonesSection(currentLevel: profile.level)
                Spacer().frame(height: 32)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
    }

    // MARK: - Hero (Total / Level / Strike)

    @ViewBuilder
    private var heroCard: some View {
        VStack(spacing: 0) {
            // Total Points row
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .resizable().scaledToFit().frame(width: 16, height: 16)
                        .foregroundColor(.white)
                    Text("Total Points")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))
                }
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(profile.totalPoints)")
                        .font(.system(size: 24, weight: .heavy))
                        .foregroundColor(.white)
                        .monospacedDigit()
                    Text("pts")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer().frame(height: 12)

            Rectangle()
                .fill(Color.white.opacity(0.25))
                .frame(height: 1)

            Spacer().frame(height: 14)

            // Level + Strike row
            HStack(spacing: 0) {
                statColumn(
                    icon: "star.fill",
                    label: "Your Level",
                    value: "\(profile.level)",
                    suffix: "Lv"
                )

                Rectangle()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: 1, height: 48)

                statColumn(
                    icon: "checkmark.circle.fill",
                    label: "Strike Points",
                    value: "\(profile.totalStrikePoints)",
                    suffix: "pts"
                )
                .padding(.leading, 16)
            }
        }
        .padding(20)
        .background(LinearGradient.primaryHorizontal)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.10), radius: 8, y: 4)
    }

    @ViewBuilder
    private func statColumn(icon: String, label: String, value: String, suffix: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .resizable().scaledToFit().frame(width: 16, height: 16)
                    .foregroundColor(.white)
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
            }
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundColor(.white)
                    .monospacedDigit()
                Text(suffix)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - LifelineStatCard

struct LifelineStatCard: View {
    let count: Int

    private let pink     = Color(red: 0xE9 / 255.0, green: 0x1E / 255.0, blue: 0x63 / 255.0)
    private let pinkDeep = Color(red: 0xAD / 255.0, green: 0x14 / 255.0, blue: 0x57 / 255.0)

    @State private var beat: Bool = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Glassy highlight blob
            Circle()
                .fill(Color.white.opacity(0.55))
                .frame(width: 80, height: 80)
                .offset(x: 18, y: -18)

            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(pink.opacity(0.15))
                        .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 1))
                        .frame(width: 44, height: 44)
                    Image(systemName: "heart.fill")
                        .resizable().scaledToFit().frame(width: 24, height: 24)
                        .foregroundColor(pink)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Available Lifelines")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(pinkDeep.opacity(0.85))

                    if count <= 0 {
                        Text("None left")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(pinkDeep.opacity(0.75))
                    } else {
                        HStack(spacing: 4) {
                            ForEach(0..<min(count, 10), id: \.self) { idx in
                                Image(systemName: "heart.fill")
                                    .resizable().scaledToFit().frame(width: 22, height: 22)
                                    .foregroundColor(pink)
                                    .scaleEffect(staggeredScale(for: idx))
                            }
                        }
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
        .frame(maxWidth: .infinity, minHeight: 96)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 1.00, green: 0.945, blue: 0.961),
                    Color(red: 0.988, green: 0.894, blue: 0.926),
                    Color(red: 1.00, green: 0.839, blue: 0.882)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.7), lineWidth: 1)
        )
        .onAppear {
            withAnimation(.easeInOut(duration: 0.65).repeatForever(autoreverses: true)) {
                beat = true
            }
        }
    }

    private func staggeredScale(for index: Int) -> CGFloat {
        // Mirrors Android's per-heart phase stagger.
        let base: CGFloat = beat ? 1.18 : 1.0
        let phase: CGFloat = base - 1.0
        let staggered = 1.0 + phase * (0.4 + 0.6 * CGFloat(((index + 1) % 3)) / 2.0)
        return staggered
    }
}

#Preview {
    LevelTab(profile: LoginData(
        userId: "1", userName: "sathya", mobileNumber: "9999",
        email: "s@x.com", dob: "2000-01-01", bloodGroup: "O+",
        coachId: "C-1", level: 8, lifeLinePass: 3,
        todayTotalPoints: 40, totalPoints: 200, totalStrikePoints: 7,
        lifelinePopup: nil
    ))
}

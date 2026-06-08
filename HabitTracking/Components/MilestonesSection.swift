import SwiftUI

struct MilestoneInfo: Identifiable, Equatable {
    let level: Int
    let emoji: String
    let title: String
    let reward: String
    var id: Int { level }
}

let milestoneList: [MilestoneInfo] = [
    MilestoneInfo(level: 5,   emoji: "🥉", title: "Bronze",   reward: "Profile Frame"),
    MilestoneInfo(level: 10,  emoji: "🥈", title: "Silver",   reward: "Custom Theme"),
    MilestoneInfo(level: 20,  emoji: "🥇", title: "Gold",     reward: "Premium Badge"),
    MilestoneInfo(level: 30,  emoji: "💠", title: "Platinum", reward: "Exclusive Avatar"),
    MilestoneInfo(level: 50,  emoji: "💎", title: "Diamond",  reward: "Streak Shield"),
    MilestoneInfo(level: 75,  emoji: "👑", title: "Master",   reward: "VIP Status"),
    MilestoneInfo(level: 100, emoji: "🏆", title: "Legend",   reward: "Legendary Title")
]

// MARK: - MilestonesSection

struct MilestonesSection: View {
    let currentLevel: Int

    @State private var selected: MilestoneInfo?

    private var nextMilestone: MilestoneInfo? {
        milestoneList.first(where: { $0.level > currentLevel })
    }
    private var previousLevel: Int {
        milestoneList.last(where: { $0.level <= currentLevel })?.level ?? 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "star.fill")
                    .foregroundColor(.primaryBlue)
                    .frame(width: 20, height: 20)
                Text("Milestones & Rewards")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(.darkBlue)
            }
            .padding(.leading, 4)
            .padding(.bottom, 12)

            if let next = nextMilestone {
                nextProgressCard(next: next)
            } else {
                allUnlockedCard
            }

            Spacer().frame(height: 20)

            MilestoneSnake(
                currentLevel: currentLevel,
                nextMilestoneLevel: nextMilestone?.level,
                onNodeTap: { selected = $0 }
            )
        }
        .frame(maxWidth: .infinity)
        .fullScreenCover(item: $selected) { m in
            MilestoneDetailDialog(
                milestone: m,
                currentLevel: currentLevel,
                onDismiss: { selected = nil }
            )
            .background(BackgroundClearView())
        }
    }

    // MARK: - Next milestone card

    @ViewBuilder
    private func nextProgressCard(next: MilestoneInfo) -> some View {
        let span = max(1, next.level - previousLevel)
        let raw = Double(currentLevel - previousLevel) / Double(span)
        let progress = min(1.0, max(0.0, raw))

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.primaryBlue.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Text(next.emoji).font(.system(size: 26))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Next: \(next.title)")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(.darkBlue)
                    Text("Unlocks \(next.reward)")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                Spacer()
                Text("+\(next.level - currentLevel) lvl")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.primaryBlue))
            }

            Spacer().frame(height: 14)

            // Animated gradient progress bar
            AnimatedProgressBar(progress: progress)
                .frame(height: 10)

            Spacer().frame(height: 8)

            HStack {
                Text("Level \(currentLevel)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.gray)
                Spacer()
                Text("Level \(next.level)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.primaryBlue)
            }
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

    @ViewBuilder
    private var allUnlockedCard: some View {
        HStack(spacing: 14) {
            Text("🏆").font(.system(size: 36))
            VStack(alignment: .leading, spacing: 2) {
                Text("All Milestones Unlocked!")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.darkBlue)
                Text("You've reached legendary status")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.successGreen.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.successGreen.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - Animated progress bar

private struct AnimatedProgressBar: View {
    let progress: Double  // 0...1
    @State private var displayed: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primaryBlue.opacity(0.15))

                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient.primaryHorizontal)
                    .frame(width: geo.size.width * displayed)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 0.8)) {
                    displayed = CGFloat(progress)
                }
            }
            .onChange(of: progress) { _, p in
                withAnimation(.easeInOut(duration: 0.6)) {
                    displayed = CGFloat(p)
                }
            }
        }
    }
}

// MARK: - Snake roadmap

private struct MilestoneSnake: View {
    let currentLevel: Int
    let nextMilestoneLevel: Int?
    var onNodeTap: (MilestoneInfo) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(milestoneList.enumerated()), id: \.element.id) { (index, milestone) in
                let isLeft = index % 2 == 0
                let isUnlocked = currentLevel >= milestone.level
                let isNext = milestone.level == nextMilestoneLevel
                let prevUnlocked = index == 0 ? true : currentLevel >= milestoneList[index - 1].level

                if index > 0 {
                    MilestoneSnakeConnector(
                        fromLeft: (index - 1) % 2 == 0,
                        toLeft: isLeft,
                        isActive: prevUnlocked
                    )
                }

                HStack {
                    if !isLeft { Spacer() }
                    MilestoneSnakeNode(
                        milestone: milestone,
                        isUnlocked: isUnlocked,
                        isNext: isNext,
                        onTap: { onNodeTap(milestone) }
                    )
                    if isLeft { Spacer() }
                }
                .padding(.horizontal, 24)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct MilestoneSnakeNode: View {
    let milestone: MilestoneInfo
    let isUnlocked: Bool
    let isNext: Bool
    var onTap: () -> Void

    @State private var pulse: Bool = false

    private var nodeGradient: LinearGradient {
        if isUnlocked {
            return LinearGradient(colors: [.primaryBlue, .darkBlue],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        } else if isNext {
            return LinearGradient(colors: [Color(red: 1.0, green: 0.835, blue: 0.31),
                                           Color(red: 1.0, green: 0.70, blue: 0.0)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        } else {
            return LinearGradient(colors: [Color(white: 0.83),
                                           Color(white: 0.55)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                ZStack(alignment: .bottomTrailing) {
                    ZStack {
                        Circle()
                            .fill(nodeGradient)
                            .frame(width: 60, height: 60)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3))
                            .scaleEffect(pulse ? 1.08 : 1.0)
                        Text(milestone.emoji)
                            .font(.system(size: 24))
                            .opacity(isUnlocked ? 1.0 : 0.55)
                    }
                    if !isUnlocked {
                        ZStack {
                            Circle()
                                .fill(isNext
                                      ? Color(red: 0.984, green: 0.549, blue: 0.0)
                                      : Color(white: 0.25))
                                .frame(width: 20, height: 20)
                                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                            Text(isNext ? "!" : "🔒")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(.white)
                        }
                        .offset(x: 2, y: 2)
                    }
                }

                Text("Lv \(milestone.level)")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(labelColor)
                    )
            }
            .padding(4)
        }
        .buttonStyle(.plain)
        .onAppear {
            guard isNext else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }

    private var labelColor: Color {
        if isUnlocked { return .primaryBlue }
        if isNext { return Color(red: 0.984, green: 0.549, blue: 0.0) }
        return Color(white: 0.8)
    }
}

private struct MilestoneSnakeConnector: View {
    let fromLeft: Bool
    let toLeft: Bool
    let isActive: Bool

    private let dotCount = 4

    var body: some View {
        let color = isActive ? Color.primaryBlue.opacity(0.55) : Color(white: 0.83)

        VStack(spacing: 2) {
            ForEach(0..<dotCount, id: \.self) { i in
                let frac = CGFloat(i + 1) / CGFloat(dotCount + 1)
                let fromX: CGFloat = fromLeft ? 0 : 1
                let toX:   CGFloat = toLeft   ? 0 : 1
                let x = min(0.98, max(0.02, fromX + (toX - fromX) * frac))

                HStack(spacing: 0) {
                    Spacer().frame(width: 0).layoutPriority(0)
                    GeometryReader { geo in
                        Circle()
                            .fill(color)
                            .frame(width: 6, height: 6)
                            .position(x: x * geo.size.width, y: geo.size.height / 2)
                    }
                    .frame(height: 6)
                }
            }
        }
        .padding(.horizontal, 48)
        .padding(.vertical, 2)
    }
}

// MARK: - Detail dialog

private struct MilestoneDetailDialog: View {
    let milestone: MilestoneInfo
    let currentLevel: Int
    var onDismiss: () -> Void

    private var isUnlocked: Bool { currentLevel >= milestone.level }
    private var levelsRemaining: Int { max(0, milestone.level - currentLevel) }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
                .onTapGesture { onDismiss() }

            VStack(spacing: 0) {
                ZStack {
                    if isUnlocked {
                        LinearGradient(colors: [.primaryBlue, .darkBlue],
                                       startPoint: .leading, endPoint: .trailing)
                    } else {
                        LinearGradient(colors: [Color(white: 0.69), Color(white: 0.42)],
                                       startPoint: .leading, endPoint: .trailing)
                    }
                    ZStack {
                        Circle().fill(Color.white.opacity(0.2))
                            .frame(width: 96, height: 96)
                            .overlay(Circle().stroke(Color.white, lineWidth: 4))
                        Text(milestone.emoji).font(.system(size: 46))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 144)

                VStack(spacing: 0) {
                    Text(milestone.title)
                        .font(.system(size: 24, weight: .heavy))
                        .foregroundColor(.darkBlue)
                    Spacer().frame(height: 6)

                    Text(isUnlocked ? "✓ Unlocked" : "🔒 Locked")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(isUnlocked ? .successGreen : .gray)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(isUnlocked
                                      ? Color.successGreen.opacity(0.15)
                                      : Color(white: 0.85).opacity(0.3))
                        )

                    Spacer().frame(height: 18)

                    VStack(spacing: 10) {
                        MilestoneDetailRow(label: "Level Required",
                                           value: "Level \(milestone.level)")
                        MilestoneDetailRow(label: "Reward",
                                           value: milestone.reward)
                        if isUnlocked {
                            MilestoneDetailRow(label: "Status", value: "Earned",
                                               valueAccent: .successGreen)
                        } else {
                            MilestoneDetailRow(label: "Levels Remaining",
                                               value: "\(levelsRemaining)",
                                               valueAccent: Color(red: 0.984, green: 0.549, blue: 0.0))
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.primaryBlue.opacity(0.05))
                    )

                    Spacer().frame(height: 20)

                    Button(action: onDismiss) {
                        Text("Got it")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.primaryBlue)
                            )
                    }
                }
                .padding(24)
            }
            .background(RoundedRectangle(cornerRadius: 28).fill(Color.white))
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .shadow(color: .black.opacity(0.3), radius: 24, y: 12)
            .padding(.horizontal, 24)
        }
    }
}

private struct MilestoneDetailRow: View {
    let label: String
    let value: String
    var valueAccent: Color = .darkBlue

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.gray)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .heavy))
                .foregroundColor(valueAccent)
        }
    }
}

/// Used to make `fullScreenCover` transparent so the underlying dim layer is
/// our own colour, not the system's solid white.
private struct BackgroundClearView: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        DispatchQueue.main.async { v.superview?.superview?.backgroundColor = .clear }
        return v
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

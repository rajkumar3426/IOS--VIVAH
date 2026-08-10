import SwiftUI

struct UserScreen: View {
    var onLogout: () -> Void = {}
    var onSwitchMode: () -> Void = {}

    @State private var repo = Repository.shared

    // Data
    @State private var taskList: [TaskData] = []
    @State private var userProfile: LoginData?
    @State private var displayedScore: Int = 0

    // Navigation / sheets
    @State private var selectedTab: Int = 0
    @State private var selectedTaskForSheet: TaskData?
    @State private var selectedCompletedTask: TaskData?

    // Submit overlay
    @State private var isSubmitting: Bool = false
    @State private var flyingBubbles: [FlyingBubbleData] = []
    @State private var scoreboardPosition: CGPoint = .zero
    /// Root container frame in global coordinates — the space flying bubbles
    /// are positioned in. Measured rather than taken from the screen so it
    /// stays correct in split view and on iPad.
    @State private var containerFrame: CGRect = .zero

    // Lifeline
    @State private var pendingLifelinePopup: LifelinePopupData?
    @State private var lifelinePopupShown: Bool = false
    @State private var heartOverlaySuccess: Bool? = nil

    // Submit failure feedback
    @State private var submitErrorMessage: String?

    @Environment(\.scenePhase) private var scenePhase

    /// Team 4 tracks a habit streak instead of a level ladder, so the Level tab
    /// is dropped for them and the streak shows on the Profile tab instead.
    private var showLevelTab: Bool { (userProfile?.teamId ?? 0) != 4 }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar

                ZStack {
                    switch selectedTab {
                    case 0:
                        taskGrid
                    case 1 where showLevelTab:
                        if let p = userProfile {
                            LevelTab(profile: p)
                        } else {
                            placeholderTab(text: "Loading…")
                        }
                    default:
                        if let p = userProfile {
                            ProfileTab(profile: p, onLogout: onLogout)
                        } else {
                            placeholderTab(text: "Loading…")
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(uiColor: .systemBackground))

                bottomNav
            }

            // Flying bubble overlay — drawn above sheets in the parent window.
            ForEach(flyingBubbles) { bubble in
                FlyingBubble(data: bubble) {
                    flyingBubbles.removeAll { $0.id == bubble.id }
                }
            }

            // Submitting GIF overlay
            if isSubmitting {
                SubmittingOverlay()
            }

            // Lifeline confirmation dialog (non-dismissible)
            if let popup = pendingLifelinePopup {
                LifelineConfirmDialog(
                    data: popup,
                    onUse: { handleLifelineUse() },
                    onCancel: { handleLifelineCancel() }
                )
            }

            // Heart result animation
            if let success = heartOverlaySuccess {
                HeartResultOverlay(success: success) {
                    heartOverlaySuccess = nil
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .reportingContainerFrame()
        .onPreferenceChange(ContainerFrameKey.self) { frame in
            containerFrame = frame
        }
        .task { await refresh(triggerLifelinePopup: true) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh(triggerLifelinePopup: true) } }
        }
        .onPreferenceChange(ScoreboardPositionKey.self) { pos in
            scoreboardPosition = pos
        }
        // Submit-task sheet
        .sheet(item: $selectedTaskForSheet) { task in
            TaskSubmitSheet(taskData: task) { proof, input, answerChoice in
                handleSubmit(
                    taskData: task,
                    proof: proof,
                    input: input,
                    answerChoice: answerChoice
                )
            }
            // The detents come from the sheet itself — it sizes to its content.
            .presentationDragIndicator(.visible)
        }
        // Completed-task read-only sheet
        .sheet(item: $selectedCompletedTask) { task in
            CompletedTaskSheet(taskData: task)
                .presentationDragIndicator(.visible)
        }
        .toast(message: $submitErrorMessage)
    }

    // MARK: - Top Bar

    private var topBar: some View {
        ZStack {
            LinearGradient.primaryVertical

            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.2))
                        .frame(width: 50, height: 50)
                    Text(
                        String(
                            (userProfile?.userName ?? repo.loggedInUser?.userName ?? "?")
                                .prefix(1)
                        ).uppercased()
                    )
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Hello, \(userProfile?.userName ?? repo.loggedInUser?.userName ?? "")")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)

                    if showLevelTab {
                        Text("Level \(userProfile?.levelNumber ?? 1)")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.8))
                    } else {
                        // Team 4: the header line doubles as the way back to the
                        // Daily/Weekly picker.
                        Button(action: onSwitchMode) {
                            HStack(spacing: 2) {
                                Text(repo.taskMode == .weekly ? "Weekly Tasks" : "Daily Tasks")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.18)))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 3)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Points")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.8))
                    RollingScoreText(value: displayedScore)
                        .reportingScoreboardPosition()
                }
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 90)
    }

    // MARK: - Task Grid (adaptive 2/3/4 columns)

    private var taskGrid: some View {
        GeometryReader { geo in
            let widthDp = geo.size.width
            let columns: Int = widthDp >= 840 ? 4 : (widthDp >= 600 ? 3 : 2)
            let gridPad: CGFloat = widthDp >= 600 ? 20 : 16
            let gridGap: CGFloat = widthDp >= 600 ? 18 : 14
            let sectionFont: CGFloat = widthDp >= 600 ? 20 : 18

            let pendingTasks   = taskList.filter { $0.taskStatus != 0 }
            let completedTasks = taskList.filter { $0.taskStatus == 0 }

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !pendingTasks.isEmpty {
                        SectionHeader(
                            text: "Pending Tasks",
                            systemImage: "info.circle.fill",
                            tint: .primaryBlue,
                            font: sectionFont
                        )
                        .padding(.horizontal, gridPad)
                        .padding(.vertical, 8)

                        LazyVGrid(
                            columns: Array(
                                repeating: GridItem(.flexible(), spacing: gridGap),
                                count: columns
                            ),
                            spacing: gridGap
                        ) {
                            ForEach(pendingTasks) { t in
                                TaskUserCard(taskData: t) {
                                    selectedTaskForSheet = t
                                }
                            }
                        }
                        .padding(.horizontal, gridPad)
                    }

                    if !completedTasks.isEmpty {
                        SectionHeader(
                            text: "Completed Tasks",
                            systemImage: "checkmark.circle.fill",
                            tint: .successGreen,
                            font: sectionFont
                        )
                        .padding(.horizontal, gridPad)
                        .padding(.top, 16)
                        .padding(.bottom, 8)

                        LazyVGrid(
                            columns: Array(
                                repeating: GridItem(.flexible(), spacing: gridGap),
                                count: columns
                            ),
                            spacing: gridGap
                        ) {
                            ForEach(completedTasks) { t in
                                TaskUserCard(taskData: t) {
                                    selectedCompletedTask = t
                                }
                            }
                        }
                        .padding(.horizontal, gridPad)
                        .padding(.bottom, gridPad)
                    }
                }
            }
        }
    }

    // MARK: - Bottom Nav (matches Android's AnimatedBottomNav)

    private var bottomNav: some View {
        HStack(spacing: 0) {
            AnimatedNavItem(label: "Tasks",   system: "list.bullet",
                            isSelected: selectedTab == 0) { selectedTab = 0 }
            if showLevelTab {
                AnimatedNavItem(label: "Level",   system: "star.fill",
                                isSelected: selectedTab == 1) { selectedTab = 1 }
            }
            AnimatedNavItem(label: "Profile", system: "person.fill",
                            isSelected: selectedTab == 2) { selectedTab = 2 }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .padding(.bottom, 12)
        .background(
            Color(uiColor: .systemBackground)
                .shadow(color: .black.opacity(0.12), radius: 12, y: -4)
        )
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 28,
                topTrailingRadius: 28
            )
        )
    }

    // MARK: - Placeholders

    private func placeholderTab(text: String) -> some View {
        VStack {
            Spacer()
            Text(text).foregroundColor(.gray)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Submit flow

    private func handleSubmit(
        taskData: TaskData,
        proof: String,
        input: String?,
        answerChoice: String?
    ) {
        // Close the sheet up front and lock it shut so a stray recomposition
        // mid-flight can't re-open it.
        selectedTaskForSheet = nil

        Task { @MainActor in
            isSubmitting = true

            guard let user = repo.loggedInUser else {
                isSubmitting = false
                return
            }

            /* team4_habit_submit.php reads the proof from $_FILES, so the file
               goes to the repository as a path and is streamed up as a
               multipart part — no base64 round-trip. A text-only answer arrives
               here as the typed string, which is not a file and so posts none. */
            let proofPath = FileManager.default.fileExists(atPath: proof) ? proof : nil

            let result = await repo.submitTask(
                taskId: taskData.taskId,
                proofPath: proofPath,
                inputVal: input,
                answerChoice: answerChoice
            )

            // Refresh task list + user
            let (apiUser, apiTasks) = await repo.fetchApiData(
                userName: user.userName,
                password: user.password
            )
            taskList = apiTasks

            isSubmitting = false
            MediaEncoder.clearTempCache()

            // Apply score / fly bubble
            if result.status == 0, let sub = result.data {
                if let apiUser = apiUser {
                    userProfile = apiUser
                }
                if sub.awardedPoints > 0 {
                    // Bubble starts from bottom-center of the container and
                    // flies to the scoreboard. Both are measured in the global
                    // space, so the two coordinates line up.
                    let bounds = containerFrame
                    let startPos = CGPoint(x: bounds.midX, y: bounds.maxY - 140)
                    let bubble = FlyingBubbleData(
                        value: sub.awardedPoints,
                        startPos: startPos,
                        targetPos: scoreboardPosition == .zero
                            ? CGPoint(x: bounds.maxX - 50, y: bounds.minY + 70)
                            : scoreboardPosition,
                        onArrive: {
                            if let apiUser = apiUser {
                                withAnimation { displayedScore = apiUser.totalPoints }
                            }
                            // Trigger a second refresh once the bubble lands so
                            // any side-effects from points (streak, new
                            // completion) appear.
                            Task { @MainActor in
                                let (postUser, postTasks) = await repo.fetchApiData(
                                    userName: user.userName,
                                    password: user.password
                                )
                                taskList = postTasks
                                if let postUser = postUser {
                                    userProfile = postUser
                                    displayedScore = postUser.todayTotalPoints
                                }
                            }
                        }
                    )
                    flyingBubbles.append(bubble)
                } else if let apiUser = apiUser {
                    displayedScore = apiUser.todayTotalPoints
                }
            } else {
                submitErrorMessage = result.message
            }
        }
    }

    // MARK: - Lifeline handlers

    private func handleLifelineUse() {
        pendingLifelinePopup = nil
        heartOverlaySuccess = true
        Task { @MainActor in
            guard let user = repo.loggedInUser else { return }
            _ = await repo.useLifeline(userId: user.userId, userName: user.userName)
            let (apiUser, apiTasks) = await repo.fetchApiData(
                userName: user.userName,
                password: user.password
            )
            taskList = apiTasks
            if let apiUser = apiUser {
                userProfile = apiUser
                displayedScore = apiUser.todayTotalPoints
            }
        }
    }

    private func handleLifelineCancel() {
        pendingLifelinePopup = nil
        heartOverlaySuccess = false
        Task { @MainActor in
            guard let user = repo.loggedInUser else { return }
            _ = await repo.resetStrike(userId: user.userId)
            let (apiUser, apiTasks) = await repo.fetchApiData(
                userName: user.userName,
                password: user.password
            )
            taskList = apiTasks
            if let apiUser = apiUser {
                userProfile = apiUser
                displayedScore = apiUser.todayTotalPoints
            }
        }
    }

    // MARK: - Refresh

    @MainActor
    private func refresh(triggerLifelinePopup: Bool) async {
        guard let user = repo.loggedInUser else { return }

        // Paint what TaskModeScreen already fetched rather than an empty grid
        // while the refresh below is in flight.
        if taskList.isEmpty { taskList = repo.cachedTasks }
        if userProfile == nil {
            userProfile = repo.cachedProfile
            displayedScore = repo.cachedProfile?.todayTotalPoints ?? 0
        }

        let (apiUser, apiTasks) = await repo.fetchApiData(
            userName: user.userName,
            password: user.password
        )
        if let apiUser = apiUser {
            userProfile = apiUser
            displayedScore = apiUser.todayTotalPoints

            if triggerLifelinePopup,
               !lifelinePopupShown,
               let popup = apiUser.lifelinePopup,
               popup.showPopup {
                pendingLifelinePopup = popup
                lifelinePopupShown = true
            }
        }
        /* A successful habit fetch always yields cards (7 daily, 2 weekly), so
           an empty list means the call failed — keep what is on screen instead
           of blanking the grid. */
        if !apiTasks.isEmpty { taskList = apiTasks }
    }
}

private struct AnimatedNavItem: View {
    let label: String
    let system: String
    let isSelected: Bool
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Image(systemName: system)
                    .resizable().scaledToFit().frame(width: 22, height: 22)
                    .foregroundColor(isSelected ? .primaryBlue : .grayLight)
                    .scaleEffect(isSelected ? 1.10 : 1.0)
                    .animation(
                        .spring(response: 0.45, dampingFraction: 0.55),
                        value: isSelected
                    )

                if isSelected {
                    Text(label)
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundColor(.primaryBlue)
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .frame(height: 48)
            .padding(.horizontal, isSelected ? 18 : 14)
            .background(
                Capsule()
                    .fill(isSelected ? Color.primaryBlue.opacity(0.14) : Color.clear)
            )
            .animation(.easeInOut(duration: 0.26), value: isSelected)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

private struct SectionHeader: View {
    let text: String
    let systemImage: String
    let tint: Color
    let font: CGFloat

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .foregroundColor(tint)
                .frame(width: 20, height: 20)
            Text(text)
                .font(.system(size: font, weight: .heavy))
                .foregroundColor(.darkBlue)
            Spacer()
        }
    }
}

#Preview {
    UserScreen()
}

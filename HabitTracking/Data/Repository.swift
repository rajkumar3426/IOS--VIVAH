import Foundation
import Observation

@Observable
final class Repository {
    @MainActor static let shared = Repository()

    var loggedInUser: AppUser?

    /// Which list the task screen is showing — chosen on TaskModeScreen.
    var taskMode: TaskMode = .daily

    /// Profile from login.php, kept so refreshes can top up the point fields
    /// without a second login round-trip.
    var cachedProfile: LoginData?

    /// Warmed by TaskModeScreen so the task grid paints without a blank frame.
    var cachedTasks: [TaskData] = []

    @ObservationIgnored private let api = ApiClient.shared

    private init() {}

    /// A sentence for the user, and the full detail in the log.
    ///
    /// `ApiError` carries a DecodingError or a URLError underneath, whose
    /// descriptions are Swift type dumps — shown in a toast they read as a
    /// crash report and bury whatever the server actually said.
    private func describe(_ error: Error) -> String {
        debugLog("[API] \(error)")
        return (error as? LocalizedError)?.errorDescription
            ?? "Something went wrong. Please try again."
    }

    // MARK: - Session

    /// Clears the cached session so the app returns to a signed-out state.
    /// The PHP session cookie goes with it — otherwise the next login would
    /// reuse the previous user's PHPSESSID.
    func logout() {
        loggedInUser = nil
        cachedProfile = nil
        cachedTasks = []
        taskMode = .daily
        api.clearSession()
    }

    /// Resolves the userId to send with authenticated calls. Prefers
    /// `preferred` (normally the freshest profile from the task-list refresh),
    /// falls back to the cached session, and as a last resort re-logs in with
    /// the cached credentials. Returns "" only when nothing can recover it —
    /// the caller must then ask the user to sign in again.
    func resolveUserId(preferred: String? = nil) async -> String {
        if let p = preferred, !p.isEmpty { return p }
        if let cached = loggedInUser?.userId, !cached.isEmpty { return cached }

        guard let user = loggedInUser, !user.password.isEmpty else { return "" }
        debugLog("[SESSION] userId is blank — re-logging in as \(user.userName) to recover it")
        let recovered = await performLogin(userName: user.userName, password: user.password)
        guard let id = recovered.data?.userId, !id.isEmpty else { return "" }
        return id
    }

    // MARK: - Login

    /// Signs in against team4_api/login.php.
    ///
    /// Two differences from the dynamic task engine this replaced: the request
    /// key is `username` (not `userName`), and the success payload sits under
    /// `user` rather than a `data` envelope. The response carries no points or
    /// task list — those arrive from team4_habit_list.php once a mode is chosen.
    func performLogin(userName: String, password: String) async -> ApiResponse<LoginData> {
        do {
            let req = Team4Request(username: userName, password: password, action: "login")
            let resp = try await api.team4Login(req)

            guard resp.status == 0, let user = resp.user else {
                return ApiResponse(status: 1, message: resp.message ?? "Login failed", data: nil)
            }

            let loginData = LoginData(
                // The habit endpoints key off the login name, so that — not the
                // numeric id — is what the rest of the app carries around.
                userId: user.username.blankToNull ?? userName,
                userName: user.name.blankToNull ?? userName,
                mobileNumber: "",
                email: "",
                dob: "",
                bloodGroup: "",
                // Posted back on every submit; team4_habit_submit.php refuses
                // the update when the member has no coach on their team.
                coachId: user.coachId.blankToNull ?? "",
                levelId: 0,
                lifeLinePass: 0,
                todayTotalPoints: 0,
                totalPoints: 0,
                totalStrikePoints: 0,
                coachName: user.coachName.blankToNull ?? "",
                totalStreak: user.totalStreak.intValue,
                teamId: user.teamId.intValue,
                teamRank: user.teamRank.blankToNull ?? "",
                overallRank: user.overallRank.blankToNull ?? "",
                lifelinePopup: nil
            )

            loggedInUser = AppUser(
                userId: loginData.userId,
                userName: userName,
                role: "member",
                password: password
            )
            cachedProfile = loginData
            cachedTasks = []
            taskMode = .daily

            return ApiResponse(status: 0, message: resp.message ?? "Login Success", data: loginData)
        } catch {
            debugLog("[API_LOGIN] EXCEPTION: \(error)")
            return ApiResponse(status: 1, message: describe(error), data: nil)
        }
    }

    // MARK: - Fetch (user + task list)

    /// Loads the task list for the current `taskMode`.
    ///
    /// daily  -> team4_habit_list.php action=load, one row folded into 7 cards.
    /// weekly -> the same endpoint twice (weekly_public + weekly_rider), each
    ///           upload list folded into one card.
    ///
    /// Both calls need the PHP session that login.php stamped; if the cookie has
    /// lapsed the server answers "Login Required", so we re-login once with the
    /// cached credentials and retry rather than bouncing the user to the sign-in
    /// screen.
    func fetchApiData(userName: String, password: String = "") async -> (LoginData?, [TaskData]) {
        if let result = await load(userName: userName, password: password) {
            cachedProfile = result.0 ?? cachedProfile
            cachedTasks = result.1
            return (cachedProfile, result.1)
        }

        // Session lapsed — one silent re-login, then one retry.
        guard !password.isEmpty else { return (cachedProfile, []) }
        debugLog("[API_FETCH] Session lost, re-logging in as \(userName)")
        guard await performLogin(userName: userName, password: password).status == 0 else {
            return (cachedProfile, [])
        }
        guard let retry = await load(userName: userName, password: password) else {
            return (cachedProfile, [])
        }

        cachedProfile = retry.0 ?? cachedProfile
        cachedTasks = retry.1
        return (cachedProfile, retry.1)
    }

    /// Returns nil when the session was rejected, so the caller can retry.
    private func load(userName: String, password: String) async -> (LoginData?, [TaskData])? {
        switch taskMode {
        case .daily:  return await loadDaily(userName: userName, password: password)
        case .weekly: return await loadWeekly(userName: userName, password: password)
        }
    }

    /// Returns nil when the session was rejected, so the caller can retry.
    private func loadDaily(
        userName: String,
        password: String
    ) async -> (LoginData?, [TaskData])? {
        do {
            let req = Team4Request(username: userName, password: password, action: "load")
            let resp = try await api.team4DailyHabits(req)

            guard resp.status == 0, let row = resp.data else {
                debugLog("[API_FETCH] Daily load failed: \(resp.message ?? "-")")
                return nil
            }

            /* The habit row carries the live point totals; merge them onto the
               profile captured at login so the header and Profile tab stay in
               step without a second call. */
            var profile = cachedProfile
            profile?.todayTotalPoints = row.totalScore.intValue
            profile?.totalPoints = row.totalScore.intValue
            profile?.totalStrikePoints = row.streakCount.intValue
            profile?.todayHabitCount = row.todayHabitCount.intValue
            /* `total_streak` is not a column on the habit row — the lifetime
               figure only ever comes from login.php. Overwriting it blindly
               would zero what login supplied on every refresh, so it is applied
               only if the endpoint ever starts sending one. */
            if let lifetime = row.totalStreak.blankToNull {
                profile?.totalStreak = lifetime.intValue
            }

            return (profile, row.toDailyTasks())
        } catch {
            debugLog("[API_FETCH] EXCEPTION: \(error)")
            return (cachedProfile, [])
        }
    }

    /// Returns nil when the session was rejected, so the caller can retry.
    private func loadWeekly(
        userName: String,
        password: String
    ) async -> (LoginData?, [TaskData])? {
        do {
            let publicBody = try await api.team4WeeklyHabits(
                Team4Request(username: userName, password: password, action: "weekly_public")
            )
            let riderBody = try await api.team4WeeklyHabits(
                Team4Request(username: userName, password: password, action: "weekly_rider")
            )

            // Both calls share one session; either being rejected means re-login.
            if publicBody.status != 0 || riderBody.status != 0 { return nil }

            let tasks = [
                weeklyTask(
                    taskId: "weekly_public",
                    title: "Public Speaking (Weekly)",
                    message: "Upload a video no longer than 1 minute — 100 points.",
                    proofType: "Videos",
                    items: publicBody.data ?? [],
                    weekStart: publicBody.weekStart
                ),
                weeklyTask(
                    taskId: "weekly_rider",
                    title: "Rider & Racer (Weekly)",
                    message: "Upload your rider proof for this week. Every upload earns points.",
                    proofType: "Photos",
                    items: riderBody.data ?? [],
                    weekStart: riderBody.weekStart
                )
            ]

            var profile = cachedProfile
            profile?.todayTotalPoints = tasks.reduce(0) { $0 + $1.earnedPoints }

            return (profile, tasks)
        } catch {
            debugLog("[API_FETCH] EXCEPTION: \(error)")
            return (cachedProfile, [])
        }
    }

    // MARK: - Submit task

    /// Submits one habit to team4_habit_submit.php.
    ///
    /// The endpoint is multipart: the proof rides in `$_FILES` under a key that
    /// changes per action, and every other value goes up as a form field. Which
    /// key and which fields is decided by `submitSpecFor`.
    ///
    /// The session cookie identifies the user — no userId travels in the body —
    /// so a lapsed session is recovered with a silent re-login and one retry,
    /// the same way the task-list calls do.
    ///
    /// - Parameters:
    ///   - proofPath: local file path of the captured proof, or nil for a
    ///     text-only learning entry.
    ///   - answerChoice: which of `TaskData.answerChoices` the user picked; nil
    ///     for the tasks that offer no choice.
    func submitTask(
        taskId: String,
        proofPath: String?,
        inputVal: String?,
        answerChoice: String? = nil
    ) async -> ApiResponse<SubmissionResult> {
        guard let user = loggedInUser else {
            return ApiResponse(status: 1, message: "Please log in again.", data: nil)
        }

        let typed = inputVal?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let spec = submitSpecFor(
            taskId: taskId,
            hasText: !typed.isEmpty,
            answerChoice: answerChoice
        ) else {
            return ApiResponse(status: 1, message: "Unknown task: \(taskId)", data: nil)
        }

        if spec.requiresProof, (proofPath ?? "").isEmpty {
            return ApiResponse(status: 1, message: "Please upload proof.", data: nil)
        }

        if let first = await postHabit(spec: spec, proofPath: proofPath, typed: typed) {
            return first
        }

        // Session lapsed mid-submit — sign back in and send it once more.
        debugLog("[SUBMIT_FLOW] Session lost during submit, re-logging in")
        guard await performLogin(userName: user.userName, password: user.password).status == 0 else {
            return ApiResponse(
                status: 1, message: "Session expired. Please log in again.", data: nil
            )
        }
        return await postHabit(spec: spec, proofPath: proofPath, typed: typed)
            ?? ApiResponse(status: 1, message: "Session expired. Please log in again.", data: nil)
    }

    /// Returns nil when the server rejected the session, so the caller retries.
    private func postHabit(
        spec: Team4SubmitSpec,
        proofPath: String?,
        typed: String
    ) async -> ApiResponse<SubmissionResult>? {
        var fields: [String: String] = ["action": spec.action]

        /* Read at post time, not before: a re-login between the first attempt
           and the retry refreshes this to the current coach. */
        if let coach = cachedProfile?.coachId.nonBlank, coach != "0" {
            fields["coach_id"] = coach
        }
        for (key, value) in spec.extras { fields[key] = value }
        if let inputField = spec.inputField, !typed.isEmpty {
            fields[inputField] = typed
        }

        /* weekly_public rejects anything over 60 seconds server-side. Measure
           the clip first so an over-long video fails instantly instead of after
           a full upload — and so the server stores a real duration rather than
           the 0.00 it defaults to when the field is missing. */
        if spec.action == "weekly_public", let path = proofPath, !path.isEmpty {
            guard let seconds = await Multipart.videoDurationSeconds(path: path) else {
                return ApiResponse(
                    status: 1,
                    message: "Could not read the video. Please try another one.",
                    data: nil
                )
            }
            if seconds > 60 {
                return ApiResponse(
                    status: 1,
                    message: "Video is longer than 1 minute (\(seconds) sec). Please upload a shorter video.",
                    data: nil
                )
            }
            fields["duration"] = String(seconds)
        }

        let filePart = proofPath
            .flatMap { $0.isEmpty ? nil : Multipart.filePart(fieldName: spec.fileField, path: $0) }

        if spec.requiresProof, filePart == nil {
            return ApiResponse(
                status: 1,
                message: "Could not read the proof file. Please try again.",
                data: nil
            )
        }

        do {
            let resp = try await api.submitHabit(fields: fields, file: filePart)

            /* Retry after a fresh login on the two failures a login actually
               fixes: "Login Required" (session lapsed) and "Coach changed.
               Please login again." (an admin moved the member to another coach,
               so the cached coach_id is stale). "Coach not assigned" is not one
               of them — it needs an admin, and is shown as-is. */
            let message = resp.message ?? ""
            if resp.status != 0, message.range(of: "login", options: .caseInsensitive) != nil {
                return nil
            }
            if resp.status != 0 {
                return ApiResponse(status: 1, message: message.isEmpty ? "Submit failed" : message, data: nil)
            }

            /* Daily actions echo the refreshed habit row; weekly ones return an
               empty array. Read the awarded points off the row when it is there
               so the score bubble can fly the real number. */
            let awarded = resp.row.map { awardedPoints(action: spec.action, row: $0) } ?? 0

            return ApiResponse(
                status: 0,
                message: message.isEmpty ? "Submitted" : message,
                data: SubmissionResult(
                    taskId: spec.action,
                    userId: loggedInUser?.userId ?? "",
                    awardedPoints: awarded,
                    awardedGrade: awarded > 0 ? "Completed" : "Not Eligible",
                    level: 0,
                    result: true
                )
            )
        } catch {
            debugLog("[SUBMIT_FLOW] EXCEPTION: \(error)")
            return ApiResponse(status: 1, message: describe(error), data: nil)
        }
    }

    /// Points the server just recorded for this habit, read back off the row.
    private func awardedPoints(action: String, row: Team4HabitRow) -> Int {
        switch action {
        case "wakeup":   return row.wakeupScore.intValue
        case "twitter":  return row.twitterScore.intValue
        case "login":    return row.loginScore.intValue
        case "walking":  return row.walkingScore.intValue
        case "todo":     return row.todoScore.intValue
        case "learning": return row.learningScore.intValue
        case "income":   return row.incomeScore.intValue
        default:         return 0
        }
    }

    // MARK: - Lifeline / strike

    func useLifeline(userId: String, userName: String) async -> ApiResponse<Int> {
        let memberId = Int(userId) ?? 0
        let req = UseLifelineRequest(memberId: memberId, type: "use_lifeline")
        do {
            let resp = try await api.useLifeline(req)
            if resp.status == 0 {
                return ApiResponse(status: 0, message: resp.message, data: resp.remainingLifeLine ?? 0)
            }
            return ApiResponse(status: 1, message: resp.message, data: nil)
        } catch {
            return ApiResponse(status: 1, message: describe(error), data: nil)
        }
    }

    func resetStrike(userId: String) async -> ApiResponse<Bool> {
        let memberId = Int(userId) ?? 0
        let req = UseLifelineRequest(memberId: memberId, type: "reset_strike")
        do {
            let resp = try await api.useLifeline(req)
            return ApiResponse(status: resp.status, message: resp.message, data: resp.status == 0)
        } catch {
            return ApiResponse(status: 1, message: describe(error), data: nil)
        }
    }

    // MARK: - Account

    /// Changes the logged-in member's password. Matches the PHP contract on
    /// login_tasklist_response.php (action = change_password): the member flow
    /// is keyed off `userName`, `changedBy` records who performed the change
    /// (the member themselves here), and the server sends a confirmation
    /// email. The old password is not sent — the server does not verify it.
    func changePassword(
        userName: String,
        newPassword: String,
        role: String = "member"
    ) async -> ApiResponse<Bool> {
        let req = ChangePasswordRequest(
            userName: userName,
            role: role,
            newPassword: newPassword,
            changedBy: userName
        )
        do {
            let resp = try await api.changePassword(req)
            guard resp.status == 0 else {
                return ApiResponse(status: 1, message: resp.message, data: nil)
            }
            // Keep the cached credential in sync so subsequent silent refresh
            // calls use the new password.
            loggedInUser?.password = newPassword
            return ApiResponse(status: 0, message: resp.message, data: true)
        } catch {
            return ApiResponse(status: 1, message: describe(error), data: nil)
        }
    }

    /// Ends the session. The Team 4 habit API exposes no logout endpoint, so
    /// this drops the local session and the PHPSESSID cookie — without the
    /// cookie the server session is unreachable and expires on its own.
    /// `loginUserId` is kept for call-site compatibility and unused.
    @discardableResult
    func logoutRemote(loginUserId: Int = 0) async -> ApiResponse<Bool> {
        logout()
        return ApiResponse(status: 0, message: "Logout successful", data: true)
    }
}

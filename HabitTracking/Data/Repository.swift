import Foundation
import Observation

@Observable
final class Repository {
    @MainActor static let shared = Repository()

    var loggedInUser: AppUser?

    @ObservationIgnored private let api = ApiClient.shared

    private init() {}

    // MARK: - Session

    /// Clears the cached session so the app returns to a signed-out state.
    /// The PHP session cookie goes with it — otherwise the next login would
    /// reuse the previous user's PHPSESSID.
    func logout() {
        loggedInUser = nil
        api.clearSession()
    }

    /// Caches a fresh userId on the session, ignoring blanks so a response that
    /// omits `userInfo.userId` can never wipe a good id out of the session.
    private func cacheUserId(_ userId: String?) {
        guard let id = userId, !id.isEmpty else { return }
        loggedInUser?.userId = id
    }

    /// Resolves the userId to send with authenticated calls. Prefers
    /// `preferred` (normally the freshest profile from the task-list refresh),
    /// falls back to the cached session, and as a last resort re-logs in with
    /// the cached credentials. The server rejects a blank userId as "Session
    /// expired", so recovering it here keeps that misleading error off the
    /// screen. Returns "" only when nothing can recover it — the caller must
    /// then ask the user to sign in again.
    func resolveUserId(preferred: String? = nil) async -> String {
        if let p = preferred, !p.isEmpty { return p }
        if let cached = loggedInUser?.userId, !cached.isEmpty { return cached }

        guard let user = loggedInUser, !user.password.isEmpty else { return "" }
        print("[SESSION] userId is blank — re-logging in as \(user.userName) to recover it")
        let recovered = await performLogin(userName: user.userName, password: user.password)
        guard let id = recovered.data?.userId, !id.isEmpty else { return "" }
        return id
    }

    // MARK: - Login

    func performLogin(userName: String, password: String) async -> ApiResponse<LoginData> {
        let req = TaskListRequest(userName: userName, password: password)
        do {
            let resp = try await api.getTaskList(req)
            guard resp.status == 0,
                  let apiData = resp.data,
                  let userInfo = apiData.userInfo else {
                return ApiResponse(status: 1, message: resp.message, data: nil)
            }

            let loginData = LoginData(
                userId: userInfo.userId ?? "",
                userName: userInfo.userName ?? userName,
                mobileNumber: userInfo.mobileNumber ?? "",
                email: userInfo.email ?? "",
                dob: userInfo.dob ?? "",
                bloodGroup: userInfo.bloodGroup ?? "",
                coachId: userInfo.coachId ?? "",
                levelId: userInfo.levelId ?? 1,
                lifeLinePass: userInfo.lifeLinePass ?? 0,
                todayTotalPoints: apiData.todayTotalPoints ?? 0,
                totalPoints: apiData.totalPoints ?? 0,
                totalStrikePoints: apiData.totalStrikePoints ?? 0,
                levelName: apiData.levelName ?? "",
                medalName: apiData.medalName ?? "",
                medalImage: apiData.medalImage ?? "",
                rewardName: apiData.rewardName ?? "",
                rewardImage: apiData.rewardImage ?? "",
                lifelinePopup: apiData.lifeLinePopup.map { pop in
                    LifelinePopupData(
                        showPopup: (pop.showPopup ?? 0) == 1,
                        lastSubmitDate: pop.lastSubmitDate ?? "",
                        daysMissed: pop.daysMissed ?? 0,
                        availableLifeLine: pop.availableLifeLine ?? 0
                    )
                }
            )

            loggedInUser = AppUser(
                userId: loginData.userId,
                userName: loginData.userName,
                role: "user",
                password: password
            )

            return ApiResponse(status: 0, message: "Login successful", data: loginData)
        } catch {
            return ApiResponse(status: 1, message: "Network Error: \(error)", data: nil)
        }
    }

    // MARK: - Fetch (user + task list)

    func fetchApiData(userName: String, password: String = "") async -> (LoginData?, [TaskData]) {
        let req = TaskListRequest(userName: userName, password: password)
        do {
            let resp = try await api.getTaskList(req)
            guard resp.status == 0, let apiData = resp.data else { return (nil, []) }

            let tasks: [TaskData] = (apiData.taskInfo ?? []).map { t in
                TaskData(
                    taskId: t.taskId ?? "",
                    title: t.taskTitle ?? "",
                    taskMessage: t.taskMessage ?? "",
                    proofType: t.proofType ?? "",
                    answerType: t.answerType ?? "None",
                    currentProofCount: 0,
                    requiredProofCount: t.proofCount ?? 0,
                    submittedValue: t.answer.flatMap { ($0.isEmpty || $0 == "null") ? nil : $0 },
                    lastProof: t.file.flatMap { $0.isEmpty ? nil : $0 },
                    earnedPoints: t.earnedPoints ?? 0,
                    isApproved: t.isApproved ?? 0,
                    taskStatus: t.taskStatus ?? 2,
                    file: t.file ?? "",
                    dropdownOptions: t.dropdownOptions ?? [],
                    inputValue: t.inputValue.flatMap { ($0.isEmpty || $0 == "null") ? nil : $0 }
                )
            }

            let loginData = apiData.userInfo.map { userInfo in
                LoginData(
                    userId: userInfo.userId ?? "",
                    userName: userInfo.userName ?? "",
                    mobileNumber: userInfo.mobileNumber ?? "",
                    email: userInfo.email ?? "",
                    dob: userInfo.dob ?? "",
                    bloodGroup: userInfo.bloodGroup ?? "",
                    coachId: userInfo.coachId ?? "",
                    levelId: userInfo.levelId ?? 1,
                    lifeLinePass: userInfo.lifeLinePass ?? 0,
                    todayTotalPoints: apiData.todayTotalPoints ?? 0,
                    totalPoints: apiData.totalPoints ?? 0,
                    totalStrikePoints: apiData.totalStrikePoints ?? 0,
                    levelName: apiData.levelName ?? "",
                    medalName: apiData.medalName ?? "",
                    medalImage: apiData.medalImage ?? "",
                    rewardName: apiData.rewardName ?? "",
                    rewardImage: apiData.rewardImage ?? "",
                    lifelinePopup: apiData.lifeLinePopup.map { pop in
                        LifelinePopupData(
                            showPopup: (pop.showPopup ?? 0) == 1,
                            lastSubmitDate: pop.lastSubmitDate ?? "",
                            daysMissed: pop.daysMissed ?? 0,
                            availableLifeLine: pop.availableLifeLine ?? 0
                        )
                    }
                )
            }

            // Keep the session's userId fresh; blanks are ignored so a
            // response without userInfo.userId leaves the good id intact.
            cacheUserId(loginData?.userId)

            return (loginData, tasks)
        } catch {
            print("fetchApiData error: \(error)")
            return (nil, [])
        }
    }

    // MARK: - Submit task

    func submitTask(
        taskId: String,
        userId: String,
        userName: String,
        imageData: String,
        proofCount: Int,
        inputVal: String?
    ) async -> ApiResponse<SubmissionResult> {
        // Never post a blank userId — work_flow.php answers that with
        // "Session expired", which reads as a logged-out user when in fact the
        // id just went missing from a task-list response. Recover it (from the
        // cached session, or a silent re-login) before going near the network.
        let resolvedUserId = await resolveUserId(preferred: userId)
        guard !resolvedUserId.isEmpty else {
            print("[SUBMIT_FLOW] Aborting submit: userId could not be resolved for \(userName)")
            return ApiResponse(
                status: 1,
                message: "Could not verify your account. Please log in again.",
                data: nil
            )
        }
        if resolvedUserId != userId {
            print("[SUBMIT_FLOW] userId recovered as \(resolvedUserId) (was '\(userId)')")
        }

        let typedInput: AnyEncodable?
        if let v = inputVal {
            if let i = Int(v) {
                typedInput = AnyEncodable(value: i)
            } else if let d = Double(v) {
                typedInput = AnyEncodable(value: d)
            } else {
                typedInput = AnyEncodable(value: v)
            }
        } else {
            typedInput = nil
        }

        let req = WorkflowSubmitRequest(
            id: UUID().uuidString,
            taskId: taskId,
            userId: resolvedUserId,
            userName: userName,
            proofInfo: imageData,
            proofCount: proofCount,
            inputVal: typedInput
        )

        do {
            let resp = try await api.submitTaskWorkflow(req)
            return ApiResponse(
                status: resp.status,
                message: resp.message,
                data: SubmissionResult(
                    taskId: resp.data?.taskId ?? taskId,
                    userId: resp.data?.userId.flatMap { $0.isEmpty ? nil : $0 } ?? resolvedUserId,
                    awardedPoints: resp.data?.awardedPoints ?? 0,
                    awardedGrade: resp.data?.awardedGrade ?? "Not Eligible",
                    level: 1,
                    result: resp.status == 0
                )
            )
        } catch {
            return ApiResponse(
                status: 1,
                message: "Network Error: \(error)",
                data: SubmissionResult(
                    taskId: taskId,
                    userId: resolvedUserId,
                    awardedPoints: 0,
                    awardedGrade: "Not Eligible",
                    level: 1,
                    result: false
                )
            )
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
            return ApiResponse(status: 1, message: "Network Error: \(error)", data: nil)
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
            return ApiResponse(status: 1, message: "Network Error: \(error)", data: nil)
        }
    }

    /// Notifies the server of a logout (action = logout) then clears the local
    /// session. `loginUserId` is optional — pass 0 to omit it, in which case
    /// the server skips the tbl_login_users activity stamp and just destroys
    /// its session. The local session is cleared regardless of the network
    /// result.
    @discardableResult
    func logoutRemote(loginUserId: Int = 0) async -> ApiResponse<Bool> {
        defer { logout() }
        do {
            let resp = try await api.logout(LogoutRequest(loginUserId: loginUserId))
            return ApiResponse(status: resp.status, message: resp.message, data: resp.status == 0)
        } catch {
            return ApiResponse(status: 1, message: "Network Error: \(error)", data: nil)
        }
    }

    func resetStrike(userId: String) async -> ApiResponse<Bool> {
        let memberId = Int(userId) ?? 0
        let req = UseLifelineRequest(memberId: memberId, type: "reset_strike")
        do {
            let resp = try await api.useLifeline(req)
            return ApiResponse(status: resp.status, message: resp.message, data: resp.status == 0)
        } catch {
            return ApiResponse(status: 1, message: "Network Error: \(error)", data: nil)
        }
    }
}

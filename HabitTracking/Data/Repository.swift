import Foundation
import Observation

@Observable
final class Repository {
    @MainActor static let shared = Repository()

    var loggedInUser: AppUser?

    @ObservationIgnored private let api = ApiClient.shared

    private init() {}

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
                level: userInfo.level ?? 1,
                lifeLinePass: userInfo.lifeLinePass ?? 0,
                todayTotalPoints: apiData.todayTotalPoints ?? 0,
                totalPoints: apiData.totalPoints ?? 0,
                totalStrikePoints: apiData.totalStrikePoints ?? 0,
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
                    level: userInfo.level ?? 1,
                    lifeLinePass: userInfo.lifeLinePass ?? 0,
                    todayTotalPoints: apiData.todayTotalPoints ?? 0,
                    totalPoints: apiData.totalPoints ?? 0,
                    totalStrikePoints: apiData.totalStrikePoints ?? 0,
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
            userId: userId,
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
                    userId: resp.data?.userId ?? userId,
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
                    userId: userId,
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

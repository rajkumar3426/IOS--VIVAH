import Foundation

struct ApiResponse<T> {
    let status: Int
    let message: String
    let data: T?
}

struct LoginData {
    let userId: String
    let userName: String
    let mobileNumber: String
    let email: String
    let dob: String
    let bloodGroup: String
    let coachId: String
    let level: Int
    let lifeLinePass: Int
    let todayTotalPoints: Int
    let totalPoints: Int
    let totalStrikePoints: Int
    let lifelinePopup: LifelinePopupData?
}

/// Mirrors the server's `lifeLinePopup` block. `showPopup == true` means the
/// client must show the confirmation dialog before the user can proceed.
struct LifelinePopupData {
    let showPopup: Bool
    let lastSubmitDate: String
    let daysMissed: Int
    let availableLifeLine: Int
}

struct TaskData: Identifiable, Equatable {
    let taskId: String
    var id: String { taskId }
    let title: String
    let taskMessage: String?
    let proofType: String
    let answerType: String
    let currentProofCount: Int
    let requiredProofCount: Int
    let submittedValue: String?
    let lastProof: String?
    let earnedPoints: Int
    let isApproved: Int
    /// taskStatus: 0 = Completed, 1 = Not Completed, 2 = Pending.
    /// Default to Pending so newly fetched tasks without an explicit status
    /// remain actionable.
    let taskStatus: Int
    let file: String?
    let dropdownOptions: [String]
    let inputValue: String?
}

struct SubmissionResult {
    let taskId: String
    let userId: String
    let awardedPoints: Int
    let awardedGrade: String
    let level: Int
    let result: Bool
}

struct AppUser {
    let userId: String
    let userName: String
    let role: String
    var password: String
}

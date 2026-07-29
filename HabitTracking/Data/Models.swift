import Foundation

extension String {
    /// `nil` when the string is empty or whitespace-only — lets call sites
    /// fall back with `??` instead of silently sending a blank value.
    var nonBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}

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
    let levelId: Int
    let lifeLinePass: Int
    let todayTotalPoints: Int
    let totalPoints: Int
    let totalStrikePoints: Int
    /// Level / medal / reward info served in the `data` block. Empty strings
    /// mean the server has nothing to show yet — the UI falls back to an
    /// "in progress" placeholder in that case.
    var levelName: String = ""
    var medalName: String = ""
    var medalImage: String = ""
    var rewardName: String = ""
    var rewardImage: String = ""
    let lifelinePopup: LifelinePopupData?
}

extension LoginData {
    /// Pulls the numeric part out of the server-provided `levelName`
    /// (e.g. "Level 3" -> 3). Falls back to `levelId` when the name has
    /// no digits.
    var levelNumber: Int {
        guard let range = levelName.range(of: "\\d+", options: .regularExpression),
              let n = Int(levelName[range]) else {
            return levelId
        }
        return n
    }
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
    /// `var` so the session can absorb a userId recovered later — see
    /// `Repository.resolveUserId(preferred:)`.
    var userId: String
    let userName: String
    let role: String
    var password: String
}

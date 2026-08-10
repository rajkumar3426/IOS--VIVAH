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
    /* Point totals arrive at login as zeros and are topped up from the habit
       row on every refresh, so the refresh can amend a cached profile instead
       of rebuilding one from a second login round-trip. */
    var todayTotalPoints: Int
    var totalPoints: Int
    /// Team 4 reports a habit *streak* here; the UI labels it accordingly.
    var totalStrikePoints: Int
    /// Habits completed today — a count of habits, not of days.
    var todayHabitCount: Int = 0
    /// The member's coach, by name. Blank until login.php has answered.
    var coachName: String = ""
    /// Lifetime count of qualifying days, beside the current run.
    var totalStreak: Int = 0
    /// From login.php. Team 4 has no level ladder, so the Level tab is hidden.
    var teamId: Int = 0
    /// Position within the member's own team, and across every team. Kept as
    /// text because the server sends "-" until a rank has been computed.
    var teamRank: String = ""
    var overallRank: String = ""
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
    /// Placeholder for the typed field, e.g. "Business Center ID". Falls back
    /// to the answer type, which on its own reads as "Enter Text".
    var inputHint: String? = nil
    /// One answer satisfies the task, not all of them — Daily Learning takes
    /// written text, an audio recording or a photo.
    var allowsEither: Bool = false
    /// The ways to answer, in the order the chips are shown. Only read when
    /// `allowsEither` is true; "Text" means typed, anything else means a file.
    var answerChoices: [String] = []
    /// Replaces the generic "n/N Submitted" line on the card when a task counts
    /// progress differently (weekly habits accept uploads all week).
    var progressLabel: String? = nil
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

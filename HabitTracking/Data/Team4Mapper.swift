import Foundation

/// Translates the Team 4 habit API into the `TaskData` shape the task UI already
/// renders. The habit API has no task catalog of its own — it returns one flat
/// row of scores and proof paths — so the catalog lives here, one entry per
/// column group.

/// Which list the task screen is showing.
enum TaskMode {
    case daily, weekly
}

extension String {
    /// Trimmed contents, or nil when the column is empty or the literal "null" —
    /// PHP writes that string into columns it has nothing to put in.
    var blankToNull: String? {
        let s = trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.lowercased() != "null" else { return nil }
        return s
    }

    /// The column as a whole number. MySQL hands back "100.00" as readily as
    /// "100", so it is parsed as a Double first and truncated.
    var intValue: Int {
        guard let d = Double(trimmingCharacters(in: .whitespaces)), d.isFinite else { return 0 }
        return Int(d)
    }
}

extension Optional where Wrapped == String {
    var blankToNull: String? { self?.blankToNull ?? nil }
    var intValue: Int { self?.intValue ?? 0 }
}

/// Absolute URL for a stored proof path. The column holds two conventions, and
/// they resolve to different places on the server:
///
///  - "uploads/twitter_x_123.jpg" — served from the web root. Written by the web
///    front end, and by team4_habit_submit.php too since it was aligned to the
///    same convention.
///  - "../uploads/twitter/x/123.jpg" — legacy rows from before that alignment,
///    when uploadFile() wrote relative to /api/team4_api/, so "../" lands in
///    /api/. Still on disk, so still resolved here.
///
/// Getting this wrong 404s every proof thumbnail.
func team4MediaUrl(_ raw: String?) -> String? {
    guard let path = raw.blankToNull else { return nil }
    if path.hasPrefix("http://") || path.hasPrefix("https://") { return path }
    if path.hasPrefix("../") {
        let tail = String(path.dropFirst(3).drop(while: { $0 == "/" }))
        return ApiClient.mediaBaseURL + "api/" + tail
    }
    return ApiClient.mediaBaseURL + String(path.drop(while: { $0 == "/" }))
}

/// Proof columns hold a comma-separated list when a habit allows many uploads.
private func csv(_ raw: String?) -> [String] {
    guard let joined = raw.blankToNull else { return [] }
    return joined.split(separator: ",").compactMap { String($0).blankToNull }
}

private func lastProof(_ raw: String?) -> String? {
    team4MediaUrl(csv(raw).last)
}

// MARK: - Daily

private struct DailyHabit {
    let id: String
    let title: String
    let message: String
    let proofType: String
    let answerType: String
    var dropdownOptions: [String] = []
    let score: (Team4HabitRow) -> Int
    let proof: (Team4HabitRow) -> String?
    /// Uploads recorded so far — drives the "n/N" progress on multi-upload habits.
    let uploaded: (Team4HabitRow) -> Int
    var required: Int = 1
    var input: (Team4HabitRow) -> String? = { _ in nil }
    /// Placeholder for the typed field — "Enter Text" says nothing useful.
    var inputHint: String? = nil
    /// Ways to answer, of which exactly one is used. Empty = the habit needs its
    /// proof and its typed value together, the way every other one does.
    var answerChoices: [String] = []
    /// Accepts more than one submission a day, each scoring again. Such a habit
    /// never moves to Completed — that section is read-only, and closing the
    /// card would block the rest of the day's entries.
    var repeatable: Bool = false
    /// A habit counts as done even without a photo (learning accepts text).
    let done: (Team4HabitRow) -> Bool
}

/// Order matters — this is the order the chips appear in the submit sheet.
let learningAnswerTypes = ["Text", "Audio", "Image"]

private let incomeSlabs =
    ["4000", "8000", "12000", "16000", "20000", "24000", "28000", "32000"]

private let dailyHabits: [DailyHabit] = [
    DailyHabit(
        id: "wakeup",
        title: "Wake Up Early",
        message: "Wake up before 4:45 AM and upload proof — 100 points. Before 5:45 AM — 50 points.",
        proofType: "Photos",
        answerType: "None",
        score: { $0.wakeupScore.intValue },
        proof: { team4MediaUrl($0.wakeImage) },
        uploaded: { $0.wakeImage.blankToNull != nil ? 1 : 0 },
        done: { $0.wakeImage.blankToNull != nil }
    ),
    DailyHabit(
        id: "login",
        title: "Business Center Login",
        message: "100 points for every Business Center ID. You can submit more than once a day — each ID can only be used once.",
        proofType: "Photos",
        answerType: "Text",
        score: { $0.loginScore.intValue },
        proof: { lastProof($0.loginImage) },
        uploaded: { csv($0.loginImage).count },
        input: { $0.businessCenterId.blankToNull },
        inputHint: "Business Center ID",
        repeatable: true,
        done: { $0.loginImage.blankToNull != nil }
    ),
    DailyHabit(
        id: "walking",
        title: "Walking",
        message: "5000 steps = 200 points, 3000 steps = 50 points.",
        proofType: "Photos",
        answerType: "Number",
        score: { $0.walkingScore.intValue },
        proof: { team4MediaUrl($0.walkImage) },
        uploaded: { $0.walkImage.blankToNull != nil ? 1 : 0 },
        input: { $0.steps.blankToNull.flatMap { s in s.intValue > 0 ? s : nil } },
        inputHint: "Steps walked",
        done: { $0.walkImage.blankToNull != nil }
    ),
    DailyHabit(
        id: "todo",
        title: "To-Do List",
        message: "Upload your to-do list before 5:00 AM — 100 points.",
        proofType: "Photos",
        answerType: "None",
        score: { $0.todoScore.intValue },
        proof: { team4MediaUrl($0.todoImage) },
        uploaded: { $0.todoImage.blankToNull != nil ? 1 : 0 },
        done: { $0.todoImage.blankToNull != nil }
    ),
    DailyHabit(
        id: "twitter",
        title: "Twitter Post",
        message: "Upload a screenshot of today's Twitter post — 100 points.",
        proofType: "Photos",
        answerType: "None",
        score: { $0.twitterScore.intValue },
        proof: { team4MediaUrl($0.twitterImage) },
        uploaded: { $0.twitterImage.blankToNull != nil ? 1 : 0 },
        done: { $0.twitterImage.blankToNull != nil }
    ),
    DailyHabit(
        id: "learning",
        title: "Daily Learning",
        message: "Write what you learned today, record it as audio, or upload a photo — 100 points.",
        proofType: "Audios",
        // "LongText" so the sheet gives it the multi-line box; a plain "Text"
        // habit like the Business Center ID gets a single-line one.
        answerType: "LongText",
        score: { $0.learningScore.intValue },
        // Only one of the three is stored per day, so whichever is filled is the proof.
        proof: { team4MediaUrl($0.learningImage.blankToNull ?? $0.learningAudio) },
        uploaded: {
            ($0.learningAudio.blankToNull != nil || $0.learningImage.blankToNull != nil) ? 1 : 0
        },
        input: { $0.learningText.blankToNull },
        inputHint: "What did you learn today?",
        answerChoices: learningAnswerTypes,
        // Any one of text, audio or image satisfies it — matching the server's own count.
        done: {
            $0.learningText.blankToNull != nil ||
            $0.learningAudio.blankToNull != nil ||
            $0.learningImage.blankToNull != nil
        }
    ),
    DailyHabit(
        id: "income",
        title: "Daily Income",
        message: "Select today's income and upload proof.",
        proofType: "Photos",
        answerType: "Dropdown",
        dropdownOptions: incomeSlabs,
        score: { $0.incomeScore.intValue },
        proof: { team4MediaUrl($0.incomeImage) },
        uploaded: { $0.incomeImage.blankToNull != nil ? 1 : 0 },
        input: { $0.income.blankToNull.flatMap { v in v.intValue > 0 ? v : nil } },
        done: { $0.incomeImage.blankToNull != nil }
    )
]

extension Team4HabitRow {
    /// Builds the daily task cards from today's habit row.
    func toDailyTasks() -> [TaskData] {
        dailyHabits.map { habit in
            let done = habit.done(self)
            let points = habit.score(self)
            let proof = habit.proof(self)
            let uploads = habit.uploaded(self)
            return TaskData(
                taskId: habit.id,
                title: habit.title,
                taskMessage: habit.message,
                proofType: habit.proofType,
                answerType: habit.answerType,
                currentProofCount: uploads,
                // A repeatable habit always asks for one more than it has, so the
                // card stays actionable however many entries are already in.
                requiredProofCount: habit.repeatable ? uploads + 1 : habit.required,
                submittedValue: habit.input(self),
                lastProof: proof,
                earnedPoints: points,
                // 0 = auto-approved, 1 = submitted but scored nothing (late /
                // off-target), 2 = nothing submitted yet.
                isApproved: !done ? 2 : (points > 0 ? 0 : 1),
                // Repeatable habits stay Pending all day — Completed is read-only.
                taskStatus: (done && !habit.repeatable) ? 0 : 2,
                file: proof,
                dropdownOptions: habit.dropdownOptions,
                inputValue: habit.input(self),
                inputHint: habit.inputHint,
                allowsEither: !habit.answerChoices.isEmpty,
                answerChoices: habit.answerChoices,
                // "3/4 Submitted" is meaningless with no fixed target; show the tally.
                progressLabel: !habit.repeatable
                    ? nil
                    : (uploads == 0 ? "Not submitted yet" : "\(uploads) submitted · \(points) pts")
            )
        }
    }
}

// MARK: - Submit spec

/// What team4_habit_submit.php expects for one action: the `$_FILES` key it
/// reads the proof from, and the `$_POST` key the typed value goes under.
struct Team4SubmitSpec {
    let action: String
    let fileField: String
    /// Nil when the action takes no typed input.
    var inputField: String? = nil
    /// Fields the server needs that the user never types.
    var extras: [String: String] = [:]
    var requiresProof: Bool = true
}

/// Resolves the submit contract for a task card.
///
/// Two actions post a value the UI does not collect:
///  - weekly_rider: the endpoint takes points straight from the request
///    (`intval($data['points'] ?? 0)`), so omitting it would bank a zero-point
///    upload. 100 matches every rider row on record.
///  - learning: the server branches on learning_type, and reads the file from a
///    different $_FILES key per type, so `answerChoice` decides both. It falls
///    back to text-or-audio for a caller that has no choice to pass.
func submitSpecFor(
    taskId: String,
    hasText: Bool,
    answerChoice: String? = nil
) -> Team4SubmitSpec? {
    switch taskId {
    case "wakeup":  return Team4SubmitSpec(action: "wakeup",  fileField: "wake_image")
    case "twitter": return Team4SubmitSpec(action: "twitter", fileField: "twitter_image")
    case "todo":    return Team4SubmitSpec(action: "todo",    fileField: "todo_image")
    case "login":
        return Team4SubmitSpec(
            action: "login", fileField: "login_image", inputField: "business_center_id"
        )
    case "walking":
        return Team4SubmitSpec(action: "walking", fileField: "walk_image", inputField: "steps")
    case "income":
        return Team4SubmitSpec(action: "income", fileField: "income_image", inputField: "income")
    case "learning":
        let type = answerChoice.flatMap { learningAnswerTypes.contains($0) ? $0 : nil }
            ?? (hasText ? "Text" : "Audio")
        return Team4SubmitSpec(
            action: "learning",
            fileField: type == "Image" ? "learning_image" : "learning_audio",
            inputField: "learning_text",
            extras: ["learning_type": type],
            // Text alone satisfies this habit, so no proof file is required.
            requiresProof: type != "Text"
        )
    // duration is measured from the file at submit time, not typed by the user.
    case "weekly_public":
        return Team4SubmitSpec(action: "weekly_public", fileField: "video")
    case "weekly_rider":
        return Team4SubmitSpec(
            action: "weekly_rider", fileField: "image", extras: ["points": "100"]
        )
    default:
        return nil
    }
}

// MARK: - Weekly

/// Folds one weekly upload list into a single card. Points accumulate across the
/// week, so the card shows the running total and the most recent proof.
func weeklyTask(
    taskId: String,
    title: String,
    message: String,
    proofType: String,
    items: [Team4WeeklyItem],
    weekStart: String?
) -> TaskData {
    let points = items.reduce(0) { $0 + $1.points.intValue }
    let latest = items.last
    let proof = team4MediaUrl(latest?.video ?? latest?.image)
    let weekLabel = weekStart.blankToNull.map { "\n\nWeek starting \($0)." } ?? ""
    // "3/4 Submitted" would be meaningless here — the week has no fixed target.
    let label = items.isEmpty
        ? "Not submitted yet"
        : "\(items.count) upload\(items.count == 1 ? "" : "s") · \(points) pts"
    return TaskData(
        taskId: taskId,
        title: title,
        taskMessage: message + weekLabel,
        proofType: proofType,
        answerType: "None",
        currentProofCount: items.count,
        // Weekly habits accept repeat uploads; keep the card actionable by
        // asking for one more than has already landed.
        requiredProofCount: items.count + 1,
        submittedValue: nil,
        lastProof: proof,
        earnedPoints: points,
        isApproved: items.isEmpty ? 2 : 0,
        // Never 0 — a weekly habit stays open for more uploads all week, and
        // marking it complete would move the card into the read-only section.
        taskStatus: 2,
        file: proof,
        dropdownOptions: [],
        inputValue: nil,
        progressLabel: label
    )
}

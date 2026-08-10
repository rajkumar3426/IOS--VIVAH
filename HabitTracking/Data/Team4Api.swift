import Foundation

/// Team 4 habit API (`/api/team4_api/`).
///
/// Two things shape these models:
///  - MySQL columns come back as JSON *strings* ("100", "4", null) while a few
///    computed values come back as numbers. Every scalar is therefore declared
///    `String?` behind `@Flexible` and converted at the mapping layer — that is
///    the only declaration that survives both token types.
///  - login.php stamps the PHP session and team4_habit_list.php refuses to
///    answer without it ("Login Required"), so every call here rides the shared
///    PHPSESSID cookie held by `ApiClient`.

// MARK: - Flexible scalar

/// Decodes a JSON string, number or bool into a `String?`, so a column the API
/// quotes in one response and leaves bare in the next still lands in one field.
@propertyWrapper
struct Flexible: Decodable {
    var wrappedValue: String?

    init(wrappedValue: String?) { self.wrappedValue = wrappedValue }

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            wrappedValue = nil
        } else if let s = try? c.decode(String.self) {
            wrappedValue = s
        } else if let i = try? c.decode(Int.self) {
            wrappedValue = String(i)
        } else if let d = try? c.decode(Double.self) {
            wrappedValue = String(d)
        } else {
            wrappedValue = nil
        }
    }
}

extension KeyedDecodingContainer {
    /// Lets a `@Flexible` field be absent from the payload entirely — the
    /// synthesized decoder calls this overload, which supplies nil rather than
    /// throwing and failing the whole response.
    func decode(_ type: Flexible.Type, forKey key: Key) throws -> Flexible {
        try decodeIfPresent(Flexible.self, forKey: key) ?? Flexible(wrappedValue: nil)
    }

    /// `status` arrives as a bare number in every response on record, but the
    /// Android client reads it through a lenient parser — a quoted one there is
    /// a value, here it would be a thrown error and a blank screen.
    func lenientInt(_ key: Key, default fallback: Int) -> Int {
        if let i = try? decode(Int.self, forKey: key) { return i }
        if let s = try? decode(String.self, forKey: key), let i = Int(s) { return i }
        return fallback
    }
}

// MARK: - Request

struct Team4Request: Encodable {
    let username: String
    let password: String
    let action: String
}

// MARK: - login.php

struct Team4LoginResponse: Decodable {
    let status: Int
    let message: String?
    /// Note the key is `user`, not `data` — this API does not use the `data`
    /// envelope the dynamic task engine uses.
    let user: Team4User?

    enum CodingKeys: String, CodingKey { case status, message, user }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.lenientInt(.status, default: 1)
        message = try c.decodeIfPresent(String.self, forKey: .message)
        // A rejected login can answer with `user: []` rather than omitting the
        // key. That is not a user object, but it must not fail the decode and
        // turn a plain "Invalid Password" into an unreadable parse error.
        user = try? c.decodeIfPresent(Team4User.self, forKey: .user)
    }
}

struct Team4User: Decodable {
    @Flexible var id: String?
    @Flexible var name: String?
    @Flexible var username: String?
    @Flexible var teamId: String?
    /// "0" when no coach of this team is assigned — submits are refused server
    /// side until an admin assigns one.
    @Flexible var coachId: String?
    @Flexible var coachName: String?
    /// Lifetime count of qualifying days. The habit row has no column for it,
    /// so login.php is the only place it comes from.
    @Flexible var totalStreak: String?
    /// Position within the member's own team, and across every team. Sent as a
    /// number once ranked and as "-" before that, which is why they ride
    /// `Flexible` like every other scalar here.
    @Flexible var teamRank: String?
    @Flexible var overallRank: String?

    enum CodingKeys: String, CodingKey {
        case id, name, username, teamRank, overallRank
        case teamId = "team_id"
        case coachId = "coach_id"
        case coachName = "coach_name"
        // Spelled without a separator, unlike its neighbours.
        case totalStreak = "totalstreak"
    }
}

// MARK: - team4_habit_list.php — action = "load"

struct Team4HabitListResponse: Decodable {
    let status: Int
    let message: String?
    let data: Team4HabitRow?

    enum CodingKeys: String, CodingKey { case status, message, data }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.lenientInt(.status, default: 1)
        message = try c.decodeIfPresent(String.self, forKey: .message)
        // A failure answers with `data: []`, which is not a row — decode it as
        // "no row" instead of letting the whole response fail to parse.
        data = try? c.decodeIfPresent(Team4HabitRow.self, forKey: .data)
    }
}

/// One row of `team4_habit_tracking` — today's habits for the logged-in user.
struct Team4HabitRow: Decodable {
    @Flexible var id: String?
    @Flexible var username: String?
    @Flexible var loginUsername: String?
    @Flexible var entryDate: String?

    @Flexible var wakeupScore: String?
    @Flexible var wakeImage: String?
    @Flexible var wakeupTime: String?

    @Flexible var twitterScore: String?
    @Flexible var twitterImage: String?

    @Flexible var loginScore: String?
    @Flexible var businessCenterId: String?
    @Flexible var loginImage: String?

    @Flexible var walkingScore: String?
    @Flexible var steps: String?
    @Flexible var walkImage: String?

    @Flexible var todoScore: String?
    @Flexible var todoImage: String?
    @Flexible var todoTime: String?

    @Flexible var learningScore: String?
    @Flexible var learningType: String?
    @Flexible var learningText: String?
    @Flexible var learningAudio: String?
    @Flexible var learningImage: String?

    @Flexible var income: String?
    @Flexible var incomeScore: String?
    @Flexible var incomeImage: String?

    @Flexible var publicSpeakingScore: String?
    @Flexible var publicSpeakingVideo: String?

    @Flexible var riderScore: String?
    @Flexible var riderImage: String?

    @Flexible var todayHabitCount: String?
    /// Days in the run they are on now.
    @Flexible var streakCount: String?
    /// Every qualifying day ever, consecutive or not. Computed by the endpoint.
    @Flexible var totalStreak: String?
    @Flexible var totalScore: String?

    enum CodingKeys: String, CodingKey {
        case id, username, steps, income
        case loginUsername = "login_username"
        case entryDate = "entry_date"

        case wakeupScore = "wakeup_score"
        case wakeImage = "wake_image"
        case wakeupTime = "wakeup_time"

        case twitterScore = "twitter_score"
        case twitterImage = "twitter_image"

        case loginScore = "login_score"
        case businessCenterId = "business_center_id"
        case loginImage = "login_image"

        case walkingScore = "walking_score"
        case walkImage = "walk_image"

        case todoScore = "todo_score"
        case todoImage = "todo_image"
        case todoTime = "todo_time"

        case learningScore = "learning_score"
        case learningType = "learning_type"
        case learningText = "learning_text"
        case learningAudio = "learning_audio"
        case learningImage = "learning_image"

        case incomeScore = "income_score"
        case incomeImage = "income_image"

        case publicSpeakingScore = "public_speaking_score"
        case publicSpeakingVideo = "public_speaking_video"

        case riderScore = "rider_score"
        case riderImage = "rider_image"

        case todayHabitCount = "today_habit_count"
        case streakCount = "streak_count"
        case totalStreak = "total_streak"
        case totalScore = "total_score"
    }
}

// MARK: - team4_habit_list.php — action = "weekly_public" / "weekly_rider"

struct Team4WeeklyResponse: Decodable {
    let status: Int
    let message: String?
    let weekStart: String?
    let totalUploads: Int?
    let data: [Team4WeeklyItem]?

    enum CodingKeys: String, CodingKey {
        case status, message, data
        case weekStart = "week_start"
        case totalUploads = "total_uploads"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.lenientInt(.status, default: 1)
        message = try c.decodeIfPresent(String.self, forKey: .message)
        weekStart = try c.decodeIfPresent(String.self, forKey: .weekStart)
        totalUploads = try? c.decodeIfPresent(Int.self, forKey: .totalUploads)
        data = try? c.decodeIfPresent([Team4WeeklyItem].self, forKey: .data)
    }
}

/// `video` is present for weekly_public, `image` for weekly_rider.
struct Team4WeeklyItem: Decodable {
    @Flexible var id: String?
    @Flexible var habitName: String?
    @Flexible var video: String?
    @Flexible var image: String?
    @Flexible var duration: String?
    @Flexible var points: String?
    @Flexible var weekStart: String?
    @Flexible var createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id, video, image, duration, points
        case habitName = "habit_name"
        case weekStart = "week_start"
        case createdAt = "created_at"
    }
}

// MARK: - team4_habit_submit.php

struct Team4SubmitResponse: Decodable {
    let status: Int
    let message: String?
    /// `data` is the refreshed habit row for the daily actions, but an empty
    /// JSON array for the weekly ones (PHP's `success($msg)` defaults it to
    /// `[]`), so a non-object payload decodes to nil rather than failing the
    /// whole response.
    let row: Team4HabitRow?

    enum CodingKeys: String, CodingKey { case status, message, data }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.lenientInt(.status, default: 1)
        message = try c.decodeIfPresent(String.self, forKey: .message)
        row = try? c.decodeIfPresent(Team4HabitRow.self, forKey: .data)
    }
}

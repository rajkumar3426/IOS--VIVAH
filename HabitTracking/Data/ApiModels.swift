import Foundation

// MARK: - Login + Task list

struct TaskListRequest: Encodable {
    let userName: String
    let password: String
    let action: String

    init(userName: String, password: String, action: String = "login") {
        self.userName = userName
        self.password = password
        self.action = action
    }
}

struct TaskApiResponse: Decodable {
    let status: Int
    let message: String
    let data: TaskApiData?
}

struct TaskApiData: Decodable {
    let userInfo: ApiUserInfo?
    let todayTotalPoints: Int?
    let totalPoints: Int?
    let totalStrikePoints: Int?
    let levelId: Int?
    let levelName: String?
    let medalName: String?
    let medalImage: String?
    let rewardName: String?
    let rewardImage: String?
    let lifeLinePopup: ApiLifelinePopup?
    let taskInfo: [ApiTaskInfo]?
}

struct ApiUserInfo: Decodable {
    let userId: String?
    let userName: String?
    let mobileNumber: String?
    let email: String?
    let dob: String?
    let bloodGroup: String?
    let coachId: String?
    let levelId: Int?
    let lifeLinePass: Int?
}

struct ApiLifelinePopup: Decodable {
    let showPopup: Int?
    let lastSubmitDate: String?
    let daysMissed: Int?
    let availableLifeLine: Int?
}

struct ApiTaskInfo: Decodable {
    let taskId: String?
    let taskTitle: String?
    let taskMessage: String?
    let proofType: String?
    let proofCount: Int?
    let answerType: String?
    let earnedPoints: Int?
    let answer: String?
    let file: String?
    let isApproved: Int?
    let taskStatus: Int?
    let dropdownOptions: [String]?
    let inputValue: String?

    enum CodingKeys: String, CodingKey {
        case taskId, taskTitle, taskMessage, proofType, proofCount, answerType
        case earnedPoints, answer, file, isApproved, taskStatus, dropdownOptions
        case inputValue = "input_value"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        taskId           = c.decodeFlexibleString(.taskId)
        taskTitle        = try c.decodeIfPresent(String.self, forKey: .taskTitle)
        taskMessage      = try c.decodeIfPresent(String.self, forKey: .taskMessage)
        proofType        = try c.decodeIfPresent(String.self, forKey: .proofType)
        proofCount       = try c.decodeIfPresent(Int.self,    forKey: .proofCount)
        answerType       = try c.decodeIfPresent(String.self, forKey: .answerType)
        earnedPoints     = try c.decodeIfPresent(Int.self,    forKey: .earnedPoints)
        answer           = try c.decodeIfPresent(String.self, forKey: .answer)
        file             = try c.decodeIfPresent(String.self, forKey: .file)
        isApproved       = try c.decodeIfPresent(Int.self,    forKey: .isApproved)
        taskStatus       = try c.decodeIfPresent(Int.self,    forKey: .taskStatus)
        dropdownOptions  = try c.decodeIfPresent([String].self, forKey: .dropdownOptions)
        inputValue       = try c.decodeIfPresent(String.self, forKey: .inputValue)
    }
}

// MARK: - Workflow submit (work_flow.php)

struct WorkflowSubmitRequest: Encodable {
    let id: String
    let taskId: String
    let userId: String
    let userName: String
    let proofInfo: String
    let proofCount: Int
    let inputVal: AnyEncodable?
}

struct WorkflowSubmitResponse: Decodable {
    let status: Int
    let message: String
    let data: WorkflowSubmitData?
}

struct WorkflowSubmitData: Decodable {
    let taskId: String?
    let userId: String?
    let awardedPoints: Int?
    let awardedGrade: String?
    let isApproved: Int?

    enum CodingKeys: String, CodingKey {
        case taskId, userId, awardedPoints, awardedGrade, isApproved
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        taskId        = c.decodeFlexibleString(.taskId)
        userId        = c.decodeFlexibleString(.userId)
        awardedPoints = try c.decodeIfPresent(Int.self,    forKey: .awardedPoints)
        awardedGrade  = try c.decodeIfPresent(String.self, forKey: .awardedGrade)
        isApproved    = try c.decodeIfPresent(Int.self,    forKey: .isApproved)
    }
}

// Decodes a JSON value (String, Int, or Double) as a normalized String?.
// Returns nil if the key is absent or null.
private extension KeyedDecodingContainer {
    func decodeFlexibleString(_ key: Key) -> String? {
        if let s = try? decode(String.self, forKey: key) { return s }
        if let i = try? decode(Int.self,    forKey: key) { return String(i) }
        if let d = try? decode(Double.self, forKey: key) { return String(d) }
        return nil
    }
}

// MARK: - Lifeline action (shares the login_tasklist_response.php endpoint,
// dispatched via `action`. `type` selects the operation: "use_lifeline" or
// "reset_strike".)

struct UseLifelineRequest: Encodable {
    let action: String
    let memberId: Int
    let type: String

    init(memberId: Int, type: String, action: String = "lifeline_action") {
        self.memberId = memberId
        self.type = type
        self.action = action
    }
}

struct UseLifelineResponse: Decodable {
    let status: Int
    let message: String
    let remainingLifeLine: Int?
}

// MARK: - Change password (shares the login_tasklist_response.php endpoint,
// dispatched via `action`). Field names mirror the PHP contract: the member
// flow keys off `userName` (role defaults to "member"), `newPassword` carries
// the new plain password, and `changedBy` (required by the server) is the
// username of whoever is performing the change. `loginUserId` is optional and
// only used by the server for the leader/coach flow.

struct ChangePasswordRequest: Encodable {
    let action: String
    let userName: String
    let role: String
    let newPassword: String
    let changedBy: String
    let loginUserId: Int

    init(
        userName: String,
        role: String = "member",
        newPassword: String,
        changedBy: String,
        loginUserId: Int = 0,
        action: String = "change_password"
    ) {
        self.action = action
        self.userName = userName
        self.role = role
        self.newPassword = newPassword
        self.changedBy = changedBy
        self.loginUserId = loginUserId
    }
}

struct ChangePasswordResponse: Decodable {
    let status: Int
    let message: String
    let emailSentTo: String?
    let emailSent: Bool?
}

// MARK: - Logout (shares the login_tasklist_response.php endpoint, dispatched
// via `action`). `loginUserId` is optional (0 = omit); the server only uses it
// to stamp last-activity on tbl_login_users and always destroys the PHP
// session regardless.

struct LogoutRequest: Encodable {
    let action: String
    let loginUserId: Int

    init(loginUserId: Int = 0, action: String = "logout") {
        self.action = action
        self.loginUserId = loginUserId
    }
}

struct LogoutResponse: Decodable {
    let status: Int
    let message: String
}

// MARK: - AnyEncodable
// Wraps either a Number or a String for the polymorphic `inputVal` JSON field.
// Mirrors the Android side's `is_numeric()` matching behaviour.

struct AnyEncodable: Encodable {
    let value: Any?

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch value {
        case let v as Int:    try c.encode(v)
        case let v as Double: try c.encode(v)
        case let v as String: try c.encode(v)
        case nil:             try c.encodeNil()
        default:              try c.encodeNil()
        }
    }
}

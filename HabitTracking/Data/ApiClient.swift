import Foundation

enum ApiError: Error, LocalizedError {
    case http(Int)
    case decoding(Error, body: String)
    case network(Error)

    /// What the user is shown. The underlying value is logged instead — a
    /// DecodingError's description is a Swift type dump, and putting that in a
    /// toast tells the user nothing and hides the real message.
    var errorDescription: String? {
        switch self {
        case .http(let code):
            return "Server error (\(code)). Please try again."
        case .decoding:
            return "The server sent a response the app could not read."
        case .network:
            return "Could not reach the server. Check your connection and try again."
        }
    }
}

struct ApiClient {
    static let baseURL = URL(string: "https://activity.vibhatrainingandconsultancy.com/")!
    static let shared = ApiClient()

    /// Host that serves uploaded proof files. The habit API returns web-root
    /// relative paths ("uploads/wakeup_pra3245_1786214485.jpg"), so proof URLs
    /// resolve against the host root — not against the /api/team4_api/ path.
    static let mediaBaseURL = baseURL.absoluteString

    /// Keeps the PHP session alive across calls. The API is session based:
    /// login.php stamps `$_SESSION` and team4_habit_list.php refuses to answer
    /// without it ("Login Required"), as does team4_habit_submit.php. That
    /// session travels on the PHPSESSID cookie.
    ///
    /// An ephemeral configuration is used deliberately: its cookie storage is
    /// in-memory and process-scoped, which matches the app — there is no
    /// persisted login, so every launch goes through AuthScreen and gets a
    /// fresh session anyway. It also keeps a stale PHPSESSID from surviving an
    /// app restart on disk.
    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 30
        cfg.httpShouldSetCookies = true
        cfg.httpCookieAcceptPolicy = .always
        return URLSession(configuration: cfg)
    }()

    /// Forgets the cached PHP session cookie — call on logout so the next
    /// login starts clean instead of reusing the previous user's PHPSESSID.
    func clearSession() {
        guard let storage = session.configuration.httpCookieStorage else { return }
        storage.cookies?.forEach { storage.deleteCookie($0) }
    }

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = []
        return e
    }()

    private let decoder = JSONDecoder()

    // MARK: - Transport

    private func send<Resp: Decodable>(
        _ req: URLRequest,
        path: String,
        responseType: Resp.Type
    ) async throws -> Resp {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw ApiError.network(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw ApiError.http(-1)
        }

        // Decoded inside the autoclosure, so a Release build never builds a
        // string out of the response body at all.
        debugLog("[API ← \(path) \(http.statusCode)] \(String(data: data, encoding: .utf8) ?? "<binary>")")

        guard (200..<300).contains(http.statusCode) else {
            throw ApiError.http(http.statusCode)
        }

        do {
            return try decoder.decode(Resp.self, from: data)
        } catch {
            let body = String(data: data, encoding: .utf8) ?? "<binary>"
            throw ApiError.decoding(error, body: body)
        }
    }

    private func post<Body: Encodable, Resp: Decodable>(
        path: String,
        body: Body,
        responseType: Resp.Type
    ) async throws -> Resp {
        let url = Self.baseURL.appendingPathComponent(path)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try encoder.encode(body)

        // The login body carries the member's password. Kept inside the
        // autoclosure so a Release build never renders it, anywhere.
        debugLog("[API → \(path)] \(String(data: req.httpBody ?? Data(), encoding: .utf8) ?? "")")

        return try await send(req, path: path, responseType: responseType)
    }

    /// Posts `fields` as `$_POST` values and `file` as the one `$_FILES` entry.
    private func postMultipart<Resp: Decodable>(
        path: String,
        fields: [String: String],
        file: Multipart.FilePart?,
        responseType: Resp.Type
    ) async throws -> Resp {
        let url = Self.baseURL.appendingPathComponent(path)
        let boundary = "Boundary-\(UUID().uuidString)"

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue(
            "multipart/form-data; boundary=\(boundary)",
            forHTTPHeaderField: "Content-Type"
        )
        req.httpBody = Multipart.body(boundary: boundary, fields: fields, file: file)

        debugLog("[API → \(path)] fields=\(fields) file=\(file?.fieldName ?? "none")")

        return try await send(req, path: path, responseType: responseType)
    }

    // MARK: - Team 4 habit endpoints

    func team4Login(_ req: Team4Request) async throws -> Team4LoginResponse {
        try await post(
            path: "api/team4_api/login.php",
            body: req,
            responseType: Team4LoginResponse.self
        )
    }

    /// action = "load"
    func team4DailyHabits(_ req: Team4Request) async throws -> Team4HabitListResponse {
        try await post(
            path: "api/team4_api/team4_habit_list.php",
            body: req,
            responseType: Team4HabitListResponse.self
        )
    }

    /// action = "weekly_public" | "weekly_rider" — same endpoint, list payload.
    func team4WeeklyHabits(_ req: Team4Request) async throws -> Team4WeeklyResponse {
        try await post(
            path: "api/team4_api/team4_habit_list.php",
            body: req,
            responseType: Team4WeeklyResponse.self
        )
    }

    /// Submits one habit. `fields` carries `action` plus whatever text fields
    /// that action needs; `file` is the proof, whose *part name* changes per
    /// action (login_image, wake_image, video, …) and is therefore baked into
    /// the part rather than this signature.
    func submitHabit(
        fields: [String: String],
        file: Multipart.FilePart?
    ) async throws -> Team4SubmitResponse {
        try await postMultipart(
            path: "api/team4_api/team4_habit_submit.php",
            fields: fields,
            file: file,
            responseType: Team4SubmitResponse.self
        )
    }

    // MARK: - Shared endpoints (dynamic task engine)

    func useLifeline(_ req: UseLifelineRequest) async throws -> UseLifelineResponse {
        try await post(
            path: "api/login_tasklist_response.php",
            body: req,
            responseType: UseLifelineResponse.self
        )
    }

    func changePassword(_ req: ChangePasswordRequest) async throws -> ChangePasswordResponse {
        try await post(
            path: "api/login_tasklist_response.php",
            body: req,
            responseType: ChangePasswordResponse.self
        )
    }
}

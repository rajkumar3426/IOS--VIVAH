import Foundation

enum ApiError: Error {
    case http(Int)
    case decoding(Error, body: String)
    case network(Error)
}

struct ApiClient {
    static let baseURL = URL(string: "https://habit.shadowws.in/")!
    static let shared = ApiClient()

    /// Keeps the PHP session alive across calls. The API is session based:
    /// login_tasklist_response.php stamps `$_SESSION['logged_in']` / `user_id`
    /// and work_flow.php refuses to submit without it ("Session expired. Please
    /// login again."). That session travels on the PHPSESSID cookie.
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

        #if DEBUG
        if let s = String(data: req.httpBody ?? Data(), encoding: .utf8) {
            print("[API → \(path)] \(s)")
        }
        #endif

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

        #if DEBUG
        if let s = String(data: data, encoding: .utf8) {
            print("[API ← \(path) \(http.statusCode)] \(s)")
        }
        #endif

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

    func getTaskList(_ req: TaskListRequest) async throws -> TaskApiResponse {
        try await post(
            path: "api/login_tasklist_response.php",
            body: req,
            responseType: TaskApiResponse.self
        )
    }

    func submitTaskWorkflow(_ req: WorkflowSubmitRequest) async throws -> WorkflowSubmitResponse {
        try await post(
            path: "api/work_flow.php",
            body: req,
            responseType: WorkflowSubmitResponse.self
        )
    }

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

    func logout(_ req: LogoutRequest) async throws -> LogoutResponse {
        try await post(
            path: "api/login_tasklist_response.php",
            body: req,
            responseType: LogoutResponse.self
        )
    }
}

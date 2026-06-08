import Foundation

enum ApiError: Error {
    case http(Int)
    case decoding(Error, body: String)
    case network(Error)
}

struct ApiClient {
    static let baseURL = URL(string: "https://habit.shadowws.in/")!
    static let shared = ApiClient()

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 30
        return URLSession(configuration: cfg)
    }()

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
}

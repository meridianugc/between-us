import Foundation

enum APIError: LocalizedError {
    case signedOut
    case server(String)

    var errorDescription: String? {
        switch self {
        case .signedOut: "That link doesn’t work anymore. Ask for a new one."
        case .server(let message): message
        }
    }
}

/// Talks to the Between Us server. The phone only holds this person's private code.
struct API {
    static let baseURL: URL = {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["BETWEENUS_URL"], let url = URL(string: s) { return url }
        #endif
        return URL(string: "https://between-us-psi-seven.vercel.app")!
    }()

    var token: String

    func home() async throws -> Home { try await send("GET", "home") }
    func moment(_ id: String) async throws -> Moment { try await send("GET", "moments/\(id)") }

    func start(title: String, text: String, secret: String) async throws -> Moment {
        try await send("POST", "moments", ["title": title, "text": text, "secret": secret])
    }

    func write(_ id: String, text: String, secret: String) async throws -> Moment {
        try await send("PUT", "moments/\(id)", ["text": text, "secret": secret])
    }

    /// These two wait on the AI, which can take a while.
    func makeCard(_ id: String) async throws -> Moment { try await send("POST", "moments/\(id)/card", timeout: 120) }
    func makeReading(_ id: String) async throws -> Moment { try await send("POST", "moments/\(id)/bridge", timeout: 120) }

    func approve(_ id: String, card: Card) async throws -> Moment { try await send("POST", "moments/\(id)/approve", card) }
    func addMissing(_ id: String, more: String) async throws -> Moment { try await send("POST", "moments/\(id)/missing", ["more": more]) }
    func understood(_ id: String) async throws -> Moment { try await send("POST", "moments/\(id)/understood") }
    func delete(_ id: String) async throws { let _: Done = try await send("DELETE", "moments/\(id)") }

    func join() async throws { let _: Done = try await send("POST", "account/join") }
    func saveNames(me: String, partner: String) async throws {
        let _: Done = try await send("POST", "account/names", ["me": me, "partner": partner])
    }
    func invitePartner() async throws -> String { (try await send("POST", "account/invite") as Token).token }
    func replaceLink() async throws -> String { (try await send("POST", "account/link") as Token).token }

    static func link(for token: String) -> URL { baseURL.appending(path: "in/\(token)") }

    // MARK: - Plumbing

    private struct Done: Decodable {}
    private struct Token: Decodable { var token: String }
    private struct Problem: Decodable { var error: String }

    private func send<T: Decodable>(_ method: String, _ path: String, timeout: TimeInterval = 30) async throws -> T {
        try await send(method, path, Optional<String>.none, timeout: timeout)
    }

    private func send<T: Decodable, B: Encodable>(_ method: String, _ path: String, _ body: B?, timeout: TimeInterval = 30) async throws -> T {
        var request = URLRequest(url: Self.baseURL.appending(path: "api/\(path)"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        let (data, response) = try await Self.session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw APIError.signedOut }
        guard (200..<300).contains(status) else {
            throw APIError.server((try? JSONDecoder().decode(Problem.self, from: data))?.error ?? "Something broke on our side. Try again in a minute.")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    /// Nothing the two of them write is cached to disk.
    private static let session = URLSession(configuration: .ephemeral)
}

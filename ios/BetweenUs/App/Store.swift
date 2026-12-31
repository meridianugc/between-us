import Foundation
import Observation

@MainActor
@Observable
final class Store {
    private(set) var token: String?
    private(set) var home: Home?
    var path: [String] = []
    var problem: String?

    init() {
        #if DEBUG
        if let t = ProcessInfo.processInfo.environment["BETWEENUS_TOKEN"] {
            token = t
            return
        }
        #endif
        token = Keychain.load()
    }

    var me: Person { home?.me ?? Person(name: "", slot: 0, joined: false) }
    var partner: Person { home?.partner ?? Person(name: "your partner", slot: 1, joined: false) }

    func run<T>(_ call: (API) async throws -> T) async throws -> T {
        guard let token else { throw APIError.signedOut }
        do {
            return try await call(API(token: token))
        } catch APIError.signedOut {
            signOut()
            problem = APIError.signedOut.localizedDescription
            throw APIError.signedOut
        }
    }

    func refresh() async throws { home = try await run { try await $0.home() } }

    /// Takes a full link, a betweenus:// link, or just the code.
    static func code(from text: String) -> String? {
        let last = text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "/").last.map(String.init) ?? ""
        return last.range(of: "^[A-Za-z0-9_-]{16,100}$", options: .regularExpression) == nil ? nil : last
    }

    /// Checks the code before replacing whoever is signed in now.
    func signIn(code: String) async throws {
        let new = try await API(token: code).home()
        Keychain.save(code)
        token = code
        path = []
        problem = nil
        home = new
    }

    func replaceLink() async throws {
        let new = try await run { try await $0.replaceLink() }
        Keychain.save(new)
        token = new
    }

    func signOut() {
        Keychain.delete()
        Drafts.clearAll()
        token = nil
        home = nil
        path = []
    }
}

/// Unsent writing, kept on this phone so a call or a dead battery doesn't lose it.
enum Drafts {
    private static let prefix = "draft."
    static func load(_ key: String) -> String? { UserDefaults.standard.string(forKey: prefix + key) }
    static func save(_ key: String, _ text: String) { UserDefaults.standard.set(text, forKey: prefix + key) }
    static func clear(_ keys: String...) { keys.forEach { UserDefaults.standard.removeObject(forKey: prefix + $0) } }
    static func clearAll() {
        for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}

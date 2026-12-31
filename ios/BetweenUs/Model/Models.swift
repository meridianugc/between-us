import Foundation

struct Person: Decodable, Equatable {
    var name: String
    var slot: Int
    var joined: Bool
}

struct Home: Decodable {
    var me: Person
    var partner: Person
    var moments: [Moment]
}

struct Card: Codable, Equatable {
    var happened: String
    var felt: String
    var meant: String
    var needed: String
}

struct Reading: Decodable, Equatable {
    var theyMeant: String
    var theyNeeded: String
    var couldSay: String
    var crossed: String
    var together: String
    var tryThis: String
}

struct Moment: Decodable, Equatable, Identifiable {
    enum Step: String, Decodable { case write, reflecting, support, review, waiting, building, read }

    struct Raw: Decodable, Equatable {
        var text: String
        var secret: String
    }

    struct Mine: Decodable, Equatable {
        var raw: Raw
        var card: Card?
        var support: String?
        var understood: Bool
        var revision: Int
    }

    struct Theirs: Decodable, Equatable {
        var started: Bool
        var approved: Bool
        var understood: Bool
        var card: Card?
    }

    var id: String
    var title: String
    var createdAt: String
    var step: Step
    var stale: Bool
    var me: Mine?
    var partner: Theirs
    var bridge: Reading?
    var status: String
    var yourTurn: Bool

    var day: String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return parser.date(from: createdAt)?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }
}

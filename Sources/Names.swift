import Foundation

/// What Pip calls you and what you call your town. Both stay on this Mac, and both can be left out.
extension Game {
    /// Nil if it was never asked, empty if you would rather not say. Settings can set it too.
    var you: String? {
        get { store.string(forKey: "you.name") }
        set { store.set(newValue.map { Self.tidy($0, 24) }, forKey: "you.name") }
    }
    /// The first thing said on a fresh day. Only a plain greeting takes your name; "Merry Christmas" is fine without.
    var hello: String {
        let g = greeting
        guard g.hasPrefix("Good "), let you, !you.isEmpty else { return g }
        return g + ", " + you
    }

    /// The name you gave the town, if you gave it one.
    var townNamed: String? {
        get { store.string(forKey: "town.name").flatMap { $0.isEmpty ? nil : $0 } }
        set { let n = Self.tidy(newValue ?? "", 30); store.set(n.isEmpty ? nil : n, forKey: "town.name") }
    }
    var townName: String { townNamed ?? "Your \(townSize)" }

    static func tidy(_ s: String, _ most: Int) -> String {
        String(s.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(most)).trimmingCharacters(in: .whitespaces)
    }

    /// The full name on the Mac's account. The tests have their own.
    static var account: () -> String = NSFullUserName
    /// The first name in a full one, as a guess to start from. Nothing when it is a role or a machine and not a person.
    static func firstName(_ full: String = account()) -> String {
        var words = full.split(whereSeparator: \.isWhitespace).map(String.init)
        // "Rivera, Ana" is the other way round.
        if let i = words.firstIndex(where: { $0.hasSuffix(",") }), i + 1 < words.count { words = Array(words[(i + 1)...]) }
        while words.count > 1, ["dr", "mr", "mrs", "ms", "miss", "mx", "prof", "professor", "sir"].contains(words[0].lowercased().trimmingCharacters(in: .punctuationCharacters)) { words.removeFirst() }
        guard var name = words.first?.trimmingCharacters(in: CharacterSet(charactersIn: ".,()\"")), name.count > 1, !name.contains(where: \.isNumber), !name.contains(where: { "@_/\\".contains($0) }),
              !["admin", "administrator", "user", "guest", "owner", "root", "test", "the", "mac", "macbook", "imac", "apple", "it", "home", "family", "office", "student", "staff", "school", "laptop", "computer", "local", "system", "default", "my"].contains(name.lowercased()) else { return "" }
        if name == name.lowercased() || name == name.uppercased() && name.count > 3 { name = name.prefix(1).uppercased() + name.dropFirst().lowercased() }
        return tidy(name, 24)
    }
}

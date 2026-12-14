/// The subshell block an element belongs to (s, p, d or f).
enum Block: String, Codable, CaseIterable, Sendable {
    case s, p, d, f

    var displayName: String { "\(rawValue)-block" }
}

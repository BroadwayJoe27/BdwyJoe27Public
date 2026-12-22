import Foundation

/// Where a value comes from, shown when its row is selected.
struct DataSource: Codable, Hashable, Sendable {
    let title: String
    let detail: String
    let url: URL?

    /// Every source, by the key `elements.json` uses.
    static let all: [String: DataSource] = {
        guard let url = Bundle.main.url(forResource: "sources", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let sources = try? JSONDecoder().decode([String: DataSource].self, from: data) else {
            assertionFailure("sources.json is missing or invalid")
            return [:]
        }
        return sources
    }()
}

import Foundation

/// The 118 elements, loaded from `elements.json` and checked on load.
struct ElementStore: Sendable {
    /// Elements in order of atomic number; `elements[0]` is hydrogen.
    let elements: [Element]

    static let expectedCount = 118
    /// Elements per period, periods 1–7.
    static let expectedPeriodCounts = [2, 8, 8, 18, 18, 32, 32]

    enum LoadError: Error, CustomStringConvertible {
        case missingResource
        case invalid([String])

        var description: String {
            switch self {
            case .missingResource: "elements.json is missing from the bundle"
            case .invalid(let problems): "elements.json is invalid:\n- " + problems.joined(separator: "\n- ")
            }
        }
    }

    /// Decodes and checks element data. Throws `LoadError.invalid` listing every problem found.
    init(data: Data) throws {
        let decoded = try JSONDecoder().decode([Element].self, from: data)
        let sorted = decoded.sorted { $0.number < $1.number }
        let problems = Self.problems(in: sorted)
        guard problems.isEmpty else { throw LoadError.invalid(problems) }
        elements = sorted
    }

    /// Loads the bundled `elements.json`. In debug builds a bad file stops the app at once.
    static func bundled(in bundle: Bundle = .main) throws -> ElementStore {
        do {
            guard let url = bundle.url(forResource: "elements", withExtension: "json") else {
                throw LoadError.missingResource
            }
            return try ElementStore(data: Data(contentsOf: url))
        } catch {
            assertionFailure("Element data failed to load: \(error)")
            throw error
        }
    }

    /// The element with this atomic number (1–118).
    func element(number: Int) -> Element? {
        elements.indices.contains(number - 1) ? elements[number - 1] : nil
    }

    func element(symbol: String) -> Element? {
        elements.first { $0.symbol == symbol }
    }

    /// Every way the data breaks the spec's rules (§4); empty when the data is good.
    /// Expects `elements` sorted by atomic number.
    static func problems(in elements: [Element]) -> [String] {
        var problems: [String] = []

        if elements.count != expectedCount {
            problems.append("expected \(expectedCount) elements, found \(elements.count)")
        }
        let numbers = elements.map(\.number)
        if numbers != Array(1...max(1, numbers.count)) || numbers.last != expectedCount {
            let missing = Set(1...expectedCount).subtracting(numbers).sorted()
            let extra = numbers.filter { !(1...expectedCount).contains($0) }
            let repeated = Dictionary(grouping: numbers, by: { $0 }).filter { $1.count > 1 }.keys.sorted()
            problems.append("atomic numbers are not exactly 1–\(expectedCount): missing \(missing), out of range \(extra), repeated \(repeated)")
        }

        let repeatedSymbols = Dictionary(grouping: elements.map(\.symbol), by: { $0 }).filter { $1.count > 1 }.keys.sorted()
        if !repeatedSymbols.isEmpty {
            problems.append("repeated symbols: \(repeatedSymbols.joined(separator: ", "))")
        }

        var periodCounts = Array(repeating: 0, count: expectedPeriodCounts.count)
        for element in elements {
            if periodCounts.indices.contains(element.period - 1) {
                periodCounts[element.period - 1] += 1
            } else {
                problems.append("\(element.symbol) has period \(element.period), outside 1–7")
            }
        }
        if periodCounts != expectedPeriodCounts {
            problems.append("elements per period are \(periodCounts), expected \(expectedPeriodCounts)")
        }

        for element in elements {
            if element.block == .f, element.group != nil {
                problems.append("\(element.symbol) is f-block but has group \(element.group!)")
            }
            if element.block != .f, !(1...18).contains(element.group ?? 0) {
                problems.append("\(element.symbol) needs a group from 1 to 18")
            }
        }
        return problems
    }
}

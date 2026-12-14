// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).

/// A subshell such as 3d: shell n and angular-momentum number ℓ.
struct Subshell: Hashable, Sendable, CustomStringConvertible {
    let n: Int
    let l: Int

    static let letters = ["s", "p", "d", "f"]

    /// Electrons the subshell holds: 2(2ℓ + 1).
    var capacity: Int { 2 * (2 * l + 1) }
    var description: String { "\(n)\(Self.letters[l])" }

    /// Parses "3d" style names.
    init?(_ name: some StringProtocol) {
        guard let first = name.first, let n = Int(String(first)),
              let letter = name.dropFirst().first, let l = Self.letters.firstIndex(of: String(letter)),
              name.count == 2 else { return nil }
        self.init(n: n, l: l)
    }

    init(n: Int, l: Int) {
        self.n = n
        self.l = l
    }
}

/// The electron an element adds compared with the element before it, under idealized filling.
struct AddedElectron: Hashable, Sendable {
    let subshell: Subshell
    /// How far into the subshell this electron is, 0 ..< capacity.
    let k: Int

    var n: Int { subshell.n }
    var l: Int { subshell.l }
    private var half: Int { 2 * l + 1 }
    /// Hund's rule: each orbital gets one electron (spin up) before any gets two.
    var spinUp: Bool { k < half }
    /// m_s: +½ or −½.
    var ms: Double { spinUp ? 0.5 : -0.5 }
    /// m_ℓ runs from +ℓ down to −ℓ within each spin (a convention, not physics).
    var ml: Int { spinUp ? l - k : l - (k - half) }
}

/// Idealized Madelung (Aufbau) filling for elements 1–118 (spec §6.6 step 1).
enum Aufbau {
    static let maxAtomicNumber = 118

    /// Subshells in filling order: by n + ℓ, then by n. Ends at 7p, which completes element 118.
    static let order: [Subshell] = {
        let all = (1...7).flatMap { n in (0..<min(n, 4)).map { Subshell(n: n, l: $0) } }
            .sorted { ($0.n + $0.l, $0.n) < ($1.n + $1.l, $1.n) }
        var total = 0
        return all.prefix { subshell in
            defer { total += subshell.capacity }
            return total < maxAtomicNumber
        }
    }()

    /// Index `z − 1` holds element z's added electron.
    static let addedElectrons: [AddedElectron] = order.flatMap { subshell in
        (0..<subshell.capacity).map { AddedElectron(subshell: subshell, k: $0) }
    }

    static func addedElectron(atomicNumber z: Int) -> AddedElectron {
        precondition((1...maxAtomicNumber).contains(z), "atomic number \(z) out of range")
        return addedElectrons[z - 1]
    }

    /// Idealized configuration: (subshell, electrons) in filling order.
    static func idealizedConfiguration(atomicNumber z: Int) -> [(subshell: Subshell, count: Int)] {
        var remaining = z
        var result: [(Subshell, Int)] = []
        for subshell in order where remaining > 0 {
            let count = min(subshell.capacity, remaining)
            result.append((subshell, count))
            remaining -= count
        }
        return result
    }

    /// Written like the data file: "1s2 2s2 2p6 3s2 3p6 4s2 3d6".
    static func idealizedConfigurationString(atomicNumber z: Int) -> String {
        idealizedConfiguration(atomicNumber: z).map { "\($0.subshell)\($0.count)" }.joined(separator: " ")
    }

    /// Reads a configuration like "1s2 2s2 2p6 3s2 3p6 4s1 3d5" into electron counts per subshell.
    static func parse(configuration: String) -> [Subshell: Int]? {
        var counts: [Subshell: Int] = [:]
        for term in configuration.split(separator: " ") {
            guard term.count >= 3, let subshell = Subshell(term.prefix(2)), let count = Int(term.dropFirst(2)) else { return nil }
            counts[subshell, default: 0] += count
        }
        return counts
    }

    /// True when an element's real configuration (from the data file) differs from the idealized one.
    static func isException(_ element: Element) -> Bool {
        let ideal = Dictionary(uniqueKeysWithValues: idealizedConfiguration(atomicNumber: element.number).map { ($0.subshell, $0.count) })
        return parse(configuration: element.electronConfiguration) != ideal
    }
}

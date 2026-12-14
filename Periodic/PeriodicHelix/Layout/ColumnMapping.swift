// Pure layout logic: no SwiftUI or RealityKit imports (spec §3).

/// Which elements sit under Sc and Y in group 3 (spec §5).
enum Group3Convention: String, CaseIterable, Sendable {
    /// 2021 IUPAC provisional recommendation: La–Yb and Ac–No are f-block; Lu and Lr are group 3.
    case luLr
    /// La and Ac are group 3; Ce–Lu and Th–Lr are f-block.
    case laAc

    var displayName: String {
        switch self {
        case .luLr: "Group 3: Sc, Y, Lu, Lr"
        case .laAc: "Group 3: Sc, Y, La, Ac"
        }
    }
}

/// A cell of the 32-column long-form table.
struct TableCell: Hashable, Sendable {
    let period: Int
    /// 0–31: s 0–1, f 2–15, d 16–25 (16 = group 3), p 26–31 (31 = noble gases).
    let column: Int
}

/// Places every element in the 32-column long-form table (spec §5).
/// Works from the atomic number alone, so it also cross-checks the data file.
enum ColumnMapping {
    static let columnCount = 32
    /// Atomic number of the first element of each period, periods 1–7.
    static let periodStarts = [1, 3, 11, 19, 37, 55, 87]
    static let maxAtomicNumber = 118

    static func period(ofAtomicNumber z: Int) -> Int {
        precondition((1...maxAtomicNumber).contains(z), "atomic number \(z) out of range")
        return periodStarts.lastIndex { $0 <= z }! + 1
    }

    static func cell(forAtomicNumber z: Int, convention: Group3Convention) -> TableCell {
        let period = period(ofAtomicNumber: z)
        let k = z - periodStarts[period - 1]   // position within the period, from 0
        let column: Int
        switch period {
        case 1:
            column = z == 1 ? 0 : 31            // H over the alkali metals, He over the noble gases
        case 2, 3:
            column = k < 2 ? k : 26 + (k - 2)
        case 4, 5:
            column = k < 2 ? k : k < 12 ? 16 + (k - 2) : 26 + (k - 12)
        default:                                // periods 6 and 7 fill all 32 columns
            switch convention {
            case .luLr:
                column = k
            case .laAc:
                if k == 2 { column = 16 }       // La / Ac move to group 3
                else if (3...16).contains(k) { column = k - 1 }  // Ce–Lu / Th–Lr shift left into the f-block
                else { column = k }
            }
        }
        return TableCell(period: period, column: column)
    }

    static func cell(for element: Element, convention: Group3Convention) -> TableCell {
        cell(forAtomicNumber: element.number, convention: convention)
    }

    /// The block of a column. He (column 31) is s-block even though it sits over the noble gases.
    static func block(forAtomicNumber z: Int, convention: Group3Convention) -> Block {
        if z == 2 { return .s }
        return block(forColumn: cell(forAtomicNumber: z, convention: convention).column)
    }

    static func block(forColumn column: Int) -> Block {
        switch column {
        case 0...1: .s
        case 2...15: .f
        case 16...25: .d
        default: .p
        }
    }

    /// The IUPAC group of a column: 1–18, or nil for f-block columns.
    static func group(forColumn column: Int) -> Int? {
        switch column {
        case 0...1: column + 1
        case 2...15: nil
        default: column - 13
        }
    }
}

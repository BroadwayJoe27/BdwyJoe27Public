import Testing
@testable import PeriodicHelix

/// Spec §10 test 2: every element gets exactly one cell, with no collisions, under both conventions.
@Suite struct ColumnMappingTests {
    let store = try! ElementStore.bundled()
    static let conventions = Group3Convention.allCases

    @Test(arguments: conventions)
    func everyElementHasOneCellAndNoCellIsShared(convention: Group3Convention) {
        let cells = store.elements.map { ColumnMapping.cell(for: $0, convention: convention) }
        #expect(cells.count == 118)
        #expect(Set(cells).count == 118, "two elements share a cell")
        for cell in cells {
            #expect((1...7).contains(cell.period))
            #expect((0..<32).contains(cell.column))
        }
    }

    @Test(arguments: conventions)
    func periodsSixAndSevenFillAll32Columns(convention: Group3Convention) {
        for period in [6, 7] {
            let columns = store.elements.filter { $0.period == period }
                .map { ColumnMapping.cell(for: $0, convention: convention).column }
            #expect(Set(columns) == Set(0..<32), "period \(period)")
        }
    }

    @Test(arguments: conventions)
    func emptyColumnsAreTheExpectedGaps(convention: Group3Convention) {
        func columns(_ period: Int) -> Set<Int> {
            Set(store.elements.filter { $0.period == period }.map { ColumnMapping.cell(for: $0, convention: convention).column })
        }
        #expect(columns(1) == [0, 31])
        for p in [2, 3] { #expect(columns(p) == Set([0, 1] + Array(26...31))) }
        for p in [4, 5] { #expect(columns(p) == Set([0, 1] + Array(16...31))) }
    }

    @Test(arguments: conventions)
    func blocksSitInTheirColumnRanges(convention: Group3Convention) {
        for e in store.elements where e.number != 2 {
            let column = ColumnMapping.cell(for: e, convention: convention).column
            let block = ColumnMapping.block(forAtomicNumber: e.number, convention: convention)
            switch block {
            case .s: #expect((0...1).contains(column), "\(e.symbol)")
            case .f: #expect((2...15).contains(column), "\(e.symbol)")
            case .d: #expect((16...25).contains(column), "\(e.symbol)")
            case .p: #expect((26...31).contains(column), "\(e.symbol)")
            }
        }
    }

    @Test(arguments: conventions)
    func hydrogenAndHeliumPlacement(convention: Group3Convention) {
        #expect(ColumnMapping.cell(forAtomicNumber: 1, convention: convention) == TableCell(period: 1, column: 0))
        #expect(ColumnMapping.cell(forAtomicNumber: 2, convention: convention) == TableCell(period: 1, column: 31))
        #expect(ColumnMapping.block(forAtomicNumber: 2, convention: convention) == .s)
    }

    @Test func luLrConventionPlacesGroup3() {
        let cell = { ColumnMapping.cell(forAtomicNumber: $0, convention: .luLr).column }
        #expect(cell(21) == 16 && cell(39) == 16)   // Sc, Y
        #expect(cell(71) == 16 && cell(103) == 16)  // Lu, Lr in group 3
        #expect(cell(57) == 2 && cell(70) == 15)    // La–Yb fill the f-block
        #expect(cell(89) == 2 && cell(102) == 15)   // Ac–No fill the f-block
    }

    @Test func laAcConventionPlacesGroup3() {
        let cell = { ColumnMapping.cell(forAtomicNumber: $0, convention: .laAc).column }
        #expect(cell(57) == 16 && cell(89) == 16)   // La, Ac in group 3
        #expect(cell(58) == 2 && cell(71) == 15)    // Ce–Lu fill the f-block
        #expect(cell(90) == 2 && cell(103) == 15)   // Th–Lr fill the f-block
        #expect(cell(72) == 17 && cell(104) == 17)  // Hf, Rf unchanged
    }

    @Test(arguments: conventions)
    func groupsFollowColumns(convention: Group3Convention) {
        let group = { (z: Int) in ColumnMapping.group(forColumn: ColumnMapping.cell(forAtomicNumber: z, convention: convention).column) }
        #expect(group(3) == 1 && group(87) == 1)
        #expect(group(4) == 2 && group(88) == 2)
        #expect(group(26) == 8)                     // Fe
        #expect(group(2) == 18 && group(118) == 18)
        #expect(group(5) == 13)
    }

    @Test func mappingAgreesWithTheDataFile() {
        // The data file is written for Lu/Lr; ColumnMapping works from atomic number alone.
        for e in store.elements {
            let cell = ColumnMapping.cell(for: e, convention: .luLr)
            #expect(cell.period == e.period, "\(e.symbol) period")
            #expect(ColumnMapping.block(forAtomicNumber: e.number, convention: .luLr) == e.block, "\(e.symbol) block")
            #expect(ColumnMapping.group(forColumn: cell.column) == e.group, "\(e.symbol) group")
        }
    }
}

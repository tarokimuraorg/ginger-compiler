import Testing
@testable import ginger_compiler

struct GingerNumericLiteralScannerTests {
    private typealias Scanner = Ginger.NumericLiteralScanner

    private func expectScan(
        _ source: String,
        from start: Int = 0,
        integer: Range<Int>,
        fraction: Range<Int>? = nil,
        exponent: Range<Int>? = nil,
        end: Int,
        isFloat: Bool,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let result = try #require(
            Scanner.scan(Array(source.utf8), from: start),
            sourceLocation: sourceLocation
        )
        let expected = Scanner.ScanResult(
            integerPart: integer, fractionPart: fraction,
            exponentPart: exponent, endPosition: end
        )
        #expect(result == expected, sourceLocation: sourceLocation)
        #expect(result.isFloat == isFloat, sourceLocation: sourceLocation)
    }

    @Test(arguments: ["", " ", ".5", "-1.5", "+2", "e3", "abc", "１.５", "(-1)"])
    func requiresAnASCIIDigitAtStart(_ source: String) {
        let result = Scanner.scan(Array(source.utf8), from: 0)
        #expect(result == nil)
    }

    @Test(arguments: [-1, 3, 4, Int.max])
    func rejectsOutOfBoundsStart(_ start: Int) {
        let result = Scanner.scan(Array("1.5".utf8), from: start)
        #expect(result == nil)
    }

    @Test func returnsOnlyDigitRanges() throws {
        try expectScan("0", integer: 0..<1, end: 1, isFloat: false)
        try expectScan("123+4", integer: 0..<3, end: 3, isFloat: false)
        try expectScan("12.345", integer: 0..<2, fraction: 3..<6, end: 6, isFloat: true)
        try expectScan("1e3", integer: 0..<1, exponent: 2..<3, end: 3, isFloat: true)
        try expectScan("12E+003", integer: 0..<2, exponent: 4..<7, end: 7, isFloat: true)
        try expectScan("123.45e-6", integer: 0..<3, fraction: 4..<6,
                       exponent: 8..<9, end: 9, isFloat: true)
    }

    @Test func stopsBeforeOperatorAndResumesAtNextOperand() throws {
        let source = "1.5e-3+2"
        try expectScan(source, integer: 0..<1, fraction: 2..<3,
                       exponent: 5..<6, end: 6, isFloat: true)
        let separator = Scanner.scan(Array(source.utf8), from: 6)
        #expect(separator == nil)
        try expectScan(source, from: 7, integer: 7..<8, end: 8, isFloat: false)
    }

    @Test func usesAbsoluteUTF8ByteOffsets() throws {
        // The prefix "あ=" occupies four bytes.
        try expectScan("あ=12.5E+03,", from: 4, integer: 4..<6, fraction: 7..<8,
                       exponent: 10..<12, end: 12, isFloat: true)
    }

    @Test func distinguishesMissingDigitsFromAbsentParts() throws {
        try expectScan("1.", integer: 0..<1, fraction: 2..<2, end: 2, isFloat: true)
        try expectScan("1e", integer: 0..<1, exponent: 2..<2, end: 2, isFloat: true)
        try expectScan("1e+", integer: 0..<1, exponent: 3..<3, end: 3, isFloat: true)
        try expectScan("1.E-", integer: 0..<1, fraction: 2..<2,
                       exponent: 4..<4, end: 4, isFloat: true)
    }

    @Test func leavesSpellingValidationToTheLiteral() throws {
        try expectScan("01.5", integer: 0..<2, fraction: 3..<4, end: 4, isFloat: true)
        try expectScan("1.00", integer: 0..<1, fraction: 2..<4, end: 4, isFloat: true)
        try expectScan("0e3", integer: 0..<1, exponent: 2..<3, end: 3, isFloat: true)
    }

    @Test(arguments: ["1.5abc", "1.5.2", "1.5)", "1.5\n", "1.5３"])
    func stopsAtEndOfCandidate(_ source: String) throws {
        try expectScan(source, integer: 0..<1, fraction: 2..<3, end: 3, isFloat: true)
    }
}

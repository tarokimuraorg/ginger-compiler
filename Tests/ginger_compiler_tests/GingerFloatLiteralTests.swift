import Testing
@testable import ginger_compiler

struct GingerFloatLiteralTests {
    @Test(arguments: [
        "0.0", "1.5", "123.456", "0.001", "1e3", "1E+03", "1e-3",
        "1.5e3", "1.5E-003", "1.5e+3", "1e309", "1e-400",
        "0.5", "1.0", "10.0", "1.01", "1.001", "0.1e3", "0.001E+3",
        "1.0e3", "1.0e03", "1e03", "1.2e-03", "1.5e+003", "1e0", "1e-000"
    ])
    func preservesSpelling(_ source: String) throws {
        let literal = try #require(Ginger.FloatLiteral(spelling: source))
        #expect(literal.spelling == source)
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(tokens == [.float(literal)])
    }

    @Test(arguments: [
        "", "123", ".", ".5", "1.", "1.2.3", "1.e2", "1e", "1e+", "1E-",
        "1e2.5", "1e2e3", "1e+-2", "e3", "-1.5", "+1.5", " 1.5", "1.5 ",
        "１.５", "1.５", "1e３", "1_000.5", "1.5x", "NaN", "Infinity", "0x1.0p2"
    ])
    func rejectsInvalidSpelling(_ source: String) {
        #expect(Ginger.FloatLiteral(spelling: source) == nil)
    }

    @Test(arguments: [
        "00.0", "00.5", "01.5", "000.123", "01e3", "00E-02",
        "0.00", "1.00", "1.10", "1.010", "1.50", "1.00e3", "1.50E-003",
        "0e3", "0e0", "0e-3", "0E-3", "0e+003", "0.0e3", "0.0E-3", "0.0e+3"
    ])
    func rejectsInvalidZeroSpelling(_ spelling: String) {
        #expect(Ginger.FloatLiteral(spelling: spelling) == nil)

        let prefix = "// あ\r\nvar x: Float = "
        #expect(throws: Ginger.LexerError.invalidFloat(offset: prefix.utf8.count)) {
            _ = try Ginger.Lexer.tokenize(prefix + spelling)
        }
    }

    @Test(arguments: ["01.5", "1.00", "0e3", "0.0E-3"])
    func reportsMagnitudeOffsetAfterMinus(_ spelling: String) {
        let prefix = "var x: Float = (-"
        #expect(throws: Ginger.LexerError.invalidFloat(offset: prefix.utf8.count)) {
            _ = try Ginger.Lexer.tokenize(prefix + spelling + ")")
        }
    }

    @Test(arguments: [("0.0", true), ("1.0", false), ("3e-324", false), ("1e-400", false)])
    func distinguishesExactZeroFromRoundedZero(_ spelling: String, _ expected: Bool) throws {
        let literal = try #require(Ginger.FloatLiteral(spelling: spelling))
        let negative = try #require(Ginger.FloatLiteral(negativeMagnitude: literal))
        #expect(literal.isZeroLiteral == expected)
        #expect(negative.isZeroLiteral == expected)
    }

    @Test func negativeMagnitudePreservesZeroSign() throws {
        let zero = try #require(Ginger.FloatLiteral(spelling: "0.0"))
        let negative = try #require(Ginger.FloatLiteral(negativeMagnitude: zero))
        #expect(negative.spelling == "-0.0")
        let value = try #require(negative.toFloat())
        #expect(value.rawValue.sign == .minus)
        #expect(Ginger.FloatLiteral(negativeMagnitude: negative) == nil)
    }

    @Test func checksRangeOnlyAtConversion() throws {
        let overflow = try #require(Ginger.FloatLiteral(spelling: "1e309"))
        #expect(overflow.toFloat() == nil)
        let negative = try #require(Ginger.FloatLiteral(negativeMagnitude: overflow))
        #expect(negative.toFloat() == nil)
    }

    @Test(arguments: [
        ("1.25e-1", 0.125),
        ("1.7976931348623157e308", Double.greatestFiniteMagnitude),
        ("5e-324", Double.leastNonzeroMagnitude),
        ("1e-400", 0.0),
        // Halfway cases with the even significand below and above.
        ("9007199254740993.0", 9007199254740992.0),
        ("9007199254740995.0", 9007199254740996.0)
    ])
    func convertsToBinary64(_ source: String, _ expected: Double) throws {
        let literal = try #require(Ginger.FloatLiteral(spelling: source))
        let value = try #require(literal.toFloat())
        #expect(value.rawValue.bitPattern == expected.bitPattern)
    }
}

struct GingerFloatLexerTests {
    @Test func separatesSymbolsFromExponentSigns() throws {
        let first = try #require(Ginger.FloatLiteral(spelling: "1.5e-3"))
        let second = try #require(Ginger.FloatLiteral(spelling: "2E+4"))
        let integer = try #require(Ginger.IntegerLiteral(spelling: "3"))
        let tokens = try Ginger.Lexer.tokenize("(-1.5e-3)+2E+4+3// 1e+\r\n")
        #expect(tokens == [
            .symbol("("), .symbol("-"), .float(first), .symbol(")"),
            .symbol("+"), .float(second), .symbol("+"), .integer(integer), .newline
        ])
    }

    @Test func tokenizesDeclaration() throws {
        let literal = try #require(Ginger.FloatLiteral(spelling: "1.5"))
        let tokens = try Ginger.Lexer.tokenize("var x: Float = 1.5")
        #expect(tokens == [
            .keywordVar, .identifier("x"), .symbol(":"), .identifier("Float"),
            .symbol("="), .float(literal)
        ])
    }

    @Test(arguments: ["1.", "1.e2", "1e", "1e+", "1E-", "1.5e+", "1e+-2"])
    func reportsStartByteOffset(_ source: String) {
        let prefix = "// あ\r\nvar x: Float = "
        #expect(throws: Ginger.LexerError.invalidFloat(offset: prefix.utf8.count)) {
            _ = try Ginger.Lexer.tokenize(prefix + source)
        }
    }

    @Test(arguments: [".5", "1.2.3", "1e2.5", "１.５", "1.５", "1e３"])
    func rejectsMalformedInput(_ source: String) {
        #expect(throws: Ginger.LexerError.self) {
            _ = try Ginger.Lexer.tokenize(source)
        }
    }

    @Test func preservesIntegerError() {
        #expect(throws: Ginger.LexerError.invalidInteger(offset: 0)) {
            _ = try Ginger.Lexer.tokenize("01")
        }
    }
}

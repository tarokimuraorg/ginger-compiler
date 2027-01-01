import Testing
@testable import ginger_compiler

struct GingerFloatParserTests {
    private func parse(_ source: String) throws -> Ginger.Expression {
        try Ginger.Parser.parseExpression(Ginger.Lexer.tokenize(source))
    }

    @Test(arguments: [
        ("1.05", "1.05"), ("1E+03", "1E+03"), ("(-0.0)", "-0.0"),
        ("(-1.05e-3)", "-1.05e-3"), ("1e309", "1e309"), ("(-1e309)", "-1e309"),
        ("1e-400", "1e-400"), ("(-1.0E-0400)", "-1.0E-0400")
    ])
    func preservesSpelling(_ source: String, _ spelling: String) throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Float = " + source)
        let statement = try Ginger.Parser.parseStatement(tokens)
        guard case let .variableDeclaration(name, typeName, .float(literal)) = statement else {
            Issue.record("Expected a Float literal initializer")
            return
        }
        #expect(name == "x")
        #expect(typeName == "Float")
        #expect(literal.spelling == spelling)
    }

    @Test func preservesLeftAssociativityAndLiteralKinds() throws {
        let one = try #require(Ginger.IntegerLiteral(spelling: "1"))
        let two = try #require(Ginger.FloatLiteral(spelling: "2.0"))
        let three = try #require(Ginger.FloatLiteral(spelling: "3e0"))
        let expression = try parse("1 + 2.0 + 3e0")
        #expect(expression == .addition(.addition(.integer(one), .float(two)), .float(three)))
    }

    @Test func negativeArgumentsMatchParenthesizedLiterals() throws {
        let expression = try parse("add(-1.5e-3, -2)")
        let first = try parse("(-1.5e-3)")
        let second = try parse("(-2)")
        #expect(expression == .functionCall(name: "add", arguments: [first, second]))
    }

    @Test(arguments: ["-1.5", "1.0 +", "1.0 + -2.0", "add(2 + -1.5, 3)", "1.0 +\n2.0"])
    func expectsExpression(_ source: String) {
        #expect(throws: Ginger.ParserError.expectedExpression) {
            try parse(source)
        }
    }

    @Test(arguments: ["(1.5)", "(-)", "(--1.5)", "(-add(1, 2))", "add(-(-1.5), 2)"])
    func expectsNumericLiteral(_ source: String) {
        #expect(throws: Ginger.ParserError.expectedNumericLiteral) {
            try parse(source)
        }
    }

    @Test(arguments: ["(-1.5", "(-1.5 + 2.0)", "add(-1.5 + 2.0, 3)", "1.0 2.0"])
    func rejectsUnexpectedTokens(_ source: String) {
        #expect(throws: Ginger.ParserError.unexpectedToken) {
            try parse(source)
        }
    }
}

struct GingerFloatLiteralTypeCheckingTests {
    private func check(_ source: String) throws -> Ginger.CheckedStatement {
        let tokens = try Ginger.Lexer.tokenize(source)
        return try Ginger.TypeChecker.check(Ginger.Parser.parseStatement(tokens))
    }

    @Test(arguments: [
        ("1.5", 1.5), ("1e3", 1000.0), ("(-1.25e-1)", -0.125), ("(-0.0)", -0.0),
        ("1.7976931348623157e308", Double.greatestFiniteMagnitude),
        ("0.0", 0.0), ("5e-324", Double.leastNonzeroMagnitude),
        ("3e-324", Double.leastNonzeroMagnitude),
        ("(-3e-324)", -Double.leastNonzeroMagnitude),
        ("2.48e-324", Double.leastNonzeroMagnitude),
        ("9007199254740993.0", 9007199254740992.0),
        ("9007199254740995.0", 9007199254740996.0)
    ])
    func checksBinary64Value(_ source: String, _ expected: Double) throws {
        let statement = try check("var x: Float = " + source)
        guard case let .variableDeclaration(name, .literal(.float(value))) = statement else {
            Issue.record("Expected a checked Float literal")
            return
        }
        #expect(name == "x")
        #expect(value.rawValue.bitPattern == expected.bitPattern)
    }

    @Test(arguments: [("1e309", "1e309"), ("(-1.0E+309)", "-1.0E+309")])
    func reportsOriginalOverflowSpelling(_ source: String, _ spelling: String) {
        #expect(throws: Ginger.TypeCheckError.floatLiteralOutOfRange(spelling)) {
            try check("var x: Float = " + source)
        }
    }

    @Test(arguments: [
        ("2e-324", "2e-324"), ("(-2e-324)", "-2e-324"),
        ("2.47e-324", "2.47e-324"), ("1e-400", "1e-400"),
        ("(-1e-400)", "-1e-400"), ("(-1.0E-0400)", "-1.0E-0400")
    ])
    func reportsOriginalUnderflowSpelling(_ source: String, _ spelling: String) {
        #expect(throws: Ginger.TypeCheckError.floatLiteralUnderflow(spelling)) {
            try check("var x: Float = " + source)
        }
    }

    @Test func rejectsUnderflowWithoutExponent() {
        let spelling = "0." + String(repeating: "0", count: 399) + "1"
        #expect(throws: Ginger.TypeCheckError.floatLiteralUnderflow(spelling)) {
            try check("var x: Float = " + spelling)
        }
    }

    @Test func rejectsFloatInIntDeclaration() {
        #expect(throws: Ginger.TypeCheckError.initializerTypeMismatch(
            name: "x", expected: .int, actual: .float
        )) {
            try check("var x: Int = 1.0")
        }
    }
}

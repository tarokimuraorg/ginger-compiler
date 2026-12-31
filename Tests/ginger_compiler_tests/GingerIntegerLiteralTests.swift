import Testing
@testable import ginger_compiler

struct GingerIntegerLiteralTests {
    @Test(arguments: ["", "00", "01", "00123", "-1", "+1", "1.0", "1_000", "123abc",
                      "abc", "１２３", " 1", "1 ", "1\n"])
    func rejectsInvalidSpelling(_ spelling: String) {
        #expect(Ginger.IntegerLiteral(spelling: spelling) == nil)
    }

    @Test(arguments: ["0", "1", "10", "123", "9007199254740991", "9007199254740992",
                      "9223372036854775808", String(repeating: "9", count: 1000)])
    func acceptsValidSpelling(_ spelling: String) throws {
        let literal = try integerLiteral(spelling)
        #expect(literal.spelling == spelling)
    }

    @Test
    func convertsToGingerInt() throws {
        let literal = try integerLiteral("123")
        let value = try #require(literal.toInt())
        #expect(value.rawValue == 123)
    }

    @Test(arguments: ["9007199254740992", "9223372036854775808", String(repeating: "9", count: 1000)])
    func rejectsOutOfRangeConversion(_ spelling: String) throws {
        let literal = try integerLiteral(spelling)
        #expect(literal.toInt() == nil)
        #expect(literal.spelling == spelling)
    }

    @Test(arguments: [
        "0", "1", "123", "9007199254740991", "9007199254740992",
        "9223372036854775807", "9223372036854775808",
        "999999999999999999999999999999999999999999",
        String(repeating: "9", count: 1000), String(repeating: "9", count: 4096),
    ])
    func preservesSpellingThroughParsing(_ spelling: String) throws {
        let literal = try integerLiteral(spelling)
        let tokens = try Ginger.Lexer.tokenize("var total: Int = " + spelling)
        #expect(tokens.last == .integer(literal))
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "total", typeName: "Int", value: .integer(literal)
        ))
    }

    @Test(arguments: [("0", 0), ("1", 1), ("9007199254740991", 9_007_199_254_740_991)] as [(String, Int64)])
    func checksIntegerAndPreservesName(_ spelling: String, _ expected: Int64) throws {
        let literal = try integerLiteral(spelling)
        let checked = try Ginger.TypeChecker.check(.variableDeclaration(
            name: "total", typeName: "Int", value: .integer(literal)
        ))
        guard case let .variableDeclaration(name, .literal(.int(value))) = checked else {
            Issue.record("Expected a checked integer literal")
            return
        }
        #expect(name == "total")
        #expect(value.rawValue == expected)
    }

    @Test(arguments: [
        "-9007199254740992", "-9223372036854775808", "-" + String(repeating: "9", count: 1000),
        "9007199254740992", "9223372036854775807", "9223372036854775808",
        String(repeating: "9", count: 1000), String(repeating: "9", count: 4096),
    ])
    func reportsOriginalSpellingAtTypeCheck(_ spelling: String) throws {
        let source = spelling.hasPrefix("-") ? "(" + spelling + ")" : spelling
        let tokens = try Ginger.Lexer.tokenize("var x: Int = " + source)
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(throws: Ginger.TypeCheckError.integerLiteralOutOfRange(spelling)) {
            try Ginger.TypeChecker.check(statement)
        }
    }

    @Test
    func separatesMinusFromIntegerAndArrow() throws {
        let one = try integerLiteral("1")
        let tokens = try Ginger.Lexer.tokenize("1-1 --> Int-")
        #expect(tokens == [
            .integer(one), .symbol("-"), .integer(one), .symbol("-"),
            .symbol("->"), .identifier("Int"), .symbol("-"),
        ])
    }

    @Test(arguments: [("(-0)", 0), ("(-1)", -1), ("( - 1 )", -1), ("(-9007199254740991)", -9_007_199_254_740_991)] as [(String, Int64)])
    func checksNegativeLiteral(_ source: String, _ expected: Int64) throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = " + source)
        let checked = try Ginger.TypeChecker.check(Ginger.Parser.parseStatement(tokens))
        let value = try #require(Ginger.Int(expected))
        #expect(checked == .variableDeclaration(name: "x", value: .literal(.int(value))))
    }

    @Test(arguments: [
        "-", "--1", "-\n1", "-add(1, 2)", "1-2", "-1", "- 1", "1 + -2",
        "add(2 + -1,3)", "add(-1 + 2,3)", "add(1,-2 + 3)", "add(--1,2)", "add(-,2)",
        "(-1", "(-)", "(--1)", "(-\n1)", "(-1 + 2)", "(-add(1, 2))", "(1)", "add((-1, 2)",
    ])
    func rejectsUnsupportedMinus(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(throws: Ginger.ParserError.self) {
            try Ginger.Parser.parseExpression(tokens)
        }
    }

    @Test(arguments: [
        ("add(-1,2)", "add((-1),2)"),
        ("add(-1,-2)", "add((-1),(-2))"),
        ("add(add(-1,2),-3)", "add(add((-1),2),(-3))"),
        ("add(2 + (-1),-3)", "add(2 + (-1),(-3))"),
        ("add((-1) + 2,-3)", "add((-1) + 2,(-3))"),
    ])
    func parsesStandaloneNegativeArguments(_ source: String, _ explicit: String) throws {
        let actual = try Ginger.Parser.parseExpression(Ginger.Lexer.tokenize(source))
        let expected = try Ginger.Parser.parseExpression(Ginger.Lexer.tokenize(explicit))
        #expect(actual == expected)
    }

    @Test(arguments: [
        "(-9007199254740991) + (-1)", "add((-9007199254740991), (-1))",
        "add(-9007199254740991, -1)",
    ])
    func emitsCheckedNegativeAddition(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = " + source)
        let statement = try Ginger.Parser.parseStatement(tokens)
        let checked = try Ginger.TypeChecker.check(statement, registry: registryWithAdd())
        let ir = try LLVMIRGenerator.generate(generateGingerIR(checked))
        #expect(ir.contains("%sum0 = add i64 -9007199254740991, -1"))
        #expect(ir.contains("br i1 %invalid0, label %overflow, label %next0"))
    }

    @Test
    func preservesLeftAssociativity() throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2 + 3")
        let registry = try registryWithAdd()
        let add = try #require(registry.lookup("add"))
        let checked = try Ginger.TypeChecker.check(Ginger.Parser.parseStatement(tokens), registry: registry)
        let one = try #require(Ginger.Int(1))
        let two = try #require(Ginger.Int(2))
        let three = try #require(Ginger.Int(3))
        #expect(checked == .variableDeclaration(
            name: "x", value: .addition(
                signature: add,
                left: .addition(signature: add, left: .literal(.int(one)), right: .literal(.int(two))),
                right: .literal(.int(three))
            )
        ))
    }

    @Test
    func leavesOverflowingAdditionForRuntime() throws {
        let maximumLiteral = try integerLiteral("9007199254740991")
        let oneLiteral = try integerLiteral("1")
        let tokens = try Ginger.Lexer.tokenize("var x: Int = 9007199254740991 + 1")
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "x", typeName: "Int", value: .addition(.integer(maximumLiteral), .integer(oneLiteral))
        ))
        let registry = try registryWithAdd()
        let add = try #require(registry.lookup("add"))
        let checked = try Ginger.TypeChecker.check(statement, registry: registry)
        let maximum = try #require(Ginger.Int(9_007_199_254_740_991))
        let one = try #require(Ginger.Int(1))
        #expect(checked == .variableDeclaration(
            name: "x", value: .addition(signature: add, left: .literal(.int(maximum)), right: .literal(.int(one)))
        ))
        let ir = try LLVMIRGenerator.generate(generateGingerIR(checked))
        #expect(ir.contains("%sum0 = add i64 9007199254740991, 1"))
        #expect(ir.contains("br i1 %invalid0, label %overflow, label %next0"))
    }

    @Test
    func checksDeclaredTypeBeforeLiteralRange() throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Banana = 9223372036854775808")
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(throws: Ginger.TypeCheckError.unsupportedType("Banana")) {
            try Ginger.TypeChecker.check(statement)
        }
    }
}

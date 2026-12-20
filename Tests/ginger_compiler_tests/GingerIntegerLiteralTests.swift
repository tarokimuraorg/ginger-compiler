import Testing
@testable import ginger_compiler

struct GingerIntegerLiteralTests {
    @Test(arguments: [
        "0", "1", "123", "9007199254740991", "9007199254740992",
        "9223372036854775807", "9223372036854775808",
        "999999999999999999999999999999999999999999",
        String(repeating: "9", count: 1000), String(repeating: "9", count: 4096),
    ])
    func preservesSpellingThroughParsing(_ spelling: String) throws {
        let tokens = try Ginger.Lexer.tokenize("var total: Int = " + spelling)
        #expect(tokens.last == .integer(spelling))
        let statement = try Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "total", typeName: "Int", value: .integer(spelling)
        ))
    }

    @Test(arguments: [("0", 0), ("1", 1), ("9007199254740991", 9_007_199_254_740_991)] as [(String, Int64)])
    func checksIntegerAndPreservesName(_ spelling: String, _ expected: Int64) throws {
        let checked = try TypeChecker.check(.variableDeclaration(
            name: "total", typeName: "Int", value: .integer(spelling)
        ))
        guard case let .variableDeclaration(name, .integer(value)) = checked else {
            Issue.record("Expected a checked integer literal")
            return
        }
        #expect(name == "total")
        #expect(value.rawValue == expected)
    }

    @Test(arguments: [
        "9007199254740992", "9223372036854775807", "9223372036854775808",
        String(repeating: "9", count: 1000), String(repeating: "9", count: 4096),
    ])
    func reportsOriginalSpellingAtTypeCheck(_ spelling: String) throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = " + spelling)
        let statement = try Parser.parseStatement(tokens)
        #expect(throws: TypeCheckError.integerLiteralOutOfRange(spelling)) {
            try TypeChecker.check(statement)
        }
    }

    @Test
    func preservesLeftAssociativity() throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2 + 3")
        let checked = try TypeChecker.check(Parser.parseStatement(tokens))
        let one = try #require(Ginger.Int(1))
        let two = try #require(Ginger.Int(2))
        let three = try #require(Ginger.Int(3))
        #expect(checked == .variableDeclaration(
            name: "x", value: .addition(.addition(.integer(one), .integer(two)), .integer(three))
        ))
    }

    @Test
    func leavesOverflowingAdditionForRuntime() throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = 9007199254740991 + 1")
        let statement = try Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "x", typeName: "Int", value: .addition(.integer("9007199254740991"), .integer("1"))
        ))
        let checked = try TypeChecker.check(statement)
        let maximum = try #require(Ginger.Int(9_007_199_254_740_991))
        let one = try #require(Ginger.Int(1))
        #expect(checked == .variableDeclaration(
            name: "x", value: .addition(.integer(maximum), .integer(one))
        ))
        let ir = try LLVMIRGenerator.generate(checked)
        #expect(ir.contains("%sum = add i64 9007199254740991, 1"))
        #expect(ir.contains("br i1 %invalid, label %overflow, label %next0"))
    }

    @Test
    func checksDeclaredTypeBeforeLiteralRange() throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Banana = 9223372036854775808")
        let statement = try Parser.parseStatement(tokens)
        #expect(throws: TypeCheckError.unsupportedType("Banana")) {
            try TypeChecker.check(statement)
        }
    }
}

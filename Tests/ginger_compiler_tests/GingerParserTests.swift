import Testing
@testable import ginger_compiler

struct GingerParserTests {
    @Test
    func preservesUncheckedTypeAndLiteralAcrossCommentLines() throws {
        let tokens = try Ginger.Lexer.tokenize(
            "// before\r\n\r\nvar total:Unknown=9223372036854775808+1 // end\n\n"
        )
        let large = try #require(Ginger.IntegerLiteral(spelling: "9223372036854775808"))
        let one = try #require(Ginger.IntegerLiteral(spelling: "1"))
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "total", typeName: "Unknown", value: .addition(.integer(large), .integer(one))
        ))
    }

    @Test(arguments: [
        "", "\n\n", "// comment", "var", "var x", "var x:", "var x: Int",
        "var x: Int =", "var x: Int = // missing\n\n",
        "var = 1", "var x Int = 1", "var x: = 1", "var x: Int 1",
        "var\nx:Int=1", "var x\n:Int=1", "var x:\nInt=1", "var x:Int\n=1",
    ])
    func rejectsInvalidDeclaration(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(throws: Ginger.ParserError.unexpectedToken) {
            try Ginger.Parser.parseStatement(tokens)
        }
    }

    @Test(arguments: [
        "+ 1", "1 +", "1 + 2 +", "1 + + 2", "1 +\n", "1 +\n2", "\n1 + 2",
    ])
    func expectsExpressionAtOperandPosition(_ source: String) throws {
        let expression = try Ginger.Lexer.tokenize(source)
        let statement = try Ginger.Lexer.tokenize("var x: Int = " + source)
        #expect(throws: Ginger.ParserError.expectedExpression) {
            try Ginger.Parser.parseExpression(expression)
        }
        #expect(throws: Ginger.ParserError.expectedExpression) {
            try Ginger.Parser.parseStatement(statement)
        }
    }

    @Test
    func rejectsParenthesizedAddition() throws {
        let expression = try Ginger.Lexer.tokenize("(1 + 2)")
        let statement = try Ginger.Lexer.tokenize("var x: Int = (1 + 2)")
        #expect(throws: Ginger.ParserError.expectedNumericLiteral) {
            try Ginger.Parser.parseExpression(expression)
        }
        #expect(throws: Ginger.ParserError.expectedNumericLiteral) {
            try Ginger.Parser.parseStatement(statement)
        }
    }

    @Test(arguments: ["1 2", "1 abc", "1)", "1 + 2,", "1\n+ 2", "1\nvar y: Int = 2"])
    func rejectsTrailingTokensAtBothEntryPoints(_ source: String) throws {
        let expression = try Ginger.Lexer.tokenize(source)
        let statement = try Ginger.Lexer.tokenize("var x: Int = " + source)
        #expect(throws: Ginger.ParserError.unexpectedToken) {
            try Ginger.Parser.parseExpression(expression)
        }
        #expect(throws: Ginger.ParserError.unexpectedToken) {
            try Ginger.Parser.parseStatement(statement)
        }
    }

    @Test
    func rejectsEmptyExpressionAndTrailingNewlines() throws {
        #expect(throws: Ginger.ParserError.expectedExpression) {
            try Ginger.Parser.parseExpression([])
        }
        let tokens = try Ginger.Lexer.tokenize("1 + 2\r\n")
        #expect(throws: Ginger.ParserError.unexpectedToken) {
            try Ginger.Parser.parseExpression(tokens)
        }
    }
}

import Testing
@testable import ginger_compiler

struct GingerNewlineTests {
    @Test(arguments: [
        ("\n", 1), ("\r", 1), ("\r\n", 1), ("\n\n\n", 3), ("\r\r", 2),
        ("\r\n\r\n", 2), ("\n\r", 2), (" \n ", 1), ("\t\r\n\t", 1),
    ])
    func countsPhysicalNewlines(_ source: String, _ count: Int) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(tokens == Array(repeating: .newline, count: count))
    }

    @Test
    func preservesOnlyExplicitLineEndings() throws {
        let oneLiteral = try integerLiteral("1")
        #expect(try Ginger.Lexer.tokenize("1") == [.integer(oneLiteral)])
        #expect(try Ginger.Lexer.tokenize("1\n") == [.integer(oneLiteral), .newline])
        #expect(try Ginger.Lexer.tokenize("\n1\r") == [.newline, .integer(oneLiteral), .newline])
        #expect(try Ginger.Lexer.tokenize("// あいうえお\n1") == [.newline, .integer(oneLiteral)])
    }

    @Test
    func preservesNewlinesInCallsAndGroups() throws {
        let oneLiteral = try integerLiteral("1")
        let twoLiteral = try integerLiteral("2")
        let call = try Ginger.Lexer.tokenize("add(\n    1,\n    2\n)")
        #expect(call == [
            .identifier("add"), .symbol("("), .newline, .integer(oneLiteral), .symbol(","),
            .newline, .integer(twoLiteral), .newline, .symbol(")"),
        ])
        let group = try Ginger.Lexer.tokenize("(\n    1 +\n    2\n)")
        #expect(group == [
            .symbol("("), .newline, .integer(oneLiteral), .symbol("+"),
            .newline, .integer(twoLiteral), .newline, .symbol(")"),
        ])
    }

    @Test
    func preservesNestedCallNewlines() throws {
        let oneLiteral = try integerLiteral("1")
        let twoLiteral = try integerLiteral("2")
        let threeLiteral = try integerLiteral("3")
        let tokens = try Ginger.Lexer.tokenize("add(\n  add(\n    1,\n    2\n  ),\n  3\n)")
        #expect(tokens == [
            .identifier("add"), .symbol("("), .newline,
            .identifier("add"), .symbol("("), .newline,
            .integer(oneLiteral), .symbol(","), .newline, .integer(twoLiteral), .newline,
            .symbol(")"), .symbol(","), .newline, .integer(threeLiteral), .newline, .symbol(")"),
        ])
    }

    @Test
    func preservesUnfinishedExpressions() throws {
        let oneLiteral = try integerLiteral("1")
        let twoLiteral = try integerLiteral("2")
        let sum = try Ginger.Lexer.tokenize("1 +\n2")
        #expect(sum == [.integer(oneLiteral), .symbol("+"), .newline, .integer(twoLiteral)])
        let declaration = try Ginger.Lexer.tokenize("var x: Int =\n    1 + 2")
        #expect(declaration == [
            .keywordVar, .identifier("x"), .symbol(":"), .identifier("Int"), .symbol("="),
            .newline, .integer(oneLiteral), .symbol("+"), .integer(twoLiteral),
        ])
    }

    @Test(arguments: [
        "\nvar x: Int = 1 + 2", "var x: Int = 1 + 2\n",
        "\nvar x: Int = 1 + 2\n", "\n\nvar x: Int = 1 + 2\n\n",
        "// comment\nvar x: Int = 1 + 2\n", "var x: Int = 1 + 2 // comment\n",
        "// before\r\n\r\nvar x: Int = 1 + 2\r\n// after\r\n",
    ])
    func parsesSingleStatementWithSurroundingLines(_ source: String) throws {
        let oneLiteral = try integerLiteral("1")
        let twoLiteral = try integerLiteral("2")
        let tokens = try Ginger.Lexer.tokenize(source)
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "x", typeName: "Int", value: .addition(.integer(oneLiteral), .integer(twoLiteral))
        ))
    }

    @Test(arguments: [
        "var x: Int = 1 +\n    2", "var x: Int =\n    1 + 2",
        "var x: Int = 1\nvar y: Int = 2", "var x: Int = 1 // comment\r\n+ 2",
        "\n\n", "// comment\n",
    ])
    func rejectsInternalBreaksAndMissingStatements(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(throws: Ginger.ParserError.self) {
            try Ginger.Parser.parseStatement(tokens)
        }
    }
}

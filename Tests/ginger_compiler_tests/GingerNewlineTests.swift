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
        #expect(try Ginger.Lexer.tokenize("1") == [.integer("1")])
        #expect(try Ginger.Lexer.tokenize("1\n") == [.integer("1"), .newline])
        #expect(try Ginger.Lexer.tokenize("\n1\r") == [.newline, .integer("1"), .newline])
        #expect(try Ginger.Lexer.tokenize("// あいうえお\n1") == [.newline, .integer("1")])
    }

    @Test
    func preservesNewlinesInCallsAndGroups() throws {
        let call = try Ginger.Lexer.tokenize("add(\n    1,\n    2\n)")
        #expect(call == [
            .identifier("add"), .symbol("("), .newline, .integer("1"), .symbol(","),
            .newline, .integer("2"), .newline, .symbol(")"),
        ])
        let group = try Ginger.Lexer.tokenize("(\n    1 +\n    2\n)")
        #expect(group == [
            .symbol("("), .newline, .integer("1"), .symbol("+"),
            .newline, .integer("2"), .newline, .symbol(")"),
        ])
    }

    @Test
    func preservesNestedCallNewlines() throws {
        let tokens = try Ginger.Lexer.tokenize("add(\n  add(\n    1,\n    2\n  ),\n  3\n)")
        #expect(tokens == [
            .identifier("add"), .symbol("("), .newline,
            .identifier("add"), .symbol("("), .newline,
            .integer("1"), .symbol(","), .newline, .integer("2"), .newline,
            .symbol(")"), .symbol(","), .newline, .integer("3"), .newline, .symbol(")"),
        ])
    }

    @Test
    func preservesUnfinishedExpressions() throws {
        let sum = try Ginger.Lexer.tokenize("1 +\n2")
        #expect(sum == [.integer("1"), .symbol("+"), .newline, .integer("2")])
        let declaration = try Ginger.Lexer.tokenize("var x: Int =\n    1 + 2")
        #expect(declaration == [
            .keywordVar, .identifier("x"), .symbol(":"), .identifier("Int"), .symbol("="),
            .newline, .integer("1"), .symbol("+"), .integer("2"),
        ])
    }

    @Test(arguments: [
        "\nvar x: Int = 1 + 2", "var x: Int = 1 + 2\n",
        "\nvar x: Int = 1 + 2\n", "\n\nvar x: Int = 1 + 2\n\n",
        "// comment\nvar x: Int = 1 + 2\n", "var x: Int = 1 + 2 // comment\n",
        "// before\r\n\r\nvar x: Int = 1 + 2\r\n// after\r\n",
    ])
    func parsesSingleStatementWithSurroundingLines(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        let statement = try Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "x", typeName: "Int", value: .addition(.integer("1"), .integer("2"))
        ))
    }

    @Test(arguments: [
        "var x: Int = 1 +\n    2", "var x: Int =\n    1 + 2",
        "var x: Int = 1\nvar y: Int = 2", "var x: Int = 1 // comment\r\n+ 2",
        "\n\n", "// comment\n",
    ])
    func rejectsInternalBreaksAndMissingStatements(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(throws: ParserError.self) {
            try Parser.parseStatement(tokens)
        }
    }
}

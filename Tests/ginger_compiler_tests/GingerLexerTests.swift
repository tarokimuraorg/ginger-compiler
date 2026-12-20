import Testing
@testable import ginger_compiler

struct GingerLexerTests {
    @Test
    func matchesOnlyExactKeywords() throws {
        let names = [
            "variable", "builtinValue", "signature", "failuresCount", "_var", "var1",
            "Builtin", "SIG", "Failures", "Int", "add", "IntegerOverflow", "_value", "value1",
        ]
        let tokens = try Ginger.Lexer.tokenize(names.joined(separator: " "))
        #expect(tokens == names.map(Ginger.Token.identifier))
    }

    @Test
    func tokenizesAddition() throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2")
        #expect(tokens == [
            .keywordVar, .identifier("x"), .symbol(":"), .identifier("Int"),
            .symbol("="), .integer("1"), .symbol("+"), .integer("2"),
        ])
    }

    @Test(arguments: ["var x: Int = add(1, 2)", "var x:Int=add(1,2)"])
    func tokenizesCall(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(tokens == [
            .keywordVar, .identifier("x"), .symbol(":"), .identifier("Int"), .symbol("="),
            .identifier("add"), .symbol("("), .integer("1"), .symbol(","), .integer("2"), .symbol(")"),
        ])
    }

    @Test
    func tokenizesBuiltinSignature() throws {
        let tokens = try Ginger.Lexer.tokenize("""
            builtin sig add(Int, Int) -> Int {
                failures { IntegerOverflow }
            }
            """)
        #expect(tokens == [
            .keywordBuiltin, .keywordSig, .identifier("add"), .symbol("("),
            .identifier("Int"), .symbol(","), .identifier("Int"), .symbol(")"),
            .symbol("->"), .identifier("Int"), .symbol("{"), .newline,
            .keywordFailures,
            .symbol("{"), .identifier("IntegerOverflow"), .symbol("}"),
            .newline, .symbol("}"),
        ])
    }

    @Test
    func tokenizesNestedCalls() throws {
        let tokens = try Ginger.Lexer.tokenize("add(add(1,2),3)")
        #expect(tokens == [
            .identifier("add"), .symbol("("), .identifier("add"), .symbol("("),
            .integer("1"), .symbol(","), .integer("2"), .symbol(")"), .symbol(","), .integer("3"), .symbol(")"),
        ])
    }

    @Test(arguments: ["Int->Int", "Int -> Int", "Int-> Int", "Int ->Int"])
    func recognizesArrow(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(tokens == [.identifier("Int"), .symbol("->"), .identifier("Int")])
    }

    @Test
    func recognizesAdjacentSymbolsAndFinalArrow() throws {
        let tokens = try Ginger.Lexer.tokenize("(),{}->->")
        #expect(tokens == [
            .symbol("("), .symbol(")"), .symbol(","), .symbol("{"), .symbol("}"),
            .symbol("->"), .symbol("->"),
        ])
    }

    @Test
    func retainsIntegersThroughInt64Max() throws {
        let tokens = try Ginger.Lexer.tokenize("0 1 9007199254740991 9007199254740992 9223372036854775807")
        #expect(tokens == [
            .integer("0"), .integer("1"), .integer("9007199254740991"),
            .integer("9007199254740992"), .integer("9223372036854775807"),
        ])
    }

    @Test(arguments: [
        ("", 0), (" ", 0), ("\t", 0), (" \t ", 0), ("\n\r\r\n", 3),
        ("// comment", 0), ("// 日本語コメント", 0),
        ("// comment\n", 1), ("// comment\r", 1), ("// comment\r\n", 1),
        ("// builtin sig add(Int, Int) -> Int\r\n// failures { IntegerOverflow }", 1),
        ("// one\n// two\n\n// three\r\n", 4),
    ])
    func preservesOnlyNewlinesInWhitespaceAndComments(_ source: String, _ count: Int) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(tokens == Array(repeating: .newline, count: count))
    }

    @Test(arguments: ["\r", "\n", "\r\n"])
    func resumesAfterLineComment(_ newline: String) throws {
        let tokens = try Ginger.Lexer.tokenize("// あ->" + newline + "builtin\tsig")
        #expect(tokens == [.newline, .keywordBuiltin, .keywordSig])
    }

    @Test(arguments: [
        "add(", "add()", "add(1,)", "add(,2)", "1 +", "var =", "builtin sig", "failures {", "(((", "}}}",
    ])
    func leavesSyntaxChecksToParser(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(!tokens.isEmpty)
    }

    @Test(arguments: ["var x: Int = add(1, 2)", "builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }"])
    func parserStillRejectsUnsupportedStatements(_ source: String) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(throws: ParserError.self) {
            try Parser.parseStatement(tokens)
        }
    }
}

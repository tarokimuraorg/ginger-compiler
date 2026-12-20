import Testing
@testable import ginger_compiler

struct GingerLexerErrorTests {
    @Test(arguments: [
        ("\n@", 1), ("\r@", 1), ("\r\n@", 2), ("//あ\r\n@", 7),
        ("-", 0), (">", 0), ("- >", 0), ("--", 0), ("-->", 0), ("->>", 2),
        ("Int-", 3), ("-1", 0), ("var @", 4), ("//あ\n@", 6), ("var 名前", 4),
    ])
    func reportsInvalidByte(_ source: String, _ offset: Int) {
        #expect(throws: Ginger.LexerError.invalidCharacter(offset: offset)) {
            try Ginger.Lexer.tokenize(source)
        }
    }

    @Test(arguments: [
        ("\r\n01", 2), ("00", 0), ("01", 0), ("1 + 01", 4), ("9223372036854775808", 0),
        ("//あ\n01", 6), ("x=" + String(repeating: "9", count: 4096), 2),
    ])
    func reportsIntegerStart(_ source: String, _ offset: Int) {
        #expect(throws: Ginger.LexerError.invalidInteger(offset: offset)) {
            try Ginger.Lexer.tokenize(source)
        }
    }
}

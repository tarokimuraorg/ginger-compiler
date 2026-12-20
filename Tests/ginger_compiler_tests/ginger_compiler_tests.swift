import Testing
import Foundation
@testable import ginger_compiler

@Test
func tokenEquality() {
    let a = Ginger.Token.identifier("x")
    let b = Ginger.Token.identifier("x")

    #expect(a == b)
}

@Test
func recognizesVarKeyword() throws {
    let tokens = try Ginger.Lexer.tokenize("var")
    #expect(tokens == [.keywordVar])
}

@Test
func recognizesIdentifier() throws {
    let tokens = try Ginger.Lexer.tokenize("var x")

    #expect(tokens == [
        .keywordVar,
        .identifier("x")
    ])
}

@Test
func distinguishesKeywordFromIdentifier() throws {
    let tokens = try Ginger.Lexer.tokenize("variable")

    #expect(tokens == [
        .identifier("variable")
    ])
}

@Test
func recognizesSymbolsAndIntegers() throws {
    let tokens = try Ginger.Lexer.tokenize("var x:Int=1+2")

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer("1"),
        .symbol("+"),
        .integer("2")
    ])
}

@Test
func rejectsInvalidCharacter() {
    #expect(throws: Ginger.LexerError.self) {
        try Ginger.Lexer.tokenize("var 名前")
    }
}

@Test
func rejectsLeadingZero() {
    #expect(throws: Ginger.LexerError.self) {
        try Ginger.Lexer.tokenize("var x:Int=01")
    }
}

@Test
func acceptsZero() throws {
    let tokens = try Ginger.Lexer.tokenize("var x:Int=0")

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer("0")
    ])
}

@Test
func recognizesUnicodeComment() throws {
    let tokens = try Ginger.Lexer.tokenize(
        "var x:Int=0 // 初期値を設定"
    )

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer("0")
    ])
}

@Test
func recognizesCodeAfterComment() throws {
    let source = """
    var x:Int=0 // 最初の変数
    var y:Int=1
    """

    let tokens = try Ginger.Lexer.tokenize(source)

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer("0"),
        .newline,
        .keywordVar,
        .identifier("y"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer("1")
    ])
}

@Test
func separatesIntegerAndIdentifier() throws {
    let tokens = try Ginger.Lexer.tokenize("123abc")

    #expect(tokens == [
        .integer("123"),
        .identifier("abc")
    ])
}

@Test
func integerExpressionEquality() {
    let expression = Expression.integer("123")

    #expect(expression == .integer("123"))
}

@Test
func parsesIntegerExpression() throws {
    let tokens = try Ginger.Lexer.tokenize("123")
    let expression = try Parser.parseExpression(tokens)

    #expect(expression == .integer("123"))
}

@Test
func rejectsIntegerFollowedByIdentifier() {
    #expect(throws: ParserError.self) {
        let tokens = try Ginger.Lexer.tokenize("123abc")
        _ = try Parser.parseExpression(tokens)
    }
}

@Test
func parsesAdditionExpression() throws {
    let tokens = try Ginger.Lexer.tokenize("1+2")
    let expression = try Parser.parseExpression(tokens)

    #expect(expression == .addition(
        .integer("1"),
        .integer("2")
    ))
}

@Test
func parsesChainedAddition() throws {
    let tokens = try Ginger.Lexer.tokenize("1+2+3")
    let expression = try Parser.parseExpression(tokens)

    #expect(expression == .addition(
        .addition(
            .integer("1"),
            .integer("2")
        ),
        .integer("3")
    ))
}

@Test
func variableDeclarationAST() {
    let statement = Statement.variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer("1"),
            .integer("2")
        )
    )

    #expect(statement == .variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer("1"),
            .integer("2")
        )
    ))
}

@Test
func parsesVariableDeclaration() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2")
    let statement = try Parser.parseStatement(tokens)

    #expect(statement == .variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer("1"),
            .integer("2")
        )
    ))
}

@Test
func typeChecksIntDeclaration() throws {
    let tokens = try Ginger.Lexer.tokenize("var x:Int=1+2")
    let statement = try Parser.parseStatement(tokens)

    let checked = try TypeChecker.check(statement)
    let one = try #require(Ginger.Int(1))
    let two = try #require(Ginger.Int(2))
    #expect(checked == .variableDeclaration(name: "x", value: .addition(.integer(one), .integer(two))))
}

@Test
func rejectsUnsupportedType() throws {
    let tokens = try Ginger.Lexer.tokenize("var x:Banana=1+2")
    let statement = try Parser.parseStatement(tokens)

    #expect(throws: TypeCheckError.unsupportedType("Banana")) {
        try TypeChecker.check(statement)
    }
}

@Test
func generatesLLVMIRForAddition() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2")
    let statement = try Parser.parseStatement(tokens)

    let checked = try TypeChecker.check(statement)

    let ir = try LLVMIRGenerator.generate(checked)

    #expect(ir.contains("%sum = add i64 1, 2"))
    #expect(ir.contains("icmp sgt i64 %sum, 9007199254740991"))
    #expect(ir.contains("icmp slt i64 %sum, -9007199254740991"))
}

@Test
func writesLLVMIRToFile() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2")
    let statement = try Parser.parseStatement(tokens)

    let checked = try TypeChecker.check(statement)

    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("ll")

    defer {
        try? FileManager.default.removeItem(at: url)
    }

    try LLVMIRGenerator.write(checked, to: url)

    let contents = try String(contentsOf: url, encoding: .utf8)

    #expect(contents.contains("define i32 @main()"))
    #expect(contents.contains("%sum = add i64 1, 2"))
}

@Test
func generatesLLVMIRForChainedAddition() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2 + 3")
    let statement = try Parser.parseStatement(tokens)

    let checked = try TypeChecker.check(statement)

    let ir = try LLVMIRGenerator.generate(checked)

    #expect(ir.contains("%sum0 = add i64 1, 2"))
    #expect(ir.contains("%sum1 = add i64 %sum0, 3"))
}

@Test
func executesGeneratedLLVMIR() throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)

    try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
    )

    defer {
        try? FileManager.default.removeItem(at: directory)
    }

    let cases: [(source: String, expected: Int32)] = [
        ("var x:Int=1+2+3", 0),
        ("var x:Int=9007199254740991+1+0", 1)
    ]

    for (index, testCase) in cases.enumerated() {
        let tokens = try Ginger.Lexer.tokenize(testCase.source)
        let statement = try Parser.parseStatement(tokens)

        let checked = try TypeChecker.check(statement)

        let irURL = directory
            .appendingPathComponent("case\(index).ll")

        let executableURL = directory
            .appendingPathComponent("case\(index)")

        try LLVMIRGenerator.write(checked, to: irURL)

        let compiler = Process()
        compiler.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        compiler.arguments = [
            "clang",
            irURL.path,
            "-o",
            executableURL.path
        ]

        try compiler.run()
        compiler.waitUntilExit()

        #expect(compiler.terminationStatus == 0)

        guard compiler.terminationStatus == 0 else {
            continue
        }

        let program = Process()
        program.executableURL = executableURL

        try program.run()
        program.waitUntilExit()

        #expect(program.terminationStatus == testCase.expected)
    }
}

@Test
func rejectsOutOfRangeIntLiteral() throws {
    let tokens = try Ginger.Lexer.tokenize(
        "var x: Int = 9007199254740992"
    )

    let statement = try Parser.parseStatement(tokens)

    #expect(throws: TypeCheckError.integerLiteralOutOfRange("9007199254740992")) {
        try TypeChecker.check(statement)
    }
}

@Test
func rejectsOutOfRangeLiteralInsideAddition() throws {
    let tokens = try Ginger.Lexer.tokenize(
        "var x: Int = 1 + 9007199254740992"
    )

    let statement = try Parser.parseStatement(tokens)

    #expect(throws: TypeCheckError.integerLiteralOutOfRange("9007199254740992")) {
        try TypeChecker.check(statement)
    }
}

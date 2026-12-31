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
    let oneLiteral = try integerLiteral("1")
    let twoLiteral = try integerLiteral("2")
    let tokens = try Ginger.Lexer.tokenize("var x:Int=1+2")

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(oneLiteral),
        .symbol("+"),
        .integer(twoLiteral)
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
    let zero = try integerLiteral("0")
    let tokens = try Ginger.Lexer.tokenize("var x:Int=0")

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(zero)
    ])
}

@Test
func recognizesUnicodeComment() throws {
    let zero = try integerLiteral("0")
    let tokens = try Ginger.Lexer.tokenize(
        "var x:Int=0 // 初期値を設定"
    )

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(zero)
    ])
}

@Test
func recognizesCodeAfterComment() throws {
    let zero = try integerLiteral("0")
    let oneLiteral = try integerLiteral("1")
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
        .integer(zero),
        .newline,
        .keywordVar,
        .identifier("y"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(oneLiteral)
    ])
}

@Test
func separatesIntegerAndIdentifier() throws {
    let literal = try integerLiteral("123")
    let tokens = try Ginger.Lexer.tokenize("123abc")

    #expect(tokens == [
        .integer(literal),
        .identifier("abc")
    ])
}

@Test
func integerExpressionEquality() throws {
    let literal = try integerLiteral("123")
    let expression = Ginger.Expression.integer(literal)

    #expect(expression == .integer(literal))
}

@Test
func parsesIntegerExpression() throws {
    let literal = try integerLiteral("123")
    let tokens = try Ginger.Lexer.tokenize("123")
    let expression = try Ginger.Parser.parseExpression(tokens)

    #expect(expression == .integer(literal))
}

@Test
func rejectsIntegerFollowedByIdentifier() {
    #expect(throws: Ginger.ParserError.self) {
        let tokens = try Ginger.Lexer.tokenize("123abc")
        _ = try Ginger.Parser.parseExpression(tokens)
    }
}

@Test
func parsesAdditionExpression() throws {
    let oneLiteral = try integerLiteral("1")
    let twoLiteral = try integerLiteral("2")
    let tokens = try Ginger.Lexer.tokenize("1+2")
    let expression = try Ginger.Parser.parseExpression(tokens)

    #expect(expression == .addition(
        .integer(oneLiteral),
        .integer(twoLiteral)
    ))
}

@Test
func parsesChainedAddition() throws {
    let oneLiteral = try integerLiteral("1")
    let twoLiteral = try integerLiteral("2")
    let threeLiteral = try integerLiteral("3")
    let tokens = try Ginger.Lexer.tokenize("1+2+3")
    let expression = try Ginger.Parser.parseExpression(tokens)

    #expect(expression == .addition(
        .addition(
            .integer(oneLiteral),
            .integer(twoLiteral)
        ),
        .integer(threeLiteral)
    ))
}

@Test
func variableDeclarationAST() throws {
    let oneLiteral = try integerLiteral("1")
    let twoLiteral = try integerLiteral("2")
    let statement = Ginger.Statement.variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer(oneLiteral),
            .integer(twoLiteral)
        )
    )

    #expect(statement == .variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer(oneLiteral),
            .integer(twoLiteral)
        )
    ))
}

@Test
func parsesVariableDeclaration() throws {
    let oneLiteral = try integerLiteral("1")
    let twoLiteral = try integerLiteral("2")
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2")
    let statement = try Ginger.Parser.parseStatement(tokens)

    #expect(statement == .variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer(oneLiteral),
            .integer(twoLiteral)
        )
    ))
}

@Test
func typeChecksIntDeclaration() throws {
    let tokens = try Ginger.Lexer.tokenize("var x:Int=1+2")
    let statement = try Ginger.Parser.parseStatement(tokens)

    let registry = try registryWithAdd()
    let add = try #require(registry.lookup("add"))
    let checked = try Ginger.TypeChecker.check(statement, registry: registry)
    let one = try #require(Ginger.Int(1))
    let two = try #require(Ginger.Int(2))
    #expect(checked == .variableDeclaration(
        name: "x", value: .addition(signature: add, left: .literal(.int(one)), right: .literal(.int(two)))
    ))
}

@Test
func rejectsUnsupportedType() throws {
    let tokens = try Ginger.Lexer.tokenize("var x:Banana=1+2")
    let statement = try Ginger.Parser.parseStatement(tokens)

    #expect(throws: Ginger.TypeCheckError.unsupportedType("Banana")) {
        try Ginger.TypeChecker.check(statement)
    }
}

@Test
func generatesLLVMIRForIntegerLiteral() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1")
    let statement = try Ginger.Parser.parseStatement(tokens)

    let checked = try Ginger.TypeChecker.check(statement)

    let ir = try LLVMIRGenerator.generate(generateGingerIR(checked))

    #expect(ir.contains("ret i32 0"))
    #expect(!ir.contains("br label %ok"))
    #expect(!ir.contains("ok:"))
}

@Test
func generatesLLVMIRForAddition() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2")
    let statement = try Ginger.Parser.parseStatement(tokens)

    let checked = try Ginger.TypeChecker.check(statement, registry: registryWithAdd())

    let ir = try LLVMIRGenerator.generate(generateGingerIR(checked))

    #expect(ir.contains("%sum0 = add i64 1, 2"))
    #expect(ir.contains("icmp sgt i64 %sum0, 9007199254740991"))
    #expect(ir.contains("icmp slt i64 %sum0, -9007199254740991"))
    #expect(ir.contains("next0:\n    ret i32 0"))
    #expect(!ir.contains("br label %ok"))
    #expect(!ir.contains("ok:"))
}

@Test
func writesLLVMIRToFile() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2")
    let statement = try Ginger.Parser.parseStatement(tokens)

    let checked = try Ginger.TypeChecker.check(statement, registry: registryWithAdd())

    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension("ll")

    defer {
        try? FileManager.default.removeItem(at: url)
    }

    try LLVMIRGenerator.write(generateGingerIR(checked), to: url)

    let contents = try String(contentsOf: url, encoding: .utf8)

    #expect(contents.contains("define i32 @main()"))
    #expect(contents.contains("%sum0 = add i64 1, 2"))
}

@Test
func generatesLLVMIRForChainedAddition() throws {
    let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + 2 + 3")
    let statement = try Ginger.Parser.parseStatement(tokens)

    let checked = try Ginger.TypeChecker.check(statement, registry: registryWithAdd())

    let ir = try LLVMIRGenerator.generate(generateGingerIR(checked))

    #expect(ir.contains("%sum0 = add i64 1, 2"))
    #expect(ir.contains("%sum1 = add i64 %sum0, 3"))
    #expect(ir.contains("next1:\n    ret i32 0"))
    #expect(!ir.contains("br label %ok"))
    #expect(!ir.contains("ok:"))
}

@Test
func executesGeneratedLLVMIR() throws {
    let cases: [(source: String, expected: Int32)] = [
        ("var x:Int=1", 0),
        ("var x:Int=1+2", 0),
        ("var x:Int=1+2+3", 0),
        ("var x:Int=9007199254740991+1+0", 1)
    ]

    for testCase in cases {
        let tokens = try Ginger.Lexer.tokenize(testCase.source)
        let statement = try Ginger.Parser.parseStatement(tokens)
        try expectLLVMExit(Ginger.TypeChecker.check(statement, registry: registryWithAdd()), expected: testCase.expected)
    }
}

func generateGingerIR(_ statement: Ginger.CheckedStatement) throws -> Ginger.IR.Program {
    try Ginger.IR.Generator.generate(Ginger.CheckedProgram(statements: [statement]))
}

func expectLLVMExit(_ checked: Ginger.CheckedStatement, expected: Int32) throws {
    try expectLLVMExit(Ginger.CheckedProgram(statements: [checked]), expected: expected)
}

func expectLLVMExit(_ checked: Ginger.CheckedProgram, expected: Int32) throws {
    let program = try Ginger.IR.Generator.generate(checked)
    try expectLLVMExit(expected: expected) { try LLVMIRGenerator.write(program, to: $0) }
}

func expectLLVMExit(expected: Int32, writeIR: (URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)

    try FileManager.default.createDirectory(
        at: directory,
        withIntermediateDirectories: true
    )

    defer {
        try? FileManager.default.removeItem(at: directory)
    }

    let irURL = directory
        .appendingPathComponent("program.ll")

    let executableURL = directory
        .appendingPathComponent("program")

    try writeIR(irURL)

    let compiler = Process()
    #if os(macOS)
    compiler.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
    #else
    compiler.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    #endif
    compiler.arguments = [
        "clang",
        irURL.path,
        "-o",
        executableURL.path
    ]

    try compiler.run()
    compiler.waitUntilExit()

    #expect(
        compiler.terminationStatus == 0,
        "LLVM IR compilation failed. Check that clang is available and review its diagnostics."
    )

    guard compiler.terminationStatus == 0 else {
        return
    }

    let program = Process()
    program.executableURL = executableURL

    try program.run()
    program.waitUntilExit()

    #expect(program.terminationStatus == expected)
}

@Test
func rejectsOutOfRangeIntLiteral() throws {
    let tokens = try Ginger.Lexer.tokenize(
        "var x: Int = 9007199254740992"
    )

    let statement = try Ginger.Parser.parseStatement(tokens)

    #expect(throws: Ginger.TypeCheckError.integerLiteralOutOfRange("9007199254740992")) {
        try Ginger.TypeChecker.check(statement)
    }
}

@Test
func rejectsOutOfRangeLiteralInsideAddition() throws {
    let tokens = try Ginger.Lexer.tokenize(
        "var x: Int = 1 + 9007199254740992"
    )

    let statement = try Ginger.Parser.parseStatement(tokens)

    #expect(throws: Ginger.TypeCheckError.integerLiteralOutOfRange("9007199254740992")) {
        try Ginger.TypeChecker.check(statement, registry: registryWithAdd())
    }
}

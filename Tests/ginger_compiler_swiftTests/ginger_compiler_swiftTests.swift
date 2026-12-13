import Testing
@testable import ginger_compiler_swift

@Test
func tokenEquality() {
    let a = Token.identifier("x")
    let b = Token.identifier("x")

    #expect(a == b)
}

@Test
func recognizesVarKeyword() throws {
    let tokens = try Lexer.tokenize("var")
    #expect(tokens == [.keywordVar])
}

@Test
func recognizesIdentifier() throws {
    let tokens = try Lexer.tokenize("var x")

    #expect(tokens == [
        .keywordVar,
        .identifier("x")
    ])
}

@Test
func distinguishesKeywordFromIdentifier() throws {
    let tokens = try Lexer.tokenize("variable")

    #expect(tokens == [
        .identifier("variable")
    ])
}

@Test
func recognizesSymbolsAndIntegers() throws {
    let tokens = try Lexer.tokenize("var x:Int=1+2")

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(1),
        .symbol("+"),
        .integer(2)
    ])
}

@Test
func rejectsInvalidCharacter() {
    #expect(throws: LexerError.self) {
        try Lexer.tokenize("var 名前")
    }
}

@Test
func rejectsLeadingZero() {
    #expect(throws: LexerError.self) {
        try Lexer.tokenize("var x:Int=01")
    }
}

@Test
func acceptsZero() throws {
    let tokens = try Lexer.tokenize("var x:Int=0")

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(0)
    ])
}

@Test
func recognizesUnicodeComment() throws {
    let tokens = try Lexer.tokenize(
        "var x:Int=0 // 初期値を設定"
    )

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(0)
    ])
}

@Test
func recognizesCodeAfterComment() throws {
    let source = """
    var x:Int=0 // 最初の変数
    var y:Int=1
    """

    let tokens = try Lexer.tokenize(source)

    #expect(tokens == [
        .keywordVar,
        .identifier("x"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(0),

        .keywordVar,
        .identifier("y"),
        .symbol(":"),
        .identifier("Int"),
        .symbol("="),
        .integer(1)
    ])
}

@Test
func separatesIntegerAndIdentifier() throws {
    let tokens = try Lexer.tokenize("123abc")

    #expect(tokens == [
        .integer(123),
        .identifier("abc")
    ])
}

@Test
func integerExpressionEquality() {
    let expression = Expression.integer(123)

    #expect(expression == .integer(123))
}

@Test
func parsesIntegerExpression() throws {
    let tokens = try Lexer.tokenize("123")
    let expression = try Parser.parseExpression(tokens)

    #expect(expression == .integer(123))
}

@Test
func rejectsIntegerFollowedByIdentifier() {
    #expect(throws: ParserError.self) {
        let tokens = try Lexer.tokenize("123abc")
        _ = try Parser.parseExpression(tokens)
    }
}

@Test
func parsesAdditionExpression() throws {
    let tokens = try Lexer.tokenize("1+2")
    let expression = try Parser.parseExpression(tokens)

    #expect(expression == .addition(
        .integer(1),
        .integer(2)
    ))
}

@Test
func parsesChainedAddition() throws {
    let tokens = try Lexer.tokenize("1+2+3")
    let expression = try Parser.parseExpression(tokens)

    #expect(expression == .addition(
        .addition(
            .integer(1),
            .integer(2)
        ),
        .integer(3)
    ))
}

@Test
func variableDeclarationAST() {
    let statement = Statement.variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer(1),
            .integer(2)
        )
    )

    #expect(statement == .variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer(1),
            .integer(2)
        )
    ))
}

@Test
func parsesVariableDeclaration() throws {
    let tokens = try Lexer.tokenize("var x: Int = 1 + 2")
    let statement = try Parser.parseStatement(tokens)

    #expect(statement == .variableDeclaration(
        name: "x",
        typeName: "Int",
        value: .addition(
            .integer(1),
            .integer(2)
        )
    ))
}

@Test
func typeChecksIntDeclaration() throws {
    let tokens = try Lexer.tokenize("var x:Int=1+2")
    let statement = try Parser.parseStatement(tokens)

    try TypeChecker.check(statement)
}

@Test
func rejectsUnsupportedType() throws {
    let tokens = try Lexer.tokenize("var x:Banana=1+2")
    let statement = try Parser.parseStatement(tokens)

    #expect(throws: TypeCheckError.self) {
        try TypeChecker.check(statement)
    }
}

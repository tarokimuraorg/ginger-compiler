import Testing
@testable import ginger_compiler

struct GingerFunctionCallTests {
    private func expectAST(
        _ source: String,
        _ expected: Ginger.Expression,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        let expression = try Ginger.Parser.parseExpression(tokens)
        #expect(expression == expected, sourceLocation: sourceLocation)

        let declaration = try Ginger.Lexer.tokenize("var x: Int = " + source)
        let statement = try Ginger.Parser.parseStatement(declaration)
        #expect(statement == .variableDeclaration(
            name: "x", typeName: "Int", value: expected
        ), sourceLocation: sourceLocation)
    }

    @Test
    func preservesNameArityAndOrder() throws {
        let one = Ginger.Expression.integer(try integerLiteral("1"))
        let two = Ginger.Expression.integer(try integerLiteral("2"))
        let three = Ginger.Expression.integer(try integerLiteral("3"))

        try expectAST("add()", .functionCall(name: "add", arguments: []))
        try expectAST("add(1)", .functionCall(name: "add", arguments: [one]))
        try expectAST("add(1, 2)", .functionCall(name: "add", arguments: [one, two]))
        try expectAST("add(1, 2, 3)", .functionCall(name: "add", arguments: [one, two, three]))
        try expectAST("unknownFunction(1, 2)", .functionCall(name: "unknownFunction", arguments: [one, two]))
    }

    @Test
    func acceptsExpressionsAsArguments() throws {
        let one = Ginger.Expression.integer(try integerLiteral("1"))
        let two = Ginger.Expression.integer(try integerLiteral("2"))
        let three = Ginger.Expression.integer(try integerLiteral("3"))
        let inner = Ginger.Expression.functionCall(name: "add", arguments: [one, two])

        try expectAST("add(1 + 2, 3)", .functionCall(name: "add", arguments: [.addition(one, two), three]))
        try expectAST("add(add(1, 2), 3)", .functionCall(name: "add", arguments: [inner, three]))
        try expectAST("f(3, add(1, 2) + 1)", .functionCall(name: "f", arguments: [three, .addition(inner, one)]))
    }

    @Test
    func preservesLeftAssociativityWithCalls() throws {
        let one = Ginger.Expression.integer(try integerLiteral("1"))
        let two = Ginger.Expression.integer(try integerLiteral("2"))
        let three = Ginger.Expression.integer(try integerLiteral("3"))
        let first = Ginger.Expression.functionCall(name: "add", arguments: [one, two])
        let second = Ginger.Expression.functionCall(name: "add", arguments: [two, three])

        try expectAST("1 + add(2, 3)", .addition(one, second))
        try expectAST("add(1, 2) + 3", .addition(first, three))
        try expectAST("add(1, 2) + 1 + add(2, 3)", .addition(.addition(first, one), second))
    }

    @Test
    func preservesLargeLiteralAndSurroundingLines() throws {
        let spelling = String(repeating: "9", count: 1000)
        let literal = try integerLiteral(spelling)
        let tokens = try Ginger.Lexer.tokenize("\n\nvar x: Int = f(" + spelling + ") // end\r\n")
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(statement == .variableDeclaration(
            name: "x", typeName: "Int", value: .functionCall(name: "f", arguments: [.integer(literal)])
        ))
    }

    @Test(arguments: [
        "add", "add 1, 2)", "add(", "add(1, 2", "add(,1)", "add(1,)", "add(1,,2)",
        "add(1 2)", "add(1, 2))", "add(1) 2", "add()abc", "add(1 + )", "f(add(1,),2)",
        "add(\n    1,\n    2\n)", "add(1,\n2)", "add(1\r\n)", "add(\n)", "add\n(1)",
    ])
    func rejectsMalformedCalls(_ source: String) throws {
        let expression = try Ginger.Lexer.tokenize(source)
        let statement = try Ginger.Lexer.tokenize("var x: Int = " + source)
        #expect(throws: Ginger.ParserError.self) {
            try Ginger.Parser.parseExpression(expression)
        }
        #expect(throws: Ginger.ParserError.self) {
            try Ginger.Parser.parseStatement(statement)
        }
    }

    @Test(arguments: [
        ("add(1, 2)", "add"),
        ("outer(add(1, 2), 9223372036854775808)", "outer"),
    ])
    func typeCheckerRejectsCallWithoutCheckingArguments(_ source: String, _ name: String) throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = " + source)
        let statement = try Ginger.Parser.parseStatement(tokens)
        #expect(throws: Ginger.TypeCheckError.undefinedFunction(name)) {
            try Ginger.TypeChecker.check(statement)
        }
    }

    @Test
    func rejectsUnknownCallInRightOperand() throws {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = 1 + unknownFunction()")
        let statement = try Ginger.Parser.parseStatement(tokens)
        let registry = try registryWithAdd()
        #expect(throws: Ginger.TypeCheckError.undefinedFunction("unknownFunction")) {
            try Ginger.TypeChecker.check(statement, registry: registry)
        }
    }
}

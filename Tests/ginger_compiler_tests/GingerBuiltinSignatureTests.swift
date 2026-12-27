import Testing
@testable import ginger_compiler

struct GingerBuiltinSignatureTests {
    private func parse(_ source: String) throws -> Ginger.Statement {
        try Ginger.Parser.parseStatement(Ginger.Lexer.tokenize(source))
    }

    @Test
    func parsesEmptyLists() throws {
        let getter = try parse("builtin sig getValue() -> Int { failures {} }")
        #expect(getter == .builtinSignature(.init(
            name: "getValue", parameterTypes: [], returnType: "Int", failures: []
        )))

        let identity = try parse("builtin sig identity(Int) -> Int {\n failures {\n }\n}")
        #expect(identity == .builtinSignature(.init(
            name: "identity", parameterTypes: ["Int"], returnType: "Int", failures: []
        )))
    }

    @Test
    func preservesOrderAndDuplicates() throws {
        let statement = try parse("""
            builtin sig calculate(Int, Float, Bool) -> Output {
                failures {
                    IntegerOverflow,
                    DivisionByZero, IntegerOverflow
                }
            }
            """)
        #expect(statement == .builtinSignature(.init(
            name: "calculate", parameterTypes: ["Int", "Float", "Bool"], returnType: "Output",
            failures: ["IntegerOverflow", "DivisionByZero", "IntegerOverflow"]
        )))
    }

    @Test
    func preservesUnknownNames() throws {
        let statement = try parse("builtin sig unknownFunction(UnknownType) -> AnotherType { failures { UnknownFailure } }")
        #expect(statement == .builtinSignature(.init(
            name: "unknownFunction", parameterTypes: ["UnknownType"],
            returnType: "AnotherType", failures: ["UnknownFailure"]
        )))
    }

    @Test
    func acceptsCommentsAndCRLFAtPermittedBreaks() throws {
        let source = [
            "", "// 前", "builtin sig add(Int, Int) -> Int { // outer", "",
            "    failures { // inner", "        IntegerOverflow, // next", "",
            "        DivisionByZero // last", "    } // end", "", "}", "// 後", "",
        ].joined(separator: "\r\n")
        let statement = try parse(source)
        #expect(statement == .builtinSignature(.init(
            name: "add", parameterTypes: ["Int", "Int"], returnType: "Int",
            failures: ["IntegerOverflow", "DivisionByZero"]
        )))
    }

    @Test(arguments: [
        "sig f() -> T", "builtin f() -> T", "builtin sig () -> T", "builtin sig 1() -> T",
        "builtin sig f -> T", "builtin sig f(T -> T", "builtin sig f(T)) -> T",
        "builtin sig f(T) T", "builtin sig f(T) ->", "builtin sig f(T) -> 1",
        "builtin\nsig f() -> T", "builtin sig\nf() -> T", "builtin sig f\n() -> T",
        "builtin sig f(\nT,\nU\n) -> T", "builtin sig f(T,\nU) -> T",
        "builtin sig f(T)\n-> T", "builtin sig f(T) ->\nT", "builtin sig f() -> T\n",
    ])
    func rejectsMalformedHeaders(_ header: String) throws {
        try expectUnexpectedToken(header + " { failures {} }")
    }

    @Test(arguments: [",Int", "Int,", "Int,,Bool", "Int Int", "1, 2", "var", "Int\n", "Int\n,Bool"])
    func rejectsInvalidParameters(_ parameters: String) throws {
        try expectUnexpectedToken("builtin sig f(" + parameters + ") -> T { failures {} }")
    }

    @Test(arguments: [
        ",A", "A,", "A,\n", "A,,B", "A B", "123", "sig", "A\nB", "A\n,B", "A,\n,B",
    ])
    func rejectsInvalidFailureLists(_ names: String) throws {
        try expectUnexpectedToken("builtin sig f() -> T { failures { " + names + " } }")
    }

    @Test(arguments: [
        "{}", "failures {} }", "{ failures }", "{ failures\n{} }", "{ failures { A }",
        "{ failures { A } failures { B } }", "{ failures { A }\n failures { B } }",
        "{ failures {} }}", "{ failures {} } )", "{ failures {} } extra",
        "{ failures {} }\nvar x: Int = 1", "{ failures {} }\nbuiltin sig g() -> T { failures {} }",
    ])
    func rejectsMalformedBodiesAndExtraTokens(_ body: String) throws {
        try expectUnexpectedToken("builtin sig f() -> T " + body)
    }

    private func expectUnexpectedToken(_ source: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let tokens = try Ginger.Lexer.tokenize(source)
        #expect(throws: Ginger.ParserError.unexpectedToken, sourceLocation: sourceLocation) {
            try Ginger.Parser.parseStatement(tokens)
        }
    }

    @Test
    func rejectsEveryIncompletePrefix() throws {
        let tokens = try Ginger.Lexer.tokenize("builtin sig f(A, B) -> C { failures { X, Y } }")
        for end in tokens.indices {
            let prefix = Array(tokens.prefix(end))
            #expect(throws: Ginger.ParserError.unexpectedToken) {
                try Ginger.Parser.parseStatement(prefix)
            }
        }
    }

    @Test
    func rejectsSignatureAsExpression() throws {
        let tokens = try Ginger.Lexer.tokenize("builtin sig f() -> T { failures {} }")
        #expect(throws: Ginger.ParserError.expectedInteger) {
            try Ginger.Parser.parseExpression(tokens)
        }
    }

    @Test(arguments: [
        ("builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }", "add"),
        ("builtin sig unknown(A) -> B { failures { X, X } }", "unknown"),
    ])
    func rejectsSignatureBeforeSemanticChecks(_ source: String, _ name: String) throws {
        let statement = try parse(source)
        #expect(throws: TypeCheckError.unsupportedBuiltinSignature(name)) {
            try TypeChecker.check(statement)
        }
    }
}

import Testing
@testable import ginger_compiler

struct GingerProgramTests {
    private let signature = """
    builtin sig add(Int, Int) -> Int {
        failures { IntegerOverflow }
    }
    """
    private let first = "var x: Int = add(1, 2)"
    private let second = "var y: Int = add(3, 4)"

    private func parse(_ source: String) throws -> Ginger.Program {
        try Ginger.Parser.parseProgram(Ginger.Lexer.tokenize(source))
    }

    private func check(_ source: String) throws -> Ginger.CheckedProgram {
        try Ginger.TypeChecker.check(parse(source))
    }

    @Test
    func preservesDeclarationsAndNewlines() throws {
        for sources in [[first], [first, second], [signature, first, second]] {
            let expected = try sources.map { try Ginger.Parser.parseStatement(Ginger.Lexer.tokenize($0)) }
            for separator in ["\n", "\r\n\r\n\r\n"] {
                let program = try parse("\n\n" + sources.joined(separator: separator) + "\n\n")
                #expect(program.statements == expected)
            }
        }
    }

    @Test
    func rejectsMissingSeparatorsAndInvalidStatements() {
        for source in [first + " " + second, signature + " " + first, first + "\nvar y: Int ="] {
            #expect(throws: Ginger.ParserError.self) { try parse(source) }
        }
    }

    @Test
    func registersInSourceOrderAndOnlyWithinOneProgram() throws {
        let program = try check(signature + "\n" + first + "\n" + second)
        #expect(program.statements.count == 2)
        for statement in program.statements {
            guard case let .variableDeclaration(_, .functionCall(contract, _)) = statement else {
                Issue.record("Expected a checked call initializer")
                continue
            }
            #expect(contract.name == "add")
            #expect(contract.failures == [.integerOverflow])
        }
        for source in [first, first + "\n" + signature] {
            #expect(throws: Ginger.TypeCheckError.undefinedFunction("add")) { try check(source) }
        }
        #expect(throws: Ginger.FunctionRegistryError.duplicateFunction("add")) {
            try check(signature + "\n" + first + "\n" + signature)
        }
    }

    @Test(arguments: ["Never, IntegerOverflow", "IntegerOverflow, Never", "Never, Never"])
    func rejectsNonStandaloneNever(_ names: String) {
        #expect(throws: Ginger.TypeCheckError.neverMustBeAlone) {
            try check("builtin sig f() -> Int { failures { " + names + " } }")
        }
    }

    @Test
    func propagatesContractAndInitializerErrors() {
        #expect(throws: Ginger.TypeCheckError.unsupportedType("Bad")) {
            try check("builtin sig f(Bad) -> Int { failures { Never } }")
        }
        #expect(throws: Ginger.TypeCheckError.unsupportedFailure("Bad")) {
            try check("builtin sig f() -> Int { failures { Bad } }")
        }
        #expect(throws: Ginger.TypeCheckError.argumentCountMismatch(name: "add", expected: 2, actual: 1)) {
            try check(signature + "\nvar x: Int = add(1)")
        }
        #expect(throws: Ginger.TypeCheckError.integerLiteralOutOfRange("9007199254740992")) {
            try check(signature + "\nvar x: Int = add(9007199254740992, 1)")
        }
    }

    @Test(arguments: ["1 + 2", "add(1, 2)"])
    func rejectsUnimplementedContractAtEmission(_ expression: String) throws {
        let checked = try check("builtin sig add(Int, Int) -> Int { failures { Never } }\nvar x: Int = " + expression)
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("add")) {
            try Ginger.IR.Generator.generate(checked)
        }
    }

    @Test
    func sharesSignatureAcrossDistinctNestedExpressions() throws {
        let program = try check(signature + "\nvar x: Int = add(1, 2) + 3")
        let statement = try #require(program.statements.first)
        guard case let .variableDeclaration(_, value) = statement,
              case let .addition(infixSignature, left, _) = value,
              case let .functionCall(callSignature, _) = left else {
            Issue.record("Expected an addition with a function call on the left")
            return
        }
        #expect(infixSignature == callSignature)
        #expect(infixSignature.failures == [.integerOverflow])
        #expect(value.type == infixSignature.returnType)
    }

    @Test
    func requiresPriorBinaryAddContract() throws {
        let source = "var x: Int = 1 + 2"
        for input in [source, source + "\n" + signature, "var x: Int = 9007199254740992 + 1"] {
            #expect(throws: Ginger.TypeCheckError.undefinedFunction("add")) { try check(input) }
        }
        let unary = "builtin sig add(Int) -> Int { failures { IntegerOverflow } }"
        #expect(throws: Ginger.TypeCheckError.argumentCountMismatch(name: "add", expected: 1, actual: 2)) {
            try check(unary + "\n" + source)
        }
    }

    @Test
    func emitsIdenticalIRForBothForms() throws {
        let infixProgram = try Ginger.IR.Generator.generate(check(signature + "\nvar x: Int = 1 + 2"))
        let callProgram = try Ginger.IR.Generator.generate(check(signature + "\n" + first))
        let infixIR = try LLVMIRGenerator.generate(infixProgram)
        let callIR = try LLVMIRGenerator.generate(callProgram)
        #expect(infixIR == callIR)
    }

    @Test
    func rejectsInvalidCheckedAddition() throws {
        let invalid = Ginger.CheckedBuiltinSignature(
            name: "other", parameterTypes: [.int, .int], returnType: .int, failures: [.integerOverflow]
        )
        let one = Ginger.CheckedExpression.literal(.int(try #require(Ginger.Int(1))))
        let value = Ginger.CheckedExpression.addition(signature: invalid, left: one, right: one)
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("other")) {
            try generateGingerIR(.variableDeclaration(name: "x", value: value))
        }
    }

    @Test
    func sharesControlFlowAcrossStatements() throws {
        let declarations = try check(signature)
        #expect(declarations.statements.isEmpty)
        let program = try Ginger.IR.Generator.generate(check(
            signature + "\nvar x: Int = add(9007199254740991, 1)\n" + second + "\nvar z: Int = 5 + 6"
        ))
        let ir = try LLVMIRGenerator.generate(program)
        let lines = ir.split(separator: "\n")
        for label in ["define i32 @main() {", "overflow:", "next0:", "next1:", "next2:"] {
            #expect(lines.filter { $0 == label }.count == 1)
        }
        #expect(lines.filter { $0.contains("add i64") } == [
            "    %sum0 = add i64 9007199254740991, 1",
            "    %sum1 = add i64 3, 4",
            "    %sum2 = add i64 5, 6",
        ])
        #expect(ir.contains("br i1 %invalid0, label %overflow, label %next0\nnext0:\n    %sum1 ="))
        #expect(ir.contains("br i1 %invalid1, label %overflow, label %next1\nnext1:\n    %sum2 ="))
        #expect(ir.contains("overflow:\n    ret i32 1"))
    }

    @Test(arguments: [
        ("var x: Int = add(1, 2)", Int32(0)),
        ("var x: Int = 1 + 2", 0),
        ("var x: Int = add(1, 2) + 3\nvar y: Int = add(4 + 5, 6)", 0),
        ("var x: Int = 9007199254740991 + 1", 1),
        ("var x: Int = add(9007199254740991, 1)", 1),
        ("var x: Int = add(1, 2)\nvar y: Int = add(3, 4)", 0),
        ("var x: Int = add(add(1, 2), 3)", 0),
        ("var x: Int = add(9007199254740991, 1)\nvar y: Int = add(3, 4)", 1),
        ("var x: Int = add(1, 2)\nvar y: Int = add(9007199254740991, 1)", 1),
        ("var x: Int = 1 + 2\nvar y: Int = add(3, 4) + 5", 0),
    ])
    func executesProgram(_ source: String, _ expected: Int32) throws {
        try expectLLVMExit(check(signature + "\n" + source), expected: expected)
    }
}

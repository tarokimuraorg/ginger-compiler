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
        try TypeChecker.check(parse(source))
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
            #expect(throws: TypeCheckError.undefinedFunction("add")) { try check(source) }
        }
        #expect(throws: Ginger.FunctionRegistryError.duplicateFunction("add")) {
            try check(signature + "\n" + first + "\n" + signature)
        }
    }

    @Test
    func propagatesContractAndInitializerErrors() {
        #expect(throws: TypeCheckError.unsupportedType("Bad")) {
            try check("builtin sig f(Bad) -> Int { failures {} }")
        }
        #expect(throws: TypeCheckError.unsupportedFailure("Bad")) {
            try check("builtin sig f() -> Int { failures { Bad } }")
        }
        #expect(throws: TypeCheckError.argumentCountMismatch(name: "add", expected: 2, actual: 1)) {
            try check(signature + "\nvar x: Int = add(1)")
        }
        #expect(throws: TypeCheckError.integerLiteralOutOfRange("9007199254740992")) {
            try check(signature + "\nvar x: Int = add(9007199254740992, 1)")
        }
    }

    @Test
    func rejectsUnimplementedContractAtEmission() throws {
        let checked = try check("builtin sig add(Int, Int) -> Int { failures {} }\n" + first)
        #expect(throws: LLVMIRGenerationError.unsupportedFunctionCall("add")) {
            try LLVMIRGenerator.generate(checked)
        }
    }

    @Test
    func sharesControlFlowAcrossStatements() throws {
        let declarations = try check(signature)
        #expect(declarations.statements.isEmpty)
        let ir = try LLVMIRGenerator.generate(check(
            signature + "\nvar x: Int = add(9007199254740991, 1)\n" + second + "\nvar z: Int = 5 + 6"
        ))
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

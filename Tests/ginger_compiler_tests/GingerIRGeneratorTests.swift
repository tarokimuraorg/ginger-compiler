import Testing
@testable import ginger_compiler

struct GingerIRGeneratorTests {
    private let signature = "builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }\n"

    private func check(_ source: String) throws -> Ginger.CheckedProgram {
        let tokens = try Ginger.Lexer.tokenize(source)
        return try Ginger.TypeChecker.check(Ginger.Parser.parseProgram(tokens))
    }

    private func generate(_ source: String) throws -> Ginger.IR.Program {
        try Ginger.IR.Generator.generate(check(source))
    }

    private func integer(_ value: Int64) throws -> Ginger.Int {
        try #require(Ginger.Int(value))
    }

    private func r(_ id: UInt) -> Ginger.IR.Register {
        .init(id: id)
    }

    @Test
    func emitsNoInstructionsForEmptyProgramOrSignature() throws {
        let empty = try Ginger.IR.Generator.generate(.init(statements: []))
        let declaration = try generate(signature)
        #expect(empty.instructions.isEmpty)
        #expect(declaration == empty)
    }

    @Test
    func storesLiteralAndResetsRegistersForEachProgram() throws {
        let checked = try check("var x: Int = 1")
        let first = try Ginger.IR.Generator.generate(checked)
        let one = try integer(1)
        #expect(first.instructions == [
            .constant(destination: r(0), value: .int(one)),
            .storeResult(name: "x", source: r(0)),
        ])
        let result = try Ginger.IR.Interpreter().execute(first)
        #expect(result.bindings == ["x": .success(.int(one))])
        _ = try generate(signature + "var y: Int = 2 + 3")
        let repeated = try Ginger.IR.Generator.generate(checked)
        #expect(repeated == first)
    }

    @Test(arguments: ["1 + 2", "add(1, 2)"])
    func emitsSameCheckedAdd(_ expression: String) throws {
        let program = try generate(signature + "var x: Int = " + expression)
        let expected: [Ginger.IR.Instruction] = try [
            .constant(destination: r(0), value: .int(integer(1))),
            .constant(destination: r(1), value: .int(integer(2))),
            .checkedAddInt(destination: r(2), lhs: r(0), rhs: r(1)),
            .storeResult(name: "x", source: r(2)),
        ]
        #expect(program.instructions == expected)
        let result = try Ginger.IR.Interpreter().execute(program)
        let three = try integer(3)
        #expect(result.bindings == ["x": .success(.int(three))])
    }

    @Test(arguments: ["1 + 2 + 3", "add(1, 2) + 3", "add(1 + 2, 3)", "add(add(1, 2), 3)"])
    func emitsLeftSubexpressionFirst(_ expression: String) throws {
        let program = try generate(signature + "var x: Int = " + expression)
        let expected: [Ginger.IR.Instruction] = try [
            .constant(destination: r(0), value: .int(integer(1))),
            .constant(destination: r(1), value: .int(integer(2))),
            .checkedAddInt(destination: r(2), lhs: r(0), rhs: r(1)),
            .constant(destination: r(3), value: .int(integer(3))),
            .checkedAddInt(destination: r(4), lhs: r(2), rhs: r(3)),
            .storeResult(name: "x", source: r(4)),
        ]
        #expect(program.instructions == expected)
        let result = try Ginger.IR.Interpreter().execute(program)
        let six = try integer(6)
        #expect(result.bindings == ["x": .success(.int(six))])
    }

    @Test
    func preservesStatementOrderAndNestedRightOperand() throws {
        let program = try generate(signature + "var x: Int = 1 + 2\nvar y: Int = add(3, 4 + 5)")
        let expected: [Ginger.IR.Instruction] = try [
            .constant(destination: r(0), value: .int(integer(1))),
            .constant(destination: r(1), value: .int(integer(2))),
            .checkedAddInt(destination: r(2), lhs: r(0), rhs: r(1)),
            .storeResult(name: "x", source: r(2)),
            .constant(destination: r(3), value: .int(integer(3))),
            .constant(destination: r(4), value: .int(integer(4))),
            .constant(destination: r(5), value: .int(integer(5))),
            .checkedAddInt(destination: r(6), lhs: r(4), rhs: r(5)),
            .checkedAddInt(destination: r(7), lhs: r(3), rhs: r(6)),
            .storeResult(name: "y", source: r(7)),
        ]
        #expect(program.instructions == expected)
        let result = try Ginger.IR.Interpreter().execute(program)
        let three = try integer(3)
        let twelve = try integer(12)
        #expect(result.bindings == ["x": .success(.int(three)), "y": .success(.int(twelve))])
    }

    @Test(arguments: ["9007199254740991 + 1", "add(9007199254740991, 1)"])
    func defersOverflowAndPreservesIndependentWork(_ expression: String) throws {
        let program = try generate(signature + """
        var x: Int = \(expression)
        var dependent: Int = add(0, \(expression))
        var independent: Int = 3 + 4
        """)
        let expected: [Ginger.IR.Instruction] = try [
            .constant(destination: r(0), value: .int(integer(Ginger.Int.maxValue))),
            .constant(destination: r(1), value: .int(integer(1))),
            .checkedAddInt(destination: r(2), lhs: r(0), rhs: r(1)),
            .storeResult(name: "x", source: r(2)),
        ]
        #expect(Array(program.instructions.prefix(4)) == expected)
        let result = try Ginger.IR.Interpreter().execute(program)
        #expect(result.registers[r(2)] == .failure(.integerOverflow))
        #expect(result.registers[r(6)] == .failure(.integerOverflow))
        #expect(result.registers[r(7)] == .failure(.integerOverflow))
        let seven = try integer(7)
        #expect(result.bindings == [
            "x": .failure(.integerOverflow),
            "dependent": .failure(.integerOverflow),
            "independent": .success(.int(seven)),
        ])
    }

    @Test(arguments: ["1 + 2", "add(1, 2)"])
    func distinguishesMissingAndUnsupportedContracts(_ expression: String) throws {
        let source = "var x: Int = " + expression
        #expect(throws: Ginger.TypeCheckError.undefinedFunction("add")) {
            try generate(source)
        }
        let noFailure = "builtin sig add(Int, Int) -> Int { failures { Never } }\n"
        let checked = try check(noFailure + source)
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("add")) {
            try Ginger.IR.Generator.generate(checked)
        }
    }

    @Test(arguments: [("other", "Int, Int", "1, 2"), ("add", "Int", "1")])
    func rejectsOtherSignatures(_ name: String, _ types: String, _ args: String) throws {
        let checked = try check("""
        builtin sig \(name)(\(types)) -> Int { failures { IntegerOverflow } }
        var first: Int = 0
        var x: Int = \(name)(\(args))
        """)
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall(name)) {
            try Ginger.IR.Generator.generate(checked)
        }
    }

    @Test(arguments: [0, 1, 3])
    func rejectsMalformedCheckedCalls(_ count: Int) throws {
        let registry = try registryWithAdd()
        let add = try #require(registry.lookup("add"))
        let arguments = Array(repeating: Ginger.CheckedExpression.literal(.int(try integer(1))), count: count)
        let call = Ginger.CheckedExpression.functionCall(signature: add, arguments: arguments)
        let checked = Ginger.CheckedProgram(statements: [.variableDeclaration(name: "x", value: call)])
        #expect(throws: Ginger.IR.GenerationError.argumentCountMismatch(
            name: "add", expected: 2, actual: count
        )) {
            try Ginger.IR.Generator.generate(checked)
        }
    }
}

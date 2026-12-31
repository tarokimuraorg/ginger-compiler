import Testing
@testable import ginger_compiler

struct GingerValueTests {
    private let a = Ginger.IR.Register(id: 0)
    private let b = Ginger.IR.Register(id: 1)
    private let output = Ginger.IR.Register(id: 2)

    @Test
    func distinguishesEqualNumbersOfDifferentTypes() throws {
        let integer = Ginger.Value.int(try #require(Ginger.Int(1)))
        let float = Ginger.Value.float(try #require(Ginger.Float(1.0)))
        #expect(integer != float)
        #expect(integer.type == .int)
        #expect(float.type == .float)
        #expect(Ginger.CheckedExpression.literal(integer).type == .int)
        #expect(Ginger.CheckedExpression.literal(float).type == .float)
    }

    @Test(arguments: [
        0.0, -0.0, 1.25, -2.5, Swift.Double.leastNonzeroMagnitude,
        -Swift.Double.leastNonzeroMagnitude, Swift.Double.greatestFiniteMagnitude,
    ])
    func preservesFloatThroughGenerationAndExecution(_ raw: Swift.Double) throws {
        let value = Ginger.Value.float(try #require(Ginger.Float(raw)))
        let checked = Ginger.CheckedProgram(statements: [
            .variableDeclaration(name: "x", value: .literal(value)),
        ])
        let program = try Ginger.IR.Generator.generate(checked)
        #expect(program.instructions == [
            .constant(destination: a, value: value),
            .storeResult(name: "x", source: a),
        ])
        let result = try Ginger.IR.Interpreter().execute(program)
        let register = try #require(result.registers[a])
        let binding = try #require(result.bindings["x"])
        for stored in [register, binding] {
            guard case let .success(.float(number)) = stored else {
                Issue.record("Expected a successful Float result")
                return
            }
            #expect(number.rawValue.bitPattern == raw.bitPattern)
        }
        // Native bindings do not emit a store yet. Check that lowering accepts Float.
        _ = try LLVMIRGenerator.generate(program)
    }

    private func expectMismatch(
        _ program: Ginger.IR.Program, register: Ginger.IR.Register,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(throws: Ginger.IR.InterpreterError.typeMismatch(
            register: register, expected: .int, actual: .float
        ), sourceLocation: sourceLocation) {
            try Ginger.IR.Interpreter().execute(program)
        }
        #expect(throws: LLVMIRGenerationError.typeMismatch(
            register: register, expected: .int, actual: .float
        ), sourceLocation: sourceLocation) {
            try LLVMIRGenerator.generate(program)
        }
    }

    @Test(arguments: [true, false])
    func rejectsFloatOnEitherSideOfIntegerOperations(_ floatOnLeft: Bool) throws {
        let integer = Ginger.Value.int(try #require(Ginger.Int(1)))
        let float = Ginger.Value.float(try #require(Ginger.Float(1.0)))
        let operations: [Ginger.IR.Instruction] = [
            .checkedAddInt(destination: output, lhs: a, rhs: b),
            .checkedSubInt(destination: output, lhs: a, rhs: b),
            .checkedMulInt(destination: output, lhs: a, rhs: b),
        ]
        for operation in operations {
            expectMismatch(.init(instructions: [
                .constant(destination: a, value: floatOnLeft ? float : integer),
                .constant(destination: b, value: floatOnLeft ? integer : float),
                operation,
            ]), register: floatOnLeft ? a : b)
        }
    }

    @Test
    func rejectsFloatForIntegerNegation() throws {
        let zero = try #require(Ginger.Float(-0.0))
        expectMismatch(.init(instructions: [
            .constant(destination: a, value: .float(zero)),
            .negInt(destination: output, source: a),
        ]), register: a)
    }

    @Test
    func checksLeftTypeBeforeReadingMissingRightOperand() throws {
        let float = try #require(Ginger.Float(1.5))
        expectMismatch(.init(instructions: [
            .constant(destination: a, value: .float(float)),
            .checkedAddInt(destination: output, lhs: a, rhs: b),
        ]), register: a)
    }

    @Test
    func checksDestinationBeforeOperandType() throws {
        let float = try #require(Ginger.Float(1.5))
        let program = Ginger.IR.Program(instructions: [
            .constant(destination: a, value: .float(float)),
            .negInt(destination: a, source: a),
        ])
        #expect(throws: Ginger.IR.InterpreterError.registerAlreadyDefined(a)) {
            try Ginger.IR.Interpreter().execute(program)
        }
        #expect(throws: LLVMIRGenerationError.registerAlreadyDefined(a)) {
            try LLVMIRGenerator.generate(program)
        }
    }

    @Test
    func keepsFloatBindingAfterIntegerOverflow() throws {
        let maximum = try #require(Ginger.Int(Ginger.Int.maxValue))
        let one = try #require(Ginger.Int(1))
        let half = try #require(Ginger.Float(0.5))
        let next = Ginger.IR.Register(id: 3)
        let program = Ginger.IR.Program(instructions: [
            .constant(destination: a, value: .int(maximum)),
            .constant(destination: b, value: .int(one)),
            .checkedAddInt(destination: output, lhs: a, rhs: b),
            .storeResult(name: "overflow", source: output),
            .constant(destination: next, value: .float(half)),
            .storeResult(name: "half", source: next),
        ])
        let result = try Ginger.IR.Interpreter().execute(program)
        #expect(result.bindings["overflow"] == .failure(.integerOverflow))
        #expect(result.bindings["half"] == .success(.float(half)))
    }
}

import Testing
@testable import ginger_compiler

struct GingerIRInterpreterErrorTests {
    private let interpreter = Ginger.IR.Interpreter()
    private let r0 = Ginger.IR.Register(id: 0)
    private let r1 = Ginger.IR.Register(id: 1)
    private let r2 = Ginger.IR.Register(id: 2)
    private let r3 = Ginger.IR.Register(id: 3)
    private let r4 = Ginger.IR.Register(id: 4)

    private func expectError(
        _ error: Ginger.IR.InterpreterError,
        instructions: [Ginger.IR.Instruction],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(throws: error, sourceLocation: sourceLocation) {
            try interpreter.execute(.init(instructions: instructions))
        }
    }

    @Test
    func reportsMissingInputsFromLeftToRight() throws {
        let one = try #require(Ginger.Int(1))
        let add = Ginger.IR.Instruction.checkedAddInt(destination: r2, lhs: r0, rhs: r1)

        expectError(.undefinedRegister(r0), instructions: [add])
        expectError(.undefinedRegister(r0), instructions: [.constant(destination: r1, value: .int(one)), add])
        expectError(.undefinedRegister(r1), instructions: [.constant(destination: r0, value: .int(one)), add])
        expectError(.undefinedRegister(r2), instructions: [.storeResult(name: "x", source: r2)])
    }

    @Test
    func rejectsRedefinitionBeforeReadingOperands() throws {
        let one = try #require(Ginger.Int(1))
        let define = Ginger.IR.Instruction.constant(destination: r0, value: .int(one))

        expectError(.registerAlreadyDefined(r0), instructions: [define, define])
        expectError(.registerAlreadyDefined(r0), instructions: [
            define, .checkedAddInt(destination: r0, lhs: r0, rhs: r0),
        ])
        expectError(.registerAlreadyDefined(r0), instructions: [
            define, .checkedAddInt(destination: r0, lhs: r1, rhs: r2),
        ])
    }

    @Test
    func failureIsDefinedAndCannotMaskMissingOperands() throws {
        let maximum = try #require(Ginger.Int(9_007_199_254_740_991))
        let one = try #require(Ginger.Int(1))
        let overflow: [Ginger.IR.Instruction] = [
            .constant(destination: r0, value: .int(maximum)),
            .constant(destination: r1, value: .int(one)),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
        ]

        expectError(.registerAlreadyDefined(r2), instructions: overflow + [
            .constant(destination: r2, value: .int(one)),
        ])
        expectError(.undefinedRegister(r3), instructions: overflow + [
            .checkedAddInt(destination: r4, lhs: r2, rhs: r3),
        ])
        expectError(.undefinedRegister(r3), instructions: overflow + [
            .checkedAddInt(destination: r4, lhs: r3, rhs: r2),
        ])
    }
}

import Testing
@testable import ginger_compiler

struct GingerIRProgramTests {
    @Test
    func allowsEmptyProgram() {
        let program = Ginger.IR.Program(instructions: [])
        #expect(program.instructions.isEmpty)
    }

    @Test
    func additionPreservesInstructionOrder() throws {
        let r0 = Ginger.IR.Register(id: 0)
        let r1 = Ginger.IR.Register(id: 1)
        let r2 = Ginger.IR.Register(id: 2)
        let one = try #require(Ginger.Int(1))
        let two = try #require(Ginger.Int(2))
        let first = Ginger.IR.Instruction.constInt(destination: r0, value: one)
        let second = Ginger.IR.Instruction.constInt(destination: r1, value: two)
        let add = Ginger.IR.Instruction.checkedAddInt(destination: r2, lhs: r0, rhs: r1)
        let store = Ginger.IR.Instruction.storeResult(name: "x", source: r2)

        let program = Ginger.IR.Program(instructions: [first, second, add, store])

        #expect(program.instructions == [first, second, add, store])
        #expect(program == Ginger.IR.Program(instructions: [first, second, add, store]))
        #expect(program != Ginger.IR.Program(instructions: [second, first, add, store]))
    }

    @Test
    func chainedAdditionReferencesPreviousDestination() throws {
        let r0 = Ginger.IR.Register(id: 0)
        let r1 = Ginger.IR.Register(id: 1)
        let r2 = Ginger.IR.Register(id: 2)
        let r3 = Ginger.IR.Register(id: 3)
        let r4 = Ginger.IR.Register(id: 4)
        let one = try #require(Ginger.Int(1))
        let two = try #require(Ginger.Int(2))
        let three = try #require(Ginger.Int(3))

        let program = Ginger.IR.Program(instructions: [
            .constInt(destination: r0, value: one),
            .constInt(destination: r1, value: two),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
            .constInt(destination: r3, value: three),
            .checkedAddInt(destination: r4, lhs: r2, rhs: r3),
            .storeResult(name: "x", source: r4),
        ])

        let instructions = program.instructions
        try #require(instructions.count == 6)
        guard case let .checkedAddInt(output, _, _) = instructions[2],
              case let .checkedAddInt(destination, lhs, rhs) = instructions[4] else {
            Issue.record("Expected two checkedAddInt instructions")
            return
        }
        #expect(output == r2)
        #expect(lhs == output)
        #expect(rhs == r3)
        #expect(destination == r4)
        #expect(instructions[5] == .storeResult(name: "x", source: destination))
    }
}

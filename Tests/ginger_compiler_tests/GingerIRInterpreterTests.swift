import Testing
@testable import ginger_compiler

struct GingerIRInterpreterTests {
    private let interpreter = Ginger.IR.Interpreter()
    private let r0 = Ginger.IR.Register(id: 0)
    private let r1 = Ginger.IR.Register(id: 1)
    private let r2 = Ginger.IR.Register(id: 2)
    private let r3 = Ginger.IR.Register(id: 3)
    private let r4 = Ginger.IR.Register(id: 4)

    @Test
    func startsEmptyOnEveryExecution() throws {
        let one = try #require(Ginger.Int(1))
        let program = Ginger.IR.Program(instructions: [
            .constant(destination: r0, value: .int(one)),
            .storeResult(name: "x", source: r0),
        ])
        let first = try interpreter.execute(program)
        #expect(first.registers == [r0: .success(.int(one))])
        #expect(first.bindings == ["x": .success(.int(one))])

        let empty = try interpreter.execute(.init(instructions: []))
        #expect(empty.registers.isEmpty)
        #expect(empty.bindings.isEmpty)
        #expect(try interpreter.execute(program) == first)
    }

    @Test(arguments: [
        (1, 2, 3), (0, 0, 0), (-1, 1, 0), (-2, -3, -5),
        (9_007_199_254_740_991, 0, 9_007_199_254_740_991),
        (-9_007_199_254_740_991, 0, -9_007_199_254_740_991),
        (9_007_199_254_740_990, 1, 9_007_199_254_740_991),
        (-9_007_199_254_740_990, -1, -9_007_199_254_740_991),
        (9_007_199_254_740_991, -9_007_199_254_740_991, 0),
    ] as [(Int64, Int64, Int64)])
    func addsAndStores(_ left: Int64, _ right: Int64, _ expected: Int64) throws {
        let a = try #require(Ginger.Int(left))
        let b = try #require(Ginger.Int(right))
        let sum = try #require(Ginger.Int(expected))
        let result = try interpreter.execute(.init(instructions: [
            .constant(destination: r0, value: .int(a)),
            .constant(destination: r1, value: .int(b)),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
            .storeResult(name: "x", source: r2),
        ]))

        #expect(result.registers == [r0: .success(.int(a)), r1: .success(.int(b)), r2: .success(.int(sum))])
        let x = try #require(result.bindings["x"])
        #expect(try x.get() == .int(sum))
    }

    @Test
    func chainsAdditionsAndOverwritesOnlyTheNamedBinding() throws {
        let one = try #require(Ginger.Int(1))
        let two = try #require(Ginger.Int(2))
        let three = try #require(Ginger.Int(3))
        let six = try #require(Ginger.Int(6))
        let result = try interpreter.execute(.init(instructions: [
            .constant(destination: r0, value: .int(one)),
            .constant(destination: r1, value: .int(two)),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
            .storeResult(name: "x", source: r2),
            .storeResult(name: "first", source: r2),
            .constant(destination: r3, value: .int(three)),
            .checkedAddInt(destination: r4, lhs: r2, rhs: r3),
            .storeResult(name: "x", source: r4),
        ]))

        #expect(result.registers[r2] == .success(.int(three)))
        #expect(result.registers[r4] == .success(.int(six)))
        #expect(result.bindings == ["first": .success(.int(three)), "x": .success(.int(six))])
    }

    @Test
    func addsSameRegisterWithSparseIDs() throws {
        let sparse = Ginger.IR.Register(id: .max)
        let two = try #require(Ginger.Int(2))
        let four = try #require(Ginger.Int(4))
        let result = try interpreter.execute(.init(instructions: [
            .constant(destination: sparse, value: .int(two)),
            .checkedAddInt(destination: r0, lhs: sparse, rhs: sparse),
        ]))

        #expect(result.registers == [sparse: .success(.int(two)), r0: .success(.int(four))])
    }
}

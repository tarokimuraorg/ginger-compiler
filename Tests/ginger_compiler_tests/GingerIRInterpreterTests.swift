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
            .constInt(destination: r0, value: one),
            .storeResult(name: "x", source: r0),
        ])
        let first = try interpreter.execute(program)
        #expect(first.registers == [r0: .success(one)])
        #expect(first.bindings == ["x": .success(one)])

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
            .constInt(destination: r0, value: a),
            .constInt(destination: r1, value: b),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
            .storeResult(name: "x", source: r2),
        ]))

        #expect(result.registers == [r0: .success(a), r1: .success(b), r2: .success(sum)])
        let x = try #require(result.bindings["x"])
        #expect(try x.get().rawValue == expected)
    }

    @Test
    func chainsAdditionsAndOverwritesOnlyTheNamedBinding() throws {
        let one = try #require(Ginger.Int(1))
        let two = try #require(Ginger.Int(2))
        let three = try #require(Ginger.Int(3))
        let six = try #require(Ginger.Int(6))
        let result = try interpreter.execute(.init(instructions: [
            .constInt(destination: r0, value: one),
            .constInt(destination: r1, value: two),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
            .storeResult(name: "x", source: r2),
            .storeResult(name: "first", source: r2),
            .constInt(destination: r3, value: three),
            .checkedAddInt(destination: r4, lhs: r2, rhs: r3),
            .storeResult(name: "x", source: r4),
        ]))

        #expect(result.registers[r2] == .success(three))
        #expect(result.registers[r4] == .success(six))
        #expect(result.bindings == ["first": .success(three), "x": .success(six)])
    }

    @Test
    func addsSameRegisterWithSparseIDs() throws {
        let sparse = Ginger.IR.Register(id: .max)
        let two = try #require(Ginger.Int(2))
        let four = try #require(Ginger.Int(4))
        let result = try interpreter.execute(.init(instructions: [
            .constInt(destination: sparse, value: two),
            .checkedAddInt(destination: r0, lhs: sparse, rhs: sparse),
        ]))

        #expect(result.registers == [sparse: .success(two), r0: .success(four)])
    }
}

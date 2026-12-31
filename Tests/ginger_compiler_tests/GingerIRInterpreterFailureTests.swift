import Testing
@testable import ginger_compiler

struct GingerIRInterpreterFailureTests {
    private let interpreter = Ginger.IR.Interpreter()
    private let r0 = Ginger.IR.Register(id: 0)
    private let r1 = Ginger.IR.Register(id: 1)
    private let r2 = Ginger.IR.Register(id: 2)
    private let r3 = Ginger.IR.Register(id: 3)
    private let r4 = Ginger.IR.Register(id: 4)
    private let r5 = Ginger.IR.Register(id: 5)
    private let r6 = Ginger.IR.Register(id: 6)

    @Test(arguments: [
        (9_007_199_254_740_991, 1),
        (-9_007_199_254_740_991, -1),
        (9_007_199_254_740_991, 9_007_199_254_740_991),
        (-9_007_199_254_740_991, -9_007_199_254_740_991),
    ] as [(Int64, Int64)])
    func overflowPreservesInputs(_ left: Int64, _ right: Int64) throws {
        let a = try #require(Ginger.Int(left))
        let b = try #require(Ginger.Int(right))
        let result = try interpreter.execute(.init(instructions: [
            .constant(destination: r0, value: .int(a)),
            .constant(destination: r1, value: .int(b)),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
        ]))

        #expect(result.registers[r0] == .success(.int(a)))
        #expect(result.registers[r1] == .success(.int(b)))
        #expect(result.registers[r2] == .failure(.integerOverflow))
    }

    @Test
    func propagatesEitherFailureEvenWhenTheMathematicalSumReturnsInRange() throws {
        let maximum = try #require(Ginger.Int(9_007_199_254_740_991))
        let one = try #require(Ginger.Int(1))
        let negativeOne = try #require(Ginger.Int(-1))
        let result = try interpreter.execute(.init(instructions: [
            .constant(destination: r0, value: .int(maximum)),
            .constant(destination: r1, value: .int(one)),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
            .constant(destination: r3, value: .int(negativeOne)),
            .checkedAddInt(destination: r4, lhs: r2, rhs: r3),
            .checkedAddInt(destination: r5, lhs: r3, rhs: r2),
            .checkedAddInt(destination: r6, lhs: r4, rhs: r5),
        ]))

        for register in [r2, r4, r5, r6] {
            #expect(result.registers[register] == .failure(.integerOverflow))
        }
        #expect(result.registers[r3] == .success(.int(negativeOne)))
    }

    @Test
    func storesFailureAndContinuesIndependentWork() throws {
        let maximum = try #require(Ginger.Int(9_007_199_254_740_991))
        let one = try #require(Ginger.Int(1))
        let two = try #require(Ginger.Int(2))
        let three = try #require(Ginger.Int(3))
        let five = try #require(Ginger.Int(5))
        let result = try interpreter.execute(.init(instructions: [
            .constant(destination: r0, value: .int(maximum)),
            .constant(destination: r1, value: .int(one)),
            .checkedAddInt(destination: r2, lhs: r0, rhs: r1),
            .storeResult(name: "x", source: r2),
            .constant(destination: r3, value: .int(two)),
            .constant(destination: r4, value: .int(three)),
            .checkedAddInt(destination: r5, lhs: r3, rhs: r4),
            .storeResult(name: "y", source: r5),
        ]))

        #expect(result.registers[r2] == .failure(.integerOverflow))
        #expect(result.bindings["x"] == .failure(.integerOverflow))
        #expect(result.bindings["missing"] == nil)
        #expect(result.bindings["y"] == .success(.int(five)))
    }
}

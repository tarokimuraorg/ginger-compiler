import Testing
@testable import ginger_compiler

struct GingerIRInstructionTests {
    @Test(arguments: [1, 9_007_199_254_740_991, -9_007_199_254_740_991] as [Swift.Int64])
    func constantPreservesDestinationAndValue(_ rawValue: Swift.Int64) throws {
        let register = Ginger.IR.Register(id: 7)
        let integer = try #require(Ginger.Int(rawValue))
        let instruction = Ginger.IR.Instruction.constant(destination: register, value: .int(integer))

        guard case let .constant(destination, value) = instruction else {
            Issue.record("Expected constant")
            return
        }
        #expect(destination == register)
        #expect(value == .int(integer))
    }

    @Test(arguments: [0, 1] as [Swift.UInt])
    func additionPreservesRegisterOperands(_ rhsID: Swift.UInt) {
        let r0 = Ginger.IR.Register(id: 0)
        let right = Ginger.IR.Register(id: rhsID)
        let r2 = Ginger.IR.Register(id: 2)
        let instruction = Ginger.IR.Instruction.checkedAddInt(destination: r2, lhs: r0, rhs: right)

        guard case let .checkedAddInt(destination, lhs, rhs) = instruction else {
            Issue.record("Expected checkedAddInt")
            return
        }
        #expect(destination == r2)
        #expect(lhs == r0)
        #expect(rhs == right)
    }

    @Test
    func storePreservesNameAndSource() {
        let register = Ginger.IR.Register(id: 2)
        let instruction = Ginger.IR.Instruction.storeResult(name: "total", source: register)

        guard case let .storeResult(name, source) = instruction else {
            Issue.record("Expected storeResult")
            return
        }
        #expect(name == "total")
        #expect(source == register)
    }
}

import Testing
@testable import ginger_compiler

struct GingerIRRegisterTests {
    @Test
    func identityDependsOnID() {
        let zero = Ginger.IR.Register(id: 0)

        #expect(zero.id == 0)
        #expect(zero == Ginger.IR.Register(id: 0))
        #expect(zero != Ginger.IR.Register(id: 1))
    }

    @Test
    func setDeduplicatesEqualRegisters() {
        let registers: Set<Ginger.IR.Register> = [.init(id: 0), .init(id: 1), .init(id: 0)]

        #expect(registers.count == 2)
        #expect(registers.contains(Ginger.IR.Register(id: 0)))
    }
}

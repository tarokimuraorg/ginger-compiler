extension Ginger.IR {
    enum Instruction: Equatable {
        case constant(destination: Register, value: Ginger.Value)
        case checkedAddInt(destination: Register, lhs: Register, rhs: Register)
        case checkedSubInt(destination: Register, lhs: Register, rhs: Register)
        case checkedMulInt(destination: Register, lhs: Register, rhs: Register)
        case checkedDivInt(destination: Register, lhs: Register, rhs: Register)
        case negInt(destination: Register, source: Register)
        case storeResult(name: Swift.String, source: Register)
    }
}

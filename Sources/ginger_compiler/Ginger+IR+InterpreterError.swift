extension Ginger.IR {
    enum InterpreterError: Swift.Error, Equatable {
        case undefinedRegister(Register)
        case registerAlreadyDefined(Register)
        case typeMismatch(
            register: Register,
            expected: Ginger.`Type`,
            actual: Ginger.`Type`
        )
    }
}

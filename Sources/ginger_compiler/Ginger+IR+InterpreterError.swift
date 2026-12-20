extension Ginger.IR {
    enum InterpreterError: Swift.Error, Equatable {
        case undefinedRegister(Register)
        case registerAlreadyDefined(Register)
    }
}

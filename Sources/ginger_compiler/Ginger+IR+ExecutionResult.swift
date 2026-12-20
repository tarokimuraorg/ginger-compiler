extension Ginger.IR {
    struct ExecutionResult: Equatable {
        let registers: [Register: Ginger.Result<Ginger.Int>]
        let bindings: [Swift.String: Ginger.Result<Ginger.Int>]
    }
}

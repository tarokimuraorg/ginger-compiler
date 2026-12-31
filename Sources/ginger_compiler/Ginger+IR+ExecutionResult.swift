extension Ginger.IR {
    struct ExecutionResult: Equatable {
        let registers: [Register: Ginger.Result<Ginger.Value>]
        let bindings: [Swift.String: Ginger.Result<Ginger.Value>]
    }
}

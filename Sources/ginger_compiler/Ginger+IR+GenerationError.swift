extension Ginger.IR {
    enum GenerationError: Swift.Error, Equatable {
        case unsupportedFunctionCall(Swift.String)
        case argumentCountMismatch(name: Swift.String, expected: Swift.Int, actual: Swift.Int)
    }
}

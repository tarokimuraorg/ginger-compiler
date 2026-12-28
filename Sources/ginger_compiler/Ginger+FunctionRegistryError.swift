extension Ginger {
    enum FunctionRegistryError: Swift.Error, Equatable {
        case duplicateFunction(Swift.String)
    }
}

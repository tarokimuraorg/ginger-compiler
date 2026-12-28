extension Ginger {
    struct FunctionRegistry {
        private var signatures: [Swift.String: Ginger.CheckedBuiltinSignature] = [:]

        mutating func register(_ signature: Ginger.CheckedBuiltinSignature) throws {
            guard signatures[signature.name] == nil else {
                throw Ginger.FunctionRegistryError.duplicateFunction(signature.name)
            }
            signatures[signature.name] = signature
        }

        func lookup(_ name: Swift.String) -> Ginger.CheckedBuiltinSignature? {
            signatures[name]
        }
    }
}

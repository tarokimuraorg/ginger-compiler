extension Ginger {
    struct BuiltinSignature: Equatable {
        let name: Swift.String
        let parameterTypes: [Swift.String]
        let returnType: Swift.String
        let failures: [Swift.String]
    }
}

extension Ginger {
    struct CheckedBuiltinSignature: Equatable {
        let name: Swift.String
        let parameterTypes: [Ginger.`Type`]
        let returnType: Ginger.`Type`
        let failures: Set<Ginger.Failure>
    }
}

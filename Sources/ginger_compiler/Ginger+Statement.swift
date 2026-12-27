extension Ginger {
    enum Statement: Equatable {
        case variableDeclaration(
            name: Swift.String,
            typeName: Swift.String,
            value: Expression
        )
        case builtinSignature(BuiltinSignature)
    }
}

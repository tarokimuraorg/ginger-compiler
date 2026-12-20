extension Ginger {
    enum CheckedStatement: Equatable {
        case variableDeclaration(name: Swift.String, value: CheckedExpression)
    }
}

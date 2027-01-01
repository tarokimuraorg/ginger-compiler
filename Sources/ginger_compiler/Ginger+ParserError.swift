extension Ginger {
    enum ParserError: Error {
        case expectedExpression
        case expectedNumericLiteral
        case unexpectedToken
    }
}

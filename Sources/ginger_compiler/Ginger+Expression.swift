extension Ginger {
    indirect enum Expression: Equatable {
        case integer(Ginger.IntegerLiteral)
        case float(Ginger.FloatLiteral)
        case addition(Expression, Expression)
        case functionCall(name: Swift.String, arguments: [Expression])
    }
}

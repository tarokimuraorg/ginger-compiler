extension Ginger {
    indirect enum Expression: Equatable {
        case integer(Ginger.IntegerLiteral)
        case addition(Expression, Expression)
    }
}

extension Ginger {
    indirect enum CheckedExpression: Equatable {
        case integer(Ginger.Int)
        case addition(CheckedExpression, CheckedExpression)
    }
}

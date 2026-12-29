extension Ginger {
    indirect enum CheckedExpression: Equatable {
        case integer(Ginger.Int)
        case addition(CheckedExpression, CheckedExpression)
        case functionCall(signature: CheckedBuiltinSignature, arguments: [CheckedExpression])

        var type: Ginger.`Type` {
            switch self {
            case .integer, .addition:
                return .int
            case let .functionCall(signature, _):
                return signature.returnType
            }
        }
    }
}

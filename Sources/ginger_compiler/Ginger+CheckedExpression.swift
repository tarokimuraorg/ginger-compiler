extension Ginger {
    indirect enum CheckedExpression: Equatable {
        case integer(Ginger.Int)
        case addition(signature: CheckedBuiltinSignature, left: CheckedExpression, right: CheckedExpression)
        case functionCall(signature: CheckedBuiltinSignature, arguments: [CheckedExpression])

        var type: Ginger.`Type` {
            switch self {
            case .integer:
                return .int
            case let .addition(signature, _, _), let .functionCall(signature, _):
                return signature.returnType
            }
        }
    }
}

extension Ginger {
    indirect enum CheckedExpression: Equatable {
        case literal(Ginger.Value)
        case addition(signature: CheckedBuiltinSignature, left: CheckedExpression, right: CheckedExpression)
        case functionCall(signature: CheckedBuiltinSignature, arguments: [CheckedExpression])

        var type: Ginger.`Type` {
            switch self {
            case let .literal(value):
                return value.type
            case let .addition(signature, _, _), let .functionCall(signature, _):
                return signature.returnType
            }
        }
    }
}

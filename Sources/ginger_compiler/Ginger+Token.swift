extension Ginger {
    enum Token: Equatable {
        case keywordVar
        case keywordBuiltin
        case keywordSig
        case keywordFailures

        case identifier(Swift.String)
        case integer(Ginger.IntegerLiteral)
        case float(Ginger.FloatLiteral)
        case symbol(Swift.String)
        case newline
    }
}

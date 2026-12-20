extension Ginger {
    enum Token: Equatable {
        case keywordVar
        case keywordBuiltin
        case keywordSig
        case keywordFailures

        case identifier(Swift.String)
        case integer(Swift.Int64)
        case symbol(Swift.String)
        case newline
    }
}

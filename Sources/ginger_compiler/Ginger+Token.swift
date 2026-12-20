extension Ginger {
    enum Token: Equatable {
        case keywordVar
        case keywordBuiltin
        case keywordSig
        case keywordFailures

        case identifier(Swift.String)
        case integer(Swift.String)
        case symbol(Swift.String)
        case newline
    }
}

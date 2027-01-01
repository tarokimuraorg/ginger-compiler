extension Ginger {
    enum LexerError: Swift.Error, Equatable {
        case invalidCharacter(offset: Swift.Int)
        case invalidInteger(offset: Swift.Int)
        case invalidFloat(offset: Swift.Int)
    }
}

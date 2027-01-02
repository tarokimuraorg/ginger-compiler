extension Ginger {
    enum Failure: Swift.Error, Hashable {
        case integerOverflow
        case divisionByZero
        case indeterminate
    }
}

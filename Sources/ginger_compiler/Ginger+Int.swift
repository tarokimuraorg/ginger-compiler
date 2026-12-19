extension Ginger {
    struct Int: Equatable {
        static let minValue: Swift.Int64 = -9_007_199_254_740_991
        static let maxValue: Swift.Int64 = 9_007_199_254_740_991

        let rawValue: Swift.Int64

        init?(_ value: Swift.Int64) {
            guard (Self.minValue...Self.maxValue).contains(value) else {
                return nil
            }
            self.rawValue = value
        }
    }
}

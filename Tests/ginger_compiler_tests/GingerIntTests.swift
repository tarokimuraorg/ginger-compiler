import Testing
@testable import ginger_compiler

struct GingerIntTests {
    @Test(arguments: [0, 1, -1, 9_007_199_254_740_991, -9_007_199_254_740_991] as [Swift.Int64])
    func preservesValidValue(_ value: Swift.Int64) {
        #expect(Ginger.Int(value)?.rawValue == value)
    }

    @Test(arguments: [
        9_007_199_254_740_992, -9_007_199_254_740_992, Swift.Int64.max, Swift.Int64.min,
    ])
    func rejectsOutOfRangeValue(_ value: Swift.Int64) {
        #expect(Ginger.Int(value) == nil)
    }
}

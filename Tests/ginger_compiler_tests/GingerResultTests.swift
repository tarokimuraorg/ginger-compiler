import Testing
@testable import ginger_compiler

struct GingerResultTests {
    @Test
    func returnsSuccessValue() throws {
        let value = try #require(Ginger.Int(3))
        let result: Ginger.Result<Ginger.Int> = .success(value)

        #expect(try result.get().rawValue == 3)
    }

    @Test
    func preservesFailure() {
        let result: Ginger.Result<Ginger.Int> = .failure(.integerOverflow)

        guard case let .failure(failure) = result else {
            Issue.record("Expected integer overflow")
            return
        }
        #expect(failure == .integerOverflow)
    }
}

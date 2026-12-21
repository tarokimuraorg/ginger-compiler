import Testing
@testable import ginger_compiler

func integerLiteral(_ spelling: String) throws -> Ginger.IntegerLiteral {
    try #require(Ginger.IntegerLiteral(spelling: spelling))
}

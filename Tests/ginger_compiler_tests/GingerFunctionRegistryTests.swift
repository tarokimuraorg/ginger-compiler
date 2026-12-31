import Testing
@testable import ginger_compiler

struct GingerFunctionRegistryTests {
    private let add = Ginger.CheckedBuiltinSignature(
        name: "add", parameterTypes: [.int, .int], returnType: .int, failures: [.integerOverflow]
    )

    @Test
    func startsEmpty() {
        #expect(Ginger.FunctionRegistry().lookup("add") == nil)
    }

    @Test
    func looksUpRegisteredNamesOnly() throws {
        var registry = Ginger.FunctionRegistry()
        try registry.register(add)
        #expect(registry.lookup("add") == add)
        #expect(registry.lookup("missing") == nil)
    }

    @Test
    func registersDifferentNames() throws {
        var registry = Ginger.FunctionRegistry()
        let other = Ginger.CheckedBuiltinSignature(
            name: "sum", parameterTypes: add.parameterTypes, returnType: .int, failures: add.failures
        )
        try registry.register(add)
        try registry.register(other)
        #expect(registry.lookup("sum") == other)
        #expect(registry.lookup("add") == add)
    }

    @Test
    func rejectsRepeatedRegistration() throws {
        var registry = Ginger.FunctionRegistry()
        try registry.register(add)
        #expect(throws: Ginger.FunctionRegistryError.duplicateFunction("add")) {
            try registry.register(add)
        }
    }

    @Test
    func rejectsDifferentArityAndPreservesOriginal() throws {
        var registry = Ginger.FunctionRegistry()
        try registry.register(add)
        #expect(throws: Ginger.FunctionRegistryError.duplicateFunction("add")) {
            try registry.register(.init(
                name: "add", parameterTypes: [.int], returnType: .int, failures: []
            ))
        }
        #expect(registry.lookup("add") == add)
    }

    @Test
    func keepsInstancesIndependent() throws {
        var first = Ginger.FunctionRegistry()
        let second = Ginger.FunctionRegistry()
        try first.register(add)
        #expect(second.lookup("add") == nil)
    }

    private func checkSource(_ source: String) throws -> Ginger.CheckedBuiltinSignature {
        let statement = try Ginger.Parser.parseStatement(Ginger.Lexer.tokenize(source))
        guard case let .builtinSignature(signature) = statement else {
            throw Ginger.ParserError.unexpectedToken
        }
        return try Ginger.TypeChecker.checkBuiltinSignature(signature)
    }

    @Test
    func registersParsedContractExplicitly() throws {
        var registry = Ginger.FunctionRegistry()
        let checked = try checkSource("""
            builtin sig add(Int, Int) -> Int {
                failures { IntegerOverflow }
            }
            """)
        #expect(registry.lookup("add") == nil)
        try registry.register(checked)
        #expect(registry.lookup("add") == add)
    }

    @Test
    func invalidContractIsNotRegistered() {
        var registry = Ginger.FunctionRegistry()
        #expect(throws: Ginger.TypeCheckError.unsupportedFailure("Unknown")) {
            let checked = try checkSource("builtin sig add(Int) -> Int { failures { Unknown } }")
            try registry.register(checked)
        }
        #expect(registry.lookup("add") == nil)
    }
}

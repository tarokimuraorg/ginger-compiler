import Testing
@testable import ginger_compiler

struct GingerFunctionCallCheckingTests {
    private let registry: Ginger.FunctionRegistry
    private let add: Ginger.CheckedBuiltinSignature

    init() throws {
        var registry = Ginger.FunctionRegistry()
        for (name, count) in [("zero", 0), ("identity", 1), ("add", 2)] {
            let signature = try TypeChecker.checkBuiltinSignature(.init(
                name: name, parameterTypes: Array(repeating: "Int", count: count),
                returnType: "Int", failures: name == "add" ? ["IntegerOverflow"] : []
            ))
            try registry.register(signature)
        }
        self.registry = registry
        add = try #require(registry.lookup("add"))
    }

    private func check(_ source: String) throws -> Ginger.CheckedStatement {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = " + source)
        return try TypeChecker.check(Ginger.Parser.parseStatement(tokens), registry: registry)
    }

    private func integer(_ value: Int64) throws -> Ginger.CheckedExpression {
        .integer(try #require(Ginger.Int(value)))
    }

    @Test
    func acceptsZeroAndOneArgument() throws {
        let zero = try #require(registry.lookup("zero"))
        let identity = try #require(registry.lookup("identity"))
        let argument = Ginger.CheckedExpression.functionCall(signature: zero, arguments: [])
        let checked = try check("identity(zero())")
        #expect(checked == .variableDeclaration(
            name: "x", value: .functionCall(signature: identity, arguments: [argument])
        ))
    }

    @Test
    func preservesNestedCallsAndArgumentOrder() throws {
        let left = Ginger.CheckedExpression.functionCall(
            signature: add, arguments: try [integer(1), integer(2)]
        )
        let right = Ginger.CheckedExpression.functionCall(
            signature: add, arguments: try [integer(3), integer(4)]
        )
        let checked = try check("add(add(1, 2), add(3, 4))")
        #expect(checked == .variableDeclaration(
            name: "x", value: .functionCall(signature: add, arguments: [left, right])
        ))
    }

    @Test
    func preservesAdditionArgument() throws {
        let arguments: [Ginger.CheckedExpression] = try [.addition(integer(1), integer(2)), integer(3)]
        let checked = try check("add(1 + 2, 3)")
        #expect(checked == .variableDeclaration(
            name: "x", value: .functionCall(signature: add, arguments: arguments)
        ))
    }

    @Test(arguments: [Int64(1), Ginger.Int.maxValue])
    func preservesContractWithoutEvaluating(_ first: Int64) throws {
        let second: Int64 = first == 1 ? 2 : 1
        let checked = try check("add(\(first), \(second))")
        let arguments = try [integer(first), integer(second)]
        #expect(add.failures == [.integerOverflow])
        #expect(checked == .variableDeclaration(
            name: "x", value: .functionCall(signature: add, arguments: arguments)
        ))
    }

    @Test(arguments: [
        ("unknown(9007199254740992)", TypeCheckError.undefinedFunction("unknown")),
        ("add(9007199254740992)", .argumentCountMismatch(name: "add", expected: 2, actual: 1)),
        ("add(1, 2, unknown())", .argumentCountMismatch(name: "add", expected: 2, actual: 3)),
        ("add(9007199254740992, 1)", .integerLiteralOutOfRange("9007199254740992")),
        ("add(1, unknown())", .undefinedFunction("unknown")),
        ("add(1, add())", .argumentCountMismatch(name: "add", expected: 2, actual: 0)),
        ("add(unknown(), 9007199254740992)", .undefinedFunction("unknown")),
        ("add(9007199254740992, unknown())", .integerLiteralOutOfRange("9007199254740992")),
    ])
    func reportsFirstError(_ source: String, _ expected: TypeCheckError) throws {
        #expect(throws: expected) { try check(source) }
    }

    @Test(arguments: ["add(1, 2)", "1 + 2 + add(1, 2)"])
    func rejectsCallsDuringIRGeneration(_ source: String) throws {
        let checked = try check(source)
        #expect(throws: LLVMIRGenerationError.unsupportedFunctionCall("add")) {
            try LLVMIRGenerator.generate(checked)
        }
    }
}

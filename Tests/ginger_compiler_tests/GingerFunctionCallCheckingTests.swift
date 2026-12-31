import Testing
@testable import ginger_compiler

struct GingerFunctionCallCheckingTests {
    private let registry: Ginger.FunctionRegistry
    private let add: Ginger.CheckedBuiltinSignature

    init() throws {
        var registry = Ginger.FunctionRegistry()
        for (name, count) in [("zero", 0), ("identity", 1), ("add", 2)] {
            let signature = try Ginger.TypeChecker.checkBuiltinSignature(.init(
                name: name, parameterTypes: Array(repeating: "Int", count: count),
                returnType: "Int", failures: name == "add" ? ["IntegerOverflow"] : ["Never"]
            ))
            try registry.register(signature)
        }
        self.registry = registry
        add = try #require(registry.lookup("add"))
    }

    private func check(_ source: String) throws -> Ginger.CheckedStatement {
        let tokens = try Ginger.Lexer.tokenize("var x: Int = " + source)
        return try Ginger.TypeChecker.check(Ginger.Parser.parseStatement(tokens), registry: registry)
    }

    private func integer(_ value: Int64) throws -> Ginger.CheckedExpression {
        .literal(.int(try #require(Ginger.Int(value))))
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
        let arguments: [Ginger.CheckedExpression] = try [
            .addition(signature: add, left: integer(1), right: integer(2)), integer(3)
        ]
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
        ("unknown(9007199254740992)", Ginger.TypeCheckError.undefinedFunction("unknown")),
        ("add(9007199254740992)", .argumentCountMismatch(name: "add", expected: 2, actual: 1)),
        ("add(1, 2, unknown())", .argumentCountMismatch(name: "add", expected: 2, actual: 3)),
        ("add(9007199254740992, 1)", .integerLiteralOutOfRange("9007199254740992")),
        ("add(1, unknown())", .undefinedFunction("unknown")),
        ("add(1, add())", .argumentCountMismatch(name: "add", expected: 2, actual: 0)),
        ("add(unknown(), 9007199254740992)", .undefinedFunction("unknown")),
        ("add(9007199254740992, unknown())", .integerLiteralOutOfRange("9007199254740992")),
    ])
    func reportsFirstError(_ source: String, _ expected: Ginger.TypeCheckError) throws {
        #expect(throws: expected) { try check(source) }
    }

    @Test(arguments: ["identity(1)", "1 + 2 + identity(1)", "add(1, identity(2))"])
    func rejectsCallsDuringIRGeneration(_ source: String) throws {
        let checked = try check(source)
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("identity")) {
            try generateGingerIR(checked)
        }
    }

    @Test(arguments: [
        ("add(1, 2)", ["1, 2"]),
        ("add(add(1, 2), 3)", ["1, 2", "%sum0, 3"]),
        ("add(1, add(2, 3))", ["2, 3", "1, %sum0"]),
        ("add(1, 2) + 3", ["1, 2", "%sum0, 3"]),
        ("add(1 + 2, 3)", ["1, 2", "%sum0, 3"]),
        ("add(add(1, 2), add(3, 4))", ["1, 2", "3, 4", "%sum0, %sum1"]),
        ("add(9007199254740991, 1)", ["9007199254740991, 1"]),
    ])
    func emitsCheckedAdds(_ source: String, _ operands: [String]) throws {
        let ir = try LLVMIRGenerator.generate(generateGingerIR(check(source)))
        let lines = ir.split(separator: "\n")
        #expect(lines.filter { $0.contains("add i64") }.count == operands.count)
        for (i, pair) in operands.enumerated() {
            let block = """
                %sum\(i) = add i64 \(pair)
                %too_high\(i) = icmp sgt i64 %sum\(i), 9007199254740991
                %too_low\(i) = icmp slt i64 %sum\(i), -9007199254740991
                %invalid\(i) = or i1 %too_high\(i), %too_low\(i)
                br i1 %invalid\(i), label %overflow, label %next\(i)
            next\(i):
            """
            #expect(ir.contains(block))
            #expect(lines.filter { $0 == "next\(i):" }.count == 1)
        }
    }

    @Test(arguments: [
        ("other", 2, ["IntegerOverflow"]),
        ("add", 1, ["IntegerOverflow"]),
        ("add", 2, ["Never"]),
    ])
    func rejectsUnsupportedContracts(_ name: String, _ count: Int, _ failures: [String]) throws {
        var registry = Ginger.FunctionRegistry()
        try registry.register(Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: name, parameterTypes: Array(repeating: "Int", count: count),
            returnType: "Int", failures: failures
        )))
        let args = count == 1 ? "1" : "1, 2"
        let tokens = try Ginger.Lexer.tokenize("var x: Int = \(name)(\(args))")
        let checked = try Ginger.TypeChecker.check(Ginger.Parser.parseStatement(tokens), registry: registry)
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall(name)) {
            try generateGingerIR(checked)
        }
    }

    @Test(arguments: [0, 1, 3])
    func rejectsMalformedCallsBeforeEmittingArguments(_ count: Int) throws {
        let zero = try #require(registry.lookup("zero"))
        let unsupported = Ginger.CheckedExpression.functionCall(signature: zero, arguments: [])
        let call = Ginger.CheckedExpression.functionCall(
            signature: add, arguments: Array(repeating: unsupported, count: count)
        )
        #expect(throws: Ginger.IR.GenerationError.argumentCountMismatch(
            name: "add", expected: 2, actual: count
        )) {
            try generateGingerIR(.variableDeclaration(name: "x", value: call))
        }
    }

    @Test(arguments: [
        ("add(1, 2)", Int32(0)),
        ("add(add(1, 2), 3)", 0),
        ("add(9007199254740990, 1)", 0),
        ("add(9007199254740991, 1)", 1),
        ("add(1 + 2, add(3, 4))", 0),
        ("add(0, add(9007199254740991, 1))", 1),
    ])
    func executesBuiltinAdd(_ source: String, _ expected: Int32) throws {
        try expectLLVMExit(check(source), expected: expected)
    }

    @Test
    func detectsUnderflowAtRuntime() throws {
        // Negative literals cannot be parsed yet.
        let call = Ginger.CheckedExpression.functionCall(
            signature: add, arguments: try [integer(Ginger.Int.minValue), integer(-1)]
        )
        try expectLLVMExit(.variableDeclaration(name: "x", value: call), expected: 1)
    }
}

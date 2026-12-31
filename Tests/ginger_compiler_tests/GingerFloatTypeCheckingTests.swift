//
//  GingerFloatTypeCheckingTests.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

import Testing
@testable import ginger_compiler

struct GingerFloatTypeCheckingTests {

    private let produce = "builtin sig produce(Int) -> Float { failures { Never } }\n"
    private let consume = "builtin sig consume(Float) -> Int { failures { Never } }\n"
    private let identity = "builtin sig identity(Float) -> Float { failures { Never } }\n"
    private let add = "builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }\n"

    private func check(_ source: Swift.String) throws -> Ginger.CheckedProgram {
        let tokens = try Ginger.Lexer.tokenize(source)
        let program = try Ginger.Parser.parseProgram(tokens)
        return try Ginger.TypeChecker.check(program)
    }

    // MARK: - Float型の解決

    @Test
    func resolvesFloatReturnType() throws {
        let signature = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "produce",
            parameterTypes: ["Int"],
            returnType: "Float",
            failures: ["Never"]
        ))

        #expect(signature.name == "produce")
        #expect(signature.parameterTypes == [.int])
        #expect(signature.returnType == .float)
        #expect(signature.failures.isEmpty)
    }

    @Test
    func resolvesFloatParameterType() throws {
        let signature = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "consume",
            parameterTypes: ["Float"],
            returnType: "Int",
            failures: ["Never"]
        ))

        #expect(signature.parameterTypes == [.float])
        #expect(signature.returnType == .int)
    }

    @Test
    func resolvesFloatParametersAndReturnType() throws {
        let signature = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "calculate",
            parameterTypes: ["Float", "Float"],
            returnType: "Float",
            failures: ["Never"]
        ))

        #expect(signature.parameterTypes == [.float, .float])
        #expect(signature.returnType == .float)
    }

    @Test
    func preservesMixedParameterTypes() throws {
        let signature = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "mixed",
            parameterTypes: ["Int", "Float", "Int", "Float"],
            returnType: "Float",
            failures: ["Never"]
        ))

        #expect(signature.parameterTypes == [.int, .float, .int, .float])
        #expect(signature.returnType == .float)
    }

    @Test
    func preservesFailureContractWithFloatReturnType() throws {
        let signature = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "calculate",
            parameterTypes: ["Int", "Int"],
            returnType: "Float",
            failures: ["IntegerOverflow"]
        ))

        #expect(signature.parameterTypes == [.int, .int])
        #expect(signature.returnType == .float)
        #expect(signature.failures == [.integerOverflow])
    }

    // MARK: - Float型の変数宣言

    @Test
    func acceptsFloatVariableDeclaration() throws {
        let program = try check(produce + "var x: Float = produce(1)")

        #expect(program.statements.count == 1)

        let statement = try #require(program.statements.first)

        guard case let .variableDeclaration(name, value) = statement else {
            Issue.record("Expected variable declaration")
            return
        }

        #expect(name == "x")
        #expect(value.type == .float)
    }

    @Test
    func acceptsFloatReturnFromMultipleIntegerArguments() throws {
        let program = try check("""
        builtin sig calculate(Int, Int) -> Float {
            failures { Never }
        }
        var x: Float = calculate(3, 2)
        """)

        let statement = try #require(program.statements.first)

        guard case let .variableDeclaration(_, value) = statement else {
            Issue.record("Expected variable declaration")
            return
        }

        #expect(value.type == .float)
    }

    @Test
    func acceptsMixedVariableDeclarations() throws {
        let program = try check(produce + """
        var x: Int = 1
        var y: Float = produce(2)
        var z: Int = 3
        """)

        #expect(program.statements.count == 3)

        let types = program.statements.map { statement -> Ginger.`Type` in
            switch statement {
            case let .variableDeclaration(_, value):
                return value.type
            }
        }

        #expect(types == [.int, .float, .int])
    }

    // MARK: - 関数呼び出しのネスト

    @Test(arguments: [
        "produce(1)",
        "produce(-1)",
        "produce(0)",
        "produce(add(1, 2))",
        "produce(1 + 2)",
        "identity(produce(1))",
        "identity(identity(produce(1)))",
        "produce(consume(produce(1)))",
    ])
    func acceptsFloatExpressions(_ expression: Swift.String) throws {
        let program = try check(
            produce + consume + identity + add +
            "var x: Float = " + expression
        )

        let statement = try #require(program.statements.first)

        guard case let .variableDeclaration(_, value) = statement else {
            Issue.record("Expected variable declaration")
            return
        }

        #expect(value.type == .float)
    }

    @Test(arguments: [
        "consume(produce(1))",
        "consume(identity(produce(1)))",
        "add(consume(produce(1)), 2)",
        "consume(produce(1)) + 2",
    ])
    func acceptsIntegerExpressionsWithFloatArguments(
        _ expression: Swift.String
    ) throws {
        let program = try check(
            produce + consume + identity + add +
            "var x: Int = " + expression
        )

        let statement = try #require(program.statements.first)

        guard case let .variableDeclaration(_, value) = statement else {
            Issue.record("Expected variable declaration")
            return
        }

        #expect(value.type == .int)
    }

    // MARK: - 変数の型不一致

    @Test(arguments: [
        "1",
        "(-1)",
        "0",
        "1 + 2",
        "add(1, 2)",
    ])
    func rejectsIntegerInitializerForFloatVariable(
        _ expression: Swift.String
    ) {
        #expect(throws: Ginger.TypeCheckError.initializerTypeMismatch(
            name: "x",
            expected: .float,
            actual: .int
        )) {
            try check(add + "var x: Float = " + expression)
        }
    }

    @Test(arguments: [
        "produce(1)",
        "produce(-1)",
        "identity(produce(1))",
    ])
    func rejectsFloatInitializerForIntegerVariable(
        _ expression: Swift.String
    ) {
        #expect(throws: Ginger.TypeCheckError.initializerTypeMismatch(
            name: "x",
            expected: .int,
            actual: .float
        )) {
            try check(produce + identity + "var x: Int = " + expression)
        }
    }

    // MARK: - 関数引数の型不一致

    @Test
    func rejectsIntegerArgumentForFloatParameter() {
        #expect(throws: Ginger.TypeCheckError.argumentTypeMismatch(
            name: "consume",
            position: 1,
            expected: .float,
            actual: .int
        )) {
            try check(consume + "var x: Int = consume(1)")
        }
    }

    @Test
    func rejectsFloatArgumentForIntegerParameter() {
        #expect(throws: Ginger.TypeCheckError.argumentTypeMismatch(
            name: "produce",
            position: 1,
            expected: .int,
            actual: .float
        )) {
            try check(produce + "var x: Float = produce(produce(1))")
        }
    }

    @Test
    func reportsSecondArgumentTypeMismatch() {
        #expect(throws: Ginger.TypeCheckError.argumentTypeMismatch(
            name: "add",
            position: 2,
            expected: .int,
            actual: .float
        )) {
            try check(produce + add + "var x: Int = add(1, produce(2))")
        }
    }

    @Test
    func reportsFirstMismatchedArgument() {
        #expect(throws: Ginger.TypeCheckError.argumentTypeMismatch(
            name: "add",
            position: 1,
            expected: .int,
            actual: .float
        )) {
            try check(
                produce + add +
                "var x: Int = add(produce(1), produce(2))"
            )
        }
    }

    // MARK: - 中置演算子との型不一致

    @Test
    func rejectsFloatLeftOperandOfIntegerAddition() {
        #expect(throws: Ginger.TypeCheckError.argumentTypeMismatch(
            name: "add",
            position: 1,
            expected: .int,
            actual: .float
        )) {
            try check(produce + add + "var x: Int = produce(1) + 2")
        }
    }

    @Test
    func rejectsFloatRightOperandOfIntegerAddition() {
        #expect(throws: Ginger.TypeCheckError.argumentTypeMismatch(
            name: "add",
            position: 2,
            expected: .int,
            actual: .float
        )) {
            try check(produce + add + "var x: Int = 1 + produce(2)")
        }
    }

    // MARK: - 未対応の型名

    @Test(arguments: [
        "float",
        "FLOAT",
        "Float32",
        "Float64",
        "Double",
        "Unknown",
    ])
    func rejectsUnsupportedTypeNames(_ name: Swift.String) {
        #expect(throws: Ginger.TypeCheckError.unsupportedType(name)) {
            try check("var x: \(name) = 1")
        }
    }

    @Test
    func rejectsUnsupportedParameterType() {
        #expect(throws: Ginger.TypeCheckError.unsupportedType("Unknown")) {
            try check("""
            builtin sig calculate(Float, Unknown) -> Float {
                failures { Never }
            }
            """)
        }
    }

    @Test
    func rejectsUnsupportedReturnType() {
        #expect(throws: Ginger.TypeCheckError.unsupportedType("Unknown")) {
            try check("""
            builtin sig calculate(Float) -> Unknown {
                failures { Never }
            }
            """)
        }
    }

    // MARK: - 引数個数の検査

    @Test(arguments: [
        ("produce()", 0),
        ("produce(1, 2)", 2),
        ("produce(1, 2, 3)", 3),
    ])
    func rejectsInvalidArgumentCount(
        _ expression: Swift.String,
        _ actual: Swift.Int
    ) {
        #expect(throws: Ginger.TypeCheckError.argumentCountMismatch(
            name: "produce",
            expected: 1,
            actual: actual
        )) {
            try check(produce + "var x: Float = " + expression)
        }
    }

    // MARK: - エラーの優先順位

    @Test
    func checksDeclaredTypeBeforeInitializer() {
        #expect(throws: Ginger.TypeCheckError.unsupportedType("Unknown")) {
            try check("var x: Unknown = missing(1)")
        }
    }

    @Test
    func checksArgumentTypeBeforeInitializerType() {
        #expect(throws: Ginger.TypeCheckError.argumentTypeMismatch(
            name: "consume",
            position: 1,
            expected: .float,
            actual: .int
        )) {
            try check(consume + "var x: Float = consume(1)")
        }
    }

    @Test
    func checksIntegerRangeBeforeInitializerType() {
        #expect(throws: Ginger.TypeCheckError.integerLiteralOutOfRange(
            "9007199254740992"
        )) {
            try check("var x: Float = 9007199254740992")
        }
    }

    // MARK: - FunctionRegistry

    @Test
    func registersFloatSignature() throws {
        var registry = Ginger.FunctionRegistry()

        let signature = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "produce",
            parameterTypes: ["Int"],
            returnType: "Float",
            failures: ["Never"]
        ))

        try registry.register(signature)

        let registered = try #require(registry.lookup("produce"))

        #expect(registered == signature)
        #expect(registered.parameterTypes == [.int])
        #expect(registered.returnType == .float)
    }

    @Test
    func rejectsUndeclaredFloatReturningFunction() {
        #expect(throws: Ginger.TypeCheckError.undefinedFunction("produce")) {
            try check("var x: Float = produce(1)")
        }
    }

    // MARK: - 意味解析とIR生成の境界

    @Test
    func acceptsFloatContractBeforeIRImplementation() throws {
        let checked = try check(produce + "var x: Float = produce(1)")

        #expect(checked.statements.count == 1)

        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall(
            "produce"
        )) {
            try Ginger.IR.Generator.generate(checked)
        }
    }
}

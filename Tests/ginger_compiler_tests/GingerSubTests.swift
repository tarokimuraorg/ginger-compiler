//
//  GingerSubTests.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

import Testing
@testable import ginger_compiler

struct GingerSubTests {
    private let sub = "builtin sig sub(Int, Int) -> Int { failures { IntegerOverflow } }\n"
    private let add = "builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }\n"
    private let neg = "builtin sig neg(Int) -> Int { failures { Never } }\n"

    private func generate(_ source: String) throws -> Ginger.IR.Program {
        let tokens = try Ginger.Lexer.tokenize(source)
        let checked = try Ginger.TypeChecker.check(Ginger.Parser.parseProgram(tokens))
        return try Ginger.IR.Generator.generate(checked)
    }

    // MARK: - 正常系

    @Test(arguments: [
        ("sub(3, 2)", Int64(1)),
        ("sub(2, 3)", -1),
        ("sub(0, 0)", 0),
        ("sub(5, 5)", 0),
        ("sub(0, 5)", -5),
        ("sub(5, 0)", 5),
        ("sub(-3, 2)", -5),
        ("sub(3, -2)", 5),
        ("sub(-3, -2)", -1),
        ("sub(-2, -3)", 1),
        ("sub((-3), (-2))", -1),
    ])
    func subtractsIntegers(
        _ expression: String,
        _ expected: Int64
    ) throws {
        let program = try generate(sub + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)
        let value = try #require(Ginger.Int(expected))

        #expect(result.bindings["x"] == .success(.int(value)))
    }

    // MARK: - 境界値

    @Test(arguments: [
        ("sub(9007199254740991, 0)", Ginger.Int.maxValue),
        ("sub(-9007199254740991, 0)", Ginger.Int.minValue),
        ("sub(0, -9007199254740991)", Ginger.Int.maxValue),
        ("sub(0, 9007199254740991)", Ginger.Int.minValue),
        ("sub(9007199254740990, -1)", Ginger.Int.maxValue),
        ("sub(-9007199254740990, 1)", Ginger.Int.minValue),
        ("sub(9007199254740991, 9007199254740991)", 0),
        ("sub(-9007199254740991, -9007199254740991)", 0),
    ])
    func acceptsBoundaryValues(
        _ expression: String,
        _ expected: Int64
    ) throws {
        let program = try generate(sub + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)
        let value = try #require(Ginger.Int(expected))

        #expect(result.bindings["x"] == .success(.int(value)))
    }

    // MARK: - オーバーフロー

    @Test(arguments: [
        "sub(9007199254740991, -1)",
        "sub(-9007199254740991, 1)",
        "sub(9007199254740991, -9007199254740991)",
        "sub(-9007199254740991, 9007199254740991)",
    ])
    func detectsIntegerOverflow(_ expression: String) throws {
        let program = try generate(sub + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)

        #expect(result.bindings["x"] == .failure(.integerOverflow))
    }

    // MARK: - failureの伝播

    @Test(arguments: [
        "sub(sub(9007199254740991, -1), 1)",
        "sub(1, sub(-9007199254740991, 1))",
        "sub(add(9007199254740991, 1), 1)",
        "sub(1, add(9007199254740991, 1))",
        "add(sub(9007199254740991, -1), 1)",
        "neg(sub(-9007199254740991, 1))",
    ])
    func propagatesIntegerOverflow(_ expression: String) throws {
        let program = try generate(
            sub + add + neg + "var x: Int = " + expression
        )
        let result = try Ginger.IR.Interpreter().execute(program)

        #expect(result.bindings["x"] == .failure(.integerOverflow))
    }

    @Test
    func preservesIndependentWorkAfterOverflow() throws {
        let program = try generate(sub + """
        var x: Int = sub(9007199254740991, -1)
        var y: Int = sub(10, 3)
        """)

        let result = try Ginger.IR.Interpreter().execute(program)
        let seven = try #require(Ginger.Int(7))

        #expect(result.bindings["x"] == .failure(.integerOverflow))
        #expect(result.bindings["y"] == .success(.int(seven)))
    }

    // MARK: - 関数の組み合わせ

    @Test(arguments: [
        ("sub(sub(10, 3), 2)", Int64(5)),
        ("sub(10, sub(3, 2))", 9),
        ("sub(add(3, 4), 2)", 5),
        ("add(sub(3, 4), 2)", 1),
        ("sub(neg(3), 2)", -5),
        ("sub(3, neg(2))", 5),
        ("neg(sub(3, 2))", -1),
        ("sub(1 + 2, 3)", 0),
        ("sub(10, 2 + 3)", 5),
        ("sub(10, 3) + 2", 9),
    ])
    func composesWithOtherFunctions(
        _ expression: String,
        _ expected: Int64
    ) throws {
        let program = try generate(
            sub + add + neg + "var x: Int = " + expression
        )
        let result = try Ginger.IR.Interpreter().execute(program)
        let value = try #require(Ginger.Int(expected))

        #expect(result.bindings["x"] == .success(.int(value)))
    }

    // MARK: - Ginger IR

    @Test
    func emitsCheckedSubInt() throws {
        let program = try generate(sub + "var x: Int = sub(3, 2)")

        let r0 = Ginger.IR.Register(id: 0)
        let r1 = Ginger.IR.Register(id: 1)
        let r2 = Ginger.IR.Register(id: 2)

        let three = try #require(Ginger.Int(3))
        let two = try #require(Ginger.Int(2))

        #expect(program.instructions == [
            .constant(destination: r0, value: .int(three)),
            .constant(destination: r1, value: .int(two)),
            .checkedSubInt(destination: r2, lhs: r0, rhs: r1),
            .storeResult(name: "x", source: r2),
        ])
    }

    // MARK: - シグネチャ

    @Test
    func rejectsUndefinedSub() {
        #expect(throws: Ginger.TypeCheckError.undefinedFunction("sub")) {
            try generate("var x: Int = sub(3, 2)")
        }
    }

    @Test(arguments: [
        ("sub()", 0),
        ("sub(1)", 1),
        ("sub(1, 2, 3)", 3),
    ])
    func rejectsInvalidArgumentCount(
        _ expression: String,
        _ actual: Int
    ) {
        #expect(throws: Ginger.TypeCheckError.argumentCountMismatch(
            name: "sub", expected: 2, actual: actual
        )) {
            try generate(sub + "var x: Int = " + expression)
        }
    }

    @Test
    func rejectsUnsupportedSubSignatures() {
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("sub")) {
            try generate("""
            builtin sig sub(Int, Int) -> Int { failures { Never } }
            var x: Int = sub(3, 2)
            """)
        }

        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("sub")) {
            try generate("""
            builtin sig sub(Int) -> Int { failures { IntegerOverflow } }
            var x: Int = sub(3)
            """)
        }
    }

    @Test(arguments: [0, 1, 3])
    func rejectsMalformedCheckedSubCalls(_ count: Int) throws {
        let signature = Ginger.CheckedBuiltinSignature(
            name: "sub",
            parameterTypes: [.int, .int],
            returnType: .int,
            failures: [.integerOverflow]
        )

        let one = try #require(Ginger.Int(1))
        let arguments = Array(
            repeating: Ginger.CheckedExpression.literal(.int(one)),
            count: count
        )

        let call = Ginger.CheckedExpression.functionCall(
            signature: signature,
            arguments: arguments
        )

        let checked = Ginger.CheckedProgram(statements: [
            .variableDeclaration(name: "x", value: call)
        ])

        #expect(throws: Ginger.IR.GenerationError.argumentCountMismatch(
            name: "sub", expected: 2, actual: count
        )) {
            try Ginger.IR.Generator.generate(checked)
        }
    }

    // MARK: - LLVM IR

    @Test
    func emitsLLVMSubtraction() throws {
        let program = try generate(sub + "var x: Int = sub(3, 2)")
        let ir = try LLVMIRGenerator.generate(program)

        #expect(ir.contains("%diff0 = sub i64 3, 2"))
        #expect(!ir.contains("add i64"))
        #expect(ir.contains("icmp sgt i64 %diff0, \(Ginger.Int.maxValue)"))
        #expect(ir.contains("icmp slt i64 %diff0, \(Ginger.Int.minValue)"))
        #expect(ir.contains("br i1 %invalid0, label %overflow, label %next0"))
    }

    @Test
    func sharesLLVMIndexWithAddition() throws {
        let program = try generate(
            sub + add + "var x: Int = sub(add(3, 4), 2)"
        )
        let ir = try LLVMIRGenerator.generate(program)

        #expect(ir.contains("%sum0 = add i64 3, 4"))
        #expect(ir.contains("%diff1 = sub i64 %sum0, 2"))
        #expect(ir.contains("next0:"))
        #expect(ir.contains("next1:"))
    }

    // MARK: - ネイティブ実行

    @Test(arguments: [
        ("sub(3, 2)", Int32(0)),
        ("sub(2, 3)", 0),
        ("sub(-3, -2)", 0),
        ("sub(9007199254740991, 0)", 0),
        ("sub(-9007199254740991, 0)", 0),
        ("sub(9007199254740991, -1)", 1),
        ("sub(-9007199254740991, 1)", 1),
        ("sub(9007199254740991, -9007199254740991)", 1),
        ("sub(-9007199254740991, 9007199254740991)", 1),
        ("sub(add(3, 4), 2)", 0),
        ("neg(sub(3, 2))", 0),
        ("sub(add(9007199254740991, 1), 1)", 1),
        ("add(sub(9007199254740991, -1), 1)", 1),
    ])
    func compilesAndExecutesSubtraction(
        _ expression: String,
        _ expected: Int32
    ) throws {
        let program = try generate(
            sub + add + neg + "var x: Int = " + expression
        )

        try expectLLVMExit(expected: expected) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }
}

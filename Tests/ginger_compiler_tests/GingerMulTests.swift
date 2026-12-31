//
//  GingerMulTests.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

import Testing
@testable import ginger_compiler

struct GingerMulTests {
    private let mul = "builtin sig mul(Int, Int) -> Int { failures { IntegerOverflow } }\n"
    private let add = "builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }\n"
    private let sub = "builtin sig sub(Int, Int) -> Int { failures { IntegerOverflow } }\n"
    private let neg = "builtin sig neg(Int) -> Int { failures { Never } }\n"

    private func generate(_ source: String) throws -> Ginger.IR.Program {
        let tokens = try Ginger.Lexer.tokenize(source)
        let checked = try Ginger.TypeChecker.check(Ginger.Parser.parseProgram(tokens))
        return try Ginger.IR.Generator.generate(checked)
    }

    // MARK: - 正常系

    @Test(arguments: [
        ("mul(3, 4)", Int64(12)),
        ("mul(4, 3)", 12),
        ("mul(0, 0)", 0),
        ("mul(0, 5)", 0),
        ("mul(5, 0)", 0),
        ("mul(1, 5)", 5),
        ("mul(5, 1)", 5),
        ("mul(-3, 4)", -12),
        ("mul(3, -4)", -12),
        ("mul(-3, -4)", 12),
        ("mul((-3), (-4))", 12),
        ("mul(-1, -1)", 1),
        ("mul(12345, 6789)", 83810205),
    ])
    func multipliesIntegers(
        _ expression: String,
        _ expected: Int64
    ) throws {
        let program = try generate(mul + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)
        let value = try #require(Ginger.Int(expected))

        #expect(result.bindings["x"] == .success(.int(value)))
    }

    // MARK: - 境界値

    @Test(arguments: [
        ("mul(9007199254740991, 1)", Ginger.Int.maxValue),
        ("mul(1, 9007199254740991)", Ginger.Int.maxValue),
        ("mul(-9007199254740991, 1)", Ginger.Int.minValue),
        ("mul(1, -9007199254740991)", Ginger.Int.minValue),
        ("mul(9007199254740991, -1)", Ginger.Int.minValue),
        ("mul(-9007199254740991, -1)", Ginger.Int.maxValue),
        ("mul(9007199254740991, 0)", 0),
        ("mul(-9007199254740991, 0)", 0),
        ("mul(4503599627370495, 2)", 9007199254740990),
        ("mul(-4503599627370495, 2)", -9007199254740990),
    ])
    func acceptsBoundaryValues(
        _ expression: String,
        _ expected: Int64
    ) throws {
        let program = try generate(mul + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)
        let value = try #require(Ginger.Int(expected))

        #expect(result.bindings["x"] == .success(.int(value)))
    }

    // MARK: - Ginger.Intの値域超過

    @Test(arguments: [
        "mul(4503599627370496, 2)",
        "mul(-4503599627370496, 2)",
        "mul(9007199254740991, 2)",
        "mul(-9007199254740991, 2)",
        "mul(9007199254740991, -2)",
        "mul(-9007199254740991, -2)",
        "mul(9007199254740991, 1024)",
    ])
    func detectsGingerIntegerOverflow(_ expression: String) throws {
        let program = try generate(mul + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)

        #expect(result.bindings["x"] == .failure(.integerOverflow))
    }

    // MARK: - Swift.Int64の値域超過

    @Test(arguments: [
        "mul(9007199254740991, 9007199254740991)",
        "mul(-9007199254740991, 9007199254740991)",
        "mul(9007199254740991, -9007199254740991)",
        "mul(-9007199254740991, -9007199254740991)",
        "mul(9007199254740991, 1025)",
        "mul(3037000500, 3037000500)",
    ])
    func detectsInt64Overflow(_ expression: String) throws {
        let program = try generate(mul + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)

        #expect(result.bindings["x"] == .failure(.integerOverflow))
    }

    // MARK: - 下位64ビットが正常値に見えるオーバーフロー

    @Test(arguments: [
        "mul(4294967296, 4294967296)",
        "mul(-4294967296, 4294967296)",
        "mul(4294967296, -4294967296)",
        "mul(-4294967296, -4294967296)",
        "mul(4294967297, 4294967295)",
        "mul(4294967297, 4294967296)",
    ])
    func rejectsWrappedProductsWithinGingerRange(
        _ expression: String
    ) throws {
        let program = try generate(mul + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)

        #expect(result.bindings["x"] == .failure(.integerOverflow))

        try expectLLVMExit(expected: 1) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }

    // MARK: - failureの伝播

    @Test(arguments: [
        "mul(mul(9007199254740991, 2), 1)",
        "mul(1, mul(9007199254740991, 2))",
        "mul(mul(9007199254740991, 2), 0)",
        "mul(0, mul(9007199254740991, 2))",
        "mul(add(9007199254740991, 1), 0)",
        "mul(0, add(9007199254740991, 1))",
        "mul(sub(-9007199254740991, 1), 1)",
        "mul(1, sub(-9007199254740991, 1))",
        "add(mul(9007199254740991, 2), 1)",
        "sub(mul(9007199254740991, 2), 1)",
        "neg(mul(9007199254740991, 2))",
    ])
    func propagatesIntegerOverflow(_ expression: String) throws {
        let program = try generate(
            mul + add + sub + neg + "var x: Int = " + expression
        )
        let result = try Ginger.IR.Interpreter().execute(program)

        #expect(result.bindings["x"] == .failure(.integerOverflow))
    }

    @Test
    func preservesIndependentWorkAfterOverflow() throws {
        let program = try generate(mul + """
        var x: Int = mul(9007199254740991, 2)
        var y: Int = mul(3, 4)
        """)

        let result = try Ginger.IR.Interpreter().execute(program)
        let twelve = try #require(Ginger.Int(12))

        #expect(result.bindings["x"] == .failure(.integerOverflow))
        #expect(result.bindings["y"] == .success(.int(twelve)))
    }

    // MARK: - 関数の組み合わせ

    @Test(arguments: [
        ("mul(mul(2, 3), 4)", Int64(24)),
        ("mul(2, mul(3, 4))", 24),
        ("mul(add(3, 4), 2)", 14),
        ("add(mul(3, 4), 2)", 14),
        ("mul(sub(3, 4), 2)", -2),
        ("sub(mul(3, 4), 2)", 10),
        ("mul(neg(3), 4)", -12),
        ("mul(3, neg(4))", -12),
        ("neg(mul(3, 4))", -12),
        ("mul(1 + 2, 3)", 9),
        ("mul(2, 3 + 4)", 14),
        ("mul(2, 3) + 4", 10),
        ("mul(add(1, 2), sub(5, 3))", 6),
        ("mul(neg(2), neg(3))", 6),
    ])
    func composesWithOtherFunctions(
        _ expression: String,
        _ expected: Int64
    ) throws {
        let program = try generate(
            mul + add + sub + neg + "var x: Int = " + expression
        )
        let result = try Ginger.IR.Interpreter().execute(program)
        let value = try #require(Ginger.Int(expected))

        #expect(result.bindings["x"] == .success(.int(value)))
    }

    // MARK: - Ginger IR

    @Test
    func emitsCheckedMulInt() throws {
        let program = try generate(mul + "var x: Int = mul(3, 4)")

        let r0 = Ginger.IR.Register(id: 0)
        let r1 = Ginger.IR.Register(id: 1)
        let r2 = Ginger.IR.Register(id: 2)

        let three = try #require(Ginger.Int(3))
        let four = try #require(Ginger.Int(4))

        #expect(program.instructions == [
            .constant(destination: r0, value: .int(three)),
            .constant(destination: r1, value: .int(four)),
            .checkedMulInt(destination: r2, lhs: r0, rhs: r1),
            .storeResult(name: "x", source: r2),
        ])
    }

    // MARK: - シグネチャ

    @Test
    func rejectsUndefinedMul() {
        #expect(throws: Ginger.TypeCheckError.undefinedFunction("mul")) {
            try generate("var x: Int = mul(3, 4)")
        }
    }

    @Test(arguments: [
        ("mul()", 0),
        ("mul(1)", 1),
        ("mul(1, 2, 3)", 3),
    ])
    func rejectsInvalidArgumentCount(
        _ expression: String,
        _ actual: Int
    ) {
        #expect(throws: Ginger.TypeCheckError.argumentCountMismatch(
            name: "mul", expected: 2, actual: actual
        )) {
            try generate(mul + "var x: Int = " + expression)
        }
    }

    @Test
    func rejectsUnsupportedMulSignatures() {
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("mul")) {
            try generate("""
            builtin sig mul(Int, Int) -> Int { failures { Never } }
            var x: Int = mul(3, 4)
            """)
        }

        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("mul")) {
            try generate("""
            builtin sig mul(Int) -> Int { failures { IntegerOverflow } }
            var x: Int = mul(3)
            """)
        }
    }

    @Test(arguments: [0, 1, 3])
    func rejectsMalformedCheckedMulCalls(_ count: Int) throws {
        let signature = Ginger.CheckedBuiltinSignature(
            name: "mul",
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
            name: "mul", expected: 2, actual: count
        )) {
            try Ginger.IR.Generator.generate(checked)
        }
    }

    // MARK: - LLVM IR

    @Test
    func emitsLLVMMultiplication() throws {
        let program = try generate(mul + "var x: Int = mul(3, 4)")
        let ir = try LLVMIRGenerator.generate(program)

        #expect(ir.contains(
            "declare { i64, i1 } @llvm.smul.with.overflow.i64(i64, i64)"
        ))
        #expect(ir.contains(
            "%mul0 = call { i64, i1 } @llvm.smul.with.overflow.i64(i64 3, i64 4)"
        ))
        #expect(ir.contains(
            "%product0 = extractvalue { i64, i1 } %mul0, 0"
        ))
        #expect(ir.contains(
            "%overflowed0 = extractvalue { i64, i1 } %mul0, 1"
        ))
        #expect(ir.contains(
            "icmp sgt i64 %product0, \(Ginger.Int.maxValue)"
        ))
        #expect(ir.contains(
            "icmp slt i64 %product0, \(Ginger.Int.minValue)"
        ))
        #expect(ir.contains(
            "%out_of_range0 = or i1 %too_high0, %too_low0"
        ))
        #expect(ir.contains(
            "%invalid0 = or i1 %overflowed0, %out_of_range0"
        ))
        #expect(ir.contains(
            "br i1 %invalid0, label %overflow, label %next0"
        ))
    }

    @Test
    func sharesLLVMIndexWithAdditionAndSubtraction() throws {
        let program = try generate(
            mul + add + sub + "var x: Int = mul(add(1, 2), sub(5, 3))"
        )
        let ir = try LLVMIRGenerator.generate(program)

        #expect(ir.contains("%sum0 = add i64 1, 2"))
        #expect(ir.contains("%diff1 = sub i64 5, 3"))
        #expect(ir.contains(
            "%mul2 = call { i64, i1 } @llvm.smul.with.overflow.i64(i64 %sum0, i64 %diff1)"
        ))
        #expect(ir.contains("next0:"))
        #expect(ir.contains("next1:"))
        #expect(ir.contains("next2:"))
    }

    @Test
    func declaresMultiplicationIntrinsicOnlyOnce() throws {
        let program = try generate(
            mul + "var x: Int = mul(mul(2, 3), mul(4, 5))"
        )
        let ir = try LLVMIRGenerator.generate(program)

        let declarations = ir.split(separator: "\n").filter {
            $0.contains("declare") &&
            $0.contains("@llvm.smul.with.overflow.i64")
        }

        #expect(declarations.count == 1)

        let calls = ir.split(separator: "\n").filter {
            $0.contains("call") &&
            $0.contains("@llvm.smul.with.overflow.i64")
        }

        #expect(calls.count == 3)
    }

    // MARK: - ネイティブ実行

    @Test(arguments: [
        ("mul(3, 4)", Int32(0)),
        ("mul(-3, 4)", 0),
        ("mul(-3, -4)", 0),
        ("mul(0, 9007199254740991)", 0),
        ("mul(9007199254740991, 1)", 0),
        ("mul(-9007199254740991, -1)", 0),
        ("mul(4503599627370496, 2)", 1),
        ("mul(-4503599627370496, 2)", 1),
        ("mul(9007199254740991, 2)", 1),
        ("mul(-9007199254740991, 2)", 1),
        ("mul(9007199254740991, 9007199254740991)", 1),
        ("mul(-9007199254740991, 9007199254740991)", 1),
        ("mul(add(3, 4), 2)", 0),
        ("mul(sub(3, 4), 2)", 0),
        ("neg(mul(3, 4))", 0),
        ("mul(add(9007199254740991, 1), 0)", 1),
        ("mul(0, sub(-9007199254740991, 1))", 1),
        ("add(mul(9007199254740991, 2), 1)", 1),
        ("mul(mul(2, 3), mul(4, 5))", 0),
        ("mul(add(1, 2), sub(5, 3))", 0),
    ])
    func compilesAndExecutesMultiplication(
        _ expression: String,
        _ expected: Int32
    ) throws {
        let program = try generate(
            mul + add + sub + neg + "var x: Int = " + expression
        )

        try expectLLVMExit(expected: expected) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }
}

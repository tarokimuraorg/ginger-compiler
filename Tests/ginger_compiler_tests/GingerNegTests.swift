import Testing
@testable import ginger_compiler

struct GingerNegTests {
    private let neg = "builtin sig neg(Int) -> Int { failures { Never } }\n"
    private let add = "builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }\n"

    private func generate(_ source: String) throws -> Ginger.IR.Program {
        let tokens = try Ginger.Lexer.tokenize(source)
        let checked = try Ginger.TypeChecker.check(Ginger.Parser.parseProgram(tokens))
        return try Ginger.IR.Generator.generate(checked)
    }

    @Test(arguments: [
        ("neg(0)", Int64(0)), ("neg(1)", -1), ("neg(-1)", 1),
        ("neg(9007199254740991)", Ginger.Int.minValue),
        ("neg((-9007199254740991))", Ginger.Int.maxValue),
        ("neg(neg(42))", 42),
    ])
    func negatesWithoutOverflow(_ expression: String, _ expected: Int64) throws {
        let program = try generate(neg + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)
        let value = try #require(Ginger.Int(expected))
        #expect(result.bindings["x"] == .success(.int(value)))
        let ir = try LLVMIRGenerator.generate(program)
        #expect(ir.contains("sub i64 0, "))
        #expect(!ir.contains("icmp"))
        #expect(!ir.contains("br i1"))
    }

    @Test(arguments: [
        ("neg(neg(-1)) + 9007199254740991", Int32(0)),
        ("neg(-1) + 9007199254740991", 1),
        ("neg(add(9007199254740991, 1))", 1),
    ])
    func composesWithCheckedAddition(_ expression: String, _ status: Int32) throws {
        let program = try generate(neg + add + "var x: Int = " + expression)
        let result = try Ginger.IR.Interpreter().execute(program)
        if status == 0 {
            let value = try #require(Ginger.Int(Ginger.Int.maxValue - 1))
            #expect(result.bindings["x"] == .success(.int(value)))
        } else {
            #expect(result.bindings["x"] == .failure(.integerOverflow))
        }
        try expectLLVMExit(expected: status) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }

    @Test
    func requiresDeclaredUnaryNeverSignature() throws {
        let source = "var x: Int = neg(1)"
        #expect(throws: Ginger.TypeCheckError.undefinedFunction("neg")) {
            try generate(source)
        }
        #expect(throws: Ginger.TypeCheckError.argumentCountMismatch(name: "neg", expected: 1, actual: 2)) {
            try generate(neg + "var x: Int = neg(1, 2)")
        }
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("neg")) {
            try generate("builtin sig neg(Int) -> Int { failures { IntegerOverflow } }\n" + source)
        }
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("neg")) {
            try generate("builtin sig neg(Int, Int) -> Int { failures { Never } }\nvar x: Int = neg(1, 2)")
        }
    }
}

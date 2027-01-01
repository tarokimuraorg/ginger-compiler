import Testing
@testable import ginger_compiler

struct GingerFloatIntegrationTests {
    private func generate(_ source: String) throws -> Ginger.IR.Program {
        let tokens = try Ginger.Lexer.tokenize(source)
        let ast = try Ginger.Parser.parseProgram(tokens)
        let checked = try Ginger.TypeChecker.check(ast)
        return try Ginger.IR.Generator.generate(checked)
    }

    @Test func preservesFloatBitsAcrossDeclarations() throws {
        let program = try generate("""
        var x: Float = 1.5
        var y: Float = (-2.5)
        var z: Float = 1.2e-3
        var zero: Float = (-0.0)
        var tiny: Float = 5e-324
        var huge: Float = 1.7976931348623157e308
        var negativeTiny: Float = (-3e-324)
        var tie: Float = 9007199254740995.0
        """)
        let expected: [(String, Double)] = [
            ("x", 1.5), ("y", -2.5), ("z", 0.0012), ("zero", -0.0),
            ("tiny", .leastNonzeroMagnitude), ("huge", .greatestFiniteMagnitude),
            ("negativeTiny", -Double.leastNonzeroMagnitude), ("tie", 9007199254740996.0)
        ]
        let result = try Ginger.IR.Interpreter().execute(program)
        #expect(result.bindings.count == expected.count)
        for (name, raw) in expected {
            let binding = try #require(result.bindings[name])
            guard case let .success(.float(value)) = binding else {
                Issue.record("Expected a Float for \(name)")
                continue
            }
            #expect(value.rawValue.bitPattern == raw.bitPattern)
        }
        try expectLLVMExit(expected: 0) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }

    @Test(arguments: [("1 + 2", Int32(0)), ("9007199254740991 + 1", Int32(1))])
    func mixedProgramPreservesIntegerExitStatus(_ expression: String, _ status: Int32) throws {
        let program = try generate("""
        builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }
        var before: Float = 1.25
        var total: Int = \(expression)
        var after: Float = (-2.5)
        """)
        try expectLLVMExit(expected: status) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }

    @Test func rejectsUnderflowBeforeIRGeneration() {
        #expect(throws: Ginger.TypeCheckError.floatLiteralUnderflow("1e-400")) {
            try generate("var x: Float = 0.0\nvar y: Float = 1e-400")
        }
    }

    @Test func rejectsUnderflowInFunctionArgument() {
        let source = """
        builtin sig identity(Float) -> Float { failures { Never } }
        var x: Float = identity(-2e-324)
        """
        #expect(throws: Ginger.TypeCheckError.floatLiteralUnderflow("-2e-324")) {
            try generate(source)
        }
    }

    @Test func rejectsOverflowBeforeIRGeneration() {
        #expect(throws: Ginger.TypeCheckError.floatLiteralOutOfRange("-1e309")) {
            try generate("var x: Float = 1.0\nvar y: Float = (-1e309)")
        }
    }
}

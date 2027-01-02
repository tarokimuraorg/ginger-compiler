import Foundation
import Testing
@testable import ginger_compiler

struct GingerDivTests {
    private func generate(
        _ expression: String,
        failures: String = "DivisionByZero, Indeterminate",
        extra: String = ""
    ) throws -> Ginger.IR.Program {
        let source = """
        builtin sig div(Int, Int) -> Float { failures { \(failures) } }
        builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }
        builtin sig mul(Int, Int) -> Int { failures { IntegerOverflow } }
        var x: Float = \(expression)
        \(extra)
        """
        let tokens = try Ginger.Lexer.tokenize(source)
        let checked = try Ginger.TypeChecker.check(Ginger.Parser.parseProgram(tokens))
        return try Ginger.IR.Generator.generate(checked)
    }

    @Test(arguments: ["DivisionByZero, Indeterminate", "Indeterminate, DivisionByZero"])
    func emitsDivision(_ failures: String) throws {
        let program = try generate("div(3, 2)", failures: failures)
        let a = Ginger.IR.Register(id: 0)
        let b = Ginger.IR.Register(id: 1)
        let c = Ginger.IR.Register(id: 2)
        let three = try #require(Ginger.Int(3))
        let two = try #require(Ginger.Int(2))
        #expect(program.instructions == [
            .constant(destination: a, value: .int(three)),
            .constant(destination: b, value: .int(two)),
            .checkedDivInt(destination: c, lhs: a, rhs: b),
            .storeResult(name: "x", source: c)
        ])
    }

    @Test(arguments: [
        "Never", "DivisionByZero", "Indeterminate",
        "DivisionByZero, IntegerOverflow",
        "Indeterminate, DivisionByZero, IntegerOverflow"
    ])
    func rejectsWrongContract(_ failures: String) {
        #expect(throws: Ginger.IR.GenerationError.unsupportedFunctionCall("div")) {
            try generate("div(3, 2)", failures: failures)
        }
    }

    @Test(arguments: [("div()", 0), ("div(1)", 1), ("div(1, 2, 3)", 3)])
    func rejectsWrongArity(_ expression: String, _ count: Int) {
        #expect(throws: Ginger.TypeCheckError.argumentCountMismatch(
            name: "div", expected: 2, actual: count
        )) {
            try generate(expression)
        }
    }

    // Compare bits because Double equality does not distinguish the two zeros.
    @Test(arguments: [
        ("div(3, 2)", 1.5),
        ("div(2, 3)", 0.6666666666666666),
        ("div(-3, 2)", -1.5),
        ("div(3, -2)", -1.5),
        ("div(-3, -2)", 1.5),
        ("div(0, 2)", 0.0),
        ("div(0, -2)", -0.0),
        ("div(9007199254740991, 1)", 9007199254740991.0),
        ("div(-9007199254740991, -1)", 9007199254740991.0),
        ("div(1, 9007199254740991)", 1.0 / 9007199254740991.0),
        ("div(add(3, 4), mul(2, 2))", 1.75)
    ])
    func computesQuotient(_ expression: String, _ expected: Double) throws {
        let program = try generate(expression)
        let result = try Ginger.IR.Interpreter().execute(program)
        let binding = try #require(result.bindings["x"])
        guard case let .success(.float(value)) = binding else {
            Issue.record("Expected a Float, got \(binding)")
            return
        }
        #expect(value.rawValue.bitPattern == expected.bitPattern)

        // Native storeResult currently emits no binding. Observe the final fdiv
        // using a test-only return path, leaving failure exits untouched.
        let ir = try LLVMIRGenerator.generate(program)
        let divisions = ir.split(separator: "\n").filter { $0.contains(" = fdiv double ") }
        try #require(divisions.count == 1)
        let operand = try #require(divisions[0].split(separator: " ").first)
        let exit = "ret i32 0"
        try #require(ir.components(separatedBy: exit).count == 2)
        let probe = """
        %test_bits = bitcast double \(operand) to i64
            %test_ok = icmp eq i64 %test_bits, \(Int64(bitPattern: expected.bitPattern))
            %test_status = select i1 %test_ok, i32 0, i32 4
            ret i32 %test_status
        """
        let instrumented = ir.replacingOccurrences(of: exit, with: probe)
        try expectLLVMExit(expected: 0) { url in
            try instrumented.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    @Test(arguments: [
        ("div(3, 0)", Ginger.Failure.divisionByZero, Int32(2)),
        ("div(-3, 0)", .divisionByZero, 2),
        ("div(0, 0)", .indeterminate, 3),
        ("div(0, add(1, -1))", .indeterminate, 3),
        ("div(add(9007199254740991, 1), 0)", .integerOverflow, 1),
        ("div(0, mul(9007199254740991, 2))", .integerOverflow, 1)
    ])
    func reportsFailure(_ expression: String, _ failure: Ginger.Failure, _ status: Int32) throws {
        let program = try generate(expression, extra: "var y: Float = div(5, 2)")
        let result = try Ginger.IR.Interpreter().execute(program)
        #expect(result.bindings["x"] == .failure(failure))
        let value = try #require(Ginger.Float(2.5))
        #expect(result.bindings["y"] == .success(.float(value)))
        try expectLLVMExit(expected: status) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }

    @Test
    func reachesSecondDivision() throws {
        let program = try generate("div(3, 2)", extra: "var y: Float = div(0, 0)")
        try expectLLVMExit(expected: 3) { url in
            try LLVMIRGenerator.write(program, to: url)
        }
    }

    @Test
    func quotientCannotFeedAnIntegerInstruction() throws {
        let program = try generate("div(4, 2)")
        let quotient = Ginger.IR.Register(id: 2)
        let invalid = Ginger.IR.Program(instructions: program.instructions + [
            .negInt(destination: .init(id: 3), source: quotient)
        ])
        #expect(throws: Ginger.IR.InterpreterError.typeMismatch(
            register: quotient, expected: .int, actual: .float
        )) {
            try Ginger.IR.Interpreter().execute(invalid)
        }
        #expect(throws: LLVMIRGenerationError.typeMismatch(
            register: quotient, expected: .int, actual: .float
        )) {
            try LLVMIRGenerator.generate(invalid)
        }
    }
}

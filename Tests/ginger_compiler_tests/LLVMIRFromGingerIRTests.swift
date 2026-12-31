import Foundation
import Testing
@testable import ginger_compiler

struct LLVMIRFromGingerIRTests {
    private let signature = "builtin sig add(Int, Int) -> Int { failures { IntegerOverflow } }\n"
    private let a = Ginger.IR.Register(id: 90)
    private let b = Ginger.IR.Register(id: 2)
    private let c = Ginger.IR.Register(id: 17)

    private func check(_ source: String) throws -> Ginger.CheckedProgram {
        let tokens = try Ginger.Lexer.tokenize(source)
        return try Ginger.TypeChecker.check(Ginger.Parser.parseProgram(tokens))
    }

    @Test(arguments: [
        ("", Int32(0), [String]()),
        ("var x: Int = 1", 0, []),
        ("var x: Int = 1 + 2", 0, ["1, 2"]),
        ("var x: Int = add(1, 2)", 0, ["1, 2"]),
        ("var x: Int = 1 + 2 + 3", 0, ["1, 2", "%sum0, 3"]),
        ("var x: Int = add(1, 2 + 3)", 0, ["2, 3", "1, %sum0"]),
        ("var x: Int = add(add(1, 2), 3)", 0, ["1, 2", "%sum0, 3"]),
        ("var x: Int = 1 + 2\nvar y: Int = add(3, 4 + 5)", 0, ["1, 2", "4, 5", "3, %sum1"]),
        ("var x: Int = 9007199254740991 + 0", 0, ["9007199254740991, 0"]),
        ("var x: Int = 9007199254740991 + 1", 1, ["9007199254740991, 1"]),
        ("var x: Int = add(9007199254740991, 1)\nvar y: Int = 3 + 4", 1, ["9007199254740991, 1", "3, 4"]),
    ])
    func compilesThroughGingerIR(_ body: String, _ expected: Int32, _ operands: [String]) throws {
        let checked = try check(signature + body)
        let program = try Ginger.IR.Generator.generate(checked)
        let lowered = try LLVMIRGenerator.generate(program)
        let sums = lowered.split(separator: "\n").filter { $0.contains("add i64") }.map(String.init)
        let expectedSums = operands.enumerated().map { "    %sum\($0.offset) = add i64 \($0.element)" }
        #expect(sums == expectedSums)
        try expectLLVMExit(expected: expected) { url in
            try LLVMIRGenerator.write(program, to: url)
            let contents = try String(contentsOf: url, encoding: .utf8)
            #expect(contents == lowered)
        }
    }

    @Test
    func infixAndCallProduceIdenticalLLVM() throws {
        let infixProgram = try Ginger.IR.Generator.generate(check(signature + "var x: Int = 1 + 2"))
        let callProgram = try Ginger.IR.Generator.generate(check(signature + "var x: Int = add(1, 2)"))
        let infixIR = try LLVMIRGenerator.generate(infixProgram)
        let callIR = try LLVMIRGenerator.generate(callProgram)
        #expect(infixIR == callIR)
        #expect(infixIR.contains("%sum0 = add i64 1, 2"))
    }

    @Test
    func emptyProgramExitsNormally() throws {
        let empty = Ginger.IR.Program(instructions: [])
        try expectLLVMExit(expected: 0) { try LLVMIRGenerator.write(empty, to: $0) }
    }

    @Test
    func preservesDependenciesAndChecksEverySum() throws {
        let checked = try check(signature + "var x: Int = 1 + 2\nvar y: Int = add(3, 4 + 5)")
        let program = try Ginger.IR.Generator.generate(checked)
        let ir = try LLVMIRGenerator.generate(program)
        let lines = ir.split(separator: "\n")
        #expect(lines.filter { $0.contains("add i64") } == [
            "    %sum0 = add i64 1, 2",
            "    %sum1 = add i64 4, 5",
            "    %sum2 = add i64 3, %sum1",
        ])
        for i in 0..<3 {
            let checks = """
                %too_high\(i) = icmp sgt i64 %sum\(i), \(Ginger.Int.maxValue)
                %too_low\(i) = icmp slt i64 %sum\(i), \(Ginger.Int.minValue)
                %invalid\(i) = or i1 %too_high\(i), %too_low\(i)
                br i1 %invalid\(i), label %overflow, label %next\(i)
            next\(i):
            """
            #expect(ir.contains(checks))
            #expect(lines.filter { $0 == "next\(i):" }.count == 1)
        }
        #expect(lines.filter { $0 == "overflow:" }.count == 1)
        let result = try Ginger.IR.Interpreter().execute(program)
        let three = try #require(Ginger.Int(3))
        let twelve = try #require(Ginger.Int(12))
        #expect(result.bindings == ["x": .success(.int(three)), "y": .success(.int(twelve))])
    }

    @Test
    func isolatesSparseRegistersAndReusesValues() throws {
        let one = try #require(Ginger.Int(1))
        let program = Ginger.IR.Program(instructions: [
            .constant(destination: a, value: .int(one)),
            .checkedAddInt(destination: b, lhs: a, rhs: a),
            .storeResult(name: "x", source: b),
            .checkedAddInt(destination: c, lhs: b, rhs: b),
            .storeResult(name: "x", source: c),
        ])
        let first = try LLVMIRGenerator.generate(program)
        #expect(first.contains("%sum1 = add i64 %sum0, %sum0"))
        let other = Ginger.IR.Program(instructions: [.storeResult(name: "x", source: b)])
        #expect(throws: LLVMIRGenerationError.undefinedRegister(b)) {
            try LLVMIRGenerator.generate(other)
        }
        let repeated = try LLVMIRGenerator.generate(program)
        #expect(first == repeated)
    }

    @Test
    func rejectsUndefinedOperandsAndDuplicateDestinations() throws {
        let one = try #require(Ginger.Int(1))
        let define = Ginger.IR.Instruction.constant(destination: a, value: .int(one))
        let invalid: [Ginger.IR.Instruction] = [
            .checkedAddInt(destination: c, lhs: b, rhs: a),
            .checkedAddInt(destination: c, lhs: a, rhs: b),
            .storeResult(name: "x", source: b),
        ]
        for instruction in invalid {
            #expect(throws: LLVMIRGenerationError.undefinedRegister(b)) {
                try LLVMIRGenerator.generate(Ginger.IR.Program(instructions: [define, instruction]))
            }
        }
        for instruction in [define, .checkedAddInt(destination: a, lhs: a, rhs: a)] {
            #expect(throws: LLVMIRGenerationError.registerAlreadyDefined(a)) {
                try LLVMIRGenerator.generate(Ginger.IR.Program(instructions: [define, instruction]))
            }
        }
    }

    @Test
    func failedGenerationLeavesFilesUntouched() throws {
        let one = try #require(Ginger.Int(1))
        let program = Ginger.IR.Program(instructions: [
            .constant(destination: a, value: .int(one)),
            .checkedAddInt(destination: b, lhs: a, rhs: a),
            .storeResult(name: "x", source: c),
        ])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(throws: LLVMIRGenerationError.undefinedRegister(c)) {
            try LLVMIRGenerator.write(program, to: url)
        }
        #expect(!FileManager.default.fileExists(atPath: url.path))
        let original = Data("existing contents".utf8)
        try original.write(to: url)
        #expect(throws: LLVMIRGenerationError.undefinedRegister(c)) {
            try LLVMIRGenerator.write(program, to: url)
        }
        let actual = try Data(contentsOf: url)
        #expect(actual == original)
    }
}

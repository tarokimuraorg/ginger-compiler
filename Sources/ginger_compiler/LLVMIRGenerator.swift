import Foundation

enum LLVMIRGenerationError: Error, Equatable {
    case undefinedRegister(Ginger.IR.Register)
    case registerAlreadyDefined(Ginger.IR.Register)
    case unsupportedFunctionCall(Swift.String)
    case argumentCountMismatch(name: Swift.String, expected: Swift.Int, actual: Swift.Int)
}

struct LLVMIRGenerator {

    static func generate(_ statement: Ginger.CheckedStatement) throws -> String {
        try generate(Ginger.CheckedProgram(statements: [statement]))
    }

    static func generate(_ program: Ginger.CheckedProgram) throws -> String {
        var emitter = IREmitter()
        for statement in program.statements {
            switch statement {
            case let .variableDeclaration(_, value):
                _ = try emitter.emit(value)
            }
        }

        let instructions = emitter.lines.joined(separator: "\n")

        return """
        define i32 @main() {
        entry:
        \(instructions)
            ret i32 0

        overflow:
            ret i32 1
        }
        """
    }

    static func write(_ statement: Ginger.CheckedStatement, to url: URL) throws {
        try write(Ginger.CheckedProgram(statements: [statement]), to: url)
    }

    static func write(_ program: Ginger.CheckedProgram, to url: URL) throws {
        let ir = try generate(program)

        try ir.write(
            to: url,
            atomically: true,
            encoding: .utf8
        )
    }

}

private struct IREmitter {

    var lines: [String] = []
    private var nextIndex = 0

    mutating func emit(_ expression: Ginger.CheckedExpression) throws -> String {
        switch expression {

        case let .integer(value):
            return String(value.rawValue)

        case let .addition(signature, left, right):
            return try emitBuiltin(signature, arguments: [left, right])

        case let .functionCall(signature, arguments):
            return try emitBuiltin(signature, arguments: arguments)
        }
    }

    private mutating func emitBuiltin(
        _ signature: Ginger.CheckedBuiltinSignature, arguments: [Ginger.CheckedExpression]
    ) throws -> String {
        guard signature == Self.checkedAddSignature else {
            throw LLVMIRGenerationError.unsupportedFunctionCall(signature.name)
        }
        guard arguments.count == 2 else {
            throw LLVMIRGenerationError.argumentCountMismatch(
                name: signature.name, expected: 2, actual: arguments.count
            )
        }
        let lhs = try emit(arguments[0])
        let rhs = try emit(arguments[1])
        return emitCheckedAdd(lhs, rhs)
    }

    private static let checkedAddSignature = Ginger.CheckedBuiltinSignature(
        name: "add", parameterTypes: [.int, .int], returnType: .int, failures: [.integerOverflow]
    )

    private mutating func emitCheckedAdd(_ lhs: String, _ rhs: String) -> String {
        let index = nextIndex
        nextIndex += 1

        let result = "%sum\(index)"

        lines.append("    \(result) = add i64 \(lhs), \(rhs)")
        lines.append("    %too_high\(index) = icmp sgt i64 \(result), \(Ginger.Int.maxValue)")
        lines.append("    %too_low\(index) = icmp slt i64 \(result), \(Ginger.Int.minValue)")
        lines.append("    %invalid\(index) = or i1 %too_high\(index), %too_low\(index)")
        lines.append("    br i1 %invalid\(index), label %overflow, label %next\(index)")
        lines.append("next\(index):")

        return result
    }
}

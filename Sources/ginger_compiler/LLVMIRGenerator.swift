import Foundation

enum LLVMIRGenerationError: Error, Equatable {
    case unsupportedFunctionCall(Swift.String)
    case argumentCountMismatch(name: Swift.String, expected: Swift.Int, actual: Swift.Int)
}

struct LLVMIRGenerator {

    static func generate(_ statement: Ginger.CheckedStatement) throws -> String {
        switch statement {
        case let .variableDeclaration(_, value):
            return try generateExpression(value)
        }
    }

    private static func generateExpression(_ value: Ginger.CheckedExpression) throws -> String {

        var emitter = IREmitter()
        _ = try emitter.emit(value)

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
        let ir = try generate(statement)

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

        case let .addition(left, right):
            let lhs = try emit(left)
            let rhs = try emit(right)
            return emitCheckedAdd(lhs, rhs)

        case let .functionCall(signature, arguments):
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

import Foundation

enum IRGenerationError: Error {
    case unsupportedExpression
    case integerOutOfRange
}

struct LLVMIRGenerator {

    static func generate(_ statement: Statement) throws -> String {
        guard case let .variableDeclaration(_, typeName, value) = statement,
              typeName == "Int" else {
            throw IRGenerationError.unsupportedExpression
        }

        let numberedNames = countAdditions(value) > 1
        var emitter = IREmitter(numberedNames: numberedNames)

        _ = try emitter.emit(value)

        let instructions = emitter.lines.joined(separator: "\n")

        return """
        define i32 @main() {
        entry:
        \(instructions)
            br label %ok

        ok:
            ret i32 0

        overflow:
            ret i32 1
        }
        """
    }

    static func write(_ statement: Statement, to url: URL) throws {
        let ir = try generate(statement)

        try ir.write(
            to: url,
            atomically: true,
            encoding: .utf8
        )
    }

    private static func countAdditions(_ expression: Expression) -> Int {
        switch expression {
        case .integer:
            return 0

        case let .addition(left, right):
            return 1 + countAdditions(left) + countAdditions(right)
        }
    }
}

private struct IREmitter {
    let numberedNames: Bool

    var lines: [String] = []
    private var nextIndex = 0

    mutating func emit(_ expression: Expression) throws -> String {
        switch expression {

        case let .integer(value):
            let limit: Int64 = 9_007_199_254_740_991

            guard (-limit...limit).contains(value) else {
                throw IRGenerationError.integerOutOfRange
            }

            return String(value)

        case let .addition(left, right):
            let lhs = try emit(left)
            let rhs = try emit(right)

            let index = nextIndex
            nextIndex += 1

            let suffix = numberedNames ? String(index) : ""
            let result = "%sum\(suffix)"

            lines.append("    \(result) = add i64 \(lhs), \(rhs)")
            lines.append("    %too_high\(suffix) = icmp sgt i64 \(result), 9007199254740991")
            lines.append("    %too_low\(suffix) = icmp slt i64 \(result), -9007199254740991")
            lines.append("    %invalid\(suffix) = or i1 %too_high\(suffix), %too_low\(suffix)")
            lines.append("    br i1 %invalid\(suffix), label %overflow, label %next\(index)")
            lines.append("next\(index):")

            return result
        }
    }
}

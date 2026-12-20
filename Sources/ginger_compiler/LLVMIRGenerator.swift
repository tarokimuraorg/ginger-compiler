import Foundation

struct LLVMIRGenerator {

    static func generate(_ statement: Ginger.CheckedStatement) throws -> String {
        switch statement {
        case let .variableDeclaration(_, value):
            return generateExpression(value)
        }
    }

    private static func generateExpression(_ value: Ginger.CheckedExpression) -> String {

        let numberedNames = countAdditions(value) > 1
        var emitter = IREmitter(numberedNames: numberedNames)

        _ = emitter.emit(value)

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

    static func write(_ statement: Ginger.CheckedStatement, to url: URL) throws {
        let ir = try generate(statement)

        try ir.write(
            to: url,
            atomically: true,
            encoding: .utf8
        )
    }

    private static func countAdditions(_ expression: Ginger.CheckedExpression) -> Int {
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

    mutating func emit(_ expression: Ginger.CheckedExpression) -> String {
        switch expression {

        case let .integer(value):
            return String(value.rawValue)

        case let .addition(left, right):
            let lhs = emit(left)
            let rhs = emit(right)

            let index = nextIndex
            nextIndex += 1

            let suffix = numberedNames ? String(index) : ""
            let result = "%sum\(suffix)"

            lines.append("    \(result) = add i64 \(lhs), \(rhs)")
            lines.append("    %too_high\(suffix) = icmp sgt i64 \(result), \(Ginger.Int.maxValue)")
            lines.append("    %too_low\(suffix) = icmp slt i64 \(result), \(Ginger.Int.minValue)")
            lines.append("    %invalid\(suffix) = or i1 %too_high\(suffix), %too_low\(suffix)")
            lines.append("    br i1 %invalid\(suffix), label %overflow, label %next\(index)")
            lines.append("next\(index):")

            return result
        }
    }
}

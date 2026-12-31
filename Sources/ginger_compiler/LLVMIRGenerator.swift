import Foundation

enum LLVMIRGenerationError: Swift.Error, Equatable {
    case undefinedRegister(Ginger.IR.Register)
    case registerAlreadyDefined(Ginger.IR.Register)
}

struct LLVMIRGenerator {
    static func generate(_ program: Ginger.IR.Program) throws -> Swift.String {
        var emitter = GingerIREmitter()
        for instruction in program.instructions {
            try emitter.emit(instruction)
        }

        let instructions = emitter.lines.joined(separator: "\n")

        return """
        declare { i64, i1 } @llvm.smul.with.overflow.i64(i64, i64)

        define i32 @main() {
        entry:
        \(instructions)
            ret i32 0

        overflow:
            ret i32 1
        }
        """
    }

    static func write(_ program: Ginger.IR.Program, to url: URL) throws {
        let ir = try generate(program)
        try ir.write(to: url, atomically: true, encoding: .utf8)
    }
}

private struct GingerIREmitter {
    private(set) var lines: [String] = []
    private var values: [Ginger.IR.Register: String] = [:]
    private var nextIndex = 0

    mutating func emit(_ instruction: Ginger.IR.Instruction) throws {
        switch instruction {
        case let .constInt(destination, value):
            try checkDestination(destination)
            values[destination] = String(value.rawValue)

        case let .checkedAddInt(destination, lhs, rhs):
            try checkDestination(destination)
            let left = try read(lhs)
            let right = try read(rhs)
            values[destination] = emitCheckedAdd(left, right)
            
        case let .checkedSubInt(destination, lhs, rhs):
            try checkDestination(destination)
            let left = try read(lhs)
            let right = try read(rhs)
            values[destination] = emitCheckedSub(left, right)
        
        case let .checkedMulInt(destination, lhs, rhs):
            try checkDestination(destination)
            let left = try read(lhs)
            let right = try read(rhs)
            values[destination] = emitCheckedMul(left, right)

        case let .negInt(destination, source):
            try checkDestination(destination)
            let operand = try read(source)
            let result = "%neg\(destination.id)"
            lines.append("    \(result) = sub i64 0, \(operand)")
            values[destination] = result

        case let .storeResult(_, source):
            // Native code has no named bindings yet.
            _ = try read(source)
        }
    }

    private func checkDestination(_ register: Ginger.IR.Register) throws {
        guard values[register] == nil else {
            throw LLVMIRGenerationError.registerAlreadyDefined(register)
        }
    }

    private func read(_ register: Ginger.IR.Register) throws -> String {
        guard let value = values[register] else {
            throw LLVMIRGenerationError.undefinedRegister(register)
        }
        return value
    }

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
    
    private mutating func emitCheckedSub(_ lhs: String, _ rhs: String) -> String {
        let index = nextIndex
        nextIndex += 1

        let result = "%diff\(index)"

        lines.append("    \(result) = sub i64 \(lhs), \(rhs)")
        lines.append("    %too_high\(index) = icmp sgt i64 \(result), \(Ginger.Int.maxValue)")
        lines.append("    %too_low\(index) = icmp slt i64 \(result), \(Ginger.Int.minValue)")
        lines.append("    %invalid\(index) = or i1 %too_high\(index), %too_low\(index)")
        lines.append("    br i1 %invalid\(index), label %overflow, label %next\(index)")
        lines.append("next\(index):")

        return result
    }
    
    private mutating func emitCheckedMul(_ lhs: String, _ rhs: String) -> String {
        let index = nextIndex
        nextIndex += 1

        let result = "%product\(index)"

        lines.append("    %mul\(index) = call { i64, i1 } @llvm.smul.with.overflow.i64(i64 \(lhs), i64 \(rhs))")
        lines.append("    \(result) = extractvalue { i64, i1 } %mul\(index), 0")
        lines.append("    %overflowed\(index) = extractvalue { i64, i1 } %mul\(index), 1")
        lines.append("    %too_high\(index) = icmp sgt i64 \(result), \(Ginger.Int.maxValue)")
        lines.append("    %too_low\(index) = icmp slt i64 \(result), \(Ginger.Int.minValue)")
        lines.append("    %out_of_range\(index) = or i1 %too_high\(index), %too_low\(index)")
        lines.append("    %invalid\(index) = or i1 %overflowed\(index), %out_of_range\(index)")
        lines.append("    br i1 %invalid\(index), label %overflow, label %next\(index)")
        lines.append("next\(index):")

        return result
    }
}

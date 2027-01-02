import Foundation

enum LLVMIRGenerationError: Swift.Error, Equatable {
    case undefinedRegister(Ginger.IR.Register)
    case registerAlreadyDefined(Ginger.IR.Register)
    case typeMismatch(
        register: Ginger.IR.Register,
        expected: Ginger.`Type`,
        actual: Ginger.`Type`
    )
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
    
    private struct LLVMValue {
        let type: Ginger.`Type`
        let operand: Swift.String
    }
    
    private(set) var lines: [String] = []
    private var values: [Ginger.IR.Register: LLVMValue] = [:]
    private var nextIndex = 0

    mutating func emit(_ instruction: Ginger.IR.Instruction) throws {
        switch instruction {
        case let .constant(destination, value):
            try checkDestination(destination)

            switch value {
            case let .int(integer):
                values[destination] = LLVMValue(
                    type: .int,
                    operand: String(integer.rawValue)
                )

            case let .float(float):
                values[destination] = LLVMValue(
                    type: .float,
                    operand: String(
                        format: "0x%016llX",
                        float.rawValue.bitPattern
                    )
                )
            }

        case let .checkedAddInt(destination, lhs, rhs):
            try checkDestination(destination)
            let left = try readInt(lhs)
            let right = try readInt(rhs)
            values[destination] = LLVMValue(
                type: .int,
                operand: emitCheckedAdd(left, right)
            )
            
        case let .checkedSubInt(destination, lhs, rhs):
            try checkDestination(destination)
            let left = try readInt(lhs)
            let right = try readInt(rhs)
            values[destination] = LLVMValue(
                type: .int,
                operand: emitCheckedSub(left, right)
            )
            
        case let .checkedMulInt(destination, lhs, rhs):
            try checkDestination(destination)
            let left = try readInt(lhs)
            let right = try readInt(rhs)
            values[destination] = LLVMValue(
                type: .int,
                operand: emitCheckedMul(left, right)
            )

        case let .checkedDivInt(destination, lhs, rhs):
            try checkDestination(destination)
            let left = try readInt(lhs)
            let right = try readInt(rhs)
            values[destination] = LLVMValue(
                type: .float,
                operand: emitCheckedDiv(left, right)
            )

        case let .negInt(destination, source):
            try checkDestination(destination)
            let operand = try readInt(source)
            let result = "%neg\(destination.id)"
            lines.append("    \(result) = sub i64 0, \(operand)")
            values[destination] = LLVMValue(
                type: .int,
                operand: result
            )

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

    private func read(_ register: Ginger.IR.Register) throws -> LLVMValue {
        guard let value = values[register] else {
            throw LLVMIRGenerationError.undefinedRegister(register)
        }
        return value
    }
    
    private func readInt(_ register: Ginger.IR.Register) throws -> Swift.String {
        let value = try read(register)

        guard value.type == .int else {
            throw LLVMIRGenerationError.typeMismatch(
                register: register,
                expected: .int,
                actual: value.type
            )
        }

        return value.operand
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

    private mutating func emitCheckedDiv(
        _ lhs: String,
        _ rhs: String
    ) -> String {
        let index = nextIndex
        nextIndex += 1

        let result = "%quotient\(index)"

        lines.append("    %rhs_zero\(index) = icmp eq i64 \(rhs), 0")
        lines.append("    br i1 %rhs_zero\(index), label %div_error\(index), label %next\(index)")

        lines.append("div_error\(index):")
        lines.append("    %lhs_zero\(index) = icmp eq i64 \(lhs), 0")
        lines.append("    %code\(index) = select i1 %lhs_zero\(index), i32 3, i32 2")
        lines.append("    ret i32 %code\(index)")

        lines.append("next\(index):")
        lines.append("    %left\(index) = sitofp i64 \(lhs) to double")
        lines.append("    %right\(index) = sitofp i64 \(rhs) to double")
        lines.append("    \(result) = fdiv double %left\(index), %right\(index)")

        return result
    }

}

extension Ginger.IR {
    struct Interpreter {
        func execute(_ program: Program) throws -> ExecutionResult {
            var registers: [Register: Ginger.Result<Ginger.Int>] = [:]
            var bindings: [Swift.String: Ginger.Result<Ginger.Int>] = [:]

            func checkDestination(_ register: Register) throws {
                guard registers[register] == nil else {
                    throw InterpreterError.registerAlreadyDefined(register)
                }
            }

            func read(_ register: Register) throws -> Ginger.Result<Ginger.Int> {
                guard let result = registers[register] else {
                    throw InterpreterError.undefinedRegister(register)
                }
                return result
            }

            for instruction in program.instructions {
                
                switch instruction {
                    
                case let .constInt(destination, value):
                    try checkDestination(destination)
                    registers[destination] = .success(value)

                case let .checkedAddInt(destination, lhs, rhs):
                    try checkDestination(destination)
                    let left = try read(lhs)
                    let right = try read(rhs)
                    registers[destination] = checkedAdd(left, right)
                    
                case let .checkedSubInt(destination, lhs, rhs):
                    try checkDestination(destination)
                    let left = try read(lhs)
                    let right = try read(rhs)
                    registers[destination] = checkedSub(left, right)
                    
                case let .checkedMulInt(destination, lhs, rhs):
                    try checkDestination(destination)
                    let left = try read(lhs)
                    let right = try read(rhs)
                    registers[destination] = checkedMul(left, right)

                case let .negInt(destination, source):
                    try checkDestination(destination)
                    registers[destination] = try read(source).map(Ginger.Int.init(negating:))

                case let .storeResult(name, source):
                    bindings[name] = try read(source)
                }
            }

            return ExecutionResult(registers: registers, bindings: bindings)
        }

        private func checkedAdd(
            _ lhs: Ginger.Result<Ginger.Int>,
            _ rhs: Ginger.Result<Ginger.Int>
        ) -> Ginger.Result<Ginger.Int> {
            switch (lhs, rhs) {
            case (.failure, _):
                return lhs
            case (_, .failure):
                return rhs
            case let (.success(left), .success(right)):
                // Each operand has at most 53 magnitude bits, so the sum fits in Int64.
                guard let sum = Ginger.Int(left.rawValue + right.rawValue) else {
                    return .failure(.integerOverflow)
                }
                return .success(sum)
            }
        }
        
        private func checkedSub(
            _ lhs: Ginger.Result<Ginger.Int>,
            _ rhs: Ginger.Result<Ginger.Int>
        ) -> Ginger.Result<Ginger.Int> {
            switch (lhs, rhs) {
            case (.failure, _):
                return lhs
            case (_, .failure):
                return rhs
            case let (.success(left), .success(right)):
                // Each operand has at most 53 magnitude bits, so the difference fits in Int64.
                guard let diff = Ginger.Int(left.rawValue - right.rawValue) else {
                    return .failure(.integerOverflow)
                }
                return .success(diff)
            }
        }
        
        private func checkedMul(
            _ lhs: Ginger.Result<Ginger.Int>,
            _ rhs: Ginger.Result<Ginger.Int>
        ) -> Ginger.Result<Ginger.Int> {
            switch (lhs, rhs) {
            case (.failure, _):
                return lhs
            case (_, .failure):
                return rhs
            case let (.success(left), .success(right)):
                let (product, overflow) = left.rawValue.multipliedReportingOverflow(
                    by: right.rawValue
                )
                // The product may exceed Int64, so check for overflow
                // before validating the Ginger.Int range.
                guard !overflow, let value = Ginger.Int(product) else {
                    return .failure(.integerOverflow)
                }
                return .success(value)
            }
        }
    }
}

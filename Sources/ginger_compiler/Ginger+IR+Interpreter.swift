extension Ginger.IR {
    struct Interpreter {
        func execute(_ program: Program) throws -> ExecutionResult {
            var registers: [Register: Ginger.Result<Ginger.Value>] = [:]
            var bindings: [Swift.String: Ginger.Result<Ginger.Value>] = [:]

            func checkDestination(_ register: Register) throws {
                guard registers[register] == nil else {
                    throw InterpreterError.registerAlreadyDefined(register)
                }
            }

            func read(_ register: Register) throws -> Ginger.Result<Ginger.Value> {
                guard let result = registers[register] else {
                    throw InterpreterError.undefinedRegister(register)
                }
                return result
            }
            
            func readInt(_ register: Register) throws -> Ginger.Result<Ginger.Int> {
                switch try read(register) {
                case let .success(.int(value)):
                    return .success(value)

                case let .success(value):
                    throw InterpreterError.typeMismatch(
                        register: register,
                        expected: .int,
                        actual: value.type
                    )

                case let .failure(failure):
                    return .failure(failure)
                }
            }

            for instruction in program.instructions {
                
                switch instruction {
                    
                case let .constant(destination, value):
                    try checkDestination(destination)
                    registers[destination] = .success(value)

                case let .checkedAddInt(destination, lhs, rhs):
                    try checkDestination(destination)
                    let left = try readInt(lhs)
                    let right = try readInt(rhs)
                    registers[destination] = checkedAdd(left, right).map(Ginger.Value.int)
                    
                case let .checkedSubInt(destination, lhs, rhs):
                    try checkDestination(destination)
                    let left = try readInt(lhs)
                    let right = try readInt(rhs)
                    registers[destination] = checkedSub(left, right).map(Ginger.Value.int)
                    
                case let .checkedMulInt(destination, lhs, rhs):
                    try checkDestination(destination)
                    let left = try readInt(lhs)
                    let right = try readInt(rhs)
                    registers[destination] = checkedMul(left, right).map(Ginger.Value.int)

                case let .checkedDivInt(destination, lhs, rhs):
                    try checkDestination(destination)
                    let left = try readInt(lhs)
                    let right = try readInt(rhs)
                    registers[destination] = checkedDiv(left, right).map(Ginger.Value.float)

                case let .negInt(destination, source):
                    try checkDestination(destination)
                    registers[destination] = try readInt(source).map {
                        Ginger.Value.int(Ginger.Int(negating: $0))
                    }
                    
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

        private func checkedDiv(
            _ lhs: Ginger.Result<Ginger.Int>,
            _ rhs: Ginger.Result<Ginger.Int>
        ) -> Ginger.Result<Ginger.Float> {
            switch (lhs, rhs) {
            case let (.failure(failure), _):
                return .failure(failure)
            case let (_, .failure(failure)):
                return .failure(failure)
            case let (.success(left), .success(right)):
                guard right.rawValue != 0 else {
                    return .failure(
                        left.rawValue == 0 ? .indeterminate : .divisionByZero
                    )
                }

                let quotient = Swift.Double(left.rawValue)
                    / Swift.Double(right.rawValue)

                // Dividing two Ginger.Int values with a nonzero
                // divisor always produces a finite Double.
                guard let value = Ginger.Float(quotient) else {
                    preconditionFailure("Expected a finite quotient")
                }

                return .success(value)
            }
        }
    }
}

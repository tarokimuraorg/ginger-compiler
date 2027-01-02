extension Ginger.IR {
    struct Generator {
        private var instructions: [Instruction] = []
        private var nextRegisterID: Swift.UInt = 0

        static func generate(_ program: Ginger.CheckedProgram) throws -> Program {
            var generator = Generator()
            for statement in program.statements {
                switch statement {
                case let .variableDeclaration(name, value):
                    let source = try generator.emit(value)
                    generator.instructions.append(.storeResult(name: name, source: source))
                }
            }
            return Program(instructions: generator.instructions)
        }

        private mutating func allocateRegister() -> Register {
            let register = Register(id: nextRegisterID)
            nextRegisterID += 1
            return register
        }

        private mutating func emit(_ expression: Ginger.CheckedExpression) throws -> Register {
            switch expression {
            case let .literal(value):
                let destination = allocateRegister()
                instructions.append(.constant(destination: destination, value: value))
                return destination

            case let .addition(signature, left, right):
                return try emitBuiltin(signature, arguments: [left, right])

            case let .functionCall(signature, arguments):
                return try emitBuiltin(signature, arguments: arguments)
            }
        }

        private static let checkedAddSignature = Ginger.CheckedBuiltinSignature(
            name: "add", parameterTypes: [.int, .int], returnType: .int, failures: [.integerOverflow]
        )
        
        private static let checkedSubSignature = Ginger.CheckedBuiltinSignature(
            name: "sub", parameterTypes: [.int, .int], returnType: .int, failures: [.integerOverflow]
        )
        
        private static let checkedMulSignature = Ginger.CheckedBuiltinSignature(
            name: "mul", parameterTypes: [.int, .int], returnType: .int, failures: [.integerOverflow]
        )

        private static let checkedDivSignature = Ginger.CheckedBuiltinSignature(
            name: "div",
            parameterTypes: [.int, .int],
            returnType: .float,
            failures: [.divisionByZero, .indeterminate]
        )

        private static let negSignature = Ginger.CheckedBuiltinSignature(
            name: "neg", parameterTypes: [.int], returnType: .int, failures: []
        )

        private mutating func emitBuiltin(
            _ signature: Ginger.CheckedBuiltinSignature, arguments: [Ginger.CheckedExpression]
        ) throws -> Register {
            
            func checkArgumentCount() throws {
                let expected = signature.parameterTypes.count
                guard arguments.count == expected else {
                    throw GenerationError.argumentCountMismatch(
                        name: signature.name,
                        expected: expected,
                        actual: arguments.count
                    )
                }
            }
            
            switch signature {

            case Self.checkedAddSignature:
                try checkArgumentCount()
                let lhs = try emit(arguments[0])
                let rhs = try emit(arguments[1])
                let destination = allocateRegister()
                instructions.append(.checkedAddInt(destination: destination, lhs: lhs, rhs: rhs))
                return destination

            case Self.checkedSubSignature:
                try checkArgumentCount()
                let lhs = try emit(arguments[0])
                let rhs = try emit(arguments[1])
                let destination = allocateRegister()
                instructions.append(.checkedSubInt(destination: destination, lhs: lhs, rhs: rhs))
                return destination

            case Self.checkedMulSignature:
                try checkArgumentCount()
                let lhs = try emit(arguments[0])
                let rhs = try emit(arguments[1])
                let destination = allocateRegister()
                instructions.append(.checkedMulInt(destination: destination, lhs: lhs, rhs: rhs))
                return destination

            case Self.checkedDivSignature:
                try checkArgumentCount()
                let lhs = try emit(arguments[0])
                let rhs = try emit(arguments[1])
                let destination = allocateRegister()
                instructions.append(.checkedDivInt(destination: destination, lhs: lhs, rhs: rhs))
                return destination

            case Self.negSignature:
                try checkArgumentCount()
                let source = try emit(arguments[0])
                let destination = allocateRegister()
                instructions.append(.negInt(destination: destination, source: source))
                return destination

            default:
                throw GenerationError.unsupportedFunctionCall(signature.name)
            }
            
        }
        
    }
}

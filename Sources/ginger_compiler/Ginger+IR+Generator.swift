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
            case let .integer(value):
                let destination = allocateRegister()
                instructions.append(.constInt(destination: destination, value: value))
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

        private static let negSignature = Ginger.CheckedBuiltinSignature(
            name: "neg", parameterTypes: [.int], returnType: .int, failures: []
        )

        private mutating func emitBuiltin(
            _ signature: Ginger.CheckedBuiltinSignature, arguments: [Ginger.CheckedExpression]
        ) throws -> Register {
            guard signature == Self.checkedAddSignature || signature == Self.negSignature else {
                throw GenerationError.unsupportedFunctionCall(signature.name)
            }
            let expected = signature.parameterTypes.count
            guard arguments.count == expected else {
                throw GenerationError.argumentCountMismatch(
                    name: signature.name, expected: expected, actual: arguments.count
                )
            }

            if signature == Self.negSignature {
                let source = try emit(arguments[0])
                let destination = allocateRegister()
                instructions.append(.negInt(destination: destination, source: source))
                return destination
            }

            let lhs = try emit(arguments[0])
            let rhs = try emit(arguments[1])
            let destination = allocateRegister()
            instructions.append(.checkedAddInt(destination: destination, lhs: lhs, rhs: rhs))
            return destination
        }
    }
}

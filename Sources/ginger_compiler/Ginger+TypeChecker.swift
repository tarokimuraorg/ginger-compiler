//
//  Ginger+TypeChecker.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

extension Ginger {
    struct TypeChecker {
        static func check(_ program: Ginger.Program) throws -> Ginger.CheckedProgram {
            var registry = Ginger.FunctionRegistry()
            var statements: [Ginger.CheckedStatement] = []
            for statement in program.statements {
                switch statement {
                case let .builtinSignature(signature):
                    try registry.register(checkBuiltinSignature(signature))
                case .variableDeclaration:
                    statements.append(try check(statement, registry: registry))
                }
            }
            return Ginger.CheckedProgram(statements: statements)
        }
        
        static func checkBuiltinSignature(
            _ signature: Ginger.BuiltinSignature
        ) throws -> Ginger.CheckedBuiltinSignature {
            let parameterTypes = try signature.parameterTypes.map(checkType)
            let returnType = try checkType(signature.returnType)
            let failures = try checkFailures(signature.failures)
            return .init(
                name: signature.name, parameterTypes: parameterTypes,
                returnType: returnType, failures: failures
            )
        }
        
        private static func checkFailures(
            _ names: [Swift.String]
        ) throws -> Set<Ginger.Failure> {
            guard !names.isEmpty else {
                throw Ginger.TypeCheckError.emptyFailureList
            }

            if names.contains("Never") {
                guard names.count == 1 else {
                    throw Ginger.TypeCheckError.neverMustBeAlone
                }
                return []
            }

            let failures = try names.map { name -> Ginger.Failure in
                switch name {
                case "IntegerOverflow":
                    return .integerOverflow
                case "DivisionByZero":
                    return .divisionByZero
                case "Indeterminate":
                    return .indeterminate
                default:
                    throw Ginger.TypeCheckError.unsupportedFailure(name)
                }
            }

            var result = Set<Ginger.Failure>()

            for (name, failure) in zip(names, failures) {
                guard result.insert(failure).inserted else {
                    throw Ginger.TypeCheckError.duplicateFailure(name)
                }
            }

            return result
        }

        private static func checkType(_ name: Swift.String) throws -> Ginger.`Type` {
            
            switch name {
            case "Int":
                return .int
            case "Float":
                return .float
            default:
                throw Ginger.TypeCheckError.unsupportedType(name)
            }
            
        }
        
        static func check(
            _ statement: Ginger.Statement,
            registry: Ginger.FunctionRegistry = .init()
        ) throws -> Ginger.CheckedStatement {
            switch statement {
            case let .builtinSignature(signature):
                throw Ginger.TypeCheckError.unsupportedBuiltinSignature(signature.name)
                
            case let .variableDeclaration(name, typeName, value):
                let declaredType = try checkType(typeName)
                let initializer = try checkExpression(value, registry: registry)
                guard initializer.type == declaredType else {
                    throw Ginger.TypeCheckError.initializerTypeMismatch(
                        name: name, expected: declaredType, actual: initializer.type
                    )
                }
                return .variableDeclaration(name: name, value: initializer)
            }
        }
        
        private static func checkExpression(
            _ expression: Ginger.Expression, registry: Ginger.FunctionRegistry
        ) throws -> Ginger.CheckedExpression {
            switch expression {
            case let .integer(literal):
                guard let value = literal.toInt() else {
                    throw Ginger.TypeCheckError.integerLiteralOutOfRange(literal.spelling)
                }
                return .literal(.int(value))
                
            case let .float(literal):
                guard let value = literal.toFloat() else {
                    throw Ginger.TypeCheckError.floatLiteralOutOfRange(literal.spelling)
                }

                if value.rawValue == 0 && !literal.isZeroLiteral {
                    throw Ginger.TypeCheckError.floatLiteralUnderflow(literal.spelling)
                }

                return .literal(.float(value))
                
            case let .addition(left, right):
                let (signature, operands) = try checkArguments("add", [left, right], registry: registry)
                return .addition(signature: signature, left: operands[0], right: operands[1])
                
            case let .functionCall(name, arguments):
                let (signature, checked) = try checkArguments(name, arguments, registry: registry)
                return .functionCall(signature: signature, arguments: checked)
            }
        }
        
        private static func checkArguments(
            _ name: Swift.String, _ arguments: [Ginger.Expression], registry: Ginger.FunctionRegistry
        ) throws -> (Ginger.CheckedBuiltinSignature, [Ginger.CheckedExpression]) {
            guard let signature = registry.lookup(name) else {
                throw Ginger.TypeCheckError.undefinedFunction(name)
            }
            guard arguments.count == signature.parameterTypes.count else {
                throw Ginger.TypeCheckError.argumentCountMismatch(
                    name: name, expected: signature.parameterTypes.count, actual: arguments.count
                )
            }
            
            var checkedArguments: [Ginger.CheckedExpression] = []
            for (index, argument) in arguments.enumerated() {
                let checked = try checkExpression(argument, registry: registry)
                let expected = signature.parameterTypes[index]
                guard checked.type == expected else {
                    throw Ginger.TypeCheckError.argumentTypeMismatch(
                        name: name, position: index + 1, expected: expected, actual: checked.type
                    )
                }
                checkedArguments.append(checked)
            }
            return (signature, checkedArguments)
        }
    }
}

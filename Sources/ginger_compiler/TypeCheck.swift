//
//  TypeCheck.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum TypeCheckError: Error, Equatable {
    case unsupportedType(String)
    case emptyFailureList
    case neverMustBeAlone
    case unsupportedFailure(Swift.String)
    case duplicateFailure(Swift.String)
    case unsupportedBuiltinSignature(Swift.String)
    case undefinedFunction(Swift.String)
    case argumentCountMismatch(name: Swift.String, expected: Swift.Int, actual: Swift.Int)
    case argumentTypeMismatch(
        name: Swift.String, position: Swift.Int, expected: Ginger.`Type`, actual: Ginger.`Type`
    )
    case initializerTypeMismatch(name: Swift.String, expected: Ginger.`Type`, actual: Ginger.`Type`)
    case integerLiteralOutOfRange(Swift.String)
}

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

    private static func checkFailures(_ names: [Swift.String]) throws -> [Ginger.Failure] {
        guard !names.isEmpty else { throw TypeCheckError.emptyFailureList }
        if names.contains("Never") {
            guard names.count == 1 else { throw TypeCheckError.neverMustBeAlone }
            return []
        }

        let failures = try names.map { name -> Ginger.Failure in
            guard name == "IntegerOverflow" else {
                throw TypeCheckError.unsupportedFailure(name)
            }
            return .integerOverflow
        }

        var seen = Set<Swift.String>()
        for name in names {
            guard seen.insert(name).inserted else {
                throw TypeCheckError.duplicateFailure(name)
            }
        }

        return failures
    }

    private static func checkType(_ name: Swift.String) throws -> Ginger.`Type` {
        guard name == "Int" else {
            throw TypeCheckError.unsupportedType(name)
        }
        return .int
    }

    static func check(
        _ statement: Ginger.Statement,
        registry: Ginger.FunctionRegistry = .init()
    ) throws -> Ginger.CheckedStatement {
        switch statement {
        case let .builtinSignature(signature):
            throw TypeCheckError.unsupportedBuiltinSignature(signature.name)

        case let .variableDeclaration(name, typeName, value):
            let declaredType = try checkType(typeName)
            let initializer = try checkExpression(value, registry: registry)
            guard initializer.type == declaredType else {
                throw TypeCheckError.initializerTypeMismatch(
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
                throw TypeCheckError.integerLiteralOutOfRange(literal.spelling)
            }
            return .integer(value)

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
            throw TypeCheckError.undefinedFunction(name)
        }
        guard arguments.count == signature.parameterTypes.count else {
            throw TypeCheckError.argumentCountMismatch(
                name: name, expected: signature.parameterTypes.count, actual: arguments.count
            )
        }

        var checkedArguments: [Ginger.CheckedExpression] = []
        for (index, argument) in arguments.enumerated() {
            let checked = try checkExpression(argument, registry: registry)
            let expected = signature.parameterTypes[index]
            guard checked.type == expected else {
                throw TypeCheckError.argumentTypeMismatch(
                    name: name, position: index + 1, expected: expected, actual: checked.type
                )
            }
            checkedArguments.append(checked)
        }
        return (signature, checkedArguments)
    }
}

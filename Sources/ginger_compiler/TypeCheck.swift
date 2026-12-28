//
//  TypeCheck.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum TypeCheckError: Error, Equatable {
    case unsupportedType(String)
    case unsupportedFailure(Swift.String)
    case duplicateFailure(Swift.String)
    case unsupportedBuiltinSignature(Swift.String)
    case unsupportedFunctionCall(Swift.String)
    case integerLiteralOutOfRange(Swift.String)
}

struct TypeChecker {
    static func checkBuiltinSignature(
        _ signature: Ginger.BuiltinSignature
    ) throws -> Ginger.CheckedBuiltinSignature {
        let parameterTypes = try signature.parameterTypes.map(checkType)
        let returnType = try checkType(signature.returnType)
        let failures = try signature.failures.map { name -> Ginger.Failure in
            guard name == "IntegerOverflow" else {
                throw TypeCheckError.unsupportedFailure(name)
            }
            return .integerOverflow
        }

        var seen = Set<Swift.String>()
        for name in signature.failures {
            guard seen.insert(name).inserted else {
                throw TypeCheckError.duplicateFailure(name)
            }
        }

        return .init(
            name: signature.name, parameterTypes: parameterTypes,
            returnType: returnType, failures: failures
        )
    }

    private static func checkType(_ name: Swift.String) throws -> Ginger.`Type` {
        guard name == "Int" else {
            throw TypeCheckError.unsupportedType(name)
        }
        return .int
    }

    static func check(_ statement: Ginger.Statement) throws -> Ginger.CheckedStatement {
        switch statement {
        case let .builtinSignature(signature):
            throw TypeCheckError.unsupportedBuiltinSignature(signature.name)

        case let .variableDeclaration(name, typeName, value):
            guard typeName == "Int" else {
                throw TypeCheckError.unsupportedType(typeName)
            }

            return .variableDeclaration(name: name, value: try checkExpression(value))
        }
    }

    private static func checkExpression(
        _ expression: Ginger.Expression
    ) throws -> Ginger.CheckedExpression {
        switch expression {
        case let .integer(literal):
            guard let value = literal.toInt() else {
                throw TypeCheckError.integerLiteralOutOfRange(literal.spelling)
            }
            return .integer(value)

        case let .addition(left, right):
            let lhs = try checkExpression(left)
            let rhs = try checkExpression(right)
            return .addition(lhs, rhs)

        case let .functionCall(name, _):
            throw TypeCheckError.unsupportedFunctionCall(name)
        }
    }
}

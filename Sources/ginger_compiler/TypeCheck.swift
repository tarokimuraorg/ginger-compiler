//
//  TypeCheck.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum TypeCheckError: Error, Equatable {
    case unsupportedType(String)
    case unsupportedBuiltinSignature(Swift.String)
    case unsupportedFunctionCall(Swift.String)
    case integerLiteralOutOfRange(Swift.String)
}

struct TypeChecker {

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

//
//  TypeCheck.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum TypeCheckError: Error, Equatable {
    case unsupportedType(String)
    case integerLiteralOutOfRange(Swift.String)
}

struct TypeChecker {

    static func check(_ statement: Statement) throws -> Ginger.CheckedStatement {
        switch statement {
        case let .variableDeclaration(name, typeName, value):
            guard typeName == "Int" else {
                throw TypeCheckError.unsupportedType(typeName)
            }

            return .variableDeclaration(name: name, value: try checkExpression(value))
        }
    }

    private static func checkExpression(
        _ expression: Expression
    ) throws -> Ginger.CheckedExpression {
        switch expression {
        case let .integer(spelling):
            guard let rawValue = Swift.Int64(spelling),
                  let value = Ginger.Int(rawValue) else {
                throw TypeCheckError.integerLiteralOutOfRange(spelling)
            }
            return .integer(value)

        case let .addition(left, right):
            let lhs = try checkExpression(left)
            let rhs = try checkExpression(right)
            return .addition(lhs, rhs)
        }
    }
}

//
//  TypeCheck.swift
//  ginger-compiler-swift
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum TypeCheckError: Error {
    case unsupportedType(String)
    case integerLiteralOutOfRange(Int64)
}

struct TypeChecker {

    static func check(_ statement: Statement) throws {
        switch statement {
        case let .variableDeclaration(_, typeName, value):
            guard typeName == "Int" else {
                throw TypeCheckError.unsupportedType(typeName)
            }

            try checkExpression(value)
        }
    }

    private static func checkExpression(
        _ expression: Expression
    ) throws {
        switch expression {

        case let .integer(value):
            let limit: Int64 = 9_007_199_254_740_991

            guard (-limit...limit).contains(value) else {
                throw TypeCheckError.integerLiteralOutOfRange(value)
            }

        case let .addition(left, right):
            try checkExpression(left)
            try checkExpression(right)
        }
    }
}

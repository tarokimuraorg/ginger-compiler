//
//  TypeCheck.swift
//  ginger-compiler-swift
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum TypeCheckError: Error {
    case unsupportedType(String)
}

struct TypeChecker {
    static func check(_ statement: Statement) throws {
        switch statement {
        case let .variableDeclaration(_, typeName, _):
            guard typeName == "Int" else {
                throw TypeCheckError.unsupportedType(typeName)
            }
        }
    }
}

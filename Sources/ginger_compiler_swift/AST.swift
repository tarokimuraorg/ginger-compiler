//
//  AST.swift
//  ginger-compiler-swift
//
//  Created by tarokimuraorg on 2026/12/13.
//

indirect enum Expression: Equatable {
    case integer(Int64)
    case addition(Expression, Expression)
}

enum Statement: Equatable {
    case variableDeclaration(
        name: String,
        typeName: String,
        value: Expression
    )
}

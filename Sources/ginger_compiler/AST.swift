//
//  AST.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/13.
//

indirect enum Expression: Equatable {
    case integer(Ginger.IntegerLiteral)
    case addition(Expression, Expression)
}

enum Statement: Equatable {
    case variableDeclaration(
        name: String,
        typeName: String,
        value: Expression
    )
}

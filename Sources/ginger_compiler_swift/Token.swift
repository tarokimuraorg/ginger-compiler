//
//  Token.swift
//  ginger-compiler-swift
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum Token: Equatable {
    case keywordVar
    case identifier(String)
    case integer(Int64)
    case symbol(String)
}

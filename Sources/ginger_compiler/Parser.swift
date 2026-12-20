//
//  Parser.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum ParserError: Error {
    case expectedInteger
    case unexpectedToken
}

struct Parser {
    
    static func parseExpression(_ tokens: [Ginger.Token]) throws -> Expression {
        guard let first = tokens.first,
              case let .integer(spelling) = first else {
            throw ParserError.expectedInteger
        }

        var expression = Expression.integer(spelling)
        var position = 1

        while position < tokens.count {
            guard tokens[position] == .symbol("+") else {
                throw ParserError.unexpectedToken
            }

            position += 1

            guard position < tokens.count,
                  case let .integer(rhsSpelling) = tokens[position] else {
                throw ParserError.expectedInteger
            }

            expression = .addition(
                expression,
                .integer(rhsSpelling)
            )

            position += 1
        }

        return expression
    }
    
    static func parseStatement(_ tokens: [Ginger.Token]) throws -> Statement {
        guard let first = tokens.firstIndex(where: { $0 != .newline }),
              let last = tokens.lastIndex(where: { $0 != .newline }) else {
            throw ParserError.unexpectedToken
        }

        let tokens = Array(tokens[first...last])
        guard tokens.count >= 6,
              tokens[0] == .keywordVar,
              case let .identifier(name) = tokens[1],
              tokens[2] == .symbol(":"),
              case let .identifier(typeName) = tokens[3],
              tokens[4] == .symbol("=") else {
            throw ParserError.unexpectedToken
        }

        let valueTokens = Array(tokens.dropFirst(5))
        let value = try parseExpression(valueTokens)

        return .variableDeclaration(
            name: name,
            typeName: typeName,
            value: value
        )
    }
}

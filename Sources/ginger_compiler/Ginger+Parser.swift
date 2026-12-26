extension Ginger {
    struct Parser {

        static func parseExpression(_ tokens: [Token]) throws -> Expression {
            guard let first = tokens.first,
                  case let .integer(literal) = first else {
                throw ParserError.expectedInteger
            }

            var expression = Expression.integer(literal)
            var position = 1

            while position < tokens.count {
                guard tokens[position] == .symbol("+") else {
                    throw ParserError.unexpectedToken
                }

                position += 1

                guard position < tokens.count,
                      case let .integer(rhsLiteral) = tokens[position] else {
                    throw ParserError.expectedInteger
                }

                expression = .addition(
                    expression,
                    .integer(rhsLiteral)
                )

                position += 1
            }

            return expression
        }

        static func parseStatement(_ tokens: [Token]) throws -> Statement {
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
}

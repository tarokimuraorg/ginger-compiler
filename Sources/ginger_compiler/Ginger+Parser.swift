extension Ginger {
    struct Parser {
        private let tokens: [Token]
        private var position: Swift.Int = 0

        static func parseExpression(_ tokens: [Token]) throws -> Expression {
            var parser = Parser(tokens: tokens)
            let expression = try parser.readExpression()
            try parser.requireEnd()
            return expression
        }

        static func parseStatement(_ tokens: [Token]) throws -> Statement {
            var parser = Parser(tokens: tokens)
            parser.skipNewlines()
            let statement = try parser.readDeclaration()
            parser.skipNewlines()
            try parser.requireEnd()
            return statement
        }

        private var current: Token? {
            position < tokens.count ? tokens[position] : nil
        }

        private mutating func consume() -> Token? {
            guard let token = current else { return nil }
            position += 1
            return token
        }

        private mutating func skipNewlines() {
            while current == .newline {
                position += 1
            }
        }

        private func requireEnd() throws {
            guard current == nil else {
                throw ParserError.unexpectedToken
            }
        }

        private mutating func readDeclaration() throws -> Statement {
            guard consume() == .keywordVar,
                  case let .identifier(name) = consume(),
                  consume() == .symbol(":"),
                  case let .identifier(typeName) = consume(),
                  consume() == .symbol("=") else {
                throw ParserError.unexpectedToken
            }

            // 初期化式の欠落と、式の先頭にある不正な改行を区別する。
            if current == nil || current == .newline {
                skipNewlines()
                throw current == nil ? ParserError.unexpectedToken : ParserError.expectedInteger
            }

            return .variableDeclaration(
                name: name,
                typeName: typeName,
                value: try readExpression()
            )
        }

        private mutating func readExpression() throws -> Expression {
            var expression = try readPrimary()
            while current == .symbol("+") {
                position += 1
                let rhs = try readPrimary()
                expression = .addition(expression, rhs)
            }
            return expression
        }

        private mutating func readPrimary() throws -> Expression {
            switch current {
            case .integer:
                return try readInteger()
            case .identifier:
                return try readFunctionCall()
            default:
                throw ParserError.expectedInteger
            }
        }

        private mutating func readFunctionCall() throws -> Expression {
            guard case let .identifier(name) = consume(),
                  consume() == .symbol("(") else {
                throw ParserError.unexpectedToken
            }

            var arguments: [Expression] = []
            if current != .symbol(")") {
                arguments.append(try readExpression())
                while current == .symbol(",") {
                    _ = consume()
                    arguments.append(try readExpression())
                }
            }

            guard consume() == .symbol(")") else {
                throw ParserError.unexpectedToken
            }
            return .functionCall(name: name, arguments: arguments)
        }

        private mutating func readInteger() throws -> Expression {
            guard case let .integer(literal) = consume() else {
                throw ParserError.expectedInteger
            }
            return .integer(literal)
        }
    }
}

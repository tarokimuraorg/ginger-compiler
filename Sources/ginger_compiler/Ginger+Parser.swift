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

        static func parseProgram(_ tokens: [Token]) throws -> Program {
            var parser = Parser(tokens: tokens)
            parser.skipNewlines()
            var statements = [try parser.readDeclaration()]
            while parser.current == .newline {
                parser.skipNewlines()
                if parser.current == nil { break }
                statements.append(try parser.readDeclaration())
            }
            try parser.requireEnd()
            return Program(statements: statements)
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
            switch current {
            case .keywordVar:
                return try readVariableDeclaration()
            case .keywordBuiltin:
                return try readBuiltinSignature()
            default:
                throw ParserError.unexpectedToken
            }
        }

        private mutating func readVariableDeclaration() throws -> Statement {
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
                throw current == nil ? ParserError.unexpectedToken : ParserError.expectedExpression
            }

            return .variableDeclaration(
                name: name,
                typeName: typeName,
                value: try readExpression()
            )
        }

        private mutating func readBuiltinSignature() throws -> Statement {
            guard consume() == .keywordBuiltin, consume() == .keywordSig else {
                throw ParserError.unexpectedToken
            }
            let name = try readIdentifier()
            guard consume() == .symbol("(") else {
                throw ParserError.unexpectedToken
            }
            let parameterTypes = try readParameterTypes()
            guard consume() == .symbol(")"), consume() == .symbol("->") else {
                throw ParserError.unexpectedToken
            }
            let returnType = try readIdentifier()
            guard consume() == .symbol("{") else {
                throw ParserError.unexpectedToken
            }

            skipNewlines()
            let failures = try readFailures()
            skipNewlines()
            guard consume() == .symbol("}") else {
                throw ParserError.unexpectedToken
            }

            return .builtinSignature(BuiltinSignature(
                name: name,
                parameterTypes: parameterTypes,
                returnType: returnType,
                failures: failures
            ))
        }

        private mutating func readIdentifier() throws -> Swift.String {
            guard case let .identifier(name) = consume() else {
                throw ParserError.unexpectedToken
            }
            return name
        }

        private mutating func readParameterTypes() throws -> [Swift.String] {
            if current == .symbol(")") { return [] }

            var types = [try readIdentifier()]
            while current == .symbol(",") {
                _ = consume()
                types.append(try readIdentifier())
            }
            return types
        }

        private mutating func readFailures() throws -> [Swift.String] {
            guard consume() == .keywordFailures, consume() == .symbol("{") else {
                throw ParserError.unexpectedToken
            }

            skipNewlines()
            var failures = [try readIdentifier()]
            while current == .symbol(",") {
                _ = consume()
                skipNewlines()
                failures.append(try readIdentifier())
            }
            skipNewlines()

            guard consume() == .symbol("}") else {
                throw ParserError.unexpectedToken
            }
            return failures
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
            case let .integer(literal):
                position += 1
                return .integer(literal)

            case let .float(literal):
                position += 1
                return .float(literal)

            case .symbol("("):
                position += 1
                let literal = try readNegativeNumericLiteral()
                guard consume() == .symbol(")") else {
                    throw ParserError.unexpectedToken
                }
                return literal

            case .identifier:
                return try readFunctionCall()

            default:
                throw ParserError.expectedExpression
            }
        }

        private mutating func readFunctionCall() throws -> Expression {
            guard case let .identifier(name) = consume(),
                  consume() == .symbol("(") else {
                throw ParserError.unexpectedToken
            }

            var arguments: [Expression] = []
            if current != .symbol(")") {
                arguments.append(try readArgument())
                while current == .symbol(",") {
                    _ = consume()
                    arguments.append(try readArgument())
                }
            }

            guard consume() == .symbol(")") else {
                throw ParserError.unexpectedToken
            }
            return .functionCall(name: name, arguments: arguments)
        }

        private mutating func readArgument() throws -> Expression {
            // 括弧なしの負数は引数全体に限る。区切りは呼び出し側で検査する。
            if current == .symbol("-") {
                return try readNegativeNumericLiteral()
            }
            return try readExpression()
        }

        private mutating func readNegativeNumericLiteral() throws -> Expression {
            guard consume() == .symbol("-") else {
                throw ParserError.expectedNumericLiteral
            }

            switch consume() {
            case let .integer(magnitude):
                guard let signed = IntegerLiteral(negativeMagnitude: magnitude) else {
                    throw ParserError.expectedNumericLiteral
                }
                return .integer(signed)

            case let .float(magnitude):
                guard let signed = FloatLiteral(negativeMagnitude: magnitude) else {
                    throw ParserError.expectedNumericLiteral
                }
                return .float(signed)

            default:
                throw ParserError.expectedNumericLiteral
            }
        }
    }
}

extension Ginger {
    struct Lexer {
        static func tokenize(_ source: Swift.String) throws -> [Token] {
            let bytes = Array(source.utf8)
            var position: Swift.Int = 0
            var tokens: [Token] = []

            while position < bytes.count {
                let byte = bytes[position]

                // 半角スペース・水平タブ
                if byte == 32 || byte == 9 {
                    position += 1
                    continue
                }

                // CRLF は元の2バイトを消費して1つの改行にする。
                if byte == 10 || byte == 13 {
                    position += 1
                    if byte == 13, position < bytes.count, bytes[position] == 10 {
                        position += 1
                    }
                    tokens.append(.newline)
                    continue
                }

                // コメントを行末まで読み飛ばす
                if byte == 47,
                   position + 1 < bytes.count,
                   bytes[position + 1] == 47 {

                    position += 2

                    // 改行に到達するまで読み飛ばす
                    while position < bytes.count,
                          bytes[position] != 10,
                          bytes[position] != 13 {
                        position += 1
                    }

                    continue
                }

                // 識別子・キーワード
                if isLetter(byte) || byte == 95 {
                    let start = position
                    position += 1

                    while position < bytes.count,
                          isLetter(bytes[position]) ||
                          isDigit(bytes[position]) ||
                          bytes[position] == 95 {
                        position += 1
                    }

                    let word = Swift.String(
                        decoding: bytes[start..<position],
                        as: UTF8.self
                    )

                    switch word {
                    case "var": tokens.append(.keywordVar)
                    case "builtin": tokens.append(.keywordBuiltin)
                    case "sig": tokens.append(.keywordSig)
                    case "failures": tokens.append(.keywordFailures)
                    default: tokens.append(.identifier(word))
                    }
                    continue
                }

                // 整数
                if isDigit(byte) {
                    let start = position
                    position += 1

                    while position < bytes.count,
                          isDigit(bytes[position]) {
                        position += 1
                    }

                    let spelling = Swift.String(
                        decoding: bytes[start..<position],
                        as: UTF8.self
                    )

                    // 先頭ゼロを禁止
                    if spelling.count > 1 && spelling.first == "0" {
                        throw LexerError.invalidInteger(offset: start)
                    }

                    guard let number = Swift.Int64(spelling) else {
                        throw LexerError.invalidInteger(offset: start)
                    }

                    tokens.append(.integer(number))
                    continue
                }

                // 記号
                let symbol = Unicode.Scalar(byte)
                switch symbol {
                case "-":
                    guard position + 1 < bytes.count, bytes[position + 1] == Swift.UInt8(ascii: ">") else {
                        throw LexerError.invalidCharacter(offset: position)
                    }
                    tokens.append(.symbol("->"))
                    position += 2
                    continue
                case ":", "=", "+", "(", ")", ",", "{", "}":
                    tokens.append(.symbol(Swift.String(symbol)))
                default:
                    throw LexerError.invalidCharacter(offset: position)
                }

                position += 1
            }

            return tokens
        }

        private static func isLetter(_ b: Swift.UInt8) -> Bool {
            (65...90).contains(b) || (97...122).contains(b)
        }

        private static func isDigit(_ b: Swift.UInt8) -> Bool {
            (48...57).contains(b)
        }
    }
}

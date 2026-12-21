extension Ginger {
    struct Lexer {
        static func tokenize(_ source: Swift.String) throws -> [Token] {
            let bytes = Array(source.utf8)
            var position: Swift.Int = 0
            var tokens: [Token] = []

            while position < bytes.count {
                let byte = bytes[position]

                // 半角スペース・水平タブ
                if byte == Swift.UInt8(ascii: " ") ||
                   byte == Swift.UInt8(ascii: "\t") {
                    position += 1
                    continue
                }

                // CRLF は元の2バイトを消費して1つの改行にする。
                if byte == Swift.UInt8(ascii: "\n") ||
                   byte == Swift.UInt8(ascii: "\r") {
                    position += 1

                    if byte == Swift.UInt8(ascii: "\r"),
                       position < bytes.count,
                       bytes[position] == Swift.UInt8(ascii: "\n") {
                        position += 1
                    }

                    tokens.append(.newline)
                    continue
                }

                // コメントを行末まで読み飛ばす
                if byte == Swift.UInt8(ascii: "/"),
                   position + 1 < bytes.count,
                   bytes[position + 1] == Swift.UInt8(ascii: "/") {

                    position += 2

                    // 改行に到達するまで読み飛ばす
                    while position < bytes.count,
                          bytes[position] != Swift.UInt8(ascii: "\n"),
                          bytes[position] != Swift.UInt8(ascii: "\r") {
                        position += 1
                    }

                    continue
                }

                // 識別子・キーワード
                if isLetter(byte) || byte == Swift.UInt8(ascii: "_") {
                    let start = position
                    position += 1

                    while position < bytes.count,
                          isLetter(bytes[position]) ||
                          isDigit(bytes[position]) ||
                          bytes[position] == Swift.UInt8(ascii: "_") {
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

                    // 先頭ゼロを禁止
                    if position - start > 1 &&
                        bytes[start] == Swift.UInt8(ascii: "0") {
                        throw LexerError.invalidInteger(offset: start)
                    }

                    let spelling = Swift.String(
                        decoding: bytes[start..<position],
                        as: UTF8.self
                    )

                    tokens.append(.integer(spelling))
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
            (Swift.UInt8(ascii: "A")...Swift.UInt8(ascii: "Z")).contains(b) ||
            (Swift.UInt8(ascii: "a")...Swift.UInt8(ascii: "z")).contains(b)
        }

        private static func isDigit(_ b: Swift.UInt8) -> Bool {
            (Swift.UInt8(ascii: "0")...Swift.UInt8(ascii: "9")).contains(b)
        }
    }
}

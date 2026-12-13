//
//  Lexer.swift
//  ginger-compiler-swift
//
//  Created by tarokimuraorg on 2026/12/13.
//

enum LexerError: Error {
    case invalidCharacter(offset: Int)
    case invalidInteger(offset: Int)
}

struct Lexer {
    static func tokenize(_ source: String) throws -> [Token] {
        let bytes = Array(source.utf8)
        var position = 0
        var tokens: [Token] = []

        while position < bytes.count {
            let byte = bytes[position]

            // 空白・タブ・改行
            if byte == 32 || byte == 9 || byte == 10 || byte == 13 {
                position += 1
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

                let word = String(
                    decoding: bytes[start..<position],
                    as: UTF8.self
                )

                tokens.append(
                    word == "var" ? .keywordVar : .identifier(word)
                )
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

                let spelling = String(
                    decoding: bytes[start..<position],
                    as: UTF8.self
                )

                // 先頭ゼロを禁止
                if spelling.count > 1 && spelling.first == "0" {
                    throw LexerError.invalidInteger(offset: start)
                }

                guard let number = Int64(spelling) else {
                    throw LexerError.invalidInteger(offset: start)
                }

                tokens.append(.integer(number))
                continue
            }

            // 記号
            switch byte {
            case 58:
                tokens.append(.symbol(":"))
            case 61:
                tokens.append(.symbol("="))
            case 43:
                tokens.append(.symbol("+"))
            default:
                throw LexerError.invalidCharacter(offset: position)
            }

            position += 1
        }

        return tokens
    }

    private static func isLetter(_ b: UInt8) -> Bool {
        (65...90).contains(b) || (97...122).contains(b)
    }

    private static func isDigit(_ b: UInt8) -> Bool {
        (48...57).contains(b)
    }
}

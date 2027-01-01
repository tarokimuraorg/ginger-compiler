//
//  Ginger+FloatLiteral.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2027/01/01.
//

extension Ginger {
    struct FloatLiteral: Equatable {

        let spelling: Swift.String

        var isZeroLiteral: Bool {
            spelling == "0.0" || spelling == "-0.0"
        }

        init?(spelling: Swift.String) {
            guard Self.isValidSpelling(spelling) else {
                return nil
            }

            self.spelling = spelling
        }

        init?(negativeMagnitude magnitude: FloatLiteral) {
            guard !magnitude.spelling.hasPrefix("-") else {
                return nil
            }

            self.spelling = "-" + magnitude.spelling
        }

        func toFloat() -> Ginger.Float? {
            guard let value = Swift.Double(spelling) else {
                return nil
            }

            return Ginger.Float(value)
        }
        
        private static func isValidSpelling(
            _ spelling: Swift.String
        ) -> Bool {
            let bytes = Array(spelling.utf8)
            var position: Swift.Int = 0

            func consumeDigits() -> Bool {
                let start = position

                while position < bytes.count,
                      (Swift.UInt8(ascii: "0")...Swift.UInt8(ascii: "9")).contains(bytes[position]) {
                    position += 1
                }

                return position > start
            }

            let zero = Swift.UInt8(ascii: "0")

            // 整数部
            guard consumeDigits() else {
                return false
            }

            guard position == 1 || bytes[0] != zero else {
                return false
            }

            var hasFraction = false
            var hasExponent = false

            // 小数部
            if position < bytes.count,
               bytes[position] == Swift.UInt8(ascii: ".") {
                hasFraction = true
                position += 1

                let fractionStart = position

                guard consumeDigits() else {
                    return false
                }

                guard position - fractionStart == 1 ||
                      bytes[position - 1] != zero else {
                    return false
                }
            }

            // 指数部
            if position < bytes.count,
               bytes[position] == Swift.UInt8(ascii: "e") ||
               bytes[position] == Swift.UInt8(ascii: "E") {

                let nonZeroDigits = Swift.UInt8(ascii: "1")...Swift.UInt8(ascii: "9")

                guard bytes[..<position].contains(where: {
                    nonZeroDigits.contains($0)
                }) else {
                    return false
                }

                hasExponent = true
                position += 1

                if position < bytes.count,
                   bytes[position] == Swift.UInt8(ascii: "+") ||
                   bytes[position] == Swift.UInt8(ascii: "-") {
                    position += 1
                }

                guard consumeDigits() else {
                    return false
                }
            }

            return position == bytes.count &&
                   (hasFraction || hasExponent)
        }
    }
}

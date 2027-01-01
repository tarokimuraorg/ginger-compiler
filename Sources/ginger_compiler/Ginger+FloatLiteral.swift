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

            guard let result = NumericLiteralScanner.scan(bytes, from: 0),
                  result.endPosition == bytes.count,
                  result.isFloat else {
                return false
            }

            let zero = Swift.UInt8(ascii: "0")

            // 整数部
            guard result.integerPart.count == 1 ||
                  bytes[result.integerPart.lowerBound] != zero else {
                return false
            }

            // 小数部
            if let fraction = result.fractionPart {
                guard !fraction.isEmpty else {
                    return false
                }

                guard fraction.count == 1 ||
                      bytes[fraction.upperBound - 1] != zero else {
                    return false
                }
            }

            // 指数部
            if let exponent = result.exponentPart {
                guard !exponent.isEmpty else {
                    return false
                }

                let nonZeroDigits = Swift.UInt8(ascii: "1")...Swift.UInt8(ascii: "9")
                let end = result.fractionPart?.upperBound
                    ?? result.integerPart.upperBound

                guard bytes[..<end].contains(where: {
                    nonZeroDigits.contains($0)
                }) else {
                    return false
                }
            }

            return true
        }
    }
}

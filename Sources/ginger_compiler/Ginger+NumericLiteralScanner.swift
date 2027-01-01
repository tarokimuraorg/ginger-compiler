//
//  Ginger+NumericLiteralScanner.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2027/01/02.
//

extension Ginger {
    struct NumericLiteralScanner {
        struct ScanResult: Equatable {
            let integerPart: Range<Swift.Int>
            let fractionPart: Range<Swift.Int>?
            let exponentPart: Range<Swift.Int>?
            let endPosition: Swift.Int

            var isFloat: Bool {
                fractionPart != nil || exponentPart != nil
            }
        }

        static func scan(
            _ bytes: [Swift.UInt8],
            from start: Swift.Int
        ) -> ScanResult? {
            guard bytes.indices.contains(start) else {
                return nil
            }

            var position = start

            func consumeDigits() -> Range<Swift.Int> {
                let begin = position
                let digits = Swift.UInt8(ascii: "0")...Swift.UInt8(ascii: "9")

                while position < bytes.count,
                      digits.contains(bytes[position]) {
                    position += 1
                }

                return begin..<position
            }

            // 整数部
            let integerPart = consumeDigits()

            guard !integerPart.isEmpty else {
                return nil
            }

            // 小数部
            var fractionPart: Range<Swift.Int>?

            if position < bytes.count,
               bytes[position] == Swift.UInt8(ascii: ".") {
                position += 1
                fractionPart = consumeDigits()
            }

            // 指数部
            var exponentPart: Range<Swift.Int>?

            if position < bytes.count,
               bytes[position] == Swift.UInt8(ascii: "e") ||
               bytes[position] == Swift.UInt8(ascii: "E") {
                position += 1

                if position < bytes.count,
                   bytes[position] == Swift.UInt8(ascii: "+") ||
                   bytes[position] == Swift.UInt8(ascii: "-") {
                    position += 1
                }

                exponentPart = consumeDigits()
            }

            return ScanResult(
                integerPart: integerPart,
                fractionPart: fractionPart,
                exponentPart: exponentPart,
                endPosition: position
            )
        }
    }
}

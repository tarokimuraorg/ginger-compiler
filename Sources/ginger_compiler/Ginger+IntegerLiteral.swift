//
//  Ginger+IntegerLiteral.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/21.
//

extension Ginger {
    struct IntegerLiteral: Equatable {
        let spelling: Swift.String

        init?(spelling: Swift.String) {
            let bytes = spelling.utf8

            guard !bytes.isEmpty else {
                return nil
            }

            guard bytes.allSatisfy({
                (Swift.UInt8(ascii: "0")...Swift.UInt8(ascii: "9")).contains($0)
            }) else {
                return nil
            }

            guard bytes.count == 1 ||
                  bytes.first != Swift.UInt8(ascii: "0") else {
                return nil
            }

            self.spelling = spelling
        }

        init?(negativeMagnitude magnitude: IntegerLiteral) {
            guard !magnitude.spelling.hasPrefix("-") else { return nil }
            self.spelling = "-" + magnitude.spelling
        }

        func toInt() -> Ginger.Int? {
            guard let value = Swift.Int64(spelling) else {
                return nil
            }

            return Ginger.Int(value)
        }
    }
}

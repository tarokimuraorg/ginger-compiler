//
//  Ginger+Float.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

extension Ginger {
    struct Float: Equatable {
        
        static let minValue: Swift.Double = -Swift.Double.greatestFiniteMagnitude
        static let maxValue: Swift.Double = Swift.Double.greatestFiniteMagnitude

        let rawValue: Swift.Double

        // Negating a finite value always produces a finite value.
        init(negating value: Self) {
            self.rawValue = -value.rawValue
        }

        init?(_ value: Swift.Double) {
            guard value.isFinite else {
                return nil
            }
            self.rawValue = value
        }
    }
}

//
//  Ginger+Value.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

extension Ginger {
    enum Value: Equatable {
        case int(Ginger.Int)
        case float(Ginger.Float)
        
        var type: Ginger.`Type` {
            switch self {
            case .int:
                return .int
            case .float:
                return .float
            }
        }
    }
}

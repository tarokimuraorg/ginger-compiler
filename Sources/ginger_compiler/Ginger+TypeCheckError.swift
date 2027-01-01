//
//  Ginger+TypeCheckError.swift
//  ginger-compiler
//
//  Created by tarokimuraorg on 2026/12/31.
//

extension Ginger {
    enum TypeCheckError: Swift.Error, Equatable {
        case unsupportedType(Swift.String)
        case emptyFailureList
        case neverMustBeAlone
        case unsupportedFailure(Swift.String)
        case duplicateFailure(Swift.String)
        case unsupportedBuiltinSignature(Swift.String)
        case undefinedFunction(Swift.String)
        case argumentCountMismatch(name: Swift.String, expected: Swift.Int, actual: Swift.Int)
        case argumentTypeMismatch(
            name: Swift.String, position: Swift.Int, expected: Ginger.`Type`, actual: Ginger.`Type`
        )
        case initializerTypeMismatch(name: Swift.String, expected: Ginger.`Type`, actual: Ginger.`Type`)
        case integerLiteralOutOfRange(Swift.String)
        case floatLiteralOutOfRange(Swift.String)
        case floatLiteralUnderflow(Swift.String)
    }
}

import Testing
@testable import ginger_compiler

struct GingerBuiltinSignatureCheckingTests {
    @Test
    func convertsContract() throws {
        let checked = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "calculate", parameterTypes: ["Int", "Int", "Int"],
            returnType: "Int", failures: ["IntegerOverflow"]
        ))
        #expect(checked == .init(
            name: "calculate", parameterTypes: [.int, .int, .int],
            returnType: .int, failures: [.integerOverflow]
        ))
    }

    @Test
    func normalizesNeverToNoFailures() throws {
        let checked = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "getValue", parameterTypes: [], returnType: "Int", failures: ["Never"]
        ))
        #expect(checked == .init(name: "getValue", parameterTypes: [], returnType: .int, failures: []))
    }

    @Test
    func rejectsEmptyFailureListInUncheckedSignature() {
        #expect(throws: Ginger.TypeCheckError.emptyFailureList) {
            try Ginger.TypeChecker.checkBuiltinSignature(.init(
                name: "f", parameterTypes: [], returnType: "Int", failures: []
            ))
        }
    }

    @Test(arguments: [1, 2])
    func acceptsAddWithoutRequiredArityOrFailures(_ count: Int) throws {
        let checked = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "add", parameterTypes: Array(repeating: "Int", count: count),
            returnType: "Int", failures: ["Never"]
        ))
        #expect(checked.parameterTypes == Array(repeating: .int, count: count))
        #expect(checked.failures.isEmpty)
    }

    @Test
    func checksParametersInOrderBeforeReturnType() {
        #expect(throws: Ginger.TypeCheckError.unsupportedType("First")) {
            try Ginger.TypeChecker.checkBuiltinSignature(.init(
                name: "f", parameterTypes: ["Int", "First", "Second"],
                returnType: "Output", failures: ["Unknown"]
            ))
        }
    }

    @Test
    func checksReturnTypeBeforeFailures() {
        #expect(throws: Ginger.TypeCheckError.unsupportedType("Output")) {
            try Ginger.TypeChecker.checkBuiltinSignature(.init(
                name: "f", parameterTypes: ["Int"], returnType: "Output", failures: ["Unknown"]
            ))
        }
    }

    @Test
    func checksAllFailureNamesBeforeDuplicates() {
        #expect(throws: Ginger.TypeCheckError.unsupportedFailure("Unknown")) {
            try Ginger.TypeChecker.checkBuiltinSignature(.init(
                name: "f", parameterTypes: [], returnType: "Int",
                failures: ["IntegerOverflow", "IntegerOverflow", "Unknown"]
            ))
        }
    }

    @Test
    func rejectsDuplicateFailure() {
        #expect(throws: Ginger.TypeCheckError.duplicateFailure("IntegerOverflow")) {
            try Ginger.TypeChecker.checkBuiltinSignature(.init(
                name: "f", parameterTypes: [], returnType: "Int",
                failures: ["IntegerOverflow", "IntegerOverflow"]
            ))
        }
    }
}

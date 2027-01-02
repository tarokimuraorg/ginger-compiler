import Testing
@testable import ginger_compiler

struct GingerBuiltinSignatureCheckingTests {
    private func divSignature(
        _ names: [String],
        parameters: [String] = ["Int", "Int"]
    ) throws -> Ginger.CheckedBuiltinSignature {
        try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "div", parameterTypes: parameters, returnType: "Float", failures: names
        ))
    }

    @Test
    func convertsContract() throws {
        let checked = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "calculate", parameterTypes: ["Int", "Int", "Int"],
            returnType: "Int", failures: ["IntegerOverflow"]
        ))
        let expected: Set<Ginger.Failure> = [.integerOverflow]
        #expect(checked == .init(
            name: "calculate", parameterTypes: [.int, .int, .int],
            returnType: .int, failures: expected
        ))
    }

    @Test
    func normalizesNeverToNoFailures() throws {
        let checked = try Ginger.TypeChecker.checkBuiltinSignature(.init(
            name: "getValue", parameterTypes: [], returnType: "Int", failures: ["Never"]
        ))
        #expect(checked.failures.isEmpty)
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

    @Test
    func resolvesEachDivisionFailure() throws {
        let zero = try divSignature(["DivisionByZero"])
        let indeterminate = try divSignature(["Indeterminate"])
        #expect(zero.failures == [.divisionByZero])
        #expect(indeterminate.failures == [.indeterminate])
        #expect(zero != indeterminate)
    }

    @Test
    func ignoresFailureOrderButNotMembership() throws {
        let forward = try divSignature(["DivisionByZero", "Indeterminate"])
        let reverse = try divSignature(["Indeterminate", "DivisionByZero"])
        let subset = try divSignature(["DivisionByZero"])
        let other = try divSignature(["DivisionByZero", "IntegerOverflow"])
        let expected: Set<Ginger.Failure> = [.divisionByZero, .indeterminate]
        #expect(forward.failures == expected)
        #expect(forward == reverse)
        #expect(forward != subset)
        #expect(forward != other)
    }

    @Test
    func preservesParameterOrder() throws {
        let names = ["DivisionByZero", "Indeterminate"]
        let first = try divSignature(names, parameters: ["Int", "Float"])
        let second = try divSignature(names, parameters: ["Float", "Int"])
        #expect(first != second)
    }

    @Test(arguments: ["DivisionByZero", "Indeterminate"])
    func rejectsNonAdjacentDuplicate(_ name: String) {
        #expect(throws: Ginger.TypeCheckError.duplicateFailure(name)) {
            try divSignature([name, "IntegerOverflow", name])
        }
    }

    @Test(arguments: [
        ["Never", "DivisionByZero"], ["Indeterminate", "Never"],
        ["DivisionByZero", "Never", "Indeterminate"], ["Never", "Never"]
    ])
    func rejectsNeverInAList(_ names: [String]) {
        #expect(throws: Ginger.TypeCheckError.neverMustBeAlone) {
            try divSignature(names)
        }
    }

    @Test(arguments: ["DivisionByZero, Indeterminate", "Indeterminate, DivisionByZero"])
    func carriesDivContractToCall(_ names: String) throws {
        let source = """
        builtin sig div(Int, Int) -> Float { failures { \(names) } }
        var x: Float = div(3, 2)
        """
        let tokens = try Ginger.Lexer.tokenize(source)
        let program = try Ginger.Parser.parseProgram(tokens)
        let checked = try Ginger.TypeChecker.check(program)
        let statement = try #require(checked.statements.first)
        guard case let .variableDeclaration(_, .functionCall(signature, _)) = statement else {
            Issue.record("Expected a checked div call")
            return
        }
        #expect(signature == .init(
            name: "div", parameterTypes: [.int, .int], returnType: .float,
            failures: [.divisionByZero, .indeterminate]
        ))
    }

    @Test
    func preservesDuplicateUntilTypeChecking() throws {
        let source = "builtin sig div(Int, Int) -> Float { failures { Indeterminate, DivisionByZero, Indeterminate } }"
        let tokens = try Ginger.Lexer.tokenize(source)
        let statement = try Ginger.Parser.parseStatement(tokens)
        guard case let .builtinSignature(signature) = statement else {
            Issue.record("Expected an unchecked builtin signature")
            return
        }
        #expect(signature.failures == ["Indeterminate", "DivisionByZero", "Indeterminate"])
        #expect(throws: Ginger.TypeCheckError.duplicateFailure("Indeterminate")) {
            try Ginger.TypeChecker.checkBuiltinSignature(signature)
        }
    }
}

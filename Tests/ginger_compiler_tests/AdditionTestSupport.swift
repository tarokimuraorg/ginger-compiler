@testable import ginger_compiler

func registryWithAdd() throws -> Ginger.FunctionRegistry {
    var registry = Ginger.FunctionRegistry()
    try registry.register(Ginger.TypeChecker.checkBuiltinSignature(.init(
        name: "add", parameterTypes: ["Int", "Int"], returnType: "Int", failures: ["IntegerOverflow"]
    )))
    return registry
}

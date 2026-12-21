import Foundation

@main
struct GingerCompiler {
    static func main() throws {
        
        guard CommandLine.arguments.count == 2 else {
            let message = "Usage: gingerc <source.ginger>\n"
            FileHandle.standardError.write(Data(message.utf8))
            exit(EXIT_FAILURE)
        }

        let sourcePath = CommandLine.arguments[1]
        let sourceURL = URL(fileURLWithPath: sourcePath)

        let source = try String(
            contentsOf: sourceURL,
            encoding: .utf8
        )

        let tokens = try Ginger.Lexer.tokenize(source)
        let statement = try Parser.parseStatement(tokens)

        let checkedStatement = try TypeChecker.check(statement)

        let outputURL = sourceURL
            .deletingPathExtension()
            .appendingPathExtension("ll")

        try LLVMIRGenerator.write(checkedStatement, to: outputURL)

        print("Generated: \(outputURL.path)")
    }
}

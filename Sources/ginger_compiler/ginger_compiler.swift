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
        
        guard sourceURL.pathExtension == "ginger" else {
            let message = "Error: Expected a .ginger source file.\n"
            FileHandle.standardError.write(Data(message.utf8))
            exit(EXIT_FAILURE)
        }

        let outputURL = sourceURL
            .deletingPathExtension()
            .appendingPathExtension("ll")

        guard sourceURL.standardizedFileURL != outputURL.standardizedFileURL else {
            let message = "Error: Input and output files must be different.\n"
            FileHandle.standardError.write(Data(message.utf8))
            exit(EXIT_FAILURE)
        }
        
//        guard sourceURL.pathExtension.lowercased() != "ll",
//              sourceURL.standardizedFileURL != outputURL.standardizedFileURL else {
//            let message = "Error: Input and output files must be different.\n"
//            FileHandle.standardError.write(Data(message.utf8))
//            exit(EXIT_FAILURE)
//        }

        let source = try String(
            contentsOf: sourceURL,
            encoding: .utf8
        )

        let tokens = try Ginger.Lexer.tokenize(source)
        let statement = try Parser.parseStatement(tokens)

        let checkedStatement = try TypeChecker.check(statement)

        try LLVMIRGenerator.write(checkedStatement, to: outputURL)

        print("Generated: \(outputURL.path)")
    }
}

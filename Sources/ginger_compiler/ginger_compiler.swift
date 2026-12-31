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

        let source = try String(
            contentsOf: sourceURL,
            encoding: .utf8
        )

        let tokens = try Ginger.Lexer.tokenize(source)
        let program = try Ginger.Parser.parseProgram(tokens)

        let checkedProgram = try Ginger.TypeChecker.check(program)
        let irProgram = try Ginger.IR.Generator.generate(checkedProgram)

        try LLVMIRGenerator.write(irProgram, to: outputURL)

        print("Generated: \(outputURL.path)")
    }
}

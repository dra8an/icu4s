// A SwiftPM command for the data tool:
//     swift package --allow-writing-to-package-directory icu-data update
//     swift package --allow-writing-to-package-directory icu-data check
// The plugin compiles the package and then runs the tool on the object files.

import Foundation
import PackagePlugin

@main
struct ICUDataCommand: CommandPlugin {
    func performCommand(context: PluginContext, arguments: [String]) async throws {
        let command = arguments.first ?? "update"
        guard let dataTarget = context.package.targets.first(where: { $0.name.hasSuffix("ICUData") }) else {
            throw PluginError("the package has no data target (a target with a name that ends in ICUData)")
        }
        // The link can fail when the data is not up to date. The object files are what the tool reads.
        let build = try packageManager.build(.all(includingTests: false), parameters: .init(configuration: .debug, logging: .concise))
        print("icu-data plugin: the build \(build.succeeded ? "succeeded" : "did not link; reading its object files")")

        let tool = try context.tool(named: "icu4s-data")
        let process = Process()
        process.executableURL = tool.url
        process.arguments = [
            command,
            "--package", context.package.directoryURL.path,
            "--data-target", dataTarget.name,
            "--objects", context.package.directoryURL.appending(path: ".build").path,
        ]
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 { throw PluginError("the data tool stopped with code \(process.terminationStatus)") }
    }
}

struct PluginError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

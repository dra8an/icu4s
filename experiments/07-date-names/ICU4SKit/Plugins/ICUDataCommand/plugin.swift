// A SwiftPM command for the data tool:
//     swift package --allow-writing-to-package-directory icu-data update
//     swift package icu-data check
// The plugin compiles the package and then runs the tool on the object files.

import Foundation
import PackagePlugin

@main
struct ICUDataCommand: CommandPlugin {
    func performCommand(context: PluginContext, arguments: [String]) async throws {
        let command = arguments.first ?? "update"
        guard let kit = context.package.dependencies.map(\.package).first(where: { $0.displayName == "ICU4SKit" }) else {
            throw PluginError("the package does not depend on ICU4SKit")
        }
        guard let dataTarget = context.package.targets.first(where: { $0.name.hasSuffix("ICUData") }) else {
            throw PluginError("the package has no data target (a target with a name that ends in ICUData)")
        }
        // The link can fail when the data is not up to date. The object files are what the tool reads.
        let build = try packageManager.build(.all(includingTests: false), parameters: .init(configuration: .debug, logging: .concise))
        print("icu-data plugin: the build \(build.succeeded ? "succeeded" : "did not link; reading its object files")")

        let python = try context.tool(named: "python3")
        let process = Process()
        process.executableURL = python.url
        process.arguments = [
            "-I", "-B", kit.directoryURL.appending(path: "../tools/icu_data.py").path, command,
            "--package", context.package.directoryURL.path,
            "--data-target", dataTarget.name,
            "--pack", kit.directoryURL.appending(path: "Data/full.pack").path,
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

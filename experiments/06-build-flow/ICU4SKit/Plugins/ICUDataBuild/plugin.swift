// A SwiftPM build plugin for the data target of an app. Before each build it writes the
// data files of the manifest of the package. With it, the generated data is not in the
// source folder of the app: only the manifest is.

import Foundation
import PackagePlugin

@main
struct ICUDataBuild: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) async throws -> [Command] {
        guard let kit = context.package.dependencies.map(\.package).first(where: { $0.displayName == "ICU4SKit" }) else {
            throw PluginError("the package does not depend on ICU4SKit")
        }
        let output = context.pluginWorkDirectoryURL.appending(path: "generated")
        return [
            .prebuildCommand(
                displayName: "ICU data of the manifest for \(target.name)",
                executable: URL(fileURLWithPath: "/usr/bin/python3"),   // a build plugin cannot look up a system tool by name
                arguments: [
                    "-I", "-B", kit.directoryURL.appending(path: "../tools/icu_data.py").path, "emit",
                    "--package", context.package.directoryURL.path,
                    "--data-target", target.name,
                    "--pack", kit.directoryURL.appending(path: "Data/full.pack").path,
                    "--out", output.path,
                ],
                outputFilesDirectory: output
            ),
        ]
    }
}

struct PluginError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

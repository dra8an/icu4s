// The tool of an app developer. See Sources/ICU4SDataKit/Tool.swift.

import Foundation
import ICU4SDataKit

// The full data of the checkout that this tool was built from: <checkout>/Data/full.pack.
let checkout = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
exit(Tool.main(Array(CommandLine.arguments.dropFirst()), defaultPack: checkout.appendingPathComponent("Data/full.pack").path))

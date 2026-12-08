// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Runs the bundled `mtm` client. Arguments are passed one by one, never
/// through a shell. `--yes` is added only when this call was allowed.
///
/// The file is `mtm-cli`, not `mtm`. The app executable is `MTM`, and on a
/// case-insensitive volume those two names are the same file.
enum AgentMTMTool {
    static func executableURL(bundle: Bundle = .main) -> URL? {
        bundle.executableURL?
            .deletingLastPathComponent()
            .appendingPathComponent("mtm-cli")
    }

    static func run(arguments: [String],
                    confirm: Bool,
                    executable: URL,
                    bundleID: String,
                    timeout: TimeInterval = 20) -> String {
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            return AgentSupport.failureJSON(id: arguments.first ?? "", code: "failed",
                                            message: "The mtm command is not in the app.")
        }
        let process = Process()
        process.executableURL = executable
        process.arguments = AgentSupport.invocationArguments(
            bundleID: bundleID, plan: arguments, confirm: confirm)
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        do {
            try process.run()
        } catch {
            return AgentSupport.failureJSON(id: arguments.first ?? "", code: "failed",
                                            message: "The mtm command did not start.")
        }
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        if process.isRunning {
            process.terminate()
            return AgentSupport.failureJSON(id: arguments.first ?? "", code: "failed",
                                            message: "The mtm command did not finish.")
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let text = String(data: data, encoding: .utf8)?
            .split(whereSeparator: \.isNewline)
            .last
            .map(String.init) ?? ""
        guard !text.isEmpty else {
            return AgentSupport.failureJSON(id: arguments.first ?? "", code: "failed",
                                            message: "The mtm command returned nothing.")
        }
        return text
    }
}

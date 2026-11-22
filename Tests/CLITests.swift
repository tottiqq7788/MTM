// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum CLITests {
    static func run(_ suite: TestSuite) {
        let known = Set(AppFeature.allCases.map(\.rawValue))
        suite.expect(CLICommandID.allCases.count == Set(CLICommandID.allCases.map(\.rawValue)).count,
                     "command ids are unique")
        for command in CLICommandID.allCases {
            let spec = command.spec
            suite.expect(!spec.summary.isEmpty, "\(command.rawValue) has a summary")
            for feature in spec.features {
                suite.expect(known.contains(feature),
                             "\(command.rawValue) names an unknown feature \(feature)")
            }
            switch spec.kind {
            case .query, .open, .toggle:
                suite.expect(spec.confirmation == .never,
                             "\(command.rawValue) does not ask for confirmation")
            case .action:
                suite.expect(spec.confirmation == .never || command == .powerPerform,
                             "\(command.rawValue) is an ordinary action")
            case .destructive:
                suite.expect(spec.confirmation == .always,
                             "\(command.rawValue) requires confirmation")
            }
        }
        suite.expect(CLICommandID.processKill.needsConfirmation(args: [:], confirmed: false),
                     "kill waits for --yes")
        suite.expect(!CLICommandID.processKill.needsConfirmation(args: [:], confirmed: true),
                     "--yes covers one kill call")
        suite.expect(!CLICommandID.powerPerform.needsConfirmation(
            args: ["action": .string("sleep")], confirmed: false),
                     "sleep does not ask again")
        suite.expect(CLICommandID.powerPerform.needsConfirmation(
            args: ["action": .string("restart")], confirmed: false),
                     "restart waits for --yes")
        suite.expect(CLICommandID.powerPerform.needsConfirmation(args: [:], confirmed: false),
                     "a power command without an action waits for --yes")

        suite.expect(CLIErrorCode.usage.exitCode == 1, "usage exits 1")
        suite.expect(CLIErrorCode.appNotRunning.exitCode == 2, "a missing app exits 2")
        suite.expect(CLIErrorCode.featureUnavailable.exitCode == 3, "a missing feature exits 3")
        suite.expect(CLIErrorCode.permissionRequired.exitCode == 4, "a missing permission exits 4")
        suite.expect(CLIErrorCode.needsConfirmation.exitCode == 5, "confirmation exits 5")
        suite.expect(CLIErrorCode.notHeadless.exitCode == 6, "a UI-only result exits 6")
        suite.expect(CLIErrorCode.failed.exitCode == 7, "failure exits 7")
        suite.expect(CLIResponse.success("ping").exitCode == 0, "success exits 0")

        suite.expect(CLIPeer.accept(peerUID: 501, currentUID: 501), "the same user is accepted")
        suite.expect(!CLIPeer.accept(peerUID: 0, currentUID: 501), "another user is refused")

        let socket = CLISocket.fileURL(bundleID: "com.mtm.app.dev")
        suite.expect(socket?.lastPathComponent == CLISocket.fileName, "the socket file has a stable name")
        suite.expect(CLISocket.prepareAddress("/tmp/mtm.sock") != nil, "a short socket path fits")
        suite.expect(CLISocket.prepareAddress(String(repeating: "a", count: 200)) == nil,
                     "an overlong socket path is refused")

        let invocation = CLIInvocation.parse([
            "--bundle-id", "com.mtm.app.dev",
            "feature.set", "feature=shelf", "enabled=false", "--yes",
        ])
        suite.expect(invocation.error == nil, "a normal invocation parses")
        suite.expect(invocation.command == .featureSet, "the command is feature.set")
        suite.expect(invocation.bundleID == "com.mtm.app.dev", "the bundle id is kept")
        suite.expect(invocation.confirm, "--yes is kept")
        suite.expect(invocation.args["feature"]?.stringValue == "shelf", "feature is shelf")
        suite.expect(invocation.args["enabled"]?.boolValue == false, "enabled is false")

        let unknown = CLIInvocation.parse(["not-a-command"])
        suite.expect(unknown.command == nil && unknown.error != nil, "an unknown command is rejected")
        let missing = CLIInvocation.parse([])
        suite.expect(missing.error != nil, "a bare invocation asks for a command")

        let request = CLIRequest(id: "feature.set",
                                 args: ["enabled": .bool(true), "feature": .string("shelf")],
                                 confirm: false)
        let encoded = CLICodec.encode(request)
        let decoded = CLICodec.decodeRequest(encoded)
        suite.expect(decoded == request, "a request survives JSON")
        let response = CLIResponse.failure("process.kill", .needsConfirmation, "Repeat it with --yes.")
        let responseData = CLICodec.encode(response)
        suite.expect(CLICodec.decodeResponse(responseData) == response, "a refusal survives JSON")
        let line = CLICodec.responseLine(response)
        suite.expect(!line.contains("\n"), "a response is one line")
        suite.expect(line.contains("needs_confirmation"), "the refusal uses the stable code")

        if case .object(let catalog) = CLICodec.catalog(),
           case .array(let commands)? = catalog["commands"] {
            suite.expect(commands.count == CLICommandID.allCases.count,
                         "the catalog lists every command")
        } else {
            suite.expect(false, "the catalog is an object of commands")
        }
    }
}

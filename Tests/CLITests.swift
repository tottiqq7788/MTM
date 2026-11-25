// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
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
        let agent = CLICommandID.openAgent.spec
        suite.expect(CLICommandID.openAgent.rawValue == "open.agent"
                     && agent.kind == .open
                     && agent.features == ["agent"]
                     && agent.confirmation == .never,
                     "open.agent opens the installed agent and never confirms")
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
        suite.expect(CLICommandID.todoFinish.needsConfirmation(args: [:], confirmed: false),
                     "finishing the day waits for --yes")
        suite.expect(!CLICommandID.todoFinish.needsConfirmation(args: [:], confirmed: true),
                     "--yes covers one finish call")
        suite.expect(CLICommandID.todoTagDelete.needsConfirmation(
            args: ["id": .string("00000000-0000-0000-0000-000000000000")], confirmed: false),
                     "deleting a tag waits for --yes")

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
            suite.expect(commands.allSatisfy { command in
                if case .object(let row) = command { return row["choices"] == nil }
                return false
            }, "a catalog without closed values omits choices")
        } else {
            suite.expect(false, "the catalog is an object of commands")
        }

        if case .object(let catalog) = CLICodec.catalog(choices: ["window.layout": ["leftHalf", "restore"]]),
           case .array(let commands)? = catalog["commands"] {
            let layout = commands.compactMap { command -> [String: CLIValue]? in
                guard case .object(let row) = command, row["id"]?.stringValue == "window.layout" else { return nil }
                return row
            }
            suite.expect(layout.count == 1, "choices attach to the named command")
            if case .array(let choices)? = layout.first?["choices"] {
            suite.expect(choices.count == 2 && choices.compactMap(\.stringValue) == ["leftHalf", "restore"],
                         "choices keep the supplied order")
            } else {
                suite.expect(false, "window.layout publishes its choices")
            }
        } else {
            suite.expect(false, "a catalog with choices is still an object")
        }

        let pageNames = SettingsPage.allCases.map(\.cliName)
        suite.expect(Set(pageNames).count == pageNames.count, "settings page CLI names are unique")
        suite.expect(pageNames.allSatisfy { SettingsPage(cliName: $0) != nil },
                     "every settings page can be opened by its CLI name")
        suite.expect(SettingsPage(cliName: "not-a-page") == nil, "an unknown settings page is refused")
        for page in SettingsPage.allCases {
            suite.expect(SettingsPage(cliName: page.cliName) == page,
                         "\(page.cliName) round-trips to the same settings page")
        }

        var pair: (Int32, Int32) = (0, 0)
        let opened = withUnsafeMutablePointer(to: &pair) { pointer -> Int32 in
            pointer.withMemoryRebound(to: Int32.self, capacity: 2) { raw in
                socketpair(AF_UNIX, SOCK_STREAM, 0, raw)
            }
        }
        suite.expect(opened == 0, "a socket pair is available for frame tests")
        if opened == 0 {
            defer {
                close(pair.0)
                close(pair.1)
            }
            CLIChannel.disableSigpipe(pair.0)
            CLIChannel.disableSigpipe(pair.1)
            suite.expect(CLIChannel.sigpipeIsDisabled(pair.0), "a CLI socket does not raise SIGPIPE")
            let payload = Data("{\"ok\":true}".utf8)
            suite.expect(CLIChannel.writeFrame(pair.0, payload: payload), "a frame is written")
            suite.expect(CLIChannel.readFrame(pair.1) == payload, "a frame comes back unchanged")
            suite.expect(!CLIChannel.writeFrame(pair.0, payload: Data()), "an empty frame is refused")
            suite.expect(!CLIChannel.writeFrame(pair.0, payload: Data("a\nb".utf8)),
                         "a payload that already contains a newline is refused")
            let oversized = Data(repeating: 0x61, count: 64)
            suite.expect(CLIChannel.writeFrame(pair.0, payload: oversized), "an oversized payload can be written")
            suite.expect(CLIChannel.readFrame(pair.1, maxBytes: 32) == nil, "a frame past the size cap is refused")
        }
    }
}

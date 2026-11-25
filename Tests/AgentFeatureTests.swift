// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation
import Security

enum AgentFeatureTests {
    static func run(_ suite: TestSuite) {
        arguments(suite)
        providers(suite)
        confirmation(suite)
        limits(suite)
        history(suite)
        keychain(suite)
        catalog(suite)
        connection(suite)
    }

    private static func arguments(_ suite: TestSuite) {
        let allowed: Set<String> = ["audio.volume.set", "todo.add", "trash.empty", "open.agent"]
        switch AgentSupport.plan(command: "audio.volume.set",
                                 args: ["percent": .int(30)],
                                 allowed: allowed) {
        case .arguments(let values):
            suite.expect(values == ["audio.volume.set", "percent=30"],
                         "a number argument becomes one key=value token")
        case .rejected:
            suite.expect(false, "a catalog command with a plain argument is accepted")
        }
        switch AgentSupport.plan(command: "todo.add",
                                 args: ["title": .string("--yes"), "tags": .array([.string("a"), .string("b")])],
                                 allowed: allowed) {
        case .arguments(let values):
            suite.expect(values == ["todo.add", "tags=a,b", "title=--yes"],
                         "a switch written as a value stays a value, and lists join with commas")
            let invoked = AgentSupport.invocationArguments(bundleID: "com.mtm.app", plan: values, confirm: false)
            suite.expect(!invoked.contains("--yes") && invoked.contains("title=--yes"),
                         "the runner does not promote a value that looks like --yes")
        case .rejected:
            suite.expect(false, "text that looks like a switch is still an argument value")
        }
        if case .rejected(let json) = AgentSupport.plan(command: "todo.add",
                                                       args: ["--yes": .bool(true)],
                                                       allowed: allowed) {
            suite.expect(json.contains("\"code\":\"usage\""), "a switch cannot be an argument name")
        } else {
            suite.expect(false, "a switch cannot be an argument name")
        }
        if case .rejected = AgentSupport.plan(command: "open.agent", args: [:], allowed: allowed) {
            suite.expect(true, "the agent cannot open itself")
        } else {
            suite.expect(false, "the agent cannot open itself")
        }
        if case .rejected = AgentSupport.plan(command: "not.a.command", args: [:], allowed: allowed) {
            suite.expect(true, "a command outside the catalog is refused")
        } else {
            suite.expect(false, "a command outside the catalog is refused")
        }
        let plain = AgentSupport.invocationArguments(
            bundleID: "com.mtm.app", plan: ["trash.empty"], confirm: false)
        let allowedOnce = AgentSupport.invocationArguments(
            bundleID: "com.mtm.app", plan: ["trash.empty"], confirm: true)
        suite.expect(plain == ["--bundle-id", "com.mtm.app", "trash.empty"],
                     "a first call carries the bundle id and no confirmation flag")
        suite.expect(allowedOnce.filter { $0 == "--yes" }.count == 1
                     && allowedOnce.firstIndex(of: "--yes")! < allowedOnce.firstIndex(of: "trash.empty")!,
                     "allowing a call inserts one --yes before the command")
        let spec = CLICommandID.openAgent.spec
        suite.expect(spec.kind == .open && spec.confirmation == .never && spec.features == ["agent"],
                     "open.agent opens the installed agent and does not ask for confirmation")
        suite.expect(!AppFeature.agent.installedByDefault && AppFeature.agent.isBeta
                     && AppFeature.agent.group == .tools && AppFeature.agent.permissions.isEmpty
                     && AppFeature.agent.enabledKeys == [DefaultsKey.agentEnabled]
                     && FeaturePreset.allCases.allSatisfy { !$0.features.contains(.agent) },
                     "agent stays opt-in, out of the first-run presets, and holds no extra permission")
        suite.expect(GlobalShortcutRole.agent.feature == .agent
                     && GlobalShortcutRole.agent.requiredEnableKeys == [
                        DefaultsKey.agentEnabled, DefaultsKey.agentShortcutEnabled,
                     ]
                     && GlobalShortcutRole.agent.defaultShortcut == .agentDefault,
                     "the agent shortcut follows the feature switch and its own shortcut switch")
    }

    private static func providers(_ suite: TestSuite) {
        let deepseek = AgentProvider.resolvedEndpoint(provider: "deepseek", customURL: "https://evil.example/v1")
        suite.expect(deepseek == "https://api.deepseek.com/v1"
                     && AgentProvider.deepseek.fixedEndpoint == deepseek,
                     "a named provider keeps its own address and ignores a typed one")
        suite.expect(AgentProvider.resolvedEndpoint(provider: "custom", customURL: "https://example.com/v1")
                     == "https://example.com/v1"
                     && AgentProvider.resolvedEndpoint(provider: "nope", customURL: "http://127.0.0.1:9/v1")
                     == "http://127.0.0.1:9/v1",
                     "custom and an unknown provider use the typed address")
        suite.expect(AgentProvider.allCases.filter { $0 != .custom }.allSatisfy { $0.fixedEndpoint != nil }
                     && AgentProvider.custom.fixedEndpoint == nil,
                     "only custom has no fixed address")
        let local = AgentSupport.chatURL(from: AgentProvider.ollama.fixedEndpoint ?? "")
        suite.expect(local?.host == "127.0.0.1" && local?.scheme == "http",
                     "the local provider stays on this Mac")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.agentProvider] as? String == AgentProvider.custom.rawValue
                     && Defaults.registeredDefaults[DefaultsKey.agentRequireConfirmation] as? Bool == true
                     && Defaults.registeredDefaults[DefaultsKey.agentWindowPinned] as? Bool == false,
                     "a new install asks for confirmation, opens a normal window, and does not pick a provider")
        let quiet = AgentSupport.systemPrompt(catalogPrompt: "catalog", instructions: "", asksConfirmation: false)
        suite.expect(!quiet.contains("the app asks the person") && quiet.contains("turned confirmation off"),
                     "turning confirmation off tells the model the app will run the command")
    }

    private static func confirmation(_ suite: TestSuite) {
        let needs = AgentSupport.failureJSON(id: "trash.empty", code: "needs_confirmation",
                                             message: "Repeat this command with --yes.")
        suite.expect(AgentSupport.needsConfirmation(needs) && !AgentSupport.succeeded(needs),
                     "a confirmation result is recognized before anything runs")
        var calls: [(confirm: Bool, arguments: [String])] = []
        let allowed = AgentLoop.run(
            history: [],
            userText: "Empty the Trash.",
            catalogPrompt: "trash.empty",
            instructions: "",
            allowed: ["trash.empty"],
            summaries: ["trash.empty": "Empties the Trash."],
            maxToolCalls: 5,
            model: script(steps: ["trash.empty"], answer: "done"),
            tool: { arguments, confirm in
                calls.append((confirm, arguments))
                return confirm ? "{\"id\":\"trash.empty\",\"ok\":true}" : needs
            },
            confirm: { _, _, _ in .allow },
            isCancelled: { false })
        suite.expect(calls.count == 2 && calls[0].confirm == false && calls[1].confirm == true,
                     "the command runs once without --yes, then again only after it is allowed")
        suite.expect(allowed.reply == "done" && allowed.messages.contains { $0.content?.contains("\"ok\":true") == true },
                     "the allowed result is what the model sees")

        calls.removeAll()
        let declined = AgentLoop.run(
            history: [],
            userText: "Empty the Trash.",
            catalogPrompt: "trash.empty",
            instructions: "",
            allowed: ["trash.empty"],
            summaries: [:],
            maxToolCalls: 5,
            model: script(steps: ["trash.empty"], answer: "I did not empty it."),
            tool: { arguments, confirm in
                calls.append((confirm, arguments))
                return needs
            },
            confirm: { _, _, _ in .decline },
            isCancelled: { false })
        suite.expect(calls.count == 1 && calls[0].confirm == false
                     && declined.messages.contains { $0.content?.contains("user_declined") == true }
                     && declined.reply == "I did not empty it.",
                     "declining returns user_declined to the loop and does not run the command")

        calls.removeAll()
        let timedOut = AgentLoop.run(
            history: [],
            userText: "Empty the Trash.",
            catalogPrompt: "trash.empty",
            instructions: "",
            allowed: ["trash.empty"],
            summaries: [:],
            maxToolCalls: 5,
            model: script(steps: ["trash.empty"], answer: "It timed out."),
            tool: { arguments, confirm in
                calls.append((confirm, arguments))
                return needs
            },
            confirm: { _, _, _ in .timeout },
            isCancelled: { false })
        suite.expect(calls.count == 1
                     && timedOut.messages.contains { $0.content?.contains("confirmation_timeout") == true },
                     "a timeout is a tool result, not a second execution")

        calls.removeAll()
        var asked = 0
        let direct = AgentLoop.run(
            history: [],
            userText: "Empty the Trash.",
            catalogPrompt: "trash.empty",
            instructions: "",
            allowed: ["trash.empty"],
            summaries: [:],
            maxToolCalls: 5,
            requireConfirmation: false,
            model: script(steps: ["trash.empty"], answer: "Emptied."),
            tool: { _, confirm in
                calls.append((confirm, []))
                return confirm ? "{\"id\":\"trash.empty\",\"ok\":true}" : needs
            },
            confirm: { _, _, _ in
                asked += 1
                return .decline
            },
            isCancelled: { false })
        suite.expect(asked == 0 && calls.count == 2 && calls[0].confirm == false && calls[1].confirm == true
                     && direct.reply == "Emptied.",
                     "with confirmation off, the loop adds --yes itself and does not ask")

        var rejectedCalls = 0
        let rejected = AgentLoop.run(
            history: [],
            userText: "Open yourself.",
            catalogPrompt: "open.agent",
            instructions: "",
            allowed: ["open.agent", "ping"],
            summaries: [:],
            maxToolCalls: 3,
            model: script(steps: ["open.agent"], answer: "I cannot."),
            tool: { _, _ in
                rejectedCalls += 1
                return "{\"ok\":true}"
            },
            confirm: { _, _, _ in .allow },
            isCancelled: { false })
        suite.expect(rejectedCalls == 0 && rejected.messages.contains { $0.content?.contains("\"code\":\"usage\"") == true },
                     "open.agent never reaches the command runner")
    }

    private static func limits(_ suite: TestSuite) {
        var modelCalls = 0
        let capped = AgentLoop.run(
            history: [],
            userText: "Keep going.",
            catalogPrompt: "ping",
            instructions: "",
            allowed: ["ping"],
            summaries: [:],
            maxToolCalls: 2,
            model: { _ in
                modelCalls += 1
                return .reply(AgentModelReply(
                    content: nil,
                    calls: [AgentWireCall(id: "\(modelCalls)", command: "ping", arguments: [:])]))
            },
            tool: { _, _ in "{\"ok\":true}" },
            confirm: { _, _, _ in .allow },
            isCancelled: { false })
        suite.expect(modelCalls == 2 && capped.reply == "Stopped after 2 tool calls." && capped.stopped,
                     "the loop stops when the tool-call limit is reached and does not ask the model again")

        modelCalls = 0
        var steps = 0
        let stopped = AgentLoop.run(
            history: [],
            userText: "Stop.",
            catalogPrompt: "ping",
            instructions: "",
            allowed: ["ping"],
            summaries: [:],
            maxToolCalls: 5,
            model: { _ in
                modelCalls += 1
                return .reply(AgentModelReply(
                    content: nil,
                    calls: [AgentWireCall(id: "stop", command: "ping", arguments: [:])]))
            },
            tool: { _, _ in "{\"ok\":true}" },
            confirm: { _, _, _ in .allow },
            isCancelled: { steps > 0 },
            onEvent: { event in
                if case .step = event { steps += 1 }
            })
        suite.expect(modelCalls == 1 && steps == 1 && stopped.stopped && stopped.reply.isEmpty,
                     "stopping after a step cancels the next model request")
        suite.expect(AgentSupport.sanitizedMaxToolCalls(0) == 1
                     && AgentSupport.sanitizedMaxToolCalls(99) == 50
                     && AgentSupport.sanitizedConfirmationSeconds(1) == 5
                     && AgentSupport.sanitizedConfirmationSeconds(999) == 300,
                     "tool-call and confirmation limits stay inside their ranges")
    }

    private static func history(_ suite: TestSuite) {
        let secret = "SECRET-CLIP-BODY"
        let container = FileManager.default.temporaryDirectory
            .appendingPathComponent("mtm-agent-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: container) }
        let call = AgentWireCall(id: "clip", command: "clipboard.read", arguments: [:])
        let tool = AgentWireMessage.tool(
            id: "clip",
            content: "{\"data\":{\"text\":\"\(secret)\"},\"id\":\"clipboard.read\",\"ok\":true}")
        let original = AgentSession(
            id: UUID(),
            title: "clip",
            updatedAt: Date(),
            messages: [.user("Read the clipboard."), .assistant(nil, calls: [call]), tool])
        suite.expect(AgentHistoryStore.save(original, container: container), "a session can be saved")
        let url = AgentHistoryStore.directory(in: container)
            .appendingPathComponent(original.id.uuidString + ".json")
        let stored = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        suite.expect(stored.contains(AgentLimits.clipboardPlaceholder) && !stored.contains(secret),
                     "clipboard text is replaced before the session is written")
        suite.expect(original.messages.contains { $0.content?.contains(secret) == true },
                     "the in-memory session keeps the clipboard text")
        suite.expect(AgentHistoryStore.fileMode(container: container, id: original.id) == 0o600,
                     "a saved session is readable only by this account")
        let loaded = AgentHistoryStore.load(original.id, container: container)
        suite.expect(loaded?.messages.contains { $0.content?.contains(secret) == true } == false,
                     "reading the saved session does not bring the clipboard text back")
        let other = AgentSession(id: UUID(), title: "other", updatedAt: Date(), messages: [.user("hi")])
        AgentHistoryStore.save(other, container: container)
        AgentHistoryStore.delete(other.id, container: container)
        suite.expect(AgentHistoryStore.load(other.id, container: container) == nil
                     && AgentHistoryStore.load(original.id, container: container) != nil,
                     "deleting one session leaves the others")
        AgentHistoryStore.clear(container: container)
        let left = (try? FileManager.default.contentsOfDirectory(at: AgentHistoryStore.directory(in: container),
                                                                 includingPropertiesForKeys: nil)) ?? []
        suite.expect(left.filter { $0.pathExtension == "json" }.isEmpty, "clearing removes every saved session")
    }

    private static func keychain(_ suite: TestSuite) {
        let query = AgentKeychain.query(service: AgentKeychain.serviceName(bundleID: "com.mtm.app"))
        suite.expect(query[kSecClass as String] as? String == kSecClassGenericPassword as String
                     && query[kSecAttrAccount as String] as? String == AgentKeychain.account
                     && query[kSecAttrService as String] as? String == "com.mtm.app.agent",
                     "the API key is one keychain item")
        let source = (try? String(contentsOfFile: "Sources/MTM/Services/Agent/AgentKeychain.swift",
                                  encoding: .utf8)) ?? ""
        suite.expect(!source.contains("UserDefaults.standard"),
                     "the keychain store does not read or write UserDefaults")
        suite.expect(!SettingsBackupSupport.exportKeys().contains(AgentKeychain.account)
                     && !SettingsBackupSupport.exportKeys().contains { $0.localizedCaseInsensitiveContains("apikey") },
                     "settings backup does not include the API key")
        let body = String(data: AgentSupport.requestBody(model: "demo", messages: [.user("hello")]),
                          encoding: .utf8) ?? ""
        suite.expect(body.contains("\"mtm\"") && !body.contains("sk-test-secret")
                     && AgentSupport.authorizationHeader(apiKey: "sk-test-secret") == "Bearer sk-test-secret",
                     "the API key is a header, not part of the request body")
    }

    private static func catalog(_ suite: TestSuite) {
        let json = """
        {"data":{"commands":[{"arguments":"","confirmation":"never","id":"ping","kind":"query","summary":"pong"},{"arguments":"","confirmation":"never","id":"open.agent","kind":"open","summary":"opens"}]},"id":"capabilities","ok":true}
        """
        let parsed = AgentSupport.parseCatalog(json)
        suite.expect(parsed.ids == ["ping"] && !parsed.prompt.contains("open.agent"),
                     "the model catalog omits the command that would open the agent")
        suite.expect(AgentSupport.chatURL(from: "https://api.deepseek.com/v1")?.absoluteString
                     == "https://api.deepseek.com/v1/chat/completions"
                     && AgentSupport.chatURL(from: "https://api.deepseek.com/v1/chat/completions")?.absoluteString
                     == "https://api.deepseek.com/v1/chat/completions"
                     && AgentSupport.chatURL(from: "http://127.0.0.1:11434/v1") != nil
                     && AgentSupport.chatURL(from: "http://localhost:11434") != nil
                     && AgentSupport.chatURL(from: "http://example.com") == nil
                     && AgentSupport.chatURL(from: "http://user:pass@127.0.0.1") == nil
                     && AgentSupport.chatURL(from: "") == nil,
                     "only https, and http on this Mac, can be an agent endpoint")
        let listed = """
        {"data":[{"id":"deepseek-reasoner"},{"id":"deepseek-chat"},{"id":" deepseek-chat "}]}
        """.data(using: .utf8) ?? Data()
        suite.expect(AgentSupport.modelsURL(from: "https://api.deepseek.com/v1")?.absoluteString
                     == "https://api.deepseek.com/v1/models"
                     && AgentSupport.modelsURL(from: "https://api.deepseek.com/v1/chat/completions")?.absoluteString
                     == "https://api.deepseek.com/v1/models"
                     && AgentSupport.modelsURL(from: "http://example.com") == nil
                     && AgentSupport.modelIDs(from: listed) == ["deepseek-chat", "deepseek-reasoner"],
                     "the connection test reads the model list and does not need a model name")
    }

    private static func connection(_ suite: TestSuite) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AgentStoppedURLProtocol.self]
        let client = AgentModelClient(session: URLSession(configuration: configuration))
        AgentStoppedURLProtocol.onStart = { client.cancel() }
        let outcome = client.complete(
            url: URL(string: "https://127.0.0.1/v1/chat/completions")!,
            model: "demo",
            apiKey: "",
            messages: [.user("hi")])
        AgentStoppedURLProtocol.onStart = nil
        if case .failed(let message) = outcome {
            suite.expect(message == "The request was stopped.", "stopping cancels the model request (\(message))")
        } else {
            suite.expect(false, "stopping cancels the model request")
        }
    }

    private static func script(steps: [String], answer: String) -> ([AgentWireMessage]) -> AgentModelOutcome {
        var remaining = steps
        return { _ in
            if remaining.isEmpty {
                return .reply(AgentModelReply(content: answer, calls: []))
            }
            let command = remaining.removeFirst()
            return .reply(AgentModelReply(
                content: nil,
                calls: [AgentWireCall(id: command, command: command, arguments: [:])]))
        }
    }
}

private final class AgentStoppedURLProtocol: URLProtocol {
    static var onStart: (() -> Void)?

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let start = Self.onStart
        DispatchQueue.global(qos: .userInitiated).async {
            start?()
        }
    }

    override func stopLoading() {
        client?.urlProtocol(self, didFailWithError: URLError(.cancelled))
    }
}

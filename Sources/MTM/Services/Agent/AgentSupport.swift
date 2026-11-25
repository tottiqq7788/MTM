// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Values the model may put in one `mtm` tool call. Objects are refused:
/// the CLI only accepts `key=value`.
enum AgentJSONValue: Equatable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([AgentJSONValue])
    case object([String: AgentJSONValue])

    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }
}

extension AgentJSONValue: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .int(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([AgentJSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: AgentJSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported agent value")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}

struct AgentWireCall: Codable, Equatable {
    var id: String
    var command: String
    var arguments: [String: AgentJSONValue]
}

struct AgentWireMessage: Codable, Equatable {
    var role: String
    var content: String?
    var toolCalls: [AgentWireCall]?
    var toolCallID: String?

    static func system(_ text: String) -> AgentWireMessage {
        AgentWireMessage(role: "system", content: text, toolCalls: nil, toolCallID: nil)
    }

    static func user(_ text: String) -> AgentWireMessage {
        AgentWireMessage(role: "user", content: text, toolCalls: nil, toolCallID: nil)
    }

    static func assistant(_ text: String?, calls: [AgentWireCall]) -> AgentWireMessage {
        AgentWireMessage(role: "assistant", content: text, toolCalls: calls.isEmpty ? nil : calls, toolCallID: nil)
    }

    static func tool(id: String, content: String) -> AgentWireMessage {
        AgentWireMessage(role: "tool", content: content, toolCalls: nil, toolCallID: id)
    }
}

enum AgentPlan: Equatable {
    case rejected(String)
    case arguments([String])
}

enum AgentConfirmChoice: Equatable {
    case allow, decline, timeout, stopped
}

enum AgentLimits {
    static let defaultMaxToolCalls = 20
    static let defaultConfirmationSeconds = 60
    static let minToolCalls = 1
    static let maxToolCalls = 50
    static let minConfirmationSeconds = 5
    static let maxConfirmationSeconds = 300
    static let retentionChoices = [7, 30, 90, 365]
    static let clipboardPlaceholder = "[剪贴板正文未保存]"
    static let selfCommand = "open.agent"
}

/// A named provider has one address. Custom is the only choice whose address
/// comes from what the person typed.
enum AgentProvider: String, CaseIterable, Identifiable {
    case deepseek
    case dashscope
    case moonshot
    case zhipu
    case siliconflow
    case openai
    case openrouter
    case groq
    case ollama
    case custom

    enum Script {
        case hans, hant, latin
    }

    static func script(for language: AppLanguage) -> Script {
        switch language {
        case .zhHans: return .hans
        case .zhTW, .zhHK: return .hant
        default: return .latin
        }
    }

    var id: String { rawValue }

    /// `nil` only for custom. Every other address is fixed.
    var fixedEndpoint: String? {
        switch self {
        case .deepseek: return "https://api.deepseek.com/v1"
        case .dashscope: return "https://dashscope.aliyuncs.com/compatible-mode/v1"
        case .moonshot: return "https://api.moonshot.cn/v1"
        case .zhipu: return "https://open.bigmodel.cn/api/paas/v4"
        case .siliconflow: return "https://api.siliconflow.cn/v1"
        case .openai: return "https://api.openai.com/v1"
        case .openrouter: return "https://openrouter.ai/api/v1"
        case .groq: return "https://api.groq.com/openai/v1"
        case .ollama: return "http://127.0.0.1:11434/v1"
        case .custom: return nil
        }
    }

    static func sanitized(_ raw: String?) -> AgentProvider {
        guard let raw, let provider = AgentProvider(rawValue: raw) else { return .custom }
        return provider
    }

    /// Named providers ignore `customURL`. An unknown id is treated as custom.
    static func resolvedEndpoint(provider raw: String?, customURL: String) -> String {
        sanitized(raw).fixedEndpoint ?? customURL
    }

    func title(script: Script, custom: String, local: String) -> String {
        switch self {
        case .custom: return custom
        case .ollama: return local
        case .deepseek: return "DeepSeek"
        case .dashscope:
            switch script {
            case .hans: return "通义千问"
            case .hant: return "通義千問"
            case .latin: return "Qwen"
            }
        case .moonshot: return "Kimi"
        case .zhipu:
            switch script {
            case .hans: return "智谱"
            case .hant: return "智譜"
            case .latin: return "Zhipu"
            }
        case .siliconflow:
            switch script {
            case .hans: return "硅基流动"
            case .hant: return "矽基流動"
            case .latin: return "SiliconFlow"
            }
        case .openai: return "OpenAI"
        case .openrouter: return "OpenRouter"
        case .groq: return "Groq"
        }
    }
}

/// Pure rules shared by the session loop, the tool and the tests.
enum AgentSupport {
    static func sanitizedMaxToolCalls(_ value: Int) -> Int {
        min(max(value, AgentLimits.minToolCalls), AgentLimits.maxToolCalls)
    }

    static func sanitizedConfirmationSeconds(_ value: Int) -> Int {
        min(max(value, AgentLimits.minConfirmationSeconds), AgentLimits.maxConfirmationSeconds)
    }

    static func sanitizedRetentionDays(_ value: Int) -> Int {
        AgentLimits.retentionChoices.contains(value) ? value : 30
    }

    /// `https` anywhere, or `http` only on this Mac. Anything else is refused
    /// before a socket is opened.
    static func chatURL(from base: String) -> URL? {
        guard let raw = validatedBase(base) else { return nil }
        if raw.hasSuffix("/chat/completions") { return URL(string: raw) }
        return URL(string: raw + "/chat/completions")
    }

    /// The model list for the same accepted address. A pasted chat path is
    /// turned into the list path instead of being called with a model name.
    static func modelsURL(from base: String) -> URL? {
        guard let raw = validatedBase(base) else { return nil }
        if raw.hasSuffix("/models") { return URL(string: raw) }
        return URL(string: raw + "/models")
    }

    static func modelIDs(from data: Data) -> [String] {
        guard let json = try? JSONSerialization.jsonObject(with: data) else { return [] }
        let rows: [Any]
        if let object = json as? [String: Any], let listed = object["data"] as? [Any] {
            rows = listed
        } else if let listed = json as? [Any] {
            rows = listed
        } else {
            return []
        }
        var seen = Set<String>()
        var ids: [String] = []
        for row in rows {
            let id: String?
            if let object = row as? [String: Any] {
                id = object["id"] as? String
            } else {
                id = row as? String
            }
            guard let name = id?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { continue }
            if seen.insert(name).inserted { ids.append(name) }
        }
        return ids.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private static func validatedBase(_ base: String) -> String? {
        var raw = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        while raw.hasSuffix("/") { raw.removeLast() }
        let chatSuffix = "/chat/completions"
        if raw.hasSuffix(chatSuffix) {
            raw.removeLast(chatSuffix.count)
            while raw.hasSuffix("/") { raw.removeLast() }
        }
        guard let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased(),
              !host.isEmpty,
              url.user == nil, url.password == nil else { return nil }
        let local = host == "localhost" || host == "127.0.0.1" || host == "::1"
        if scheme == "http" {
            guard local else { return nil }
        } else if scheme != "https" {
            return nil
        }
        return raw
    }

    static func plan(command: String, args: [String: AgentJSONValue], allowed: Set<String>) -> AgentPlan {
        let name = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isCommandName(name) else {
            return .rejected(failureJSON(id: name, code: "usage", message: "That command name is not usable."))
        }
        guard name != AgentLimits.selfCommand else {
            return .rejected(failureJSON(id: name, code: "usage", message: "The agent cannot open itself."))
        }
        guard allowed.contains(name) else {
            return .rejected(failureJSON(id: name, code: "usage", message: "That command is not in the catalog."))
        }
        var rendered: [String] = []
        for key in args.keys.sorted() {
            guard isArgumentName(key) else {
                return .rejected(failureJSON(id: name, code: "usage",
                                             message: "Argument names are plain words. Switches are not accepted."))
            }
            guard let value = render(args[key] ?? .null) else {
                return .rejected(failureJSON(id: name, code: "usage",
                                             message: "Argument \(key) must be text, a number, yes or no, or a list."))
            }
            rendered.append("\(key)=\(value)")
        }
        return .arguments([name] + rendered)
    }

    /// Arguments the `mtm` process receives. `--yes` is inserted only after the
    /// person allows this call. It is never taken from the model's arguments.
    static func invocationArguments(bundleID: String, plan: [String], confirm: Bool) -> [String] {
        var arguments = ["--bundle-id", bundleID]
        if confirm { arguments.append("--yes") }
        arguments.append(contentsOf: plan)
        return arguments
    }

    static func needsConfirmation(_ json: String) -> Bool {
        guard let object = jsonObject(json),
              (object["ok"] as? Bool) == false,
              let error = object["error"] as? [String: Any] else { return false }
        return (error["code"] as? String) == "needs_confirmation"
    }

    static func succeeded(_ json: String) -> Bool {
        (jsonObject(json)?["ok"] as? Bool) == true
    }

    static func personResult(command: String, timedOut: Bool) -> String {
        let code = timedOut ? "confirmation_timeout" : "user_declined"
        let message = timedOut
            ? "The confirmation timed out."
            : "The person declined this command."
        return failureJSON(id: command, code: code, message: message)
    }

    static func failureJSON(id: String, code: String, message: String) -> String {
        let body: [String: Any] = [
            "ok": false,
            "id": id,
            "error": ["code": code, "message": message],
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"error\":{\"code\":\"failed\",\"message\":\"Could not encode the result.\"},\"id\":\"\",\"ok\":false}"
        }
        return text
    }

    static func parseCatalog(_ json: String) -> (ids: Set<String>, summaries: [String: String], prompt: String) {
        guard let object = jsonObject(json),
              (object["ok"] as? Bool) == true,
              let data = object["data"] as? [String: Any],
              let commands = data["commands"] as? [[String: Any]] else {
            return ([], [:], "The command catalog is unavailable. Do not call the tool.")
        }
        var ids = Set<String>()
        var summaries: [String: String] = [:]
        var lines: [String] = []
        for command in commands {
            guard let id = command["id"] as? String, !id.isEmpty,
                  id != AgentLimits.selfCommand else { continue }
            ids.insert(id)
            let summary = command["summary"] as? String ?? ""
            summaries[id] = summary
            let kind = command["kind"] as? String ?? ""
            let confirmation = command["confirmation"] as? String ?? ""
            let arguments = command["arguments"] as? String ?? ""
            var line = "\(id) | \(kind) | confirmation=\(confirmation) | arguments=\(arguments) | \(summary)"
            if let choices = command["choices"] as? [String], !choices.isEmpty {
                line += " | choices=\(choices.joined(separator: ","))"
            }
            lines.append(line)
        }
        let prompt = lines.isEmpty
            ? "The command catalog is empty. Do not call the tool."
            : "Command catalog:\n" + lines.joined(separator: "\n")
        return (ids, summaries, prompt)
    }

    static func systemPrompt(catalogPrompt: String, instructions: String, asksConfirmation: Bool = true) -> String {
        let confirmation = asksConfirmation
            ? "You cannot pass --yes, --socket or --bundle-id. If a command needs confirmation, the app asks the person."
            : "You cannot pass --yes, --socket or --bundle-id. The person turned confirmation off, so a command that asks for it will be run by the app."
        var parts = [
            "You are the agent inside MTM, a menu-bar app on this Mac.",
            "You can act only by calling the tool named mtm. One call runs one MTM command.",
            "Pass command and args. Argument values are text, numbers, booleans or lists of text.",
            "Never invent a command. Use only the catalog below.",
            confirmation,
            "A declined or timed-out confirmation comes back as the tool result. Do not pretend the command ran.",
            "Do not claim success unless the tool result has ok set to true.",
            catalogPrompt,
        ]
        let note = instructions.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty {
            parts.append("The person's extra instructions:\n\(note)")
        }
        return parts.joined(separator: "\n")
    }

    static func argsLine(_ arguments: [String]) -> String {
        arguments.dropFirst().joined(separator: " ")
    }

    static func summary(for command: String, summaries: [String: String]) -> String {
        let text = summaries[command]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? command : text
    }

    /// Disk copy of a transcript. Clipboard text read in this session stays in
    /// memory for the model, and is replaced before the file is written.
    static func redactTranscript(_ messages: [AgentWireMessage]) -> [AgentWireMessage] {
        var commandForCall: [String: String] = [:]
        for message in messages {
            for call in message.toolCalls ?? [] {
                commandForCall[call.id] = call.command
            }
        }
        return messages.map { message in
            guard message.role == "tool",
                  let id = message.toolCallID,
                  commandForCall[id] == "clipboard.read",
                  let content = message.content else { return message }
            var copy = message
            copy.content = redactClipboardResult(content)
            return copy
        }
    }

    static func redactClipboardResult(_ json: String) -> String {
        guard var object = jsonObject(json) else {
            return failureJSON(id: "clipboard.read", code: "failed", message: AgentLimits.clipboardPlaceholder)
        }
        if var data = object["data"] as? [String: Any], data["text"] != nil {
            data["text"] = AgentLimits.clipboardPlaceholder
            object["data"] = data
        }
        guard let encoded = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let text = String(data: encoded, encoding: .utf8) else {
            return failureJSON(id: "clipboard.read", code: "failed", message: AgentLimits.clipboardPlaceholder)
        }
        return text
    }

    static func requestBody(model: String, messages: [AgentWireMessage]) -> Data {
        let payload: [String: Any] = [
            "model": model,
            "messages": messages.map(wireObject),
            "tools": [toolDefinition],
            "tool_choice": "auto",
        ]
        return (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])) ?? Data()
    }

    static func authorizationHeader(apiKey: String) -> String? {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        return "Bearer \(key)"
    }

    static func parseModelReply(_ data: Data) -> Result<AgentModelReply, AgentReplyError> {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return .failure(AgentReplyError(message: "The model did not return JSON."))
        }
        if let error = object["error"] as? [String: Any] {
            let message = (error["message"] as? String) ?? "The model refused the request."
            return .failure(AgentReplyError(message: message))
        }
        guard let choices = object["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any] else {
            return .failure(AgentReplyError(message: "The model returned no message."))
        }
        let content = message["content"] as? String
        let calls = toolCalls(from: message["tool_calls"])
        return .success(AgentModelReply(content: content, calls: calls))
    }

    private static func toolCalls(from value: Any?) -> [AgentWireCall] {
        guard let rows = value as? [[String: Any]] else { return [] }
        var calls: [AgentWireCall] = []
        for (index, row) in rows.enumerated() {
            let function = row["function"] as? [String: Any]
            let name = (function?["name"] as? String) ?? ""
            let id = (row["id"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "call-\(index + 1)"
            let arguments = argumentsObject(function?["arguments"])
            let command = arguments["command"]?.stringValue ?? ""
            let args = arguments["args"]?.objectValue ?? [:]
            calls.append(AgentWireCall(id: id, command: name == "mtm" ? command : name, arguments: name == "mtm" ? args : ["command": .string(name)]))
        }
        return calls
    }

    /// A tool call whose name is not `mtm` is kept so the loop can refuse it.
    /// The command field then holds that other name, which fails the catalog check.
    private static func argumentsObject(_ value: Any?) -> [String: AgentJSONValue] {
        if let text = value as? String, let data = text.data(using: .utf8),
           let object = try? JSONDecoder().decode([String: AgentJSONValue].self, from: data) {
            return object
        }
        if let object = value as? [String: Any],
           let data = try? JSONSerialization.data(withJSONObject: object),
           let decoded = try? JSONDecoder().decode([String: AgentJSONValue].self, from: data) {
            return decoded
        }
        return [:]
    }

    private static func wireObject(_ message: AgentWireMessage) -> [String: Any] {
        var row: [String: Any] = ["role": message.role]
        if let content = message.content { row["content"] = content }
        if let id = message.toolCallID { row["tool_call_id"] = id }
        if let calls = message.toolCalls, !calls.isEmpty {
            row["tool_calls"] = calls.map { call -> [String: Any] in
                let arguments = requestArguments(command: call.command, args: call.arguments)
                let encoded = (try? JSONSerialization.data(withJSONObject: arguments, options: [.sortedKeys]))
                    .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
                return [
                    "id": call.id,
                    "type": "function",
                    "function": ["name": "mtm", "arguments": encoded],
                ]
            }
        }
        return row
    }

    private static func requestArguments(command: String, args: [String: AgentJSONValue]) -> [String: Any] {
        var object: [String: Any] = ["command": command]
        if !args.isEmpty {
            var rendered: [String: Any] = [:]
            for (key, value) in args {
                rendered[key] = jsonObject(value)
            }
            object["args"] = rendered
        }
        return object
    }

    private static func jsonObject(_ value: AgentJSONValue) -> Any {
        switch value {
        case .null: return NSNull()
        case .bool(let item): return item
        case .int(let item): return item
        case .double(let item): return item
        case .string(let item): return item
        case .array(let items): return items.map(jsonObject)
        case .object(let items):
            var object: [String: Any] = [:]
            for (key, item) in items { object[key] = jsonObject(item) }
            return object
        }
    }

    private static var toolDefinition: [String: Any] {
        [
            "type": "function",
            "function": [
                "name": "mtm",
                "description": "Run one MTM command from the catalog. Do not add confirmation flags.",
                "parameters": [
                    "type": "object",
                    "properties": [
                        "command": ["type": "string"],
                        "args": ["type": "object"],
                    ],
                    "required": ["command"],
                ],
            ],
        ]
    }

    private static func isCommandName(_ name: String) -> Bool {
        guard let first = name.first, first.isLetter else { return false }
        return name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" }
    }

    private static func isArgumentName(_ name: String) -> Bool {
        guard let first = name.first, first.isLetter || first == "_" else { return false }
        return name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
    }

    private static func render(_ value: AgentJSONValue) -> String? {
        switch value {
        case .bool(let item): return item ? "true" : "false"
        case .int(let item): return String(item)
        case .double(let item):
            guard item.isFinite else { return nil }
            if item.rounded() == item, abs(item) <= Double(Int.max) { return String(Int(item)) }
            return String(item)
        case .string(let item):
            guard !item.contains("\n"), !item.contains("\r") else { return nil }
            return item
        case .array(let items):
            var parts: [String] = []
            for item in items {
                guard case .string(let text) = item, !text.contains(","), !text.contains("\n") else { return nil }
                parts.append(text)
            }
            return parts.joined(separator: ",")
        case .null, .object:
            return nil
        }
    }

    private static func jsonObject(_ json: String) -> [String: Any]? {
        guard let data = json.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}

extension AgentJSONValue {
    var objectValue: [String: AgentJSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }
}

struct AgentModelReply: Equatable {
    var content: String?
    var calls: [AgentWireCall]
}

struct AgentReplyError: Error, Equatable {
    var message: String
}

enum AgentModelOutcome: Equatable {
    case reply(AgentModelReply)
    case failed(String)
}

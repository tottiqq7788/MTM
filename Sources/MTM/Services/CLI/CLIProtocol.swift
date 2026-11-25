// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation

/// Wire types shared by the menu-bar process and the `mtm` client.
/// This file is compiled into both binaries; it does not touch a feature service.
enum CLIProtocolInfo {
    static let version = 1
}

enum CLICommandClass: String, Codable, Equatable {
    case query, action, toggle, open, destructive
}

enum CLIFeatureMatch: String, Codable, Equatable {
    case any, all
}

enum CLIConfirmation: String, Codable, Equatable {
    /// Safe to run as soon as the command is named.
    case never
    /// Refused until this invocation passes `--yes`.
    case always
    /// `power.perform` sleeps without a flag; restart, shut down and log out do not.
    case exceptSleep
}

enum CLIErrorCode: String, Codable, Equatable {
    case usage
    case appNotRunning = "app_not_running"
    case featureUnavailable = "feature_unavailable"
    case permissionRequired = "permission_required"
    case needsConfirmation = "needs_confirmation"
    case notHeadless = "not_headless"
    case failed

    var exitCode: Int32 {
        switch self {
        case .usage: return 1
        case .appNotRunning: return 2
        case .featureUnavailable: return 3
        case .permissionRequired: return 4
        case .needsConfirmation: return 5
        case .notHeadless: return 6
        case .failed: return 7
        }
    }
}

enum CLICommandID: String, Codable, CaseIterable, Equatable {
    case ping
    case capabilities
    case featureList = "feature.list"
    case permissionStatus = "permission.status"
    case windowList = "window.list"
    case displayList = "display.list"
    case audioVolumeGet = "audio.volume.get"
    case audioMuteGet = "audio.mute.get"
    case audioOutputList = "audio.output.list"
    case awakeStatus = "awake.status"
    case micMuteGet = "mic.mute.get"
    case monitorSnapshot = "monitor.snapshot"
    case portList = "port.list"
    case clipboardList = "clipboard.list"
    case systemWifiGet = "system.wifi.get"
    case appearanceGet = "appearance.get"

    case featureSet = "feature.set"
    case windowLayout = "window.layout"
    case displayBrightnessSet = "display.brightness.set"
    case audioVolumeSet = "audio.volume.set"
    case audioMuteSet = "audio.mute.set"
    case audioOutputSet = "audio.output.set"
    case awakeSet = "awake.set"
    case micMuteSet = "mic.mute.set"
    case finderCreate = "finder.create"
    case finderCopyPath = "finder.copy-path"
    case finderJump = "finder.jump"
    case finderHiddenFilesSet = "finder.hidden-files.set"
    case toggleDarkMode = "toggle.dark-mode"
    case toggleDesktopIcons = "toggle.desktop-icons"
    case toggleEject = "toggle.eject"
    case systemWifiSet = "system.wifi.set"

    case openCommandBar = "open.command-bar"
    case openRadialMenu = "open.radial-menu"
    case openShelf = "open.shelf"
    case openScratchpad = "open.scratchpad"
    case openTodos = "open.todos"
    case openScreenshot = "open.screenshot"
    case openColorPicker = "open.color-picker"
    case openOCR = "open.ocr"
    case openClipboard = "open.clipboard"
    case openSettings = "open.settings"
    case openCleaner = "open.cleaner"
    case openUninstaller = "open.uninstaller"
    case openQuitApps = "open.quit-apps"
    case openCamera = "open.camera"
    case openSnippets = "open.snippets"
    case openLauncher = "open.launcher"
    case openRecentCaptures = "open.recent-captures"
    case openAgent = "open.agent"

    case clipboardRead = "clipboard.read"
    case processKill = "process.kill"
    case trashEmpty = "trash.empty"
    case powerPerform = "power.perform"
    case fanSet = "fan.set"
    case appRestart = "app.restart"
    case appUninstall = "app.uninstall"
    case captureRecord = "capture.record"
    case cleanerDelete = "cleaner.delete"

    case todoProjectList = "todo.project.list"
    case todoProjectAdd = "todo.project.add"
    case todoProjectRename = "todo.project.rename"
    case todoProjectDelete = "todo.project.delete"
    case todoList = "todo.list"
    case todoAdd = "todo.add"
    case todoUpdate = "todo.update"
    case todoComplete = "todo.complete"
    case todoReopen = "todo.reopen"
    case todoDelete = "todo.delete"
    case todoToday = "todo.today"
    case todoPlanner = "todo.planner"
    case todoSchedule = "todo.schedule"
    case todoMove = "todo.move"
    case todoPlan = "todo.plan"
    case todoPin = "todo.pin"
    case todoSubtaskAdd = "todo.subtask.add"
    case todoTagList = "todo.tag.list"
    case todoTagAdd = "todo.tag.add"
    case todoTagRename = "todo.tag.rename"
    case todoTagDelete = "todo.tag.delete"
    case todoTagSet = "todo.tag.set"
    case todoTrack = "todo.track"
    case todoFinish = "todo.finish"

    var spec: CLICommandSpec {
        switch self {
        case .ping:
            return spec("Answers when the menu-bar process is listening.", .query, [], .never, "")
        case .capabilities:
            return spec("Lists every command this process can run.", .query, [], .never, "")
        case .featureList:
            return spec("Lists installed features and their switches.", .query, [], .never, "")
        case .permissionStatus:
            return spec("Reports the permissions the running app currently holds.", .query, [], .never, "")
        case .windowList:
            return spec("Lists on-screen windows.", .query,
                        ["switcher", "windowLayout", "dockPreview"], .never, "")
        case .displayList:
            return spec("Lists displays and brightness.", .query, ["brightness"], .never, "")
        case .audioVolumeGet:
            return spec("Reads the default output volume.", .query, ["mixer"], .never, "")
        case .audioMuteGet:
            return spec("Reads whether the default output is muted.", .query, ["mixer"], .never, "")
        case .audioOutputList:
            return spec("Lists audio outputs.", .query, ["mixer", "soundOutputSwitcher"], .never, "")
        case .awakeStatus:
            return spec("Reads the keep-awake session.", .query, ["keepAwake"], .never, "")
        case .micMuteGet:
            return spec("Reads the microphone mute.", .query, ["micMute"], .never, "")
        case .monitorSnapshot:
            return spec("Reads the current monitor snapshot.", .query,
                        ["monitorCPU", "monitorGPU", "monitorMemory", "monitorNetwork",
                         "monitorDisk", "monitorPower", "connectedDevices"], .never, "")
        case .portList:
            return spec("Lists listening TCP ports.", .query, ["portManager"], .never, "")
        case .clipboardList:
            return spec("Lists clipboard history metadata without entry text.", .query,
                        ["clipboardHistory"], .never, "")
        case .systemWifiGet:
            return spec("Reads whether Wi-Fi power is on.", .query, [], .never, "")
        case .appearanceGet:
            return spec("Reads whether the system appearance is dark.", .query, ["quickToggles"], .never, "")
        case .featureSet:
            return spec("Turns one installed feature switch on or off.", .toggle, [], .never,
                        "feature, enabled, key?")
        case .windowLayout:
            return spec("Places the focused window.", .action, ["windowLayout"], .never, "action")
        case .displayBrightnessSet:
            return spec("Sets one display's brightness percent.", .action, ["brightness"], .never,
                        "percent, display?")
        case .audioVolumeSet:
            return spec("Sets the default output volume percent.", .action, ["mixer"], .never, "percent")
        case .audioMuteSet:
            return spec("Sets the default output mute.", .action, ["mixer"], .never, "muted")
        case .audioOutputSet:
            return spec("Selects the default audio output.", .action,
                        ["mixer", "soundOutputSwitcher"], .never, "uid", match: .all)
        case .awakeSet:
            return spec("Starts a preset keep-awake session or stops it.", .action, ["keepAwake"], .never,
                        "minutes")
        case .micMuteSet:
            return spec("Sets microphone mute.", .action, ["micMute"], .never, "muted")
        case .finderCreate:
            return spec("Creates a file in a directory.", .action, ["finder"], .never,
                        "format, name, directory")
        case .finderCopyPath:
            return spec("Copies the Finder selection's absolute paths.", .action, ["finder"], .never, "")
        case .finderJump:
            return spec("Reveals the path currently on the clipboard.", .action, ["finder"], .never, "")
        case .finderHiddenFilesSet:
            return spec("Shows or hides Finder hidden files.", .toggle, ["finder"], .never, "shown")
        case .toggleDarkMode:
            return spec("Sets light or dark appearance.", .toggle, ["quickToggles"], .never, "dark")
        case .toggleDesktopIcons:
            return spec("Shows or hides desktop icons.", .toggle, ["quickToggles"], .never, "shown")
        case .toggleEject:
            return spec("Ejects external volumes.", .action, ["quickToggles"], .never, "")
        case .systemWifiSet:
            return spec("Turns Wi-Fi power on or off.", .toggle, [], .never, "enabled")
        case .openCommandBar:
            return spec("Opens the command bar.", .open, ["commandBar"], .never, "")
        case .openRadialMenu:
            return spec("Opens the radial menu.", .open, ["radialMenu"], .never, "")
        case .openShelf:
            return spec("Opens the shelf.", .open, ["shelf"], .never, "")
        case .openScratchpad:
            return spec("Opens the scratchpad.", .open, ["scratchpad"], .never, "")
        case .openTodos:
            return spec("Opens the to-do window.", .open, ["todos"], .never, "")
        case .openScreenshot:
            return spec("Opens the screenshot selector.", .open, ["screenshot"], .never, "")
        case .openColorPicker:
            return spec("Opens the color picker.", .open, ["colorPicker"], .never, "")
        case .openOCR:
            return spec("Opens the screen text selector.", .open, ["screenOCR"], .never, "")
        case .openClipboard:
            return spec("Opens clipboard history.", .open, ["clipboardHistory"], .never, "")
        case .openSettings:
            return spec("Opens Settings.", .open, [], .never, "page?")
        case .openCleaner:
            return spec("Opens the cleaner.", .open, ["cleaner"], .never, "")
        case .openUninstaller:
            return spec("Opens the uninstaller.", .open, ["uninstaller"], .never, "")
        case .openQuitApps:
            return spec("Opens the quit-apps window.", .open, ["quitApps"], .never, "scope?")
        case .openCamera:
            return spec("Opens the camera preview.", .open, ["cameraPreview"], .never, "")
        case .openSnippets:
            return spec("Opens the snippet library.", .open, ["textSnippets"], .never, "")
        case .openLauncher:
            return spec("Opens the quick launcher.", .open, ["quickLauncher"], .never, "")
        case .openRecentCaptures:
            return spec("Opens recent captures.", .open, ["screenshot", "screenRecorder"], .never, "")
        case .openAgent:
            return spec("Opens the agent session.", .open, ["agent"], .never, "")
        case .clipboardRead:
            return spec("Returns one text clipboard entry.", .destructive, ["clipboardHistory"], .always, "id")
        case .processKill:
            return spec("Stops a process by pid.", .destructive, ["killProcess"], .always,
                        "pid, name?, force?")
        case .trashEmpty:
            return spec("Empties the Trash.", .destructive, ["quickToggles"], .always, "")
        case .powerPerform:
            return spec("Sleeps, restarts, shuts down or logs out.", .action, [], .exceptSleep, "action")
        case .fanSet:
            return spec("Sets a manual fan level or returns fans to the system.", .destructive,
                        ["fanControl"], .always, "mode, level?")
        case .appRestart:
            return spec("Restarts MTM.", .destructive, [], .always, "")
        case .appUninstall:
            return spec("Refuses headless app removal.", .destructive, ["uninstaller"], .always, "")
        case .captureRecord:
            return spec("Starts or stops the existing screen recording flow.", .destructive,
                        ["screenRecorder"], .always, "")
        case .cleanerDelete:
            return spec("Refuses headless cleaner deletion.", .destructive, ["cleaner"], .always, "")
        case .todoProjectList:
            return spec("Lists the to-do project tree.", .query, ["todos"], .never, "")
        case .todoProjectAdd:
            return spec("Adds a child project.", .action, ["todos"], .never, "name, parent?")
        case .todoProjectRename:
            return spec("Renames a project, including the inbox.", .action, ["todos"], .never, "id, name")
        case .todoProjectDelete:
            return spec("Deletes a project and everything inside it.", .destructive, ["todos"], .always, "id")
        case .todoList:
            return spec("Lists one project's own to-dos, including notes, schedule and tags. Pass scope subtree to include descendants.",
                        .query, ["todos"], .never, "project, scope?")
        case .todoAdd:
            return spec("Adds a to-do at the end of the incomplete items.", .action, ["todos"], .never,
                        "project, title, notes?, priority?, estimate?, due?, minute?, pinned?")
        case .todoUpdate:
            return spec("Changes the named fields of a to-do. Fields that are omitted stay as they are.",
                        .action, ["todos"], .never, "id, title?, notes?, priority?, estimate?, due?, minute?, pinned?")
        case .todoComplete:
            return spec("Marks a to-do complete.", .action, ["todos"], .never, "id")
        case .todoReopen:
            return spec("Marks a to-do incomplete.", .action, ["todos"], .never, "id")
        case .todoDelete:
            return spec("Deletes one to-do.", .destructive, ["todos"], .always, "id")
        case .todoToday:
            return spec("Lists today's open to-dos with the remaining estimate, time worked and the number done.",
                        .query, ["todos"], .never, "")
        case .todoPlanner:
            return spec("Lists overdue to-dos and the next seven days.", .query, ["todos"], .never, "")
        case .todoSchedule:
            return spec("Lists one day's scheduled and unscheduled to-dos. Pass id, day and minute to set a to-do's time.",
                        .action, ["todos"], .never, "day?, id?, minute?")
        case .todoMove:
            return spec("Moves a to-do into a project.", .action, ["todos"], .never, "id, project")
        case .todoPlan:
            return spec("Plans a to-do on a day and clears its time. An empty day clears the date.",
                        .action, ["todos"], .never, "id, day")
        case .todoPin:
            return spec("Pins a to-do to today or takes the pin off.", .action, ["todos"], .never, "id, pinned")
        case .todoSubtaskAdd:
            return spec("Adds a subtask under a to-do.", .action, ["todos"], .never, "parent, title")
        case .todoTagList:
            return spec("Lists to-do tags.", .query, ["todos"], .never, "")
        case .todoTagAdd:
            return spec("Adds a tag, or returns the existing tag with the same name.", .action, ["todos"], .never, "name")
        case .todoTagRename:
            return spec("Renames a tag.", .action, ["todos"], .never, "id, name")
        case .todoTagDelete:
            return spec("Deletes a tag and removes it from every to-do.", .destructive, ["todos"], .always, "id")
        case .todoTagSet:
            return spec("Replaces a to-do's tags. An empty list clears them.", .action, ["todos"], .never, "id, tags")
        case .todoTrack:
            return spec("Starts timing a to-do, or stops the one that is running.", .action, ["todos"], .never, "action, id?")
        case .todoFinish:
            return spec("Moves the named unfinished to-dos to tomorrow and records today's bounds.",
                        .destructive, ["todos"], .always, "move?")
        }
    }

    func needsConfirmation(args: [String: CLIValue], confirmed: Bool) -> Bool {
        guard !confirmed else { return false }
        switch spec.confirmation {
        case .never: return false
        case .always: return true
        case .exceptSleep: return args["action"]?.stringValue != "sleep"
        }
    }

    private func spec(_ summary: String, _ kind: CLICommandClass, _ features: [String],
                      _ confirmation: CLIConfirmation, _ arguments: String,
                      match: CLIFeatureMatch = .any) -> CLICommandSpec {
        CLICommandSpec(summary: summary, kind: kind, features: features, match: match,
                       confirmation: confirmation, arguments: arguments)
    }
}

struct CLICommandSpec: Equatable {
    var summary: String
    var kind: CLICommandClass
    var features: [String]
    var match: CLIFeatureMatch
    var confirmation: CLIConfirmation
    var arguments: String
}

enum CLIValue: Equatable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([CLIValue])
    case object([String: CLIValue])

    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    var boolValue: Bool? {
        switch self {
        case .bool(let value): return value
        case .int(let value) where value == 0 || value == 1: return value == 1
        case .string(let value):
            switch value.lowercased() {
            case "true", "yes", "on": return true
            case "false", "no", "off": return false
            default: return nil
            }
        default: return nil
        }
    }

    var intValue: Int? {
        switch self {
        case .int(let value): return value
        case .double(let value) where value.isFinite && value.rounded() == value && abs(value) <= Double(Int.max):
            return Int(value)
        case .string(let value): return Int(value)
        default: return nil
        }
    }
}

extension CLIValue: Codable {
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
        } else if let value = try? container.decode([CLIValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: CLIValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported CLI value")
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

struct CLIErrorBody: Codable, Equatable {
    var code: CLIErrorCode
    var message: String
}

struct CLIRequest: Codable, Equatable {
    var id: String
    var args: [String: CLIValue]
    var confirm: Bool

    init(id: String, args: [String: CLIValue] = [:], confirm: Bool = false) {
        self.id = id
        self.args = args
        self.confirm = confirm
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        args = try container.decodeIfPresent([String: CLIValue].self, forKey: .args) ?? [:]
        confirm = try container.decodeIfPresent(Bool.self, forKey: .confirm) ?? false
    }
}

struct CLIResponse: Codable, Equatable {
    var ok: Bool
    var id: String
    var data: CLIValue?
    var error: CLIErrorBody?

    static func success(_ id: String, _ data: CLIValue = .object([:])) -> CLIResponse {
        CLIResponse(ok: true, id: id, data: data, error: nil)
    }

    static func failure(_ id: String, _ code: CLIErrorCode, _ message: String) -> CLIResponse {
        CLIResponse(ok: false, id: id, data: nil, error: CLIErrorBody(code: code, message: message))
    }

    var exitCode: Int32 { error?.code.exitCode ?? 0 }
}

enum CLICodec {
    static func encode(_ value: some Encodable) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(value)) ?? Data()
    }

    static func responseLine(_ response: CLIResponse) -> String {
        let data = encode(response)
        guard !data.isEmpty else {
            return "{\"error\":{\"code\":\"failed\",\"message\":\"Could not encode the response.\"},\"id\":\"\",\"ok\":false}"
        }
        return String(decoding: data, as: UTF8.self)
    }

    static func decodeRequest(_ data: Data) -> CLIRequest? {
        try? JSONDecoder().decode(CLIRequest.self, from: data)
    }

    static func decodeResponse(_ data: Data) -> CLIResponse? {
        try? JSONDecoder().decode(CLIResponse.self, from: data)
    }

    /// `choices` adds the closed set of values for a command id. Keys that are
    /// absent or empty stay off the command object, so a catalog without them
    /// still decodes.
    static func catalog(choices: [String: [String]] = [:]) -> CLIValue {
        let commands = CLICommandID.allCases.map { id -> CLIValue in
            let spec = id.spec
            var row: [String: CLIValue] = [
                "arguments": .string(spec.arguments),
                "confirmation": .string(spec.confirmation.rawValue),
                "features": .array(spec.features.map { .string($0) }),
                "id": .string(id.rawValue),
                "kind": .string(spec.kind.rawValue),
                "match": .string(spec.match.rawValue),
                "summary": .string(spec.summary),
            ]
            if let values = choices[id.rawValue], !values.isEmpty {
                row["choices"] = .array(values.map { .string($0) })
            }
            return .object(row)
        }
        return .object([
            "commands": .array(commands),
            "protocol": .int(CLIProtocolInfo.version),
        ])
    }
}

/// One newline-delimited frame on a connected socket. Shared so the client and
/// the menu-bar process cannot drift on the size cap or the write loop.
enum CLIChannel {
    static func disableSigpipe(_ fd: Int32) {
        var enabled: Int32 = 1
        _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout.size(ofValue: enabled)))
    }

    static func setTimeout(_ fd: Int32, seconds: Int) {
        var timeout = timeval(tv_sec: seconds, tv_usec: 0)
        let size = socklen_t(MemoryLayout<timeval>.size)
        _ = setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, size)
        _ = setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, size)
    }

    static func sigpipeIsDisabled(_ fd: Int32) -> Bool {
        var enabled: Int32 = 0
        var size = socklen_t(MemoryLayout.size(ofValue: enabled))
        guard getsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, &size) == 0 else { return false }
        return enabled != 0
    }

    static func writeFrame(_ fd: Int32, payload: Data) -> Bool {
        guard !payload.isEmpty, !payload.contains(0x0A) else { return false }
        var bytes = Array(payload)
        bytes.append(0x0A)
        var sent = 0
        while sent < bytes.count {
            let count = bytes[sent...].withUnsafeBytes { raw -> Int in
                guard let base = raw.baseAddress else { return -1 }
                return Darwin.write(fd, base, raw.count)
            }
            if count < 0 {
                if errno == EINTR { continue }
                return false
            }
            if count == 0 { return false }
            sent += count
        }
        return true
    }

    /// `nil` when the peer closes, the read fails, or the frame has no newline
    /// inside the size cap. Bytes after the newline stay unread. Tests pass a
    /// small cap so they do not have to fill the real 256KB limit.
    static func readFrame(_ fd: Int32, maxBytes: Int = CLISocket.maxMessageBytes) -> Data? {
        guard maxBytes > 0 else { return nil }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: min(4096, max(maxBytes, 1)))
        while data.count < maxBytes {
            let count = read(fd, &buffer, buffer.count)
            if count == 0 { break }
            if count < 0 {
                if errno == EINTR { continue }
                return nil
            }
            let room = maxBytes - data.count
            if count > room { return nil }
            data.append(buffer, count: count)
            if data.contains(0x0A) { break }
        }
        guard let newline = data.firstIndex(of: 0x0A) else { return nil }
        return Data(data[..<newline])
    }
}

enum CLISocket {
    static let fileName = "cli.sock"
    static let knownBundleIDs = ["com.mtm.app", "com.mtm.app.dev"]
    static let maxMessageBytes = 256 * 1024

    static func fileURL(bundleID: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                                  in: .userDomainMask).first else { return nil }
        return base.appendingPathComponent(bundleID, isDirectory: true)
            .appendingPathComponent(fileName, isDirectory: false)
    }

    /// `nil` when `path` cannot fit in `sockaddr_un`, including the terminator.
    static func prepareAddress(_ path: String) -> sockaddr_un? {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        guard bytes.count < capacity else { return nil }
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            guard let base = buffer.baseAddress else { return }
            bytes.withUnsafeBytes { source in
                guard let raw = source.baseAddress else { return }
                base.copyMemory(from: raw, byteCount: bytes.count)
            }
        }
        return address
    }
}

enum CLIPeer {
    static func accept(peerUID: uid_t, currentUID: uid_t) -> Bool {
        peerUID == currentUID
    }
}

struct CLIInvocation: Equatable {
    var command: CLICommandID?
    var args: [String: CLIValue]
    var confirm: Bool
    var bundleID: String?
    var socketPath: String?
    var help: Bool
    var error: String?

    static func parse(_ arguments: [String]) -> CLIInvocation {
        var invocation = CLIInvocation(command: nil, args: [:], confirm: false,
                                       bundleID: nil, socketPath: nil, help: false, error: nil)
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            if argument == "--yes" || argument == "--confirm" {
                invocation.confirm = true
            } else if argument == "--help" || argument == "-h" || argument == "help" {
                invocation.help = true
            } else if argument.hasPrefix("--bundle-id=") {
                invocation.bundleID = String(argument.dropFirst("--bundle-id=".count))
            } else if argument == "--bundle-id" {
                index += 1
                guard index < arguments.count else {
                    invocation.error = "Missing the bundle id."
                    return invocation
                }
                invocation.bundleID = arguments[index]
            } else if argument.hasPrefix("--socket=") {
                invocation.socketPath = String(argument.dropFirst("--socket=".count))
            } else if argument == "--socket" {
                index += 1
                guard index < arguments.count else {
                    invocation.error = "Missing the socket path."
                    return invocation
                }
                invocation.socketPath = arguments[index]
            } else if argument.contains("="), !argument.hasPrefix("-") {
                let parts = argument.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                let key = String(parts[0])
                let raw = parts.count > 1 ? String(parts[1]) : ""
                guard !key.isEmpty else {
                    invocation.error = "Missing an argument name."
                    return invocation
                }
                invocation.args[key] = Self.value(raw)
            } else if argument.hasPrefix("-") {
                invocation.error = "Unknown option \(argument)."
                return invocation
            } else if invocation.command == nil {
                guard let command = CLICommandID(rawValue: argument) else {
                    invocation.error = "Unknown command \(argument)."
                    return invocation
                }
                invocation.command = command
            } else {
                invocation.error = "Unexpected argument \(argument)."
                return invocation
            }
            index += 1
        }
        if !invocation.help, invocation.command == nil, invocation.error == nil {
            invocation.error = "Name a command. Run mtm help for the catalog."
        }
        return invocation
    }

    private static func value(_ raw: String) -> CLIValue {
        switch raw.lowercased() {
        case "true", "yes", "on": return .bool(true)
        case "false", "no", "off": return .bool(false)
        default: break
        }
        if let integer = Int(raw) { return .int(integer) }
        return .string(raw)
    }
}

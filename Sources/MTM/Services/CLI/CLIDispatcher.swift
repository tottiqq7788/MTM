// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import CoreGraphics
import CoreWLAN
import EventKit
import Foundation

/// Runs a command inside the menu-bar process. Call it off the main thread:
/// a few Finder calls wait for their own main-queue completion.
enum CLIDispatcher {
    static func handle(_ request: CLIRequest) -> CLIDispatchResult {
        guard let command = CLICommandID(rawValue: request.id) else {
            return CLIDispatchResult(response: .failure(request.id, .usage, "Unknown command."))
        }
        if command.needsConfirmation(args: request.args, confirmed: request.confirm) {
            return CLIDispatchResult(response: .failure(
                command.rawValue, .needsConfirmation,
                "Repeat this command with --yes. The flag covers only this call."))
        }
        if let refusal = unavailable(command) {
            return CLIDispatchResult(response: refusal)
        }
        return perform(command, request.args)
    }

    private static func unavailable(_ command: CLICommandID) -> CLIResponse? {
        let names = command.spec.features
        guard !names.isEmpty else { return nil }
        let features = names.compactMap(AppFeature.init(rawValue:))
        guard features.count == names.count else {
            return .failure(command.rawValue, .failed, "The command names a feature that does not exist.")
        }
        let ready = features.filter(\.isAvailable)
        let allowed = command.spec.match == .all ? ready.count == features.count : !ready.isEmpty
        guard allowed else {
            return .failure(command.rawValue, .featureUnavailable,
                            "Requires \(command.spec.match.rawValue) of: \(names.joined(separator: ", ")).")
        }
        return nil
    }

    private static func perform(_ command: CLICommandID, _ args: [String: CLIValue]) -> CLIDispatchResult {
        let id = command.rawValue
        switch command {
        case .ping:
            return done(.success(id, .object(["protocol": .int(CLIProtocolInfo.version)])))
        case .capabilities:
            return done(.success(id, catalog()))
        case .featureList:
            return done(main { .success(id, featureList()) })
        case .permissionStatus:
            return done(main { .success(id, permissionStatus()) })
        case .windowList:
            return done(.success(id, windowList()))
        case .displayList:
            return done(displayList(id))
        case .audioVolumeGet:
            return done(main { volumeGet(id) })
        case .audioMuteGet:
            return done(main { muteGet(id) })
        case .audioOutputList:
            return done(main { outputList(id) })
        case .awakeStatus:
            return done(main { awakeStatus(id) })
        case .micMuteGet:
            return done(main { .success(id, .object(["muted": .bool(MicMuteService.shared.isMuted)])) })
        case .monitorSnapshot:
            return done(main { .success(id, monitorSnapshot()) })
        case .portList:
            return done(portList(id))
        case .clipboardList:
            return done(main { clipboardList(id) })
        case .systemWifiGet:
            return done(wifiGet(id))
        case .appearanceGet:
            return done(main { appearance(id) })
        case .featureSet:
            return done(main { featureSet(id, args) })
        case .windowLayout:
            return done(main { windowLayout(id, args) })
        case .displayBrightnessSet:
            return done(displayBrightnessSet(id, args))
        case .audioVolumeSet:
            return done(main { volumeSet(id, args) })
        case .audioMuteSet:
            return done(main { muteSet(id, args) })
        case .audioOutputSet:
            return done(main { outputSet(id, args) })
        case .awakeSet:
            return done(main { awakeSet(id, args) })
        case .micMuteSet:
            return done(micMuteSet(id, args))
        case .finderCreate:
            return done(finderCreate(id, args))
        case .finderCopyPath:
            return done(finderCopyPath(id))
        case .finderJump:
            return done(finderJump(id))
        case .finderHiddenFilesSet:
            return done(finderHidden(id, args))
        case .toggleDarkMode:
            return done(main { darkMode(id, args) })
        case .toggleDesktopIcons:
            return done(desktopIcons(id, args))
        case .toggleEject:
            return done(main { eject(id) })
        case .systemWifiSet:
            return done(wifiSet(id, args))
        case .openCommandBar:
            return done(main { open(id) { CommandBarService.shared.show() } })
        case .openRadialMenu:
            return done(main { openRadialMenu(id) })
        case .openShelf:
            return done(main { openShelf(id) })
        case .openScratchpad:
            return done(main { open(id) { ScratchpadService.shared.show() } })
        case .openTodos:
            return done(main { open(id) { TodoService.shared.show() } })
        case .openScreenshot:
            return done(main { openCapture(id) { ScreenshotService.shared.capture() } })
        case .openColorPicker:
            return done(main { openCapture(id) { ColorSamplerService.shared.pick() } })
        case .openOCR:
            return done(main { openCapture(id) { ScreenTextService.shared.capture() } })
        case .openClipboard:
            return done(main { openClipboard(id) })
        case .openSettings:
            return done(main { openSettings(id, args) })
        case .openCleaner:
            return done(main { openSettingsPage(id, .cleaner) })
        case .openUninstaller:
            return done(main { openSettingsPage(id, .uninstaller) })
        case .openQuitApps:
            return done(main { openQuitApps(id, args) })
        case .openCamera:
            return done(main { openCamera(id) })
        case .openSnippets:
            return done(main { open(id) { SnippetLibraryService.shared.show() } })
        case .openLauncher:
            return done(main { open(id) { QuickLauncherService.shared.show() } })
        case .openRecentCaptures:
            return done(main { open(id) { RecentCaptureService.shared.showHistoryWindow() } })
        case .openAgent:
            return done(main { openAgent(id) })
        case .clipboardRead:
            return done(main { clipboardRead(id, args) })
        case .processKill:
            return done(main { processKill(id, args) })
        case .trashEmpty:
            return done(main { trashEmpty(id) })
        case .powerPerform:
            return done(main { power(id, args) })
        case .fanSet:
            return done(main { fanSet(id, args) })
        case .appRestart:
            return CLIDispatchResult(
                response: .success(id, .object(["accepted": .bool(true)])),
                afterResponse: { FeatureRuntime.shared.relaunchApp() })
        case .appUninstall, .cleanerDelete:
            return done(.failure(id, .notHeadless,
                                 "Removal stays in its review window. Open that window instead."))
        case .captureRecord:
            return done(main { captureRecord(id) })
        case .todoProjectList:
            return done(main { todoProjectList(id) })
        case .todoProjectAdd:
            return done(main { todoProjectAdd(id, args) })
        case .todoProjectRename:
            return done(main { todoProjectRename(id, args) })
        case .todoProjectDelete:
            return done(main { todoProjectDelete(id, args) })
        case .todoList:
            return done(main { todoList(id, args) })
        case .todoAdd:
            return done(main { todoAdd(id, args) })
        case .todoUpdate:
            return done(main { todoUpdate(id, args) })
        case .todoComplete:
            return done(main { todoComplete(id, args) })
        case .todoReopen:
            return done(main { todoReopen(id, args) })
        case .todoDelete:
            return done(main { todoDelete(id, args) })
        case .todoToday:
            return done(main { todoToday(id) })
        case .todoPlanner:
            return done(main { todoPlanner(id) })
        case .todoSchedule:
            return done(main { todoSchedule(id, args) })
        case .todoMove:
            return done(main { todoMove(id, args) })
        case .todoPlan:
            return done(main { todoPlan(id, args) })
        case .todoPin:
            return done(main { todoPin(id, args) })
        case .todoSubtaskAdd:
            return done(main { todoSubtaskAdd(id, args) })
        case .todoTagList:
            return done(main { todoTagList(id) })
        case .todoTagAdd:
            return done(main { todoTagAdd(id, args) })
        case .todoTagRename:
            return done(main { todoTagRename(id, args) })
        case .todoTagDelete:
            return done(main { todoTagDelete(id, args) })
        case .todoTagSet:
            return done(main { todoTagSet(id, args) })
        case .todoTrack:
            return done(main { todoTrack(id, args) })
        case .todoFinish:
            return done(main { todoFinish(id, args) })
        }
    }

    private static func done(_ response: CLIResponse) -> CLIDispatchResult {
        CLIDispatchResult(response: response)
    }

    private static func main<T>(_ body: () -> T) -> T {
        if Thread.isMainThread { return body() }
        return DispatchQueue.main.sync(execute: body)
    }

    private static func failed(_ command: String, _ message: String) -> CLIResponse {
        .failure(command, .failed, message)
    }

    // MARK: - Queries

    private static func featureList() -> CLIValue {
        let features = AppFeature.allCases.map { feature -> CLIValue in
            let switches = feature.enabledKeys.map { key -> CLIValue in
                .object([
                    "enabled": .bool(UserDefaults.standard.bool(forKey: key)),
                    "key": .string(key),
                ])
            }
            return .object([
                "available": .bool(feature.isAvailable),
                "group": .string(feature.group.rawValue),
                "id": .string(feature.rawValue),
                "onDemand": .bool(feature.enabledKeys.isEmpty),
                "permissions": .array(feature.permissions.map { .string($0.rawValue) }),
                "switches": .array(switches),
            ])
        }
        return .object(["features": .array(features)])
    }

    private static func permissionStatus() -> CLIValue {
        let permissions = Permissions.shared
        return .object([
            "accessibility": .bool(permissions.accessibility),
            "calendar": .string(calendar(permissions.calendarAccess)),
            "camera": .string(camera(permissions.camera)),
            "fullDiskAccess": .bool(permissions.fullDiskAccess),
            "microphone": .string(microphone(permissions.microphone)),
            "notifications": .string(notifications(permissions.notifications)),
            "screenRecording": .bool(permissions.screenRecording),
        ])
    }

    private static func windowList() -> CLIValue {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let rows = (CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? [])
            .compactMap(windowRow)
            .prefix(80)
        return .object(["windows": .array(Array(rows))])
    }

    private static func windowRow(_ item: [String: Any]) -> CLIValue? {
        let layer = (item[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0
        guard layer == 0 else { return nil }
        guard let bounds = item[kCGWindowBounds as String] as? [String: Any],
              let width = (bounds["Width"] as? NSNumber)?.doubleValue,
              let height = (bounds["Height"] as? NSNumber)?.doubleValue,
              width >= 1, height >= 1 else { return nil }
        var row: [String: CLIValue] = [
            "height": .double(height),
            "owner": .string(item[kCGWindowOwnerName as String] as? String ?? ""),
            "pid": .int(Int((item[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value ?? 0)),
            "width": .double(width),
            "windowID": .int((item[kCGWindowNumber as String] as? NSNumber)?.intValue ?? 0),
            "x": .double((bounds["X"] as? NSNumber)?.doubleValue ?? 0),
            "y": .double((bounds["Y"] as? NSNumber)?.doubleValue ?? 0),
        ]
        if let title = item[kCGWindowName as String] as? String, !title.isEmpty {
            row["title"] = .string(title)
        }
        return .object(row)
    }

    private static func displayList(_ id: String) -> CLIResponse {
        let enabled = UserDefaults.standard.bool(forKey: DefaultsKey.brightnessControlEnabled)
        if enabled {
            main { BrightnessService.shared.refresh(force: true) }
            _ = poll { main { BrightnessService.shared.displays.isEmpty ? nil : true } }
        }
        let displays = main { BrightnessService.shared.displays }
        let rows = displays.map { display -> CLIValue in
            .object([
                "brightness": .int(Int((display.brightness * 100).rounded())),
                "builtIn": .bool(display.isBuiltIn),
                "id": .int(Int(display.id)),
                "name": .string(display.name),
                "readable": .bool(display.readable),
            ])
        }
        return .success(id, .object(["displays": .array(rows), "enabled": .bool(enabled)]))
    }

    private static func volumeGet(_ id: String) -> CLIResponse {
        guard let volume = AppVolumeMixer.systemOutputVolume() else {
            return failed(id, "This output has no software volume.")
        }
        return .success(id, .object(["percent": .int(Int((volume * 100).rounded()))]))
    }

    private static func muteGet(_ id: String) -> CLIResponse {
        guard let muted = AppVolumeMixer.systemOutputIsMuted() else {
            return .success(id, .object(["muted": .null, "supported": .bool(false)]))
        }
        return .success(id, .object(["muted": .bool(muted), "supported": .bool(true)]))
    }

    private static func outputList(_ id: String) -> CLIResponse {
        let rows = AppVolumeMixer.shared.outputDevices.filter(\.canBeDefaultOutput).map { device -> CLIValue in
            .object([
                "current": .bool(device.isDefault),
                "headphones": .bool(device.isHeadphones),
                "name": .string(device.name),
                "uid": .string(device.uid),
            ])
        }
        return .success(id, .object(["outputs": .array(rows)]))
    }

    private static func awakeStatus(_ id: String) -> CLIResponse {
        let manager = KeepAwakeManager.shared
        var data: [String: CLIValue] = ["active": .bool(manager.isActive)]
        if let end = manager.endDate {
            data["endsAt"] = .string(ISO8601DateFormatter().string(from: end))
        }
        if let minutes = manager.sessionMinutes { data["minutes"] = .int(minutes) }
        return .success(id, .object(data))
    }

    private static func monitorSnapshot() -> CLIValue {
        let snapshot = SystemMonitor.shared.snapshot
        var data: [String: CLIValue] = [
            "cpuUsage": number(snapshot.cpuUsage),
            "fanSpeeds": .array(snapshot.fanSpeeds.map { .double($0) }),
            "gpuUsage": number(snapshot.gpuUsage),
            "memoryPressure": .string(memoryPressureName(snapshot.memoryPressure)),
            "memoryTotal": number(snapshot.memoryTotal),
            "memoryUsed": number(snapshot.memoryUsed),
            "netDownBytesPerSec": number(snapshot.netDownBytesPerSec),
            "netUpBytesPerSec": number(snapshot.netUpBytesPerSec),
        ]
        if let power = snapshot.power {
            data["batteryPercent"] = power.chargePercent.map { .int($0) } ?? .null
            data["batteryCharging"] = .bool(power.isCharging)
            data["systemWatts"] = number(power.systemWatts)
        }
        let disks = (snapshot.disk?.devices ?? []).prefix(8).map { device -> CLIValue in
            .object([
                "freeBytes": .int(Int(min(device.freeBytes, UInt64(Int.max)))),
                "mount": .string(device.mountPath),
                "name": .string(device.name),
                "totalBytes": .int(Int(min(device.totalBytes, UInt64(Int.max)))),
            ])
        }
        data["disks"] = .array(Array(disks))
        let devices = snapshot.connectedDevices.prefix(20).map { CLIValue.string($0.name) }
        data["connectedDevices"] = .array(Array(devices))
        return .object(data)
    }

    private static func portList(_ id: String) -> CLIResponse {
        guard let entries = PortManagerService.loadListeningPorts() else {
            return failed(id, "The port listing did not finish.")
        }
        let rows = entries.prefix(200).map { entry -> CLIValue in
            .object([
                "address": .string(entry.address),
                "pid": .int(Int(entry.pid)),
                "port": .int(entry.port),
                "process": .string(entry.processName),
                "protocol": .string(entry.protocolName),
            ])
        }
        return .success(id, .object(["ports": .array(Array(rows))]))
    }

    private static func clipboardList(_ id: String) -> CLIResponse {
        guard UserDefaults.standard.bool(forKey: DefaultsKey.clipboardHistoryEnabled) else {
            return failed(id, "Clipboard history is off.")
        }
        let rows = ClipboardHistoryService.shared.entries.prefix(50).map { entry -> CLIValue in
            var row: [String: CLIValue] = [
                "characters": .int(entry.kind == .text ? entry.text.count : 0),
                "copiedAt": .string(ISO8601DateFormatter().string(from: entry.copiedAt)),
                "id": .string(entry.id.uuidString),
                "kind": .string(entry.kind.rawValue),
                "pinned": .bool(entry.isPinned),
            ]
            if let source = entry.sourceBundleID { row["source"] = .string(source) }
            if entry.kind == .files {
                row["files"] = .array(entry.fileNames.map { .string($0) })
            }
            if let width = entry.imageWidth, let height = entry.imageHeight {
                row["imageWidth"] = .int(width)
                row["imageHeight"] = .int(height)
            }
            return .object(row)
        }
        return .success(id, .object(["entries": .array(Array(rows))]))
    }

    private static func wifiGet(_ id: String) -> CLIResponse {
        guard let enabled = CommandBarExtras.readWiFiPowerState() else {
            return failed(id, "This Mac has no Wi-Fi interface.")
        }
        return .success(id, .object(["enabled": .bool(enabled)]))
    }

    private static func appearance(_ id: String) -> CLIResponse {
        guard let dark = QuickTogglesService.shared.systemAppearanceIsDark else {
            return failed(id, "Appearance is unavailable.")
        }
        return .success(id, .object(["dark": .bool(dark)]))
    }

    // MARK: - Actions

    private static func featureSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let name = args["feature"]?.stringValue, let feature = AppFeature(rawValue: name) else {
            return .failure(id, .usage, "Name feature= and enabled=.")
        }
        guard feature.isAvailable else {
            return .failure(id, .featureUnavailable, "\(name) is not installed.")
        }
        guard let enabled = args["enabled"]?.boolValue else {
            return .failure(id, .usage, "enabled=true or enabled=false is required.")
        }
        let keys = feature.enabledKeys
        guard !keys.isEmpty else {
            return failed(id, "\(name) runs on demand and has no switch.")
        }
        let key: String
        if let requested = args["key"]?.stringValue {
            guard keys.contains(requested) else {
                return .failure(id, .usage, "key must be one of \(keys.joined(separator: ", ")).")
            }
            key = requested
        } else if keys.count == 1 {
            key = keys[0]
        } else {
            return .failure(id, .usage, "key is required. Choose \(keys.joined(separator: ", ")).")
        }
        let before = UserDefaults.standard.bool(forKey: key)
        UserDefaults.standard.set(enabled, forKey: key)
        FeatureRuntime.shared.sync([feature])
        return .success(id, .object([
            "changed": .bool(before != enabled),
            "enabled": .bool(enabled),
            "feature": .string(name),
            "key": .string(key),
        ]))
    }

    private static func windowLayout(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let name = args["action"]?.stringValue, let action = WindowLayoutAction(rawValue: name) else {
            return .failure(id, .usage, "action must be a window layout name such as leftHalf.")
        }
        switch WindowLayoutService.shared.apply(action) {
        case .success(let restored):
            return .success(id, .object(["action": .string(name), "restored": .bool(restored)]))
        case .failure(let error):
            switch error {
            case .missingAccessibility:
                return .failure(id, .permissionRequired, "Accessibility is required.")
            case .noWindow:
                return failed(id, "There is no window to place.")
            case .noRestore:
                return failed(id, "There is no earlier frame to restore.")
            case .failed:
                return failed(id, "The window did not move.")
            }
        }
    }

    private static func displayBrightnessSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard UserDefaults.standard.bool(forKey: DefaultsKey.brightnessControlEnabled) else {
            return failed(id, "Brightness control is off.")
        }
        guard let percent = args["percent"]?.intValue, (0...100).contains(percent) else {
            return .failure(id, .usage, "percent must be from 0 to 100.")
        }
        main { BrightnessService.shared.refresh(force: true) }
        _ = poll { main { BrightnessService.shared.displays.isEmpty ? nil : true } }
        let requested = args["display"]?.intValue
        let target: CGDirectDisplayID? = main {
            if let requested, let display = BrightnessService.shared.displays.first(where: { Int($0.id) == requested }) {
                return display.id
            }
            return pointerDisplayID().flatMap { id in
                BrightnessService.shared.displays.contains(where: { $0.id == id }) ? id : nil
            }
        }
        guard let target else { return failed(id, "No controllable display matched.") }
        main { BrightnessService.shared.setBrightness(Double(percent) / 100, for: target, showOSD: false, announces: false) }
        return .success(id, .object(["display": .int(Int(target)), "percent": .int(percent)]))
    }

    private static func volumeSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let percent = args["percent"]?.intValue, (0...100).contains(percent) else {
            return .failure(id, .usage, "percent must be from 0 to 100.")
        }
        guard AppVolumeMixer.setSystemOutputVolume(Double(percent) / 100) else {
            return failed(id, "This output rejected the volume.")
        }
        return .success(id, .object(["percent": .int(percent)]))
    }

    private static func muteSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let muted = args["muted"]?.boolValue else {
            return .failure(id, .usage, "muted=true or muted=false is required.")
        }
        guard AppVolumeMixer.setSystemOutputMuted(muted) else {
            return failed(id, "This output has no mute switch.")
        }
        return .success(id, .object(["muted": .bool(muted)]))
    }

    private static func outputSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let uid = args["uid"]?.stringValue, !uid.isEmpty else {
            return .failure(id, .usage, "uid is required.")
        }
        guard AppVolumeMixer.shared.setUniversalOutputDeviceUID(uid) else {
            return failed(id, "That output is not available.")
        }
        return .success(id, .object(["uid": .string(uid)]))
    }

    /// 0 stops the session. Any other value has to be one of these, because
    /// `KeepAwakeManager.activate(minutes:)` treats a non-positive number as
    /// an indefinite session.
    private static let awakeMinutes = [0, 15, 30, 60, 120, 240, 480]
    private static let fanManual = "manual"
    private static let fanSystem = "system"
    private static let fanModes = [fanManual, fanSystem]
    private static let quitAll = "all"
    private static let quitAllExceptFront = "allExceptFront"
    private static let quitScopes = [quitAll, quitAllExceptFront]
    private static let todoTrackStart = "start"
    private static let todoTrackStop = "stop"
    private static let todoPriorities = TodoPriority.allCases.map(\.rawValue) + ["none"]

    private static func catalog() -> CLIValue {
        CLICodec.catalog(choices: [
            CLICommandID.windowLayout.rawValue: WindowLayoutAction.allCases.map(\.rawValue),
            CLICommandID.finderCreate.rawValue: FinderNewFileFormat.allCases.map(\.rawValue),
            CLICommandID.powerPerform.rawValue: CommandBarExtras.PowerAction.allCases.map(\.rawValue),
            CLICommandID.openSettings.rawValue: SettingsPage.allCases.map(\.cliName),
            CLICommandID.openQuitApps.rawValue: quitScopes,
            CLICommandID.fanSet.rawValue: fanModes,
            CLICommandID.awakeSet.rawValue: awakeMinutes.map(String.init),
            CLICommandID.todoList.rawValue: [TodoScope.subtree.rawValue, TodoScope.project.rawValue],
            CLICommandID.todoAdd.rawValue: todoPriorities,
            CLICommandID.todoUpdate.rawValue: todoPriorities,
            CLICommandID.todoTrack.rawValue: [todoTrackStart, todoTrackStop],
        ])
    }

    private static func awakeSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        let allowed = awakeMinutes.map(String.init).joined(separator: ", ")
        guard let minutes = args["minutes"]?.intValue else {
            return .failure(id, .usage, "minutes is required. Use \(allowed). 0 stops the session.")
        }
        if minutes == 0 {
            KeepAwakeManager.shared.deactivate(reason: .manual)
            return .success(id, .object(["active": .bool(KeepAwakeManager.shared.isActive)]))
        }
        guard awakeMinutes.contains(minutes) else {
            return .failure(id, .usage, "minutes must be \(allowed). 0 stops the session.")
        }
        KeepAwakeManager.shared.activate(minutes: minutes)
        guard KeepAwakeManager.shared.isActive else {
            return failed(id, "Keep awake did not start.")
        }
        return .success(id, .object(["active": .bool(true), "minutes": .int(minutes)]))
    }

    private static func micMuteSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let muted = args["muted"]?.boolValue else {
            return .failure(id, .usage, "muted=true or muted=false is required.")
        }
        let current = main { MicMuteService.shared.isMuted }
        if current == muted {
            return .success(id, .object(["muted": .bool(muted)]))
        }
        main { MicMuteService.shared.setMuted(muted) }
        let matched = poll { main { MicMuteService.shared.isMuted == muted ? true : nil } } ?? false
        guard matched else { return failed(id, "The microphone did not change.") }
        return .success(id, .object(["muted": .bool(muted)]))
    }

    private static func finderCreate(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let formatName = args["format"]?.stringValue,
              let format = FinderNewFileFormat(rawValue: formatName),
              let name = args["name"]?.stringValue, !name.isEmpty,
              let directory = args["directory"]?.stringValue, !directory.isEmpty else {
            return .failure(id, .usage, "format, name and directory are required.")
        }
        let result: Result<URL, FinderActionError>? = wait { done in
            FinderActionsService.shared.create(format: format, draft: name, directory: directory, completion: done)
        }
        guard let result else { return failed(id, "Finder did not answer.") }
        switch result {
        case .success(let url):
            return .success(id, .object(["path": .string(url.path)]))
        case .failure(let error):
            return failed(id, finderMessage(error))
        }
    }

    private static func finderCopyPath(_ id: String) -> CLIResponse {
        let result: Result<String, FinderActionError>? = wait { done in
            FinderActionsService.shared.copySelectionPaths(completion: done)
        }
        guard let result else { return failed(id, "Finder did not answer.") }
        switch result {
        case .success(let paths):
            return .success(id, .object(["paths": .string(paths)]))
        case .failure(let error):
            return failed(id, finderMessage(error))
        }
    }

    private static func finderJump(_ id: String) -> CLIResponse {
        let error: FinderActionError?? = wait { done in
            FinderActionsService.shared.jumpToClipboard { done($0) }
        }
        guard let error else { return failed(id, "Finder did not answer.") }
        if let error { return failed(id, finderMessage(error)) }
        return .success(id, .object(["revealed": .bool(true)]))
    }

    private static func finderHidden(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let shown = args["shown"]?.boolValue else {
            return .failure(id, .usage, "shown=true or shown=false is required.")
        }
        if FinderHiddenFiles.isShown() == shown {
            return .success(id, .object(["shown": .bool(shown)]))
        }
        guard FinderHiddenFiles.setShown(shown) else {
            return failed(id, "Finder did not restart.")
        }
        return .success(id, .object(["shown": .bool(shown)]))
    }

    private static func darkMode(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let dark = args["dark"]?.boolValue else {
            return .failure(id, .usage, "dark=true or dark=false is required.")
        }
        guard let current = QuickTogglesService.shared.systemAppearanceIsDark else {
            return failed(id, "Appearance is unavailable.")
        }
        if current != dark { QuickTogglesService.shared.toggleDarkMode() }
        guard let after = QuickTogglesService.shared.systemAppearanceIsDark, after == dark else {
            return failed(id, "Appearance did not change.")
        }
        return .success(id, .object(["dark": .bool(after)]))
    }

    private static func desktopIcons(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let shown = args["shown"]?.boolValue else {
            return .failure(id, .usage, "shown=true or shown=false is required.")
        }
        guard FinderHiddenFiles.setDesktopIconsShown(shown) else {
            return failed(id, "Finder did not restart.")
        }
        guard FinderHiddenFiles.desktopIconsAreShown() == shown else {
            return failed(id, "Desktop icons did not change.")
        }
        return .success(id, .object(["shown": .bool(shown)]))
    }

    private static func eject(_ id: String) -> CLIResponse {
        let count = QuickTogglesService.shared.ejectableVolumeCount()
        QuickTogglesService.shared.ejectAllDisks()
        return .success(id, .object(["accepted": .bool(true), "volumes": .int(count)]))
    }

    private static func wifiSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let enabled = args["enabled"]?.boolValue else {
            return .failure(id, .usage, "enabled=true or enabled=false is required.")
        }
        guard let interface = CWWiFiClient.shared().interface() else {
            return failed(id, "This Mac has no Wi-Fi interface.")
        }
        do {
            try interface.setPower(enabled)
        } catch {
            return failed(id, "Wi-Fi did not change.")
        }
        return .success(id, .object(["enabled": .bool(enabled)]))
    }

    // MARK: - Open

    private static func openAgent(_ id: String) -> CLIResponse {
        guard UserDefaults.standard.bool(forKey: DefaultsKey.agentEnabled) else {
            return failed(id, "Agent is off.")
        }
        AgentService.shared.show()
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func open(_ id: String, _ body: () -> Void) -> CLIResponse {
        body()
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func openRadialMenu(_ id: String) -> CLIResponse {
        guard UserDefaults.standard.bool(forKey: DefaultsKey.radialMenuEnabled) else {
            return failed(id, "The radial menu switch is off.")
        }
        if !RadialMenuService.shared.sessionActive {
            RadialMenuService.shared.presentPreview()
        }
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func openShelf(_ id: String) -> CLIResponse {
        guard UserDefaults.standard.bool(forKey: DefaultsKey.shelfEnabled) else {
            return failed(id, "The shelf switch is off.")
        }
        ShelfService.shared.summon()
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func openCapture(_ id: String, _ body: () -> Void) -> CLIResponse {
        guard Permissions.shared.screenRecording else {
            return .failure(id, .permissionRequired, "Screen Recording is required.")
        }
        body()
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func openClipboard(_ id: String) -> CLIResponse {
        guard UserDefaults.standard.bool(forKey: DefaultsKey.clipboardHistoryEnabled) else {
            return failed(id, "Clipboard history is off.")
        }
        ClipboardHistoryService.shared.showHistoryWindow()
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func openSettings(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        let name = args["page"]?.stringValue ?? "general"
        guard let page = SettingsPage(cliName: name) else {
            return .failure(id, .usage, "Unknown settings page \(name).")
        }
        return openSettingsPage(id, page)
    }

    private static func openSettingsPage(_ id: String, _ page: SettingsPage) -> CLIResponse {
        SettingsRouter.shared.page = page
        guard let delegate = appDelegate() else {
            return failed(id, "Settings did not open.")
        }
        delegate.openSettingsWindow()
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func openQuitApps(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        let requested = args["scope"]?.stringValue ?? quitAll
        let scope: QuitAppsScope
        if requested == quitAll {
            scope = .all
        } else if requested == quitAllExceptFront {
            scope = .allExceptFront
        } else {
            return .failure(id, .usage, "scope must be \(quitScopes.joined(separator: " or ")).")
        }
        QuickTogglesService.shared.showQuitApps(scope: scope)
        return .success(id, .object(["opened": .bool(true)]))
    }

    private static func openCamera(_ id: String) -> CLIResponse {
        guard Permissions.shared.camera == .granted else {
            return .failure(id, .permissionRequired, "Camera permission is required.")
        }
        CameraPreviewService.shared.show()
        return .success(id, .object(["opened": .bool(true)]))
    }

    // MARK: - Confirmed

    private static func clipboardRead(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let raw = args["id"]?.stringValue, let uuid = UUID(uuidString: raw) else {
            return .failure(id, .usage, "id must be a clipboard entry UUID.")
        }
        guard let entry = ClipboardHistoryService.shared.entries.first(where: { $0.id == uuid }) else {
            return failed(id, "No clipboard entry has that id.")
        }
        guard entry.kind == .text else {
            return .failure(id, .notHeadless, "Only text entries can be read. Images stay in the app.")
        }
        return .success(id, .object(["id": .string(raw), "text": .string(entry.text)]))
    }

    private static func processKill(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let pid = args["pid"]?.intValue, pid > 0 else {
            return .failure(id, .usage, "pid is required.")
        }
        let process = pid_t(pid)
        let name = args["name"]?.stringValue ?? ""
        guard !KillProcessService.isProtected(pid: process, name: name) else {
            return failed(id, "That process is protected.")
        }
        guard let startedAt = KillProcessService.startTime(for: process) else {
            return failed(id, "That process is not running.")
        }
        let force = args["force"]?.boolValue ?? false
        KillProcessService.shared.kill(pid: process, name: name.isEmpty ? "process" : name,
                                       startedAt: startedAt, force: force)
        return .success(id, .object(["accepted": .bool(true), "pid": .int(pid)]))
    }

    private static func trashEmpty(_ id: String) -> CLIResponse {
        QuickTogglesService.shared.emptyTrashConfirmed()
        return .success(id, .object(["accepted": .bool(true)]))
    }

    private static func power(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        let names = CommandBarExtras.PowerAction.allCases.map(\.rawValue).joined(separator: ", ")
        guard let name = args["action"]?.stringValue,
              let action = CommandBarExtras.PowerAction(rawValue: name) else {
            return .failure(id, .usage, "action must be \(names).")
        }
        CommandBarExtras.run(action)
        return .success(id, .object(["accepted": .bool(true), "action": .string(name)]))
    }

    private static func fanSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let mode = args["mode"]?.stringValue else {
            return .failure(id, .usage, "mode must be \(fanModes.joined(separator: " or ")).")
        }
        guard FanControlService.shared.accessState == .enabled else {
            return .failure(id, .permissionRequired, "Fan control is not allowed to change fans yet.")
        }
        if mode == fanSystem {
            FanControlService.shared.returnToSystem()
            return .success(id, .object(["mode": .string(mode)]))
        }
        if mode == fanManual {
            guard let level = args["level"]?.intValue, FanControlPolicy.validCoolingLevel(level) else {
                return .failure(id, .usage, "level must be a multiple of 5 from 0 to 100.")
            }
            FanControlService.shared.applyConfiguration(.manual(level: level))
            if FanControlService.shared.error != nil {
                return failed(id, "Fan control did not accept the level.")
            }
            return .success(id, .object(["level": .int(level), "mode": .string(mode)]))
        }
        return .failure(id, .usage, "mode must be \(fanModes.joined(separator: " or ")).")
    }

    private static func captureRecord(_ id: String) -> CLIResponse {
        guard Permissions.shared.screenRecording else {
            return .failure(id, .permissionRequired, "Screen Recording is required.")
        }
        ScreenRecorderService.shared.toggle()
        return .success(id, .object(["accepted": .bool(true), "opened": .bool(true)]))
    }

    // MARK: - Support

    private static func pointerDisplayID() -> CGDirectDisplayID? {
        let pointer = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) }
            .flatMap { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value }
    }

    private static func number(_ value: UInt64?) -> CLIValue {
        guard let value else { return .null }
        if value <= UInt64(Int.max) { return .int(Int(value)) }
        return .double(Double(value))
    }

    private static func number(_ value: Double?) -> CLIValue {
        guard let value, value.isFinite else { return .null }
        return .double(value)
    }

    private static func poll(_ body: () -> Bool?, attempts: Int = 20) -> Bool? {
        for attempt in 0..<attempts {
            if let value = body() { return value }
            if attempt + 1 < attempts { Thread.sleep(forTimeInterval: 0.1) }
        }
        return nil
    }

    private static func wait<T>(_ start: @escaping (@escaping (T) -> Void) -> Void) -> T? {
        let box = CLIBox<T>()
        let semaphore = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            start { value in
                box.value = value
                semaphore.signal()
            }
        }
        guard semaphore.wait(timeout: .now() + 8) == .success else { return nil }
        return box.value
    }

    private static func finderMessage(_ error: FinderActionError) -> String {
        switch error {
        case .multiple: return "Finder has more than one place selected."
        case .missing: return "Finder has nowhere to put the file."
        case .invalidName: return "That file name is not usable."
        case .nameConflict: return "A file with that name is already there."
        case .nothingSelected: return "Finder has nothing selected."
        case .clipboardMissing: return "The clipboard does not hold a path that exists."
        case .failed: return "Finder did not finish the action."
        }
    }

    private static func memoryPressureName(_ pressure: MemoryPressure) -> String {
        switch pressure {
        case .normal: return "normal"
        case .warning: return "warning"
        case .critical: return "critical"
        case .unknown: return "unknown"
        }
    }

    private static func calendar(_ status: EKAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: return "notDetermined"
        case .restricted: return "restricted"
        case .denied: return "denied"
        case .authorized: return "authorized"
        case .fullAccess: return "fullAccess"
        case .writeOnly: return "writeOnly"
        @unknown default: return "unknown"
        }
    }

    private static func notifications(_ status: Permissions.NotificationPermissionState) -> String {
        switch status {
        case .granted: return "granted"
        case .denied: return "denied"
        case .undetermined: return "undetermined"
        case .unknown: return "unknown"
        }
    }

    private static func camera(_ status: Permissions.CameraPermissionState) -> String {
        switch status {
        case .granted: return "granted"
        case .denied: return "denied"
        case .undetermined: return "undetermined"
        case .unknown: return "unknown"
        }
    }

    private static func microphone(_ status: Permissions.MicrophonePermissionState) -> String {
        switch status {
        case .granted: return "granted"
        case .denied: return "denied"
        case .undetermined: return "undetermined"
        case .unknown: return "unknown"
        }
    }

    // MARK: - To-dos

    private static func todoRootName() -> String {
        FeatureStrings.todos(L10n.shared.language).rootName
    }

    private static func todoProjectList(_ id: String) -> CLIResponse {
        guard let projects = TodoService.shared.cliProjects(rootName: todoRootName()) else {
            return failed(id, "To-dos could not be read.")
        }
        return .success(id, .object(["projects": projects]))
    }

    private static func todoProjectAdd(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let name = todoText(args["name"]) else {
            return .failure(id, .usage, "name is required.")
        }
        let parent: UUID?
        if args["parent"] != nil {
            guard let parentID = todoID(args["parent"]) else {
                return .failure(id, .usage, "parent must be a project id.")
            }
            parent = parentID
        } else {
            parent = nil
        }
        switch TodoService.shared.cliAddProject(parentID: parent, name: name) {
        case .success(let project):
            return .success(id, .object([
                "id": .string(project.id.uuidString),
                "name": .string(project.name),
            ]))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoProjectRename(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let projectID = todoID(args["id"]), let name = todoText(args["name"]) else {
            return .failure(id, .usage, "id and name are required.")
        }
        switch TodoService.shared.cliRenameProject(id: projectID, name: name) {
        case .success(let project):
            return .success(id, .object(["id": .string(project.id.uuidString), "name": .string(project.name)]))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoProjectDelete(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let projectID = todoID(args["id"]) else {
            return .failure(id, .usage, "id is required.")
        }
        switch TodoService.shared.cliDeleteProject(id: projectID) {
        case .success:
            return .success(id, .object(["deleted": .bool(true)]))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoList(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let projectID = todoID(args["project"]) else {
            return .failure(id, .usage, "project is required.")
        }
        let scope: TodoScope
        if let raw = args["scope"]?.stringValue {
            guard let parsed = TodoScope(rawValue: raw) else {
                return .failure(id, .usage, "scope is subtree or project.")
            }
            scope = parsed
        } else {
            scope = .project
        }
        switch TodoService.shared.cliItems(projectID: projectID, scope: scope) {
        case .some(.success(let items)):
            return .success(id, .object(["items": items]))
        case .some(.failure(let failure)):
            return todoFailure(id, failure)
        case nil:
            return failed(id, "To-dos could not be read.")
        }
    }

    private static func todoAdd(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let projectID = todoID(args["project"]), let title = todoText(args["title"]) else {
            return .failure(id, .usage, "project and title are required.")
        }
        switch todoPatch(id, args) {
        case .patch(let patch):
            return todoItem(id, TodoService.shared.cliAddItem(projectID: projectID, title: title, patch: patch))
        case .rejected(let response):
            return response
        }
    }

    private static func todoUpdate(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]) else {
            return .failure(id, .usage, "id is required.")
        }
        if args["title"] != nil && todoText(args["title"]) == nil {
            return .failure(id, .usage, "title must be text.")
        }
        let title = args["title"] == nil ? nil : todoText(args["title"])
        switch todoPatch(id, args) {
        case .patch(let patch):
            guard title != nil || !patch.isEmpty else {
                return .failure(id, .usage, "Name a field to change.")
            }
            return todoItem(id, TodoService.shared.cliUpdate(id: itemID, title: title, patch: patch))
        case .rejected(let response):
            return response
        }
    }

    private static func todoComplete(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]) else {
            return .failure(id, .usage, "id is required.")
        }
        switch TodoService.shared.cliComplete(id: itemID) {
        case .success(let item):
            return .success(id, .object(["id": .string(item.id.uuidString), "completed": .bool(item.isCompleted)]))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoReopen(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]) else {
            return .failure(id, .usage, "id is required.")
        }
        switch TodoService.shared.cliReopen(id: itemID) {
        case .success(let item):
            return .success(id, .object(["id": .string(item.id.uuidString), "completed": .bool(item.isCompleted)]))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoDelete(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]) else {
            return .failure(id, .usage, "id is required.")
        }
        switch TodoService.shared.cliDeleteItem(id: itemID) {
        case .success:
            return .success(id, .object(["deleted": .bool(true)]))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoToday(_ id: String) -> CLIResponse {
        guard let value = TodoService.shared.cliToday() else { return failed(id, "To-dos could not be read.") }
        return .success(id, value)
    }

    private static func todoPlanner(_ id: String) -> CLIResponse {
        guard let value = TodoService.shared.cliPlanner() else { return failed(id, "To-dos could not be read.") }
        return .success(id, value)
    }

    private static func todoSchedule(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        if args["id"] != nil {
            guard let itemID = todoID(args["id"]) else {
                return .failure(id, .usage, "id must be a to-do id.")
            }
            guard let day = todoText(args["day"]), TodoLibrary.isDay(day) else {
                return .failure(id, .usage, "day must be YYYY-MM-DD.")
            }
            guard let minute = args["minute"]?.intValue, (0..<(24 * 60)).contains(minute) else {
                return .failure(id, .usage, "minute must be from 0 to 1439.")
            }
            return todoItem(id, TodoService.shared.cliSchedule(id: itemID, day: day, minute: minute))
        }
        let day: String?
        if args["day"] != nil {
            guard let parsed = todoText(args["day"]), TodoLibrary.isDay(parsed) else {
                return .failure(id, .usage, "day must be YYYY-MM-DD.")
            }
            day = parsed
        } else {
            day = nil
        }
        switch TodoService.shared.cliSchedule(day: day) {
        case .some(.success(let value)):
            return .success(id, value)
        case .some(.failure(let failure)):
            return todoFailure(id, failure)
        case nil:
            return failed(id, "To-dos could not be read.")
        }
    }

    private static func todoMove(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]), let projectID = todoID(args["project"]) else {
            return .failure(id, .usage, "id and project are required.")
        }
        return todoItem(id, TodoService.shared.cliMove(id: itemID, projectID: projectID))
    }

    private static func todoPlan(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]), let day = todoText(args["day"]) else {
            return .failure(id, .usage, "id and day are required.")
        }
        let trimmed = day.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty && !TodoLibrary.isDay(trimmed) {
            return .failure(id, .usage, "day must be YYYY-MM-DD.")
        }
        return todoItem(id, TodoService.shared.cliPlan(id: itemID, day: trimmed.isEmpty ? nil : trimmed))
    }

    private static func todoPin(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]), let pinned = args["pinned"]?.boolValue else {
            return .failure(id, .usage, "id and pinned are required.")
        }
        return todoItem(id, TodoService.shared.cliPin(id: itemID, pinned: pinned))
    }

    private static func todoSubtaskAdd(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let parentID = todoID(args["parent"]), let title = todoText(args["title"]) else {
            return .failure(id, .usage, "parent and title are required.")
        }
        return todoItem(id, TodoService.shared.cliAddSubtask(parentID: parentID, title: title))
    }

    private static func todoTagList(_ id: String) -> CLIResponse {
        guard let tags = TodoService.shared.cliTags() else { return failed(id, "To-dos could not be read.") }
        return .success(id, .object(["tags": tags]))
    }

    private static func todoTagAdd(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let name = todoText(args["name"]) else { return .failure(id, .usage, "name is required.") }
        switch TodoService.shared.cliAddTag(name: name) {
        case .success(let tag):
            return .success(id, todoTagValue(tag))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoTagRename(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let tagID = todoID(args["id"]), let name = todoText(args["name"]) else {
            return .failure(id, .usage, "id and name are required.")
        }
        switch TodoService.shared.cliRenameTag(id: tagID, name: name) {
        case .success(let tag):
            return .success(id, todoTagValue(tag))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoTagDelete(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let tagID = todoID(args["id"]) else { return .failure(id, .usage, "id is required.") }
        switch TodoService.shared.cliDeleteTag(id: tagID) {
        case .success:
            return .success(id, .object(["deleted": .bool(true)]))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoTagSet(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        guard let itemID = todoID(args["id"]) else { return .failure(id, .usage, "id is required.") }
        guard args["tags"] != nil, let tagIDs = todoIDs(args["tags"]) else {
            return .failure(id, .usage, "tags is a comma-separated list of tag ids.")
        }
        return todoItem(id, TodoService.shared.cliSetTags(id: itemID, tagIDs: tagIDs))
    }

    private static func todoTrack(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        switch args["action"]?.stringValue {
        case todoTrackStart:
            guard let itemID = todoID(args["id"]) else {
                return .failure(id, .usage, "id is required to start timing.")
            }
            return todoValue(id, TodoService.shared.cliTrack(id: itemID, start: true))
        case todoTrackStop:
            return todoValue(id, TodoService.shared.cliTrack(id: nil, start: false))
        default:
            return .failure(id, .usage, "action is start or stop.")
        }
    }

    private static func todoFinish(_ id: String, _ args: [String: CLIValue]) -> CLIResponse {
        let ids: [UUID]
        if args["move"] == nil {
            ids = []
        } else if let parsed = todoIDs(args["move"]) {
            ids = parsed
        } else {
            return .failure(id, .usage, "move is a comma-separated list of to-do ids.")
        }
        return todoValue(id, TodoService.shared.cliFinish(move: Set(ids)))
    }

    private enum TodoPatchRead {
        case patch(TodoService.TodoFieldPatch)
        case rejected(CLIResponse)
    }

    private static func todoPatch(_ id: String, _ args: [String: CLIValue]) -> TodoPatchRead {
        var patch = TodoService.TodoFieldPatch()
        if let notes = args["notes"] {
            guard let text = todoText(notes) else { return .rejected(.failure(id, .usage, "notes must be text.")) }
            patch.notes = text
        }
        if let priority = args["priority"] {
            guard let raw = priority.stringValue?.lowercased() else {
                return .rejected(.failure(id, .usage, "priority is low, medium, high or none."))
            }
            if raw == "none" {
                patch.clearPriority = true
            } else if let value = TodoPriority(rawValue: raw) {
                patch.priority = value
            } else {
                return .rejected(.failure(id, .usage, "priority is low, medium, high or none."))
            }
        }
        if let estimate = args["estimate"] {
            guard let text = todoText(estimate)?.trimmingCharacters(in: .whitespaces) else {
                return .rejected(.failure(id, .usage, "estimate is a duration such as 30m."))
            }
            if text.isEmpty {
                patch.estimate = 0
            } else if let seconds = TodoLibrary.parseDuration(text) {
                patch.estimate = seconds
            } else if let seconds = Int(text), seconds >= 0 {
                patch.estimate = TimeInterval(seconds)
            } else {
                return .rejected(.failure(id, .usage, "estimate is a duration such as 30m."))
            }
        }
        if let due = args["due"] {
            guard let text = todoText(due)?.trimmingCharacters(in: .whitespaces) else {
                return .rejected(.failure(id, .usage, "due must be YYYY-MM-DD."))
            }
            if text.isEmpty {
                patch.clearDue = true
            } else if TodoLibrary.isDay(text) {
                patch.dueDay = text
            } else {
                return .rejected(.failure(id, .usage, "due must be YYYY-MM-DD."))
            }
        }
        if let minute = args["minute"] {
            guard let value = minute.intValue, (0..<(24 * 60)).contains(value) else {
                return .rejected(.failure(id, .usage, "minute must be from 0 to 1439."))
            }
            patch.minute = value
        }
        if patch.clearDue && patch.minute != nil {
            return .rejected(.failure(id, .usage, "minute needs a due day."))
        }
        if let pinned = args["pinned"] {
            guard let value = pinned.boolValue else {
                return .rejected(.failure(id, .usage, "pinned is true or false."))
            }
            patch.pinned = value
        }
        return .patch(patch)
    }

    private static func todoItem(_ id: String, _ result: Result<TodoItem, TodoFailure>) -> CLIResponse {
        switch result {
        case .success(let item):
            return .success(id, TodoService.cliValue(for: item))
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoValue(_ id: String, _ result: Result<CLIValue, TodoFailure>) -> CLIResponse {
        switch result {
        case .success(let value):
            return .success(id, value)
        case .failure(let failure):
            return todoFailure(id, failure)
        }
    }

    private static func todoTagValue(_ tag: TodoTag) -> CLIValue {
        .object([
            "id": .string(tag.id.uuidString),
            "name": .string(tag.name),
            "color": .string(tag.color),
        ])
    }

    /// A comma-separated list of ids. An empty string is an empty list. Nil means the text was not a list of ids.
    private static func todoIDs(_ value: CLIValue?) -> [UUID]? {
        guard let raw = todoText(value) else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return [] }
        var ids: [UUID] = []
        for part in trimmed.split(separator: ",") {
            guard let id = UUID(uuidString: part.trimmingCharacters(in: .whitespaces)) else { return nil }
            ids.append(id)
        }
        return ids
    }

    private static func todoID(_ value: CLIValue?) -> UUID? {
        guard let raw = value?.stringValue else { return nil }
        return UUID(uuidString: raw)
    }

    private static func todoText(_ value: CLIValue?) -> String? {
        switch value {
        case .string(let text): return text
        case .int(let number): return String(number)
        default: return nil
        }
    }

    private static func todoFailure(_ id: String, _ failure: TodoFailure) -> CLIResponse {
        switch failure {
        case .missing: return .failure(id, .usage, "That id was not found.")
        case .blank: return .failure(id, .usage, "The name is empty.")
        case .root: return .failure(id, .usage, "The inbox cannot be deleted.")
        case .unreadable: return failed(id, "To-dos could not be read.")
        case .cycle: return .failure(id, .usage, "A project cannot move into itself.")
        case .refused: return .failure(id, .usage, "That to-do cannot move there.")
        }
    }
}

private final class CLIBox<T>: @unchecked Sendable {
    var value: T?
}

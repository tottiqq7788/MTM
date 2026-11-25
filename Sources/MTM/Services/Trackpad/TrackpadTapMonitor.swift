// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import Foundation

/// Listens for short taps only while some installed shortcut row owns one
/// and Accessibility is granted. The contact stream itself lives in
/// `MiddleClickService`, because the trackpad accepts one callback.
final class TrackpadTapMonitor {
    static let shared = TrackpadTapMonitor()

    private let lock = NSLock()
    private var recognizers: [UInt: TrackpadTapRecognizer] = [:]
    private var claimedFingers: Set<Int> = []

    private init() {}

    /// Starts or stops the shared contact stream to match the saved taps.
    static func refresh() {
        MiddleClickService.shared.syncWithPreferences()
    }

    /// True when a saved tap should be watched. Called after `reloadClaims`.
    func wantsContacts() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return !claimedFingers.isEmpty
    }

    func claims(_ fingerCount: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return claimedFingers.contains(fingerCount)
    }

    /// Rebuilds the set of finger counts that belong to an installed row.
    /// Without Accessibility the set stays empty, so the stream is not opened
    /// just to ignore every frame.
    func reloadClaims() {
        var fingers: Set<Int> = []
        if AXIsProcessTrusted() {
            let raw = UserDefaults.standard.string(forKey: DefaultsKey.trackpadTapAssignments) ?? "{}"
            let map = TrackpadTapAssignments.decode(raw)
            for (key, gesture) in map where TrackpadTapAssignments.shouldListen(key) {
                fingers.insert(gesture.rawValue)
            }
        }
        lock.lock()
        claimedFingers = fingers
        if fingers.isEmpty { recognizers.removeAll() }
        lock.unlock()
    }

    /// Runs on the multitouch callback thread.
    func observe(device: UnsafeMutableRawPointer?, fingerCount: Int, center: TrackpadTapPoint?) {
        let key = device.map { UInt(bitPattern: $0) } ?? 0
        let now = ProcessInfo.processInfo.systemUptime
        lock.lock()
        var recognizer = recognizers[key] ?? TrackpadTapRecognizer()
        let fired = recognizer.receive(fingerCount: fingerCount, center: center, at: now)
        if fingerCount <= 0 {
            recognizers[key] = nil
        } else {
            recognizers[key] = recognizer
        }
        lock.unlock()
        ScreenBlackoutVisibility.noteTrackpadFingers(fingerCount, recognizedTap: fired != nil)
        guard let fired, let gesture = TrackpadTapGesture(rawValue: fired) else { return }
        Task { @MainActor in
            guard !ShortcutCapture.isCapturing else { return }
            ShortcutRoleAction.perform(gesture)
        }
    }
}

/// Runs the shortcut role's existing action. The tap works with the shortcut
/// field empty, so this calls the action instead of synthesizing the keys.
enum ShortcutRoleAction {
    @MainActor
    static func perform(_ gesture: TrackpadTapGesture) {
        let raw = UserDefaults.standard.string(forKey: DefaultsKey.trackpadTapAssignments) ?? "{}"
        let map = TrackpadTapAssignments.decode(raw)
        guard let key = TrackpadTapAssignments.owner(of: gesture, in: map) else { return }
        perform(storageKey: key)
    }

    /// Runs whatever trigger owns this key. Role keys keep their existing
    /// actions. Every other key is one shortcut setting that was not a role.
    @MainActor
    static func perform(storageKey key: String) {
        if let role = GlobalShortcutRole.allCases.first(where: { $0.storageKey == key }) {
            perform(role)
            return
        }
        if let action = TrackpadTapTarget.layoutAction(in: key) {
            guard AppFeature.windowLayout.isAvailable else { return }
            _ = WindowLayoutService.shared.apply(action)
            return
        }
        if let id = TrackpadTapTarget.radialProfileID(in: key) {
            RadialMenuService.shared.toggleProfileFromTap(id)
            return
        }
        if let id = TrackpadTapTarget.radialItemID(in: key) {
            RadialMenuService.shared.performShortcutItemFromTap(id)
            return
        }
        if let stableKey = TrackpadTapTarget.commandBarStableKey(in: key) {
            CommandBarService.shared.performRowFromTap(stableKey: stableKey)
            return
        }
        if let id = TrackpadTapTarget.keyMappingID(in: key) {
            KeyMappingService.shared.performFromTap(id: id)
            return
        }
        if let button = TrackpadTapTarget.mouseButton(in: key) {
            MouseButtonShortcutService.shared.performFromTap(button: button)
            return
        }
        if let tool = TrackpadTapTarget.editorTool(in: key) {
            ScreenshotService.shared.selectEditorToolFromTap(tool)
        }
    }

    @MainActor
    static func perform(_ role: GlobalShortcutRole) {
        guard role.feature.isAvailable else { return }
        switch role {
        case .keepAwake:
            KeepAwakeManager.shared.toggle()
        case .shelf:
            ShelfService.shared.handleShortcut()
        case .switcher:
            AppSwitcher.shared.beginFromTrackpad(scope: .allApps)
        case .switcherWindow:
            AppSwitcher.shared.beginFromTrackpad(scope: .frontmostApp)
        case .switcherAllWindows:
            AppSwitcher.shared.beginFromTrackpad(scope: .allWindows)
        case .clipboard:
            ClipboardHistoryService.shared.toggleHistoryWindow()
        case .soundOutputSwitcher:
            _ = SoundOutputSwitcher.shared.switchToNextOutput()
        case .pastePlain:
            PastePlainService.shared.performPastePlain()
        case .finderRename:
            FinderRenameService.shared.performFromGesture()
        case .colorPicker:
            ScreenCaptureService.shared.capture(initial: .color, fromShortcut: true)
        case .screenOCR:
            ScreenCaptureService.shared.capture(initial: .text, fromShortcut: true)
        case .micMute:
            MicMuteService.shared.toggle()
        case .quitAll:
            QuickTogglesService.shared.showQuitApps(scope: .all)
        case .quitAllExceptFront:
            QuickTogglesService.shared.showQuitApps(scope: .allExceptFront)
        case .quickLauncher:
            QuickLauncherService.shared.toggle()
        case .screenshot:
            ScreenCaptureService.shared.capture(initial: .screenshot, fromShortcut: true)
        case .screenshotScrolling:
            ScreenCaptureService.shared.capture(initial: .scrolling, fromShortcut: true)
        case .screenshotFullScreen:
            ScreenshotService.shared.captureFullScreen()
        case .screenshotLastCapture:
            ScreenshotService.shared.openLastCaptureFromTap()
        case .screenshotUpload:
            ScreenshotService.shared.uploadLastCaptureFromTap()
        case .recentCaptures:
            RecentCaptureService.shared.showHistoryWindow()
        case .screenshotClipboard:
            ScreenshotService.shared.openClipboardImageFromTap()
        case .cameraPreview:
            CameraPreviewService.shared.toggle()
        case .radialMenu:
            RadialMenuService.shared.toggleFromShortcutGesture()
        case .scratchpad:
            ScratchpadService.shared.toggle()
        case .todos:
            TodoService.shared.toggle()
        case .agent:
            AgentService.shared.toggle()
        case .snippetLibrary:
            SnippetLibraryService.shared.toggle()
        case .commandBar:
            CommandBarService.shared.toggle()
        case .screenRecorder:
            ScreenCaptureService.shared.capture(initial: .recording, fromShortcut: true)
        case .displayBrightnessDecrease:
            BrightnessService.shared.stepDisplayBrightnessFromTap(delta: -BrightnessSupport.brightnessKeyStep)
        case .displayBrightnessIncrease:
            BrightnessService.shared.stepDisplayBrightnessFromTap(delta: BrightnessSupport.brightnessKeyStep)
        case .keyboardBrightnessDecrease:
            BrightnessService.shared.stepKeyboardLight(direction: -1)
        case .keyboardBrightnessIncrease:
            BrightnessService.shared.stepKeyboardLight(direction: 1)
        case .pointerNextDisplay:
            PointerDisplayService.shared.moveToNextDisplay()
        case .notch:
            NotchService.shared.toggleFromShortcut()
        case .screenBlackout:
            ScreenBlackoutService.shared.showFromButton()
        }
    }
}

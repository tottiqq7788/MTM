// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// True while a cover is the key window, so a key cannot reach an app the
/// person cannot see. One clear display turns this off and typing works there.
enum ScreenBlackoutVisibility {
    static var swallowsKeys = false

    private static let clickLock = NSLock()
    private static var ignoreCoverClicks = false
    private static var clearClicks: DispatchWorkItem?

    static var ignoresCoverClicks: Bool {
        clickLock.lock()
        defer { clickLock.unlock() }
        return ignoreCoverClicks
    }

    /// A three-or-more-finger contact, and a short tail after a recognized
    /// tap, must not count as the click that dismisses the cover just raised.
    /// A swipe clears the guard as soon as the fingers lift.
    static func noteTrackpadFingers(_ count: Int, recognizedTap: Bool) {
        if count >= 3 {
            clickLock.lock()
            ignoreCoverClicks = true
            clearClicks?.cancel()
            clearClicks = nil
            clickLock.unlock()
            return
        }
        guard count <= 0 else { return }
        clickLock.lock()
        guard ignoreCoverClicks else {
            clickLock.unlock()
            return
        }
        if !recognizedTap {
            ignoreCoverClicks = false
            clearClicks?.cancel()
            clearClicks = nil
            clickLock.unlock()
            return
        }
        clickLock.unlock()
        let item = DispatchWorkItem {
            clickLock.lock()
            ignoreCoverClicks = false
            clearClicks = nil
            clickLock.unlock()
        }
        clickLock.lock()
        clearClicks?.cancel()
        clearClicks = item
        clickLock.unlock()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
    }
}

/// One opaque black window per covered display. It covers full-screen apps
/// and the menu bar, stays under the lock screen, and comes down on its own
/// click. A key never lifts it.
final class ScreenBlackoutService: ObservableObject {
    static let shared = ScreenBlackoutService()

    @Published private(set) var registrationFailed = false

    private var covered: Set<CGDirectDisplayID> = []
    private var windows: [CGDirectDisplayID: ScreenBlackoutWindow] = [:]
    private let hotkey = QuickToolHotkey(id: 83)
    private var screenObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?

    private init() {
        hotkey.onPress = { [weak self] in
            self?.trigger()
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main) { [weak self] _ in
                self?.screensChanged()
            }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil, queue: .main) { [weak self] _ in
                self?.perform(.forceDismiss)
            }
    }

    func showFromButton() {
        trigger()
    }

    func dismissForTeardown() {
        perform(.forceDismiss)
    }

    /// Registers the shortcut only while Screen Control is installed, a
    /// shortcut is set, and Accessibility is granted. The button does not
    /// wait for that permission.
    func syncWithPreferences() {
        guard AppFeature.cleaningMode.isAvailable else {
            dismissForTeardown()
            hotkey.unregister()
            registrationFailed = false
            return
        }
        let shortcut = GlobalShortcutRole.screenBlackout.assignedShortcut()
        guard let shortcut, AXIsProcessTrusted(), !ShortcutCapture.isCapturing else {
            hotkey.unregister()
            registrationFailed = false
            return
        }
        registrationFailed = !hotkey.sync(
            enabled: true,
            shortcut: shortcut,
            storageKey: GlobalShortcutRole.screenBlackout.storageKey)
    }

    /// A password field or the lock screen is already above everything this
    /// window can cover, so a trigger brings every cover down and adds none.
    private func trigger() {
        if presentationBlocked {
            perform(.forceDismiss)
            return
        }
        perform(.trigger(screens: Set(Self.screensByID().keys)))
    }

    private func perform(_ command: ScreenBlackout.Command<CGDirectDisplayID>) {
        let result = ScreenBlackout.step(covered: covered, command: command, blocked: presentationBlocked)
        apply(result)
    }

    private func apply(_ result: (covered: Set<CGDirectDisplayID>, change: ScreenBlackout.Change<CGDirectDisplayID>)) {
        let screens = Self.screensByID()
        let nextSwallow = ScreenBlackout.swallowsKeys(covered: result.covered, present: Set(screens.keys))
        if !nextSwallow {
            for window in windows.values {
                window.allowsKey = false
            }
        }
        covered = result.covered
        for id in result.change.removed {
            windows.removeValue(forKey: id)?.orderOut(nil)
        }
        for id in result.change.added {
            guard windows[id] == nil, let screen = screens[id] else { continue }
            windows[id] = makeWindow(on: screen, id: id)
        }
        updateKeyCapture(present: Set(screens.keys))
    }

    private func screensChanged() {
        if presentationBlocked {
            perform(.forceDismiss)
            return
        }
        guard !covered.isEmpty else { return }
        let screens = Self.screensByID()
        perform(.reconcile(present: Set(screens.keys)))
        for (id, window) in windows {
            guard let screen = screens[id] else { continue }
            window.setFrame(screen.frame, display: true)
        }
    }

    private var presentationBlocked: Bool {
        if IsSecureEventInputEnabled() { return true }
        guard let session = CGSessionCopyCurrentDictionary() as NSDictionary? else { return false }
        return (session["CGSSessionScreenIsLocked"] as? Bool) == true
    }

    /// Holds the keyboard only while every connected display is covered.
    /// Activating the app can put a window back on the app’s own space, so
    /// the collection behavior is applied again after that.
    private func updateKeyCapture(present: Set<CGDirectDisplayID>) {
        let swallow = ScreenBlackout.swallowsKeys(covered: covered, present: present)
        ScreenBlackoutVisibility.swallowsKeys = swallow
        guard swallow, let chosen = preferredKeyID(in: present), let window = windows[chosen] else {
            for other in windows.values {
                other.allowsKey = false
            }
            if let key = NSApp.keyWindow, windows.values.contains(where: { $0 === key }) {
                key.resignKey()
            }
            return
        }
        let alreadyKey = window.allowsKey && window.isKeyWindow
        for (id, other) in windows {
            other.allowsKey = id == chosen
        }
        guard !alreadyKey else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        for other in windows.values {
            other.collectionBehavior = Self.behavior
        }
    }

    private func preferredKeyID(in present: Set<CGDirectDisplayID>) -> CGDirectDisplayID? {
        if let main = NSScreen.main, let id = Self.displayID(of: main), present.contains(id), covered.contains(id) {
            return id
        }
        return present.filter { covered.contains($0) }.sorted().first
    }

    private func makeWindow(on screen: NSScreen, id: CGDirectDisplayID) -> ScreenBlackoutWindow {
        let window = ScreenBlackoutWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false)
        window.level = .screenSaver
        window.collectionBehavior = Self.behavior
        window.isOpaque = true
        window.backgroundColor = .black
        window.hasShadow = false
        window.isMovable = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = false
        let root = ScreenBlackoutRootView(frame: .zero)
        root.autoresizingMask = [.width, .height]
        root.onDismiss = { [weak self] in
            guard let self else { return }
            // A password field may have appeared under this cover. One click
            // then clears every cover, the same as quit and the lock screen.
            self.perform(self.presentationBlocked ? .forceDismiss : .click(id))
        }
        window.contentView = root
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        return window
    }

    private static func screensByID() -> [CGDirectDisplayID: NSScreen] {
        var screens: [CGDirectDisplayID: NSScreen] = [:]
        for screen in NSScreen.screens {
            guard let id = displayID(of: screen) else { continue }
            screens[id] = screen
        }
        return screens
    }

    private static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    /// Joins every space, including a full-screen app’s space, and stays out
    /// of the window cycle.
    private static let behavior: NSWindow.CollectionBehavior = [
        .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
}

private final class ScreenBlackoutWindow: NSWindow {
    /// Off while any display is clear, so a click on a cover cannot steal
    /// the keyboard from the screen the person just uncovered.
    var allowsKey = false
    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }
}

private final class ScreenBlackoutRootView: NSView {
    var onDismiss: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func keyDown(with event: NSEvent) {}
    override func mouseDown(with event: NSEvent) {
        guard !ScreenBlackoutVisibility.ignoresCoverClicks else { return }
        onDismiss?()
    }
    override func rightMouseDown(with event: NSEvent) {
        guard !ScreenBlackoutVisibility.ignoresCoverClicks else { return }
        onDismiss?()
    }
    override func otherMouseDown(with event: NSEvent) {
        guard !ScreenBlackoutVisibility.ignoresCoverClicks else { return }
        onDismiss?()
    }
}

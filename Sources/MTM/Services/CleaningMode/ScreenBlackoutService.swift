// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// True while the black cover is on screen. The keyboard taps read this and
/// let the key through, without having to build the windows first.
enum ScreenBlackoutVisibility {
    static var isPresented = false
}

/// One opaque black window per display. It covers full-screen apps and the
/// menu bar, stays under the lock screen, and lifts on a key or a click.
final class ScreenBlackoutService: ObservableObject {
    static let shared = ScreenBlackoutService()

    @Published private(set) var registrationFailed = false

    private var phase = ScreenBlackout.Phase.hidden
    private var windows: [NSWindow] = []
    private let hotkey = QuickToolHotkey(id: 83)
    private var screenObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?

    private init() {
        hotkey.onPress = { [weak self] in
            self?.apply(.shortcut)
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main) { [weak self] _ in
                guard self?.phase == .shown else { return }
                self?.presentWindows()
            }
        lockObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil, queue: .main) { [weak self] _ in
                self?.apply(.forceDismiss)
            }
    }

    func showFromButton() {
        apply(.button)
    }

    func dismissForTeardown() {
        apply(.forceDismiss)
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

    private func apply(_ command: ScreenBlackout.Command) {
        let result = ScreenBlackout.step(phase: phase, command: command, blocked: presentationBlocked)
        phase = result.phase
        switch result.change {
        case .none:
            break
        case .show:
            presentWindows()
        case .dismiss:
            closeWindows()
        }
    }

    /// A password field or the lock screen is already above everything this
    /// window can cover, so the cover stays down.
    private var presentationBlocked: Bool {
        if IsSecureEventInputEnabled() { return true }
        guard let session = CGSessionCopyCurrentDictionary() as NSDictionary? else { return false }
        return (session["CGSSessionScreenIsLocked"] as? Bool) == true
    }

    private func presentWindows() {
        closeWindows()
        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            phase = .hidden
            return
        }
        for screen in screens {
            windows.append(makeWindow(on: screen))
        }
        ScreenBlackoutVisibility.isPresented = true
        NSApp.activate(ignoringOtherApps: true)
        windows.first?.makeKeyAndOrderFront(nil)
        for window in windows {
            window.collectionBehavior = Self.behavior
        }
    }

    private func closeWindows() {
        for window in windows {
            window.orderOut(nil)
        }
        windows.removeAll()
        ScreenBlackoutVisibility.isPresented = false
    }

    private func makeWindow(on screen: NSScreen) -> NSWindow {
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
        let root = ScreenBlackoutRootView(frame: screen.frame)
        root.onDismiss = { [weak self] in self?.apply(.keyDown) }
        window.contentView = root
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
        return window
    }

    /// Joins every space, including a full-screen app’s space, and stays out
    /// of the window cycle. Activating the app can put a window back on the
    /// app’s own space, so the behavior is applied again after that.
    private static let behavior: NSWindow.CollectionBehavior = [
        .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
    ]
}

private final class ScreenBlackoutWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class ScreenBlackoutRootView: NSView {
    var onDismiss: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func keyDown(with event: NSEvent) { onDismiss?() }
    override func mouseDown(with event: NSEvent) { onDismiss?() }
    override func rightMouseDown(with event: NSEvent) { onDismiss?() }
    override func otherMouseDown(with event: NSEvent) { onDismiss?() }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import ApplicationServices
import CoreGraphics
import Foundation

/// Replaces saved keys while the list is not empty and Accessibility is
/// granted. The tap sits at the tail of the keyboard, behind the Totti
/// listener, so a Totti combination is already marked when it arrives.
/// Posted targets carry the synthetic mark and are not mapped again. The
/// post waits until this callback has returned: posting into the HID stream
/// from inside it re-enters every listener before the space bar's key-up
/// can be seen, which is how Totti stays armed.
final class KeyMappingService: ObservableObject {
    static let shared = KeyMappingService()

    @Published private(set) var isRunning = false

    private var engine = KeyMappingEngine()
    private var mappings: [KeyMapping] = []
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var postQueue = KeyMappingPostQueue()
    /// Nested callbacks must not look "outside" when an inner one returns,
    /// or a post started by the outer callback would run before it returns.
    private var callbackDepth = 0
    private var flushingPosts = false
    private var flushScheduled = false

    /// The source key whose target is still down. Main thread only.
    var heldSourceKey: Int64? { engine.heldSourceKey }

    private init() {
        SessionActivity.shared.onChange { [weak self] _ in self?.syncWithPreferences() }
    }

    /// True only while this listener is installed. A saved rule that cannot
    /// run yet leaves the key to the feature shortcut that already owns it.
    func claims(_ shortcut: GlobalShortcut) -> Bool {
        isRunning && KeyMappingEngine.owns(shortcut, among: mappings)
    }

    func syncWithPreferences() {
        releaseHeld()
        mappings = KeyMappingStore.load(from: UserDefaults.standard.string(forKey: DefaultsKey.keyMappings))
        engine.mappings = mappings
        let wanted = SessionActivitySupport.tapShouldRun(
            featureWanted: !mappings.isEmpty,
            accessibilityGranted: AXIsProcessTrusted(),
            sessionIsActive: SessionActivity.shared.isActive)
        if wanted {
            installTapIfNeeded()
        } else {
            tearDown()
        }
    }

    private func installTapIfNeeded() {
        if let tap, !CGEvent.tapIsEnabled(tap: tap) {
            tearDown()
        }
        guard tap == nil else {
            isRunning = true
            return
        }
        let mask = (CGEventMask(1) << CGEventType.keyDown.rawValue)
            | (CGEventMask(1) << CGEventType.keyUp.rawValue)
        guard let created = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .tailAppendEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                KeyMappingService.shared.handle(type: type, event: event)
            },
            userInfo: nil
        ) else {
            isRunning = false
            return
        }
        tap = created
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: created, enable: true)
        isRunning = true
    }

    private func tearDown() {
        releaseHeld()
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        isRunning = false
    }

    /// The hardware source came up without a key-up. Only that key is released:
    /// a newer hold of a different source is left alone.
    func releaseHeldSourceIfUp(_ keyCode: Int64) {
        guard engine.heldSourceKey == keyCode else { return }
        releaseHeld()
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        callbackDepth += 1
        defer { callbackDepth -= 1 }
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if SessionActivity.shared.isActive, AXIsProcessTrusted(), !mappings.isEmpty, let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
                isRunning = true
            } else {
                DispatchQueue.main.async { self.tearDown() }
            }
            return Unmanaged.passUnretained(event)
        }
        // A shortcut field owns the keys. A mapping must not fire while one
        // is being recorded, and a key already held has to come back up.
        if ShortcutCapture.isCapturing {
            releaseHeld()
            return Unmanaged.passUnretained(event)
        }
        // Every display is covered, so a mapped key would land in an app the
        // person cannot see. The cover discards the key instead.
        if ScreenBlackoutVisibility.swallowsKeys {
            releaseHeld()
            return Unmanaged.passUnretained(event)
        }
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let userData = event.getIntegerValueField(.eventSourceUserData)
        let modifiers = KeyMappingChordMark.modifiers(
            GlobalShortcutModifiers(cgFlags: event.flags),
            userData: userData,
            tottiIsHeld: TottiKeyService.shared.isTottiHeld)
        let previous = engine.heldTarget
        let outcome = engine.process(KeyMappingEvent(
            keyCode: keyCode,
            modifiers: modifiers,
            isKeyDown: type == .keyDown,
            isAutoRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
            isSynthesized: userData == TottiKeyMark.syntheticSpace))
        switch outcome {
        case .pass:
            return Unmanaged.passUnretained(event)
        case .emitDown(let target):
            if let previous, previous != target { post(previous, down: false, autoRepeat: false) }
            guard post(target, down: true, autoRepeat: false) else {
                _ = engine.reset()
                return Unmanaged.passUnretained(event)
            }
            return nil
        case .emitRepeat(let target):
            guard post(target, down: true, autoRepeat: true) else { return nil }
            return nil
        case .emitUp(let target):
            post(target, down: false, autoRepeat: false)
            return nil
        }
    }

    private func releaseHeld() {
        guard let target = engine.reset() else { return }
        post(target, down: false, autoRepeat: false)
    }

    /// A tap runs the saved replacement once: the target goes down and comes
    /// back up. The source key is not required, because the tap is the trigger.
    func performFromTap(id: UUID) {
        guard let mapping = KeyMappingStore.load(
            from: UserDefaults.standard.string(forKey: DefaultsKey.keyMappings)
        ).first(where: { $0.id == id }) else { return }
        let target = mapping.target.shortcut
        guard post(target, down: true, autoRepeat: false) else { return }
        post(target, down: false, autoRepeat: false)
    }

    /// Records the target and sends it once this callback has returned. A
    /// caller that is already outside the callback (tear-down, the hold
    /// check) sends immediately, so a released key does not wait a turn.
    @discardableResult
    private func post(_ shortcut: GlobalShortcut, down: Bool, autoRepeat: Bool) -> Bool {
        guard shortcut.canBePosted, UInt16(exactly: shortcut.keyCode) != nil else { return false }
        postQueue.enqueue(shortcut, down: down, autoRepeat: autoRepeat)
        if callbackDepth > 0 || flushingPosts {
            scheduleFlush()
        } else {
            flushQueuedPosts()
        }
        return true
    }

    private func scheduleFlush() {
        guard !flushScheduled else { return }
        flushScheduled = true
        DispatchQueue.main.async { [weak self] in
            self?.flushQueuedPosts()
        }
    }

    private func flushQueuedPosts() {
        guard !flushingPosts else { return }
        flushingPosts = true
        defer { flushingPosts = false }
        flushScheduled = false
        for item in postQueue.drain() {
            deliver(item)
        }
    }

    /// The mark is the same one a synthesized space uses, so neither this
    /// listener nor the Totti listener treats the posted key as a new press.
    private func deliver(_ item: KeyMappingPostQueue.Item) {
        guard let code = UInt16(exactly: item.shortcut.keyCode) else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        guard let event = CGEvent(keyboardEventSource: source,
                                  virtualKey: CGKeyCode(code),
                                  keyDown: item.isKeyDown) else { return }
        event.flags = item.shortcut.syntheticEventFlags
        if item.isAutoRepeat { event.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        event.setIntegerValueField(.eventSourceUserData, value: TottiKeyMark.syntheticSpace)
        event.post(tap: .cghidEventTap)
    }
}

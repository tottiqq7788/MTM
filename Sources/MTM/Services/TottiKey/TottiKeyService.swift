// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import ApplicationServices
import CoreGraphics
import Foundation

/// While the Totti key is on and Accessibility is granted, a tap at the
/// keyboard decides whether the space bar is a space or a modifier. The tap
/// is absent otherwise, so a closed switch leaves every key where it was.
final class TottiKeyService {
    static let shared = TottiKeyService()

    private var engine = TottiKeyEngine()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    /// The chord key a registered shortcut consumed. Its repeats and release
    /// stay swallowed so the letter is not also typed.
    private var swallowed: GlobalShortcut?

    private init() {
        SessionActivity.shared.onChange { [weak self] _ in self?.syncWithPreferences() }
    }

    func syncWithPreferences() {
        let wanted = SessionActivitySupport.tapShouldRun(
            featureWanted: UserDefaults.standard.bool(forKey: DefaultsKey.tottiKeyEnabled),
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
        guard tap == nil else { return }
        let mask = (CGEventMask(1) << CGEventType.keyDown.rawValue)
            | (CGEventMask(1) << CGEventType.keyUp.rawValue)
        guard let created = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                TottiKeyService.shared.handle(type: type, event: event)
            },
            userInfo: nil
        ) else { return }
        tap = created
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: created, enable: true)
    }

    private func tearDown() {
        engine.reset()
        swallowed = nil
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if SessionActivity.shared.isActive, AXIsProcessTrusted(),
               UserDefaults.standard.bool(forKey: DefaultsKey.tottiKeyEnabled),
               let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            } else {
                DispatchQueue.main.async { self.tearDown() }
            }
            return Unmanaged.passUnretained(event)
        }
        // A shortcut field is listening at a tap in front of this one, or this
        // one was installed later and sits in front. Either way the field owns
        // the keys, and a Totti shortcut must not fire while it is recorded.
        if ShortcutCapture.isCapturing { return Unmanaged.passUnretained(event) }
        // Every display is covered, so this key would fire a chord the person
        // cannot see. Updating the engine keeps a held space from staying
        // armed, and the cover itself discards the key.
        if ScreenBlackoutVisibility.swallowsKeys {
            swallowed = nil
            if type == .keyDown || type == .keyUp {
                _ = engine.process(TottiKeyEvent(
                    keyCode: event.getIntegerValueField(.keyboardEventKeycode),
                    isKeyDown: type == .keyDown,
                    isAutoRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
                    isSynthesized: event.getIntegerValueField(.eventSourceUserData) == TottiKeyMark.syntheticSpace,
                    heldSystemModifiers: GlobalShortcutModifiers(cgFlags: event.flags),
                    time: Date().timeIntervalSinceReferenceDate))
            }
            return Unmanaged.passUnretained(event)
        }

        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        if type == .keyUp, swallowed?.keyCode == keyCode {
            let released = swallowed
            swallowed = nil
            if let released { TottiChordHotkeys.release(matching: released)?() }
            return nil
        }

        let outcome = engine.process(TottiKeyEvent(
            keyCode: keyCode,
            isKeyDown: type == .keyDown,
            isAutoRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
            isSynthesized: event.getIntegerValueField(.eventSourceUserData) == TottiKeyMark.syntheticSpace,
            heldSystemModifiers: GlobalShortcutModifiers(cgFlags: event.flags),
            time: Date().timeIntervalSinceReferenceDate))
        switch outcome {
        case .pass:
            return Unmanaged.passUnretained(event)
        case .suppress:
            return nil
        case .emitSpace:
            postSpace()
            AppSwitcher.shared.noteTottiModifierReleased()
            return nil
        case .releaseTotti:
            AppSwitcher.shared.noteTottiModifierReleased()
            return nil
        case .chord(let shortcut, let isRepeat):
            // A saved mapping owns this combination. Mark it and let the
            // mapping listener, which sits behind this one, send the target.
            if KeyMappingService.shared.claims(shortcut) {
                event.setIntegerValueField(.eventSourceUserData, value: TottiKeyMark.chord)
                return Unmanaged.passUnretained(event)
            }
            if swallowed?.keyCode == shortcut.keyCode { return nil }
            if !isRepeat, let press = TottiChordHotkeys.press(matching: shortcut) {
                swallowed = shortcut
                press()
                return nil
            }
            // No feature claimed it. The letter still types. The mark lets the
            // switcher, which matches keys in its own tap, see the Totti bit.
            event.setIntegerValueField(.eventSourceUserData, value: TottiKeyMark.chord)
            return Unmanaged.passUnretained(event)
        }
    }

    /// Replaces a swallowed space with a real one. The mark keeps this tap
    /// from arming Totti a second time when the posted pair comes back.
    private func postSpace() {
        let source = CGEventSource(stateID: .hidSystemState)
        let key = CGKeyCode(TottiKeyEngine.spaceKeyCode)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        else { return }
        down.setIntegerValueField(.eventSourceUserData, value: TottiKeyMark.syntheticSpace)
        up.setIntegerValueField(.eventSourceUserData, value: TottiKeyMark.syntheticSpace)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }
}

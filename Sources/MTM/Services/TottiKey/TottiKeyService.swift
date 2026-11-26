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
    /// Bumps when a new press arms Totti, so a reading taken for the previous
    /// press cannot release the new one.
    private var holdGeneration: UInt = 0
    /// Bumps on tear-down, so a reading already in flight is discarded.
    private var holdEpoch: UInt = 0
    private var holdWatchdog: DispatchWorkItem?

    /// Main thread only, like the engine. The mapping listener reads it so a
    /// chord mark that outlived the space bar does not keep replacing keys.
    var isTottiHeld: Bool { engine.isTottiHeld }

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
        holdEpoch &+= 1
        cancelHoldWatchdog()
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
                // The key-up that arrived while the tap was off never reaches
                // the engine. Ask the hardware immediately; space may still
                // be down, so this does not clear the hold on its own.
                reconcileHold()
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
                _ = process(event, type: type)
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

        let outcome = process(event, type: type)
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

    private func process(_ event: CGEvent, type: CGEventType) -> TottiKeyOutcome {
        let wasHeld = engine.isTottiHeld
        let outcome = engine.process(TottiKeyEvent(
            keyCode: event.getIntegerValueField(.keyboardEventKeycode),
            isKeyDown: type == .keyDown,
            isAutoRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
            isSynthesized: event.getIntegerValueField(.eventSourceUserData) == TottiKeyMark.syntheticSpace,
            heldSystemModifiers: GlobalShortcutModifiers(cgFlags: event.flags),
            time: Date().timeIntervalSinceReferenceDate))
        noteHold(wasHeld: wasHeld)
        return outcome
    }

    private func noteHold(wasHeld: Bool) {
        if engine.isTottiHeld {
            if !wasHeld {
                holdGeneration &+= 1
                armHoldWatchdog()
            }
        } else if wasHeld {
            cancelHoldWatchdog()
        }
    }

    private func armHoldWatchdog() {
        holdWatchdog?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.reconcileHold()
        }
        holdWatchdog = work
        DispatchQueue.main.asyncAfter(deadline: .now() + TottiKeyEngine.tapLimit, execute: work)
    }

    private func cancelHoldWatchdog() {
        holdWatchdog?.cancel()
        holdWatchdog = nil
    }

    /// While the engine believes the space bar is down, compare that with the
    /// hardware. A lost key-up never arrives here, and waiting for the next
    /// space press is what leaves L mapped to an arrow. The read is off the
    /// main thread: `keyState` takes a lock the main run loop itself has to
    /// service, so calling it here deadlocks.
    private func reconcileHold() {
        guard tap != nil else { return }
        guard engine.isTottiHeld || KeyMappingService.shared.heldSourceKey != nil else {
            cancelHoldWatchdog()
            return
        }
        let epoch = holdEpoch
        let generation = holdGeneration
        let sourceKey = KeyMappingService.shared.heldSourceKey
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let spaceDown = Self.hardwareKeyIsDown(TottiKeyEngine.spaceKeyCode) ?? true
            let sourceDown = sourceKey.flatMap(Self.hardwareKeyIsDown)
            DispatchQueue.main.async {
                self?.applyHoldReading(epoch: epoch,
                                       generation: generation,
                                       spaceDown: spaceDown,
                                       sourceKey: sourceKey,
                                       sourceDown: sourceDown)
            }
        }
    }

    private func applyHoldReading(epoch: UInt,
                                  generation: UInt,
                                  spaceDown: Bool,
                                  sourceKey: Int64?,
                                  sourceDown: Bool?) {
        guard epoch == holdEpoch, tap != nil else { return }
        if let sourceKey, sourceDown == false {
            KeyMappingService.shared.releaseHeldSourceIfUp(sourceKey)
        }
        switch TottiKeyEngine.holdReconciliation(engineHeld: engine.isTottiHeld,
                                                 sameHold: generation == holdGeneration,
                                                 spaceDown: spaceDown) {
        case .release:
            let wasHeld = engine.isTottiHeld
            let outcome = engine.releaseBecauseSpaceIsUp()
            noteHold(wasHeld: wasHeld)
            if outcome == .releaseTotti {
                AppSwitcher.shared.noteTottiModifierReleased()
            }
        case .recheck:
            guard engine.isTottiHeld else { return }
            armHoldWatchdog()
        case .idle:
            cancelHoldWatchdog()
        }
    }

    /// Nil when the code cannot be a hardware key. A failed space read is
    /// treated as still down by the caller, so a bad conversion cannot release
    /// a hold that is real.
    private static func hardwareKeyIsDown(_ keyCode: Int64) -> Bool? {
        guard let code = UInt16(exactly: keyCode) else { return nil }
        return CGEventSource.keyState(.hidSystemState, key: CGKeyCode(code))
    }
}

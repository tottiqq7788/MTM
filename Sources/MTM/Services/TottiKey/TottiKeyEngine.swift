// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Carbon.HIToolbox
import Foundation

/// One key the space-bar modifier sees. Times are compared only with each
/// other, so a test can pass a clock that starts at zero.
struct TottiKeyEvent: Equatable {
    var keyCode: Int64
    var isKeyDown: Bool
    var isAutoRepeat: Bool
    var isSynthesized: Bool
    var heldSystemModifiers: GlobalShortcutModifiers
    var time: TimeInterval
}

enum TottiKeyOutcome: Equatable {
    case pass
    /// The space bar is being held, or an automatic repeat of it arrived.
    case suppress
    /// A tap shorter than the limit, with no other key, becomes a space.
    case emitSpace
    /// Space went up after it had been armed. No space character is typed.
    case releaseTotti
    /// A non-modifier key while space is held. `isRepeat` is an automatic
    /// repeat of that key, which must not fire a shortcut a second time.
    case chord(GlobalShortcut, isRepeat: Bool)
}

/// What a hardware reading means for a hold the engine still believes in.
/// `sameHold` is false when a newer press replaced the one that was measured,
/// so a stale "already up" must not cancel that newer press.
enum TottiHoldReconciliation: Equatable {
    /// Space still looks down, or the reading belongs to an older press.
    case recheck
    /// The space bar is physically up and this is still the press we measured.
    case release
    /// The engine has already let go.
    case idle
}

/// Decides when the space bar is still a space and when it is the Totti key.
/// A tap under 250 ms with no other key types a space. Holding it and pressing
/// another key makes that key Totti plus whatever system modifiers are already
/// down. Space pressed while ⌘, ⌥, ⌃ or ⇧ is already held is left alone.
/// A key this app posted is neither of those: it must not arm Totti and it
/// must not count as the other key in the tap.
struct TottiKeyEngine {
    static let spaceKeyCode = Int64(kVK_Space)
    static let tapLimit: TimeInterval = 0.250

    /// Left and right Command, Option, Control and Shift. They change the
    /// chord's modifiers; they are not the key the chord is named after.
    static let systemModifierKeyCodes: Set<Int64> = [
        Int64(kVK_Command), Int64(kVK_Shift), Int64(kVK_Option), Int64(kVK_Control),
        Int64(kVK_RightCommand), Int64(kVK_RightShift), Int64(kVK_RightOption), Int64(kVK_RightControl),
    ]

    private var armed = false
    private var armedAt: TimeInterval = 0
    private var usedWithAnotherKey = false
    private(set) var isTottiHeld = false

    mutating func reset() {
        armed = false
        armedAt = 0
        usedWithAnotherKey = false
        isTottiHeld = false
    }

    mutating func process(_ event: TottiKeyEvent) -> TottiKeyOutcome {
        if event.keyCode == Self.spaceKeyCode { return processSpace(event) }
        // A posted arrow (or any other posted key) travels back through this
        // listener while space is still held. It is not a chord, and it must
        // not keep the following space release from typing a space.
        if event.isSynthesized { return .pass }
        guard armed, event.isKeyDown else { return .pass }
        if Self.systemModifierKeyCodes.contains(event.keyCode) {
            // Pressing ⌘ after space must not also type a space when space is
            // released, or the still-held ⌘ would turn that space into ⌘Space.
            if !event.isAutoRepeat { usedWithAnotherKey = true }
            return .pass
        }
        usedWithAnotherKey = true
        let system = event.heldSystemModifiers.intersection([.control, .option, .shift, .command])
        let shortcut = GlobalShortcut(keyCode: event.keyCode, modifiers: system.union(.totti))
        return .chord(shortcut, isRepeat: event.isAutoRepeat)
    }

    /// The space bar is already up, but no key-up reached `process`. The
    /// watchdog asks for the release a real key-up would have produced. A
    /// space typed now would land long after the tap, so this never emits one.
    mutating func releaseBecauseSpaceIsUp() -> TottiKeyOutcome {
        guard armed else { return .pass }
        disarm()
        return .releaseTotti
    }

    static func holdReconciliation(engineHeld: Bool, sameHold: Bool, spaceDown: Bool) -> TottiHoldReconciliation {
        guard engineHeld else { return .idle }
        if spaceDown || !sameHold { return .recheck }
        return .release
    }

    /// A registered Totti shortcut consumes the key. The same key without
    /// Totti does not, so the two can be assigned at the same time.
    static func claims(_ shortcut: GlobalShortcut, registered: [GlobalShortcut]) -> Bool {
        shortcut.modifiers.contains(.totti) && registered.contains(shortcut)
    }

    private mutating func processSpace(_ event: TottiKeyEvent) -> TottiKeyOutcome {
        if event.isSynthesized {
            // The replacement space is posted only after a real release has
            // already disarmed. A key-up that still finds Totti armed is a
            // real release wearing a stale mark. Leaving it armed is what
            // sticks the modifier. The tap itself is over, so no space is typed.
            if !event.isKeyDown, armed {
                disarm()
                return .releaseTotti
            }
            return .pass
        }
        if !event.isKeyDown {
            guard armed else { return .pass }
            let chorded = usedWithAnotherKey
            let elapsed = event.time - armedAt
            disarm()
            if chorded || elapsed >= Self.tapLimit { return .releaseTotti }
            return .emitSpace
        }
        if event.isAutoRepeat { return armed ? .suppress : .pass }
        let held = event.heldSystemModifiers.intersection([.control, .option, .shift, .command])
        if !held.isEmpty { return .pass }
        armed = true
        isTottiHeld = true
        usedWithAnotherKey = false
        armedAt = event.time
        return .suppress
    }

    private mutating func disarm() {
        armed = false
        isTottiHeld = false
        usedWithAnotherKey = false
    }
}

/// Shortcuts that include Totti cannot be registered with the system, so the
/// features that own them leave the press here. Main thread only, like the
/// Carbon registrars it stands in for.
enum TottiChordHotkeys {
    struct Entry {
        let shortcut: GlobalShortcut
        let onPress: () -> Void
        let onRelease: () -> Void
    }

    private static var entries: [String: Entry] = [:]

    static func register(id: String,
                         shortcut: GlobalShortcut,
                         onPress: @escaping () -> Void,
                         onRelease: @escaping () -> Void = {}) {
        entries[id] = Entry(shortcut: shortcut, onPress: onPress, onRelease: onRelease)
    }

    static func unregister(id: String) {
        entries.removeValue(forKey: id)
    }

    static func owns(_ id: String, shortcut: GlobalShortcut) -> Bool {
        entries[id]?.shortcut == shortcut
    }

    static func contains(_ id: String) -> Bool {
        entries[id] != nil
    }

    static func press(matching shortcut: GlobalShortcut) -> (() -> Void)? {
        entries.values.first { $0.shortcut == shortcut }?.onPress
    }

    static func release(matching shortcut: GlobalShortcut) -> (() -> Void)? {
        entries.values.first { $0.shortcut == shortcut }?.onRelease
    }
}

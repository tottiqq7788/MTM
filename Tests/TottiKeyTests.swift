// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Carbon.HIToolbox
import Foundation

enum TottiKeyTests {
    static func run(_ suite: TestSuite) {
        storage(suite)
        spaceBar(suite)
    }

    private static func storage(_ suite: TestSuite) {
        let letter = GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [.totti])
        let plain = GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [])
        let command = GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [.command])
        let both = GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [.totti, .command])
        suite.expect(letter.isValid, "totti+A is a shortcut without a system modifier")
        suite.expect(letter.displayString == "totti+" + plain.displayString, "totti+A shows the word in front")
        suite.expect(both.displayString == "totti+" + command.displayString, "totti+⌘A keeps the system cap")
        suite.expect(letter.carbonModifiers == 0 && letter.modifiers.cgFlags.isEmpty, "totti is not a system modifier flag")
        suite.expect(both.carbonModifiers == command.carbonModifiers && both.modifiers.cgFlags == command.modifiers.cgFlags,
                     "totti does not change the system flags it is combined with")
        suite.expect(both.storageValue == "totti+command:\(kVK_ANSI_A)", "totti is stored as its own word")
        suite.expect(GlobalShortcut(storageValue: both.storageValue) == both, "a totti shortcut reads back")
        let old = GlobalShortcut(storageValue: "command:\(kVK_ANSI_A)")
        suite.expect(old?.modifiers == [.command] && old?.modifiers.contains(.totti) == false,
                     "an old shortcut string has no totti")
        suite.expect(GlobalShortcut(storageValue: "hyper:0") == nil, "an unknown modifier is still rejected")
        suite.expect(letter != plain, "plain A and totti+A are different shortcuts")
        suite.expect(!letter.canBePosted && command.canBePosted, "totti cannot be sent to another app")
        suite.expect(GlobalShortcut.clearsShortcut(keyCode: Int64(kVK_Delete), modifiers: []),
                     "delete on its own still clears a shortcut")
        suite.expect(!GlobalShortcut.clearsShortcut(keyCode: Int64(kVK_Delete), modifiers: [.totti]),
                     "totti+delete is a shortcut, not the clear gesture")
    }

    private static func spaceBar(_ suite: TestSuite) {
        func space(_ down: Bool, at time: TimeInterval,
                   modifiers: GlobalShortcutModifiers = [],
                   synthesized: Bool = false,
                   autoRepeat: Bool = false) -> TottiKeyEvent {
            TottiKeyEvent(keyCode: TottiKeyEngine.spaceKeyCode,
                          isKeyDown: down,
                          isAutoRepeat: autoRepeat,
                          isSynthesized: synthesized,
                          heldSystemModifiers: modifiers,
                          time: time)
        }
        func key(_ code: Int, at time: TimeInterval,
                 modifiers: GlobalShortcutModifiers = [],
                 autoRepeat: Bool = false,
                 synthesized: Bool = false) -> TottiKeyEvent {
            TottiKeyEvent(keyCode: Int64(code),
                          isKeyDown: true,
                          isAutoRepeat: autoRepeat,
                          isSynthesized: synthesized,
                          heldSystemModifiers: modifiers,
                          time: time)
        }

        var quick = TottiKeyEngine()
        suite.expect(!quick.isTottiHeld, "space is not totti before it is pressed")
        suite.expect(quick.process(space(true, at: 0)) == .suppress, "a tap is swallowed on the way down")
        suite.expect(quick.isTottiHeld, "holding space is holding totti")
        suite.expect(quick.process(space(false, at: 0.249)) == .emitSpace, "a tap under 250 ms types a space")
        suite.expect(!quick.isTottiHeld, "releasing space lets totti go")

        var boundary = TottiKeyEngine()
        suite.expect(boundary.process(space(true, at: 0)) == .suppress, "the 250 ms press is swallowed")
        suite.expect(boundary.process(space(false, at: 0.250)) == .releaseTotti,
                     "holding space for 250 ms does not type a space")

        let letter = GlobalShortcut(keyCode: Int64(kVK_ANSI_V), modifiers: [.totti])
        var chord = TottiKeyEngine()
        suite.expect(chord.process(space(true, at: 0)) == .suppress, "a chord swallows the space press")
        suite.expect(chord.process(key(kVK_ANSI_V, at: 0.01)) == .chord(letter, isRepeat: false),
                     "the next key is totti plus that key")
        suite.expect(chord.process(space(false, at: 0.02)) == .releaseTotti,
                     "a chord does not type the space afterwards")
        suite.expect(TottiKeyEngine.claims(letter, registered: [letter]), "a registered totti chord is consumed")
        suite.expect(!TottiKeyEngine.claims(letter, registered: [
            GlobalShortcut(keyCode: Int64(kVK_ANSI_V), modifiers: [.command]),
        ]), "the same key without totti is not that chord")

        var held = TottiKeyEngine()
        suite.expect(held.process(space(true, at: 0)) == .suppress, "a long hold starts as totti")
        suite.expect(held.process(key(kVK_ANSI_A, at: 0.4)) == .chord(
            GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [.totti]), isRepeat: false),
                     "a key after 250 ms is still totti")
        suite.expect(held.process(space(false, at: 0.5)) == .releaseTotti, "releasing after a chord types no space")

        var commanded = TottiKeyEngine()
        suite.expect(commanded.process(space(true, at: 0, modifiers: [.command])) == .pass,
                     "space stays a space when command is already held")
        suite.expect(commanded.process(key(kVK_ANSI_A, at: 0.01, modifiers: [.command])) == .pass,
                     "the following key is not marked totti")
        suite.expect(commanded.process(space(false, at: 0.02, modifiers: [.command])) == .pass,
                     "releasing command-space leaves the keys alone")

        let combined = GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [.totti, .command])
        var after = TottiKeyEngine()
        suite.expect(after.process(space(true, at: 0)) == .suppress, "space before command is armed")
        suite.expect(after.process(key(kVK_Command, at: 0.01)) == .pass, "command is not the chord key")
        suite.expect(after.process(key(kVK_ANSI_A, at: 0.02, modifiers: [.command])) == .chord(combined, isRepeat: false),
                     "command pressed after space joins the totti chord")
        suite.expect(after.process(space(false, at: 0.03)) == .releaseTotti,
                     "space is not typed after command joined the chord")

        var repeated = TottiKeyEngine()
        suite.expect(repeated.process(space(true, at: 0)) == .suppress, "the first space press is swallowed")
        suite.expect(repeated.process(space(true, at: 0.05, autoRepeat: true)) == .suppress,
                     "a repeating space is not another key")
        suite.expect(repeated.process(space(false, at: 0.1)) == .emitSpace,
                     "a repeating space still types one space when released quickly")

        var synthetic = TottiKeyEngine()
        suite.expect(synthetic.process(space(true, at: 0, synthesized: true)) == .pass,
                     "a space the app itself typed is not totti")
        suite.expect(synthetic.process(key(kVK_ANSI_A, at: 0.01)) == .pass,
                     "a key after that space is not totti")

        let postedL = GlobalShortcut(keyCode: Int64(kVK_ANSI_L), modifiers: [.totti])
        var posted = TottiKeyEngine()
        suite.expect(posted.process(space(true, at: 0)) == .suppress, "space is armed before a posted key")
        suite.expect(posted.process(key(kVK_ANSI_L, at: 0.01, synthesized: true)) == .pass,
                     "a posted L is not a totti chord")
        suite.expect(posted.isTottiHeld, "a posted key leaves totti held")
        suite.expect(posted.process(space(false, at: 0.02)) == .emitSpace,
                     "a posted key does not consume the space tap")
        suite.expect(!posted.isTottiHeld, "releasing after a posted key lets totti go")
        suite.expect(posted.process(key(kVK_ANSI_L, at: 0.03)) == .pass,
                     "L after that release is not a chord")

        var realL = TottiKeyEngine()
        suite.expect(realL.process(space(true, at: 0)) == .suppress, "space is armed before L")
        suite.expect(realL.process(key(kVK_ANSI_L, at: 0.01)) == .chord(postedL, isRepeat: false),
                     "a real L while space is held is totti+L")
        suite.expect(realL.process(space(false, at: 0.02)) == .releaseTotti,
                     "releasing after L types no space")

        var staleUp = TottiKeyEngine()
        suite.expect(staleUp.process(space(true, at: 0)) == .suppress, "space is armed before a stale key-up")
        suite.expect(staleUp.process(space(false, at: 0.02, synthesized: true)) == .releaseTotti,
                     "a space key-up while totti is armed releases it even with the posted mark")
        suite.expect(!staleUp.isTottiHeld, "a marked space key-up lets totti go")
        suite.expect(staleUp.process(space(false, at: 0.03, synthesized: true)) == .pass,
                     "a posted space key-up does nothing once totti is already up")

        var lost = TottiKeyEngine()
        suite.expect(lost.releaseBecauseSpaceIsUp() == .pass,
                     "a hardware release does nothing before space is pressed")
        suite.expect(lost.process(space(true, at: 0)) == .suppress, "space is armed before the hardware check")
        suite.expect(lost.releaseBecauseSpaceIsUp() == .releaseTotti,
                     "a space bar that is already up releases totti without typing a space")
        suite.expect(!lost.isTottiHeld, "the hardware release lets totti go")
        suite.expect(lost.releaseBecauseSpaceIsUp() == .pass, "a second hardware release does nothing")

        suite.expect(TottiKeyEngine.holdReconciliation(engineHeld: true, sameHold: true, spaceDown: true) == .recheck,
                     "space still down keeps the hold under watch")
        suite.expect(TottiKeyEngine.holdReconciliation(engineHeld: true, sameHold: true, spaceDown: false) == .release,
                     "space physically up releases a hold whose key-up was lost")
        suite.expect(TottiKeyEngine.holdReconciliation(engineHeld: true, sameHold: false, spaceDown: false) == .recheck,
                     "a newer press is not released by the previous press's reading")
        suite.expect(TottiKeyEngine.holdReconciliation(engineHeld: false, sameHold: true, spaceDown: false) == .idle,
                     "an engine that already released does not release again")
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Carbon.HIToolbox
import Foundation

enum KeyMappingTests {
    static func run(_ suite: TestSuite) {
        storage(suite)
        keys(suite)
    }

    private static func storage(_ suite: TestSuite) {
        suite.expect(KeyMappingStore.load(from: nil).isEmpty, "a missing mapping list is empty")
        suite.expect(KeyMappingStore.load(from: "[]").isEmpty, "the default mapping list is empty")
        suite.expect(KeyMappingStore.load(from: "{").isEmpty, "a broken mapping list is ignored")

        let letter = GlobalShortcut(keyCode: Int64(kVK_ANSI_J), modifiers: [.totti])
        let arrow = GlobalShortcut(keyCode: Int64(kVK_LeftArrow), modifiers: [])
        let plain = GlobalShortcut(keyCode: Int64(kVK_ANSI_J), modifiers: [])
        let command = GlobalShortcut(keyCode: Int64(kVK_ANSI_C), modifiers: [.command])
        let paste = GlobalShortcut(keyCode: Int64(kVK_ANSI_V), modifiers: [.command])
        let space = GlobalShortcut(keyCode: Int64(kVK_Space), modifiers: [])
        let tottiArrow = GlobalShortcut(keyCode: Int64(kVK_LeftArrow), modifiers: [.totti])

        if case .failure(.emptyName) = KeyMappingStore.updated([], with: KeyMappingDraft(
            name: "  ", source: letter, target: arrow)) {
            suite.expect(true, "a blank mapping name is refused")
        } else {
            suite.expect(false, "a blank mapping name is refused")
        }
        if case .failure(.missingSource) = KeyMappingStore.updated([], with: KeyMappingDraft(
            name: "向左", target: arrow)) {
            suite.expect(true, "a mapping without a source is refused")
        } else {
            suite.expect(false, "a mapping without a source is refused")
        }
        if case .failure(.missingTarget) = KeyMappingStore.updated([], with: KeyMappingDraft(
            name: "向左", source: letter)) {
            suite.expect(true, "a mapping without a target is refused")
        } else {
            suite.expect(false, "a mapping without a target is refused")
        }
        if case .failure(.bareSpace) = KeyMappingStore.updated([], with: KeyMappingDraft(
            name: "空格", source: space, target: arrow)) {
            suite.expect(true, "the space bar itself cannot be a source")
        } else {
            suite.expect(false, "the space bar itself cannot be a source")
        }
        if case .failure(.targetContainsTotti) = KeyMappingStore.updated([], with: KeyMappingDraft(
            name: "不能发出", source: letter, target: tottiArrow)) {
            suite.expect(true, "a target that contains totti is refused")
        } else {
            suite.expect(false, "a target that contains totti is refused")
        }
        if case .failure(.identical) = KeyMappingStore.updated([], with: KeyMappingDraft(
            name: "相同", source: plain, target: plain)) {
            suite.expect(true, "a mapping whose source and target match is refused")
        } else {
            suite.expect(false, "a mapping whose source and target match is refused")
        }

        guard case .success(let firstList) = KeyMappingStore.updated([], with: KeyMappingDraft(
            name: "  向左  ", source: letter, target: arrow)) else {
            suite.expect(false, "the first mapping is saved")
            return
        }
        suite.expect(firstList.count == 1 && firstList[0].name == "向左", "the saved name drops surrounding spaces")
        let first = firstList[0]
        suite.expect(first.source.shortcut == letter && first.target.shortcut == arrow,
                     "totti+J can point at the left arrow")
        suite.expect(KeyMappingStore.load(from: KeyMappingStore.encode(firstList)) == firstList,
                     "a mapping list reads back as it was written")

        if case .failure(.duplicateName) = KeyMappingStore.updated(firstList, with: KeyMappingDraft(
            name: "向左", source: plain, target: arrow)) {
            suite.expect(true, "two mappings cannot share a name")
        } else {
            suite.expect(false, "two mappings cannot share a name")
        }
        if case .failure(.duplicateSource) = KeyMappingStore.updated(firstList, with: KeyMappingDraft(
            name: "另一个", source: letter, target: paste)) {
            suite.expect(true, "two mappings cannot share a source combination")
        } else {
            suite.expect(false, "two mappings cannot share a source combination")
        }

        guard case .success(let both) = KeyMappingStore.updated(firstList, with: KeyMappingDraft(
            name: "复制", source: command, target: paste)),
              case .success(let withPlain) = KeyMappingStore.updated(both, with: KeyMappingDraft(
                name: "单独 J", source: plain, target: arrow)) else {
            suite.expect(false, "a plain key can be mapped beside the same key with totti")
            return
        }
        suite.expect(withPlain.count == 3, "plain J and totti+J are different sources")

        guard case .success(let edited) = KeyMappingStore.updated(withPlain, with: KeyMappingDraft(
            id: first.id, name: "向左改", source: letter, target: paste)) else {
            suite.expect(false, "an existing mapping can be edited")
            return
        }
        suite.expect(edited[0].id == first.id && edited[0].name == "向左改" && edited[0].target.shortcut == paste,
                     "editing keeps the same rule in the same place")
        suite.expect(edited.map { $0.id } == withPlain.map { $0.id }, "editing does not reorder the list")

        let removed = KeyMappingStore.deleting(first.id, from: edited)
        suite.expect(removed.count == 2 && removed.allSatisfy { $0.id != first.id },
                     "delete removes only the chosen mapping")
    }

    private static func keys(_ suite: TestSuite) {
        let letter = GlobalShortcut(keyCode: Int64(kVK_ANSI_J), modifiers: [.totti])
        let arrow = GlobalShortcut(keyCode: Int64(kVK_LeftArrow), modifiers: [])
        let plain = GlobalShortcut(keyCode: Int64(kVK_ANSI_J), modifiers: [])
        let a = GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: [])
        let b = GlobalShortcut(keyCode: Int64(kVK_ANSI_B), modifiers: [])
        let mapping = KeyMapping(id: UUID(), name: "向左",
                                 source: KeyMappingShortcut(letter), target: KeyMappingShortcut(arrow))
        let chained = KeyMapping(id: UUID(), name: "继续",
                                 source: KeyMappingShortcut(a), target: KeyMappingShortcut(b))
        var engine = KeyMappingEngine(mappings: [mapping, chained])

        func event(_ shortcut: GlobalShortcut, down: Bool, repeat repeatDown: Bool = false,
                   synthesized: Bool = false) -> KeyMappingEvent {
            KeyMappingEvent(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers,
                            isKeyDown: down, isAutoRepeat: repeatDown, isSynthesized: synthesized)
        }

        suite.expect(engine.process(event(letter, down: true)) == .emitDown(arrow),
                     "totti+J presses the left arrow")
        suite.expect(engine.process(event(letter, down: true, repeat: true)) == .emitRepeat(arrow),
                     "holding totti+J keeps the left arrow down")
        suite.expect(engine.process(event(GlobalShortcut(keyCode: letter.keyCode, modifiers: []), down: false))
                        == .emitUp(arrow),
                     "releasing the source lifts the target even after the modifiers are gone")
        suite.expect(engine.process(event(GlobalShortcut(keyCode: letter.keyCode, modifiers: []), down: false)) == .pass,
                     "a second release does nothing")

        suite.expect(engine.process(event(GlobalShortcut(keyCode: letter.keyCode, modifiers: [.command]), down: true)) == .pass,
                     "command-J is not totti+J")
        suite.expect(engine.process(event(plain, down: true)) == .pass,
                     "plain J is not the totti mapping")
        suite.expect(engine.process(event(letter, down: true, synthesized: true)) == .pass,
                     "a key the app itself posted is not mapped again")
        suite.expect(engine.process(event(a, down: true, synthesized: true)) == .pass,
                     "a posted A is not turned into B")
        suite.expect(engine.process(event(a, down: true)) == .emitDown(b),
                     "a real A still follows its own mapping")
        suite.expect(KeyMappingEngine.owns(letter, among: [mapping]),
                     "a running mapping claims its source")
        suite.expect(!KeyMappingEngine.owns(plain, among: [mapping]),
                     "the same key without totti is not that mapping")

        let bare = GlobalShortcutModifiers()
        suite.expect(KeyMappingChordMark.modifiers(bare, userData: TottiKeyMark.chord, tottiIsHeld: true) == [.totti],
                     "a chord mark counts while totti is held")
        suite.expect(KeyMappingChordMark.modifiers(bare, userData: TottiKeyMark.chord, tottiIsHeld: false) == bare,
                     "a chord mark is ignored once totti has been released")
        suite.expect(KeyMappingChordMark.modifiers([.shift], userData: TottiKeyMark.chord, tottiIsHeld: true)
                        == [.shift, .totti],
                     "a chord mark keeps the system modifiers that were already down")
        suite.expect(KeyMappingChordMark.modifiers(bare, userData: TottiKeyMark.syntheticSpace, tottiIsHeld: true) == bare,
                     "a posted key does not become a totti chord")

        var queue = KeyMappingPostQueue()
        let right = GlobalShortcut(keyCode: Int64(kVK_RightArrow), modifiers: [])
        queue.enqueue(right, down: true, autoRepeat: false)
        queue.enqueue(right, down: false, autoRepeat: false)
        let posted = queue.drain()
        suite.expect(posted.count == 2 && posted[0].isKeyDown && !posted[1].isKeyDown
                        && posted[0].shortcut == right && posted[1].shortcut == right,
                     "a mapped key goes down before it comes up")
        suite.expect(queue.drain().isEmpty, "draining the post queue takes everything")
    }
}

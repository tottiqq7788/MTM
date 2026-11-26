// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Carbon.HIToolbox
import Foundation

/// One saved key, stored by its code and modifier bits. A bare arrow has no
/// modifier word, so this does not go through the shortcut string that
/// requires one.
struct KeyMappingShortcut: Equatable, Codable {
    var keyCode: Int64
    var modifiers: Int

    init(_ shortcut: GlobalShortcut) {
        keyCode = shortcut.keyCode
        modifiers = shortcut.modifiers.intersection(.validMask).rawValue
    }

    var shortcut: GlobalShortcut {
        GlobalShortcut(keyCode: keyCode,
                       modifiers: GlobalShortcutModifiers(rawValue: modifiers).intersection(.validMask))
    }
}

/// One named replacement. The id stays put when the rule is edited.
struct KeyMapping: Equatable, Identifiable, Codable {
    var id: UUID
    var name: String
    var source: KeyMappingShortcut
    var target: KeyMappingShortcut
}

/// What the editor is holding before it is accepted.
struct KeyMappingDraft: Equatable {
    var id: UUID?
    var name: String
    var source: GlobalShortcut?
    var target: GlobalShortcut?

    init(id: UUID? = nil, name: String = "", source: GlobalShortcut? = nil, target: GlobalShortcut? = nil) {
        self.id = id
        self.name = name
        self.source = source
        self.target = target
    }

    init(_ mapping: KeyMapping) {
        id = mapping.id
        name = mapping.name
        source = mapping.source.shortcut
        target = mapping.target.shortcut
    }
}

enum KeyMappingFailure: Equatable, Error {
    case emptyName
    case missingSource
    case missingTarget
    case bareSpace
    case duplicateName
    case duplicateSource
    case targetContainsTotti
    case identical
}

enum KeyMappingStore {
    static func load(from json: String?) -> [KeyMapping] {
        guard let json, let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([KeyMapping].self, from: data) else { return [] }
        return decoded
    }

    static func encode(_ mappings: [KeyMapping]) -> String {
        guard let data = try? JSONEncoder().encode(mappings),
              let text = String(data: data, encoding: .utf8) else { return "[]" }
        return text
    }

    /// The space bar that still types a space. Command-space is a different key.
    static func isBareSpace(_ shortcut: GlobalShortcut) -> Bool {
        shortcut.keyCode == Int64(kVK_Space)
            && shortcut.modifiers.intersection([.control, .option, .shift, .command, .totti]).isEmpty
    }

    /// Inserts a new rule at the end, or writes an edit back where it was.
    static func updated(_ mappings: [KeyMapping], with draft: KeyMappingDraft) -> Result<[KeyMapping], KeyMappingFailure> {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { return .failure(.emptyName) }
        guard let source = draft.source else { return .failure(.missingSource) }
        guard let target = draft.target else { return .failure(.missingTarget) }
        let sourceShortcut = KeyMappingShortcut(source)
        let targetShortcut = KeyMappingShortcut(target)
        if isBareSpace(sourceShortcut.shortcut) { return .failure(.bareSpace) }
        if targetShortcut.shortcut.modifiers.contains(.totti) { return .failure(.targetContainsTotti) }
        if sourceShortcut == targetShortcut { return .failure(.identical) }
        let others = mappings.filter { $0.id != draft.id }
        if others.contains(where: { $0.name == name }) { return .failure(.duplicateName) }
        if others.contains(where: { $0.source == sourceShortcut }) { return .failure(.duplicateSource) }
        let saved = KeyMapping(id: draft.id ?? UUID(), name: name,
                               source: sourceShortcut, target: targetShortcut)
        var next = mappings
        if let id = draft.id, let index = next.firstIndex(where: { $0.id == id }) {
            next[index] = saved
        } else {
            next.append(saved)
        }
        return .success(next)
    }

    static func deleting(_ id: UUID, from mappings: [KeyMapping]) -> [KeyMapping] {
        mappings.filter { $0.id != id }
    }
}

/// One key the mapping listener sees. Times are not needed: a match is the
/// whole combination, and a release is the key that was pressed.
struct KeyMappingEvent: Equatable {
    var keyCode: Int64
    var modifiers: GlobalShortcutModifiers
    var isKeyDown: Bool
    var isAutoRepeat: Bool
    var isSynthesized: Bool
}

enum KeyMappingOutcome: Equatable {
    case pass
    case emitDown(GlobalShortcut)
    case emitRepeat(GlobalShortcut)
    case emitUp(GlobalShortcut)
}

/// The chord mark is only meaningful while the space bar is still Totti.
/// A mark left on a later hardware event must not keep mapping that key.
enum KeyMappingChordMark {
    static func modifiers(_ eventModifiers: GlobalShortcutModifiers,
                          userData: Int64,
                          tottiIsHeld: Bool) -> GlobalShortcutModifiers {
        guard userData == TottiKeyMark.chord, tottiIsHeld else { return eventModifiers }
        var modifiers = eventModifiers
        modifiers.insert(.totti)
        return modifiers
    }
}

/// Target keys waiting to be posted. Down stays ahead of up, because the
/// listener that recorded them may still be inside its callback.
struct KeyMappingPostQueue: Equatable {
    struct Item: Equatable {
        var shortcut: GlobalShortcut
        var isKeyDown: Bool
        var isAutoRepeat: Bool
    }

    private(set) var items: [Item] = []

    mutating func enqueue(_ shortcut: GlobalShortcut, down: Bool, autoRepeat: Bool) {
        items.append(Item(shortcut: shortcut, isKeyDown: down, isAutoRepeat: autoRepeat))
    }

    mutating func drain() -> [Item] {
        let batch = items
        items.removeAll()
        return batch
    }
}

/// Decides when a key is replaced. A posted target is marked synthesized, so
/// it cannot match another rule on the way back through the listener.
struct KeyMappingEngine {
    var mappings: [KeyMapping]
    private(set) var heldTarget: GlobalShortcut?
    private(set) var heldSourceKey: Int64?

    init(mappings: [KeyMapping] = []) {
        self.mappings = mappings
    }

    mutating func reset() -> GlobalShortcut? {
        let target = heldTarget
        heldTarget = nil
        heldSourceKey = nil
        return target
    }

    static func owns(_ shortcut: GlobalShortcut, among mappings: [KeyMapping]) -> Bool {
        let wanted = KeyMappingShortcut(shortcut)
        return mappings.contains { $0.source == wanted }
    }

    mutating func process(_ event: KeyMappingEvent) -> KeyMappingOutcome {
        if event.isSynthesized { return .pass }
        if event.isKeyDown {
            let source = KeyMappingShortcut(GlobalShortcut(
                keyCode: event.keyCode,
                modifiers: event.modifiers.intersection(.validMask)))
            guard let mapping = mappings.first(where: { $0.source == source }) else { return .pass }
            let target = mapping.target.shortcut
            heldSourceKey = event.keyCode
            heldTarget = target
            return event.isAutoRepeat ? .emitRepeat(target) : .emitDown(target)
        }
        guard heldSourceKey == event.keyCode, let target = heldTarget else { return .pass }
        heldSourceKey = nil
        heldTarget = nil
        return .emitUp(target)
    }
}

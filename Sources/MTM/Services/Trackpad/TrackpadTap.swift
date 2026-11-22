// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// A short trackpad tap with an exact finger count. Two and six fingers are
/// not values here, so they cannot be stored or fired as a five-finger tap.
enum TrackpadTapGesture: Int, Codable, CaseIterable, Equatable {
    case three = 3
    case four = 4
    case five = 5
}

/// One gesture belongs to one trigger. A global shortcut role keeps the storage
/// key it already had. Every other shortcut setting uses a prefixed key, so an
/// old map still decodes and a new row cannot collide with it.
enum TrackpadTapTarget {
    static let layoutPrefix = "layout:"
    static let radialProfilePrefix = "radial-profile:"
    static let radialItemPrefix = "radial-item:"
    static let commandBarPrefix = "cb:"
    static let keyMappingPrefix = "keymap:"
    static let mousePrefix = "mouse:"
    static let editorPrefix = "editor:"

    static func layoutKey(_ action: WindowLayoutAction) -> String {
        layoutPrefix + action.rawValue
    }

    static func radialProfileKey(_ id: UUID) -> String {
        radialProfilePrefix + id.uuidString
    }

    static func radialItemKey(_ id: UUID) -> String {
        radialItemPrefix + id.uuidString
    }

    static func commandBarKey(_ stableKey: String) -> String {
        commandBarPrefix + stableKey
    }

    static func keyMappingKey(_ id: UUID) -> String {
        keyMappingPrefix + id.uuidString
    }

    static func mouseKey(_ button: Int64) -> String {
        mousePrefix + String(button)
    }

    static func editorKey(_ tool: ScreenshotSupport.Tool) -> String {
        editorPrefix + tool.rawValue
    }

    static func accepts(_ key: String) -> Bool {
        if GlobalShortcutRole.allCases.contains(where: { $0.storageKey == key }) { return true }
        if layoutAction(in: key) != nil { return true }
        if radialProfileID(in: key) != nil { return true }
        if radialItemID(in: key) != nil { return true }
        if keyMappingID(in: key) != nil { return true }
        if mouseButton(in: key) != nil { return true }
        if editorTool(in: key) != nil { return true }
        if let stableKey = commandBarStableKey(in: key), !stableKey.isEmpty { return true }
        return false
    }

    static func feature(of key: String) -> AppFeature? {
        if let role = GlobalShortcutRole.allCases.first(where: { $0.storageKey == key }) {
            return role.feature
        }
        if layoutAction(in: key) != nil { return .windowLayout }
        if radialProfileID(in: key) != nil || radialItemID(in: key) != nil { return .radialMenu }
        if commandBarStableKey(in: key) != nil { return .commandBar }
        if mouseButton(in: key) != nil { return .mouseButtonShortcuts }
        if editorTool(in: key) != nil { return .screenshot }
        return nil
    }

    static func layoutAction(in key: String) -> WindowLayoutAction? {
        guard let raw = suffix(of: key, prefix: layoutPrefix),
              let action = WindowLayoutAction(rawValue: raw), action.supportsShortcut else { return nil }
        return action
    }

    static func radialProfileID(in key: String) -> UUID? {
        guard let raw = suffix(of: key, prefix: radialProfilePrefix) else { return nil }
        return UUID(uuidString: raw)
    }

    static func radialItemID(in key: String) -> UUID? {
        guard let raw = suffix(of: key, prefix: radialItemPrefix) else { return nil }
        return UUID(uuidString: raw)
    }

    static func keyMappingID(in key: String) -> UUID? {
        guard let raw = suffix(of: key, prefix: keyMappingPrefix) else { return nil }
        return UUID(uuidString: raw)
    }

    static func mouseButton(in key: String) -> Int64? {
        guard let raw = suffix(of: key, prefix: mousePrefix), let button = Int64(raw),
              MouseButtonShortcutSupport.canMap(button) else { return nil }
        return button
    }

    static func editorTool(in key: String) -> ScreenshotSupport.Tool? {
        guard let raw = suffix(of: key, prefix: editorPrefix),
              let tool = ScreenshotSupport.Tool(rawValue: raw),
              ScreenshotSupport.Tool.editorTools.contains(tool) else { return nil }
        return tool
    }

    static func commandBarStableKey(in key: String) -> String? {
        suffix(of: key, prefix: commandBarPrefix)
    }

    private static func suffix(of key: String, prefix: String) -> String? {
        guard key.hasPrefix(prefix) else { return nil }
        return String(key.dropFirst(prefix.count))
    }
}

/// One gesture belongs to one trigger. The stored object maps that trigger's
/// key to 3, 4 or 5. An empty object means every row is unused.
enum TrackpadTapAssignments {
    /// Set while Settings builds its directory, so each row's search words
    /// use that build's language. The directory stub in tests has no place
    /// of its own to keep the language.
    static var searchLanguage: AppLanguage = .enUS

    /// The app installs these. The shortcut model itself stays free of the
    /// services that draw a name or reopen the contact stream, so the tests
    /// can compile this file without those services.
    static var storedDidChange: () -> Void = {}
    static var commandBarOwnerTitle: (String) -> String? = { $0 }
    static func decode(_ raw: String) -> [String: TrackpadTapGesture] {
        guard let data = raw.data(using: .utf8),
              let object = try? JSONDecoder().decode([String: Int].self, from: data) else {
            return [:]
        }
        var claimed: [TrackpadTapGesture: String] = [:]
        var map: [String: TrackpadTapGesture] = [:]
        for key in object.keys.sorted() {
            guard TrackpadTapTarget.accepts(key), let gesture = TrackpadTapGesture(rawValue: object[key] ?? 0),
                  claimed[gesture] == nil else { continue }
            claimed[gesture] = key
            map[key] = gesture
        }
        return map
    }

    static func encode(_ map: [String: TrackpadTapGesture]) -> String {
        let object = Dictionary(uniqueKeysWithValues: map.map { ($0.key, $0.value.rawValue) })
        guard let data = try? JSONEncoder().encode(object),
              let raw = String(data: data, encoding: .utf8) else { return "{}" }
        return raw
    }

    static func owner(of gesture: TrackpadTapGesture, in map: [String: TrackpadTapGesture]) -> String? {
        map.first { $0.value == gesture }?.key
    }

    /// `nil` clears the role. Choosing a gesture takes it off every other role.
    static func setting(_ gesture: TrackpadTapGesture?,
                        for storageKey: String,
                        in map: [String: TrackpadTapGesture]) -> [String: TrackpadTapGesture] {
        var next = map
        next[storageKey] = nil
        guard let gesture else { return next }
        for (key, value) in next where value == gesture {
            next[key] = nil
        }
        next[storageKey] = gesture
        return next
    }

    /// Drops these triggers from the saved map. A missing key is left alone,
    /// so cancelling a new rule that never chose a tap does not rewrite the
    /// preference.
    static func removeStored(_ keys: some Sequence<String>, defaults: UserDefaults = .standard) {
        let dropping = Set(keys)
        guard !dropping.isEmpty else { return }
        let raw = defaults.string(forKey: DefaultsKey.trackpadTapAssignments) ?? "{}"
        var map = decode(raw)
        let before = map.count
        for key in dropping { map[key] = nil }
        guard map.count != before else { return }
        defaults.set(encode(map), forKey: DefaultsKey.trackpadTapAssignments)
        storedDidChange()
    }

    static func removeStored(_ key: String, defaults: UserDefaults = .standard) {
        removeStored([key], defaults: defaults)
    }

    /// Whether this saved trigger should open the contact stream. A feature
    /// that is switched off, or a row that has already been deleted, does not
    /// keep the finger count away from middle click and the wheel's own tap.
    static func shouldListen(_ key: String, defaults: UserDefaults = .standard) -> Bool {
        guard TrackpadTapTarget.accepts(key) else { return false }
        if let role = GlobalShortcutRole.allCases.first(where: { $0.storageKey == key }) {
            return role.feature.isAvailable
        }
        if TrackpadTapTarget.layoutAction(in: key) != nil {
            return AppFeature.windowLayout.isAvailable
        }
        if TrackpadTapTarget.radialProfileID(in: key) != nil || TrackpadTapTarget.radialItemID(in: key) != nil {
            guard AppFeature.radialMenu.isAvailable,
                  defaults.bool(forKey: DefaultsKey.radialMenuEnabled) else { return false }
            let profiles = RadialMenuSupport.decodeProfiles(
                defaults.data(forKey: DefaultsKey.radialMenuProfiles), defaults: defaults)
            if let id = TrackpadTapTarget.radialProfileID(in: key) {
                return profiles.contains { $0.id == id }
            }
            if let id = TrackpadTapTarget.radialItemID(in: key) {
                return RadialMenuSupport.shortcutItem(id: id, in: profiles) != nil
            }
            return false
        }
        if TrackpadTapTarget.commandBarStableKey(in: key) != nil {
            return AppFeature.commandBar.isAvailable
        }
        if let id = TrackpadTapTarget.keyMappingID(in: key) {
            return KeyMappingStore.load(from: defaults.string(forKey: DefaultsKey.keyMappings))
                .contains { $0.id == id }
        }
        if TrackpadTapTarget.mouseButton(in: key) != nil {
            return AppFeature.mouseButtonShortcuts.isAvailable
                && defaults.bool(forKey: DefaultsKey.mouseButtonShortcutsEnabled)
        }
        if TrackpadTapTarget.editorTool(in: key) != nil {
            return AppFeature.screenshot.isAvailable
        }
        return false
    }

    /// The name shown when another row already holds this tap.
    static func ownerTitle(for key: String, language: AppLanguage) -> String? {
        let strings = Strings.localized(language)
        if let role = GlobalShortcutRole.allCases.first(where: { $0.storageKey == key }) {
            return role.title(strings)
        }
        if let action = TrackpadTapTarget.layoutAction(in: key) {
            return action.title(FeatureStrings.windowLayout(language))
        }
        let defaults = UserDefaults.standard
        if let id = TrackpadTapTarget.radialProfileID(in: key) {
            let profiles = RadialMenuSupport.decodeProfiles(
                defaults.data(forKey: DefaultsKey.radialMenuProfiles), defaults: defaults)
            return profiles.first { $0.id == id }?.displayName(FeatureStrings.radialMenu(language))
        }
        if let id = TrackpadTapTarget.radialItemID(in: key) {
            let profiles = RadialMenuSupport.decodeProfiles(
                defaults.data(forKey: DefaultsKey.radialMenuProfiles), defaults: defaults)
            guard let item = RadialMenuSupport.shortcutItem(id: id, in: profiles) else { return nil }
            if !item.name.isEmpty { return item.name }
            return GlobalShortcut(storageValue: item.payload)?.displayString
                ?? FeatureStrings.radialMenu(language).kindShortcut
        }
        if let stableKey = TrackpadTapTarget.commandBarStableKey(in: key) {
            return commandBarOwnerTitle(stableKey)
        }
        if let id = TrackpadTapTarget.keyMappingID(in: key) {
            return KeyMappingStore.load(from: defaults.string(forKey: DefaultsKey.keyMappings))
                .first { $0.id == id }?.name
        }
        if let button = TrackpadTapTarget.mouseButton(in: key) {
            return MouseButtonShortcutSupport.buttonName(for: button,
                                                         strings: FeatureStrings.mouseButtons(language))
        }
        if let tool = TrackpadTapTarget.editorTool(in: key) {
            return tool.screenshotTitle(FeatureStrings.screenshot(language))
        }
        return nil
    }

    /// Gesture names bound to keys with this prefix. Key mapping has no hub
    /// feature, so its page asks for these words directly.
    static func boundGestureNames(prefix: String, language: AppLanguage, raw: String? = nil) -> [String] {
        let stored = raw ?? UserDefaults.standard.string(forKey: DefaultsKey.trackpadTapAssignments)
        let map = decode(stored ?? "{}")
        let text = TrackpadTapStrings.localized(language)
        var words: [String] = []
        for key in map.keys.sorted() where key.hasPrefix(prefix) {
            guard let gesture = map[key] else { continue }
            let name = text.title(for: gesture)
            if !words.contains(name) { words.append(name) }
        }
        return words
    }

    /// Words that should find the row this gesture is bound to. With nothing
    /// bound, the blackout row still matches the three tap names.
    static func searchTitles(for feature: AppFeature,
                             language: AppLanguage,
                             raw: String? = nil) -> [String] {
        let stored = raw ?? UserDefaults.standard.string(forKey: DefaultsKey.trackpadTapAssignments)
        let map = decode(stored ?? "{}")
        let text = TrackpadTapStrings.localized(language)
        var words: [String] = []
        if feature == .cleaningMode {
            words.append(contentsOf: [text.emptyBox, text.three, text.four, text.five])
        }
        for key in map.keys.sorted() where TrackpadTapTarget.feature(of: key) == feature {
            guard let gesture = map[key] else { continue }
            let name = text.title(for: gesture)
            if !words.contains(name) { words.append(name) }
        }
        return words
    }
}

/// The pad's contact centroid in normalized units.
struct TrackpadTapPoint: Equatable {
    var x: Float
    var y: Float
}

/// Decides a short tap from one device's contact frames. A count above five,
/// a count that falls and then rises, or a long contact ends the candidate.
/// The centroid is compared only while the count stays at its peak: fingers
/// landing and lifting move that average even when the hand is still. Two
/// frames at the peak are required so a single noisy frame cannot fire.
struct TrackpadTapRecognizer {
    private static let minimumDuration: TimeInterval = 0.025
    private static let maximumDuration: TimeInterval = 0.45
    private static let maximumMovement: Float = 0.065
    private static let minimumFrames = 2

    private var startedAt: TimeInterval?
    private var origin: TrackpadTapPoint?
    private var peak = 0
    private var framesAtPeak = 0
    private var lastCount = 0
    private var invalid = false
    private var dropped = false

    mutating func reset() {
        self = TrackpadTapRecognizer()
    }

    /// Returns 3, 4 or 5 when the pad has just emptied into a tap. Every
    /// other frame, and every rejected lift, returns nil.
    mutating func receive(fingerCount: Int, center: TrackpadTapPoint?, at now: TimeInterval) -> Int? {
        if fingerCount <= 0 {
            defer { reset() }
            guard let startedAt, !invalid, framesAtPeak >= Self.minimumFrames else { return nil }
            let duration = now - startedAt
            guard duration >= Self.minimumDuration, duration <= Self.maximumDuration else { return nil }
            return TrackpadTapGesture(rawValue: peak) == nil ? nil : peak
        }
        if fingerCount > 5 {
            invalid = true
            return nil
        }
        // A finger lifting is the end of a tap. A count that falls and then
        // climbs again is a different gesture, so the candidate is discarded.
        if dropped, fingerCount > lastCount {
            invalid = true
        } else if peak > 0, fingerCount < peak {
            dropped = true
        }
        lastCount = fingerCount
        if fingerCount > peak {
            // A new finger resets the reference. The jump from one finger's
            // position to the whole hand is not a swipe.
            peak = fingerCount
            framesAtPeak = 1
            origin = center
            if startedAt == nil { startedAt = now }
        } else if fingerCount == peak {
            framesAtPeak += 1
            if let origin, let center {
                let dx = center.x - origin.x
                let dy = center.y - origin.y
                if dx * dx + dy * dy > Self.maximumMovement * Self.maximumMovement {
                    invalid = true
                }
            }
        }
        if let startedAt, now - startedAt > Self.maximumDuration {
            invalid = true
        }
        return nil
    }
}

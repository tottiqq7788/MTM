// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum TrackpadTapTests {
    static func run(_ suite: TestSuite) {
        assignments(suite)
        recognizer(suite)
        backup(suite)
        search(suite)
    }

    private static func assignments(_ suite: TestSuite) {
        let blackout = GlobalShortcutRole.screenBlackout.storageKey
        let screenshot = GlobalShortcutRole.screenshot.storageKey
        var map = TrackpadTapAssignments.setting(.three, for: blackout, in: [:])
        suite.expect(map[blackout] == .three && map.count == 1,
                     "a three-finger tap binds to the row that chose it")
        map = TrackpadTapAssignments.setting(.three, for: screenshot, in: map)
        suite.expect(map[screenshot] == .three && map[blackout] == nil,
                     "choosing a tap that another row holds takes it off that row")
        map = TrackpadTapAssignments.setting(.four, for: blackout, in: map)
        suite.expect(map[blackout] == .four && map[screenshot] == .three,
                     "three, four and five finger taps are chosen independently")
        map = TrackpadTapAssignments.setting(nil, for: screenshot, in: map)
        suite.expect(map[screenshot] == nil && map[blackout] == .four,
                     "clearing one row leaves the other tap where it is")

        let raw = TrackpadTapAssignments.encode(map)
        let decoded = TrackpadTapAssignments.decode(raw)
        suite.expect(decoded == map, "a saved tap map round-trips through the preference string")
        let crowded = """
        {"\(blackout)":3,"\(screenshot)":3,"unknown":4,"\(GlobalShortcutRole.shelf.storageKey)":2}
        """
        let cleaned = TrackpadTapAssignments.decode(crowded)
        suite.expect(cleaned.count == 1 && cleaned[blackout] == .three,
                     "a duplicate, an unknown row and a two-finger value are dropped")
        suite.expect(TrackpadTapAssignments.decode("not json").isEmpty,
                     "an unreadable preference means no tap is bound")

        let leftHalf = TrackpadTapTarget.layoutKey(.leftHalf)
        let profile = TrackpadTapTarget.radialProfileKey(UUID())
        let command = TrackpadTapTarget.commandBarKey("app.bundle.example")
        map = TrackpadTapAssignments.setting(.four, for: leftHalf, in: map)
        suite.expect(map[leftHalf] == .four && map[blackout] == nil,
                     "a window-layout tap takes the finger count from a shortcut role")
        let extended = TrackpadTapAssignments.encode(
            TrackpadTapAssignments.setting(.three, for: profile, in: [leftHalf: .five, command: .four]))
        let roundTrip = TrackpadTapAssignments.decode(extended)
        suite.expect(roundTrip[leftHalf] == .five && roundTrip[profile] == .three && roundTrip[command] == .four,
                     "layout, radial-menu and command-bar taps round-trip")
        let rejected = """
        {"\(leftHalf)":5,"layout:nope":3,"mouse:1":4,"mouse:3":3,"editor:image":5,"editor:arrow":4,"cb:":3}
        """
        let kept = TrackpadTapAssignments.decode(rejected)
        suite.expect(kept == [leftHalf: .five, TrackpadTapTarget.mouseKey(3): .three,
                              TrackpadTapTarget.editorKey(.arrow): .four],
                     "unknown layout, unmappable mouse buttons, the image tool and an empty command-bar key are dropped")
        suite.expect(TrackpadTapTarget.feature(of: leftHalf) == .windowLayout
                     && TrackpadTapTarget.feature(of: profile) == .radialMenu
                     && TrackpadTapTarget.feature(of: command) == .commandBar
                     && TrackpadTapTarget.feature(of: blackout) == .cleaningMode,
                     "a tap key still names the feature whose settings should find it")
        suite.expect(TrackpadTapAssignments.ownerTitle(for: leftHalf, language: .zhHans) != nil,
                     "a window-layout tap can name the action that holds it")
    }

    private static func recognizer(_ suite: TestSuite) {
        suite.expect(tap([3, 3], until: 0.08) == 3, "two still frames of three fingers are a tap")
        suite.expect(tap([4, 4, 4], until: 0.1) == 4, "a four-finger tap reports four")
        suite.expect(tap([5, 5], until: 0.1) == 5, "a five-finger tap reports five")
        suite.expect(tap([2, 2], until: 0.1) == nil, "two fingers do not fire and are not five")
        suite.expect(tap([5, 6, 5], until: 0.1) == nil, "six fingers invalidate the touch instead of becoming five")
        suite.expect(tap([3], until: 0.08) == nil, "a single frame is not enough to fire")
        suite.expect(tap([3, 3], until: 0.5) == nil, "a long press does not fire")
        suite.expect(tap([3, 2, 3], until: 0.12) == nil, "a finger count that falls and rises is not a tap")

        var moved = TrackpadTapRecognizer()
        let start = TrackpadTapPoint(x: 0.4, y: 0.4)
        let away = TrackpadTapPoint(x: 0.4, y: 0.5)
        _ = moved.receive(fingerCount: 3, center: start, at: 0)
        _ = moved.receive(fingerCount: 3, center: away, at: 0.05)
        suite.expect(moved.receive(fingerCount: 0, center: nil, at: 0.1) == nil,
                     "a swipe does not fire")

        var landing = TrackpadTapRecognizer()
        _ = landing.receive(fingerCount: 1, center: TrackpadTapPoint(x: 0.2, y: 0.45), at: 0)
        _ = landing.receive(fingerCount: 5, center: TrackpadTapPoint(x: 0.5, y: 0.5), at: 0.04)
        _ = landing.receive(fingerCount: 5, center: TrackpadTapPoint(x: 0.51, y: 0.5), at: 0.08)
        _ = landing.receive(fingerCount: 1, center: TrackpadTapPoint(x: 0.75, y: 0.45), at: 0.12)
        suite.expect(landing.receive(fingerCount: 0, center: nil, at: 0.16) == 5,
                     "fingers landing and lifting move the centroid; a still five-finger tap still fires")
    }

    private static func tap(_ counts: [Int], until lift: TimeInterval) -> Int? {
        var recognizer = TrackpadTapRecognizer()
        var fired: Int?
        for (index, count) in counts.enumerated() {
            let at = lift * Double(index) / Double(max(counts.count, 1))
            fired = recognizer.receive(fingerCount: count, center: TrackpadTapPoint(x: 0.5, y: 0.5), at: at)
        }
        return recognizer.receive(fingerCount: 0, center: nil, at: lift) ?? fired
    }

    private static func backup(_ suite: TestSuite) {
        suite.expect(Defaults.registeredDefaults[DefaultsKey.trackpadTapAssignments] as? String == "{}",
                     "an empty tap map is the registered preference")
        suite.expect(SettingsBackupSupport.exportKeys().contains(DefaultsKey.trackpadTapAssignments),
                     "the tap map is part of a settings backup")
    }

    private static func search(_ suite: TestSuite) {
        let raw = TrackpadTapAssignments.encode([
            GlobalShortcutRole.screenshot.storageKey: .three,
        ])
        let bound = TrackpadTapAssignments.searchTitles(for: .screenshot, language: .zhHans, raw: raw)
        suite.expect(bound.contains("三指轻点"),
                     "a bound tap is a search word of the row that holds it")
        let other = TrackpadTapAssignments.searchTitles(for: .shelf, language: .zhHans, raw: raw)
        suite.expect(!other.contains("三指轻点"),
                     "a tap is not a search word of a row that does not hold it")
        let layoutRaw = TrackpadTapAssignments.encode([
            TrackpadTapTarget.layoutKey(.rightHalf): .four,
        ])
        suite.expect(TrackpadTapAssignments.searchTitles(for: .windowLayout, language: .zhHans, raw: layoutRaw)
                        .contains("四指轻点"),
                     "a window-layout tap is a search word of window layout")
        let unbound = TrackpadTapAssignments.searchTitles(for: .cleaningMode, language: .zhHans, raw: "{}")
        suite.expect(unbound.contains("三指轻点") && unbound.contains("触控"),
                     "with nothing bound, the blackout row still matches the tap names")
    }
}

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

/// One gesture belongs to one shortcut role. The stored object maps a role's
/// `storageKey` to 3, 4 or 5. An empty object means every row is unused.
enum TrackpadTapAssignments {
    /// Set while Settings builds its directory, so each row's search words
    /// use that build's language. The directory stub in tests has no place
    /// of its own to keep the language.
    static var searchLanguage: AppLanguage = .enUS
    static func decode(_ raw: String) -> [String: TrackpadTapGesture] {
        guard let data = raw.data(using: .utf8),
              let object = try? JSONDecoder().decode([String: Int].self, from: data) else {
            return [:]
        }
        let known = Set(GlobalShortcutRole.allCases.map(\.storageKey))
        var claimed: [TrackpadTapGesture: String] = [:]
        var map: [String: TrackpadTapGesture] = [:]
        for key in object.keys.sorted() {
            guard known.contains(key), let gesture = TrackpadTapGesture(rawValue: object[key] ?? 0),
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
        for role in GlobalShortcutRole.allCases where role.feature == feature {
            guard let gesture = map[role.storageKey] else { continue }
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

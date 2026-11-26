// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The shortcuts and switches captured with Totti推荐 on 2026-11-26.
///
/// The file holds values that were actually saved on that Developer install,
/// and only for the features that set keeps installed, plus the shared key
/// map and the menu-bar choices. It does not hold API keys, keychain
/// accounts, model catalogs, this Mac's audio devices, window frames, or
/// Dock backup markers. Agent is not in the set, so its confirmation switch
/// stays at the registered default.
enum TottiRecommendedSettings {
    private static let fileName = "TottiRecommended.settings.plist"

    static func preferences() -> [String: Any] {
        guard let url = resourceURL(),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dictionary = plist as? [String: Any] else { return [:] }
        return dictionary
    }

    static func apply(in defaults: UserDefaults) {
        for (key, value) in preferences() {
            defaults.set(value, forKey: key)
        }
    }

    static func clear(in defaults: UserDefaults) {
        for key in preferences().keys {
            defaults.removeObject(forKey: key)
        }
    }

    /// Writes or removes the snapshot only while first-run setup is still
    /// open. Finishing onboarding freezes later edits in place.
    static func applyChoice(_ preset: FeaturePreset, in defaults: UserDefaults,
                            onboardingFinished: Bool) {
        guard !onboardingFinished else { return }
        switch preset {
        case .recommended: apply(in: defaults)
        case .empty: clear(in: defaults)
        }
    }

    private static func resourceURL() -> URL? {
        if let bundled = Bundle.main.url(forResource: "TottiRecommended.settings",
                                          withExtension: "plist") {
            return bundled
        }
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources")
            .appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: source.path) { return source }
        return nil
    }
}

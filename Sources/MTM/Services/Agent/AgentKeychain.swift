// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation
import Security

/// One generic password. The API key never goes through UserDefaults.
enum AgentKeychain {
    static let account = "api-key"

    static func serviceName(bundleID: String) -> String {
        bundleID + ".agent"
    }

    static func query(service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    @discardableResult
    static func save(_ secret: String, service: String = currentService) -> Bool {
        let trimmed = secret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else { return false }
        delete(service: service)
        var attributes = query(service: service)
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    static func load(service: String = currentService) -> String? {
        var attributes = query(service: service)
        attributes[kSecReturnData as String] = true
        attributes[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(attributes as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func delete(service: String = currentService) -> Bool {
        let status = SecItemDelete(query(service: service) as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    static var hasSecret: Bool { load() != nil }

    private static var currentService: String {
        serviceName(bundleID: Bundle.main.bundleIdentifier ?? "com.mtm.app")
    }
}

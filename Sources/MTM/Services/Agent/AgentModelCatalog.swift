// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// One saved model. The secret for `credentialID` lives in the keychain, not here.
struct AgentModelRecord: Codable, Equatable, Identifiable {
    var id: UUID
    var credentialID: UUID
    var alias: String
    var provider: String
    var customURL: String
    var modelID: String

    var label: String { AgentModelCatalog.label(alias: alias, modelID: modelID) }
}

enum AgentModelCatalogError: Equatable, Error {
    case emptyAlias
    case aliasTaken
    case noModels
}

struct AgentModelAddition: Equatable {
    var catalog: AgentModelCatalog
    var credentialID: UUID
    var keychainAccount: String
}

struct AgentModelRemoval: Equatable {
    var catalog: AgentModelCatalog
    var keychainAccount: String?
}

struct AgentLegacyMigration: Equatable {
    var catalog: AgentModelCatalog
    var credentialID: UUID
    var keychainAccount: String
    var legacyAccount: String
}

/// Saved models, the default row, and the row the conversation will use next.
struct AgentModelCatalog: Codable, Equatable {
    var records: [AgentModelRecord]
    var defaultID: UUID?
    var selectedID: UUID?

    static let empty = AgentModelCatalog(records: [], defaultID: nil, selectedID: nil)

    static func label(alias: String, modelID: String) -> String {
        alias + "-" + modelID
    }

    static func keychainAccount(for credentialID: UUID) -> String {
        "credential." + credentialID.uuidString
    }

    func record(id: UUID?) -> AgentModelRecord? {
        guard let id else { return nil }
        return records.first { $0.id == id }
    }

    /// The row a send uses: the conversation's choice, otherwise the default.
    var activeRecord: AgentModelRecord? {
        record(id: selectedID) ?? record(id: defaultID) ?? records.first
    }

    func encoded() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    static func decoded(_ raw: String) -> AgentModelCatalog {
        guard let data = raw.data(using: .utf8), !data.isEmpty,
              let catalog = try? JSONDecoder().decode(AgentModelCatalog.self, from: data) else {
            return .empty
        }
        return catalog
    }

    /// Saves every returned model under one alias and one keychain item.
    /// A named provider drops `customURL`. An alias already in the catalog is refused.
    func adding(alias rawAlias: String, provider rawProvider: String?, customURL: String,
                modelIDs: [String], credentialID: UUID = UUID()) -> Result<AgentModelAddition, AgentModelCatalogError> {
        let alias = rawAlias.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !alias.isEmpty else { return .failure(.emptyAlias) }
        if records.contains(where: { $0.alias == alias }) { return .failure(.aliasTaken) }
        var seen = Set<String>()
        var unique: [String] = []
        for id in modelIDs {
            let name = id.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, seen.insert(name).inserted else { continue }
            unique.append(name)
        }
        guard !unique.isEmpty else { return .failure(.noModels) }
        let provider = AgentProvider.sanitized(rawProvider)
        let storedURL = provider == .custom
            ? customURL.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let rows = unique.map { name in
            AgentModelRecord(id: UUID(), credentialID: credentialID, alias: alias,
                             provider: provider.rawValue, customURL: storedURL, modelID: name)
        }
        var updated = self
        updated.records.append(contentsOf: rows)
        if updated.record(id: updated.defaultID) == nil {
            updated.defaultID = rows.first?.id
        }
        if updated.record(id: updated.selectedID) == nil {
            updated.selectedID = updated.defaultID
        }
        return .success(AgentModelAddition(
            catalog: updated, credentialID: credentialID,
            keychainAccount: Self.keychainAccount(for: credentialID)))
    }

    func makingDefault(_ id: UUID) -> AgentModelCatalog {
        guard record(id: id) != nil else { return self }
        var updated = self
        updated.defaultID = id
        return updated
    }

    func selecting(_ id: UUID) -> AgentModelCatalog {
        guard record(id: id) != nil else { return self }
        var updated = self
        updated.selectedID = id
        return updated
    }

    /// A new conversation uses the default without changing which row is the default.
    func startingNewSession() -> AgentModelCatalog {
        var updated = self
        if record(id: defaultID) != nil {
            updated.selectedID = defaultID
        } else {
            updated.defaultID = records.first?.id
            updated.selectedID = updated.defaultID
        }
        return updated
    }

    /// Removes one row. The keychain account is set only when that alias has no rows left.
    func removing(_ id: UUID) -> AgentModelRemoval {
        guard let row = record(id: id) else {
            return AgentModelRemoval(catalog: self, keychainAccount: nil)
        }
        var updated = self
        updated.records.removeAll { $0.id == id }
        let account = updated.records.contains(where: { $0.credentialID == row.credentialID })
            ? nil : Self.keychainAccount(for: row.credentialID)
        if updated.record(id: updated.defaultID) == nil {
            updated.defaultID = updated.records.first?.id
        }
        if updated.record(id: updated.selectedID) == nil {
            updated.selectedID = updated.defaultID
        }
        return AgentModelRemoval(catalog: updated, keychainAccount: account)
    }

    /// One previously saved model becomes one row. An empty model name migrates nothing.
    static func migratingLegacy(provider rawProvider: String?, model: String, customURL: String,
                                alias rawAlias: String, credentialID: UUID = UUID()) -> AgentLegacyMigration? {
        let modelID = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !modelID.isEmpty else { return nil }
        let provider = AgentProvider.sanitized(rawProvider)
        let alias = rawAlias.trimmingCharacters(in: .whitespacesAndNewlines)
        let usedAlias = alias.isEmpty ? provider.rawValue : alias
        let storedURL = provider == .custom
            ? customURL.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let row = AgentModelRecord(id: UUID(), credentialID: credentialID, alias: usedAlias,
                                   provider: provider.rawValue, customURL: storedURL, modelID: modelID)
        let catalog = AgentModelCatalog(records: [row], defaultID: row.id, selectedID: row.id)
        return AgentLegacyMigration(
            catalog: catalog, credentialID: credentialID,
            keychainAccount: keychainAccount(for: credentialID),
            legacyAccount: AgentKeychain.legacyAccount)
    }
}

/// The catalog is preferences. Secrets stay in the keychain under the account the catalog names.
enum AgentModelStore {
    static func load(defaults: UserDefaults = .standard) -> AgentModelCatalog {
        AgentModelCatalog.decoded(defaults.string(forKey: DefaultsKey.agentModels) ?? "")
    }

    static func save(_ catalog: AgentModelCatalog, defaults: UserDefaults = .standard) {
        defaults.set(catalog.encoded(), forKey: DefaultsKey.agentModels)
    }

    static func migrateIfNeeded(aliasFor providerName: (AgentProvider) -> String,
                                defaults: UserDefaults = .standard) {
        if defaults.bool(forKey: DefaultsKey.agentModelsMigrated) { return }
        let model = defaults.string(forKey: DefaultsKey.agentModel) ?? ""
        let rawProvider = defaults.string(forKey: DefaultsKey.agentProvider)
        let customURL = defaults.string(forKey: DefaultsKey.agentBaseURL) ?? ""
        let provider = AgentProvider.sanitized(rawProvider)
        if let migration = AgentModelCatalog.migratingLegacy(
            provider: rawProvider, model: model, customURL: customURL,
            alias: providerName(provider)) {
            if let secret = AgentKeychain.load(account: migration.legacyAccount) {
                guard AgentKeychain.save(secret, account: migration.keychainAccount) else { return }
                _ = AgentKeychain.delete(account: migration.legacyAccount)
            }
            save(migration.catalog, defaults: defaults)
            defaults.set("", forKey: DefaultsKey.agentModel)
        }
        defaults.set(true, forKey: DefaultsKey.agentModelsMigrated)
    }

    static func migrateSavedModelIfNeeded() {
        let language = L10n.shared.language
        let strings = FeatureStrings.agent(language)
        let script = AgentProvider.script(for: language)
        migrateIfNeeded { provider in
            provider.title(script: script, custom: strings.providerCustom, local: strings.providerLocal)
        }
    }

    static func erase(defaults: UserDefaults = .standard) {
        let catalog = load(defaults: defaults)
        var accounts = Set(catalog.records.map { AgentModelCatalog.keychainAccount(for: $0.credentialID) })
        accounts.insert(AgentKeychain.legacyAccount)
        for account in accounts {
            _ = AgentKeychain.delete(account: account)
        }
        save(.empty, defaults: defaults)
    }
}

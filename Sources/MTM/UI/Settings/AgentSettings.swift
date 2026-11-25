// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct AgentSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var agent = AgentService.shared
    @AppStorage(DefaultsKey.agentEnabled) private var enabled = false
    @AppStorage(DefaultsKey.agentModels) private var catalogJSON = ""
    @AppStorage(DefaultsKey.agentRequireConfirmation) private var requireConfirmation = true
    @AppStorage(DefaultsKey.agentMaxToolCalls) private var maxCalls = AgentLimits.defaultMaxToolCalls
    @AppStorage(DefaultsKey.agentConfirmationSeconds) private var confirmationSeconds = AgentLimits.defaultConfirmationSeconds
    @AppStorage(DefaultsKey.agentInstructions) private var instructions = ""
    @AppStorage(DefaultsKey.agentShortcutEnabled) private var shortcutEnabled = true
    @AppStorage(DefaultsKey.panelUtilityAgent) private var showInPanel = true
    @AppStorage(DefaultsKey.agentHistoryEnabled) private var saveHistory = true
    @AppStorage(DefaultsKey.agentHistoryRetentionDays) private var retentionDays = 30

    @State private var showingAdd = false
    @State private var sessionCount = 0
    @State private var sessionBytes = 0

    var body: some View {
        let strings = FeatureStrings.agent(l10n.language)
        let catalog = AgentModelCatalog.decoded(catalogJSON)
        Form {
            Section {
                Toggle(strings.enable, isOn: $enabled)
                    .onChange(of: enabled) { _, _ in agent.syncWithPreferences() }
            }
            Section {
                if catalog.records.isEmpty {
                    Text(strings.emptyModels)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(catalog.records) { record in
                        HStack(spacing: 8) {
                            Button {
                                AgentModelStore.save(AgentModelStore.load().makingDefault(record.id))
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: catalog.defaultID == record.id
                                          ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(catalog.defaultID == record.id
                                                         ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                                    Text(record.label)
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(strings.defaultModel)
                            Button {
                                let removal = AgentModelStore.load().removing(record.id)
                                if let account = removal.keychainAccount {
                                    _ = AgentKeychain.delete(account: account)
                                }
                                AgentModelStore.save(removal.catalog)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .help(strings.deleteModel)
                        }
                    }
                }
            } header: {
                HStack {
                    Text(strings.availableModels)
                    Spacer()
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.borderless)
                    .help(strings.addModel)
                    .accessibilityLabel(strings.addModel)
                }
            }
            Section {
                Toggle(strings.requireConfirmation, isOn: $requireConfirmation)
                if requireConfirmation {
                    Stepper(value: $confirmationSeconds,
                            in: AgentLimits.minConfirmationSeconds...AgentLimits.maxConfirmationSeconds,
                            step: 5) {
                        Text("\(strings.confirmWait) \(confirmationSeconds)")
                    }
                } else {
                    Text(strings.directExecutionNote)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Stepper(value: $maxCalls, in: AgentLimits.minToolCalls...AgentLimits.maxToolCalls) {
                    Text("\(strings.maxCalls): \(maxCalls)")
                }
                TextField(strings.instructions, text: $instructions, axis: .vertical)
                    .lineLimit(2...5)
            }
            Section {
                Toggle(l10n.s.quickToolShortcutToggle, isOn: $shortcutEnabled)
                    .onChange(of: shortcutEnabled) { _, _ in agent.syncWithPreferences() }
                ShortcutPreferenceRow(role: .agent, isEnabled: shortcutEnabled) {
                    agent.syncWithPreferences()
                }
                if shortcutEnabled, agent.shortcutRegistrationFailed {
                    Text(l10n.s.shortcutUnavailable)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Toggle(strings.showInPanel, isOn: $showInPanel)
                Text(strings.cliHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle(strings.saveHistory, isOn: $saveHistory)
                Picker(strings.retention, selection: $retentionDays) {
                    ForEach(AgentLimits.retentionChoices, id: \.self) { days in
                        Text(String(format: strings.daysFormat, days)).tag(days)
                    }
                }
                HStack {
                    Text(String(format: strings.historyUsageFormat, sessionCount, sessionKilobytes))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(strings.clearHistory) { clearHistory() }
                }
            }
            Section {
                Text(strings.privacy)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            AgentModelStore.migrateSavedModelIfNeeded()
            refreshUsage()
        }
        .sheet(isPresented: $showingAdd) {
            AgentModelAddSheet()
        }
    }

    private var sessionKilobytes: Int {
        sessionBytes == 0 ? 0 : max(1, (sessionBytes + 1023) / 1024)
    }

    private func clearHistory() {
        guard let container = PrivateFileStore.containerURL else { return }
        AgentHistoryStore.clear(container: container)
        refreshUsage()
        agent.newSession()
    }

    private func refreshUsage() {
        guard let container = PrivateFileStore.containerURL else {
            sessionCount = 0
            sessionBytes = 0
            return
        }
        let usage = AgentHistoryStore.usage(container: container)
        sessionCount = usage.count
        sessionBytes = usage.bytes
    }
}

/// Alias, provider, address, key, test, then every model the test returned.
private struct AgentModelAddSheet: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DefaultsKey.agentModels) private var catalogJSON = ""

    @State private var alias = ""
    @State private var provider = AgentProvider.custom.rawValue
    @State private var baseURL = ""
    @State private var keyDraft = ""
    @State private var revealKey = false
    @State private var testing = false
    @State private var testResult = ""
    @State private var testToken = 0
    @State private var testedAlias = ""
    @State private var testedProvider = ""
    @State private var testedURL = ""
    @State private var testedKey = ""
    @State private var availableModels: [String] = []

    var body: some View {
        let strings = FeatureStrings.agent(l10n.language)
        VStack(alignment: .leading, spacing: 16) {
            Form {
                TextField(strings.alias, text: $alias)
                    .textFieldStyle(.roundedBorder)
                if aliasTaken {
                    Text(strings.aliasTaken)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Picker(strings.provider, selection: $provider) {
                    ForEach(AgentProvider.allCases) { item in
                        Text(item.title(script: AgentProvider.script(for: l10n.language),
                                        custom: strings.providerCustom,
                                        local: strings.providerLocal))
                            .tag(item.rawValue)
                    }
                }
                if let fixed = selectedProvider.fixedEndpoint {
                    TextField(strings.baseURL, text: .constant(fixed))
                        .textFieldStyle(.roundedBorder)
                        .disabled(true)
                } else {
                    TextField(strings.baseURL, text: $baseURL)
                        .textFieldStyle(.roundedBorder)
                }
                LabeledContent(strings.apiKey) {
                    HStack(spacing: 8) {
                        Group {
                            if revealKey {
                                TextField("", text: $keyDraft)
                            } else {
                                SecureField("", text: $keyDraft)
                            }
                        }
                        .textFieldStyle(.roundedBorder)
                        Button(revealKey ? strings.hideKey : strings.showKey) {
                            revealKey.toggle()
                        }
                        .fixedSize()
                    }
                }
                Text(strings.keychainNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Button(strings.testConnection) { test(strings) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!canTest)
                    if !testResult.isEmpty {
                        Text(testResult)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if !availableModels.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(availableModels, id: \.self) { id in
                                Text(AgentModelCatalog.label(alias: trimmedAlias, modelID: id))
                                    .font(.callout)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 180)
                }
            }
            .formStyle(.grouped)
            HStack {
                Button(strings.cancel) { dismiss() }
                Spacer()
                Button(strings.saveModel) { save(strings) }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onChange(of: alias) { _, _ in invalidate() }
        .onChange(of: provider) { _, _ in invalidate() }
        .onChange(of: baseURL) { _, _ in invalidate() }
        .onChange(of: keyDraft) { _, _ in invalidate() }
    }

    private var catalog: AgentModelCatalog { AgentModelCatalog.decoded(catalogJSON) }

    private var trimmedAlias: String {
        alias.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedKey: String {
        keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var selectedProvider: AgentProvider { AgentProvider.sanitized(provider) }

    private var activeEndpoint: String {
        AgentProvider.resolvedEndpoint(provider: provider, customURL: baseURL)
    }

    private var aliasTaken: Bool {
        !trimmedAlias.isEmpty && catalog.records.contains { $0.alias == trimmedAlias }
    }

    private var endpointIsLocal: Bool {
        guard let host = AgentSupport.modelsURL(from: activeEndpoint)?.host?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1"
    }

    private var canTest: Bool {
        guard !testing, !trimmedAlias.isEmpty, !aliasTaken,
              AgentSupport.modelsURL(from: activeEndpoint) != nil else { return false }
        return !trimmedKey.isEmpty || endpointIsLocal
    }

    private var canSave: Bool {
        guard !testing, !availableModels.isEmpty, !aliasTaken, !trimmedAlias.isEmpty else { return false }
        return testedAlias == trimmedAlias && testedProvider == provider
            && testedURL == baseURL && testedKey == trimmedKey
    }

    private func invalidate() {
        testToken += 1
        testing = false
        availableModels = []
        testResult = ""
    }

    private func test(_ strings: AgentFeatureStrings) {
        guard let url = AgentSupport.modelsURL(from: activeEndpoint) else {
            testResult = strings.endpointRejected
            return
        }
        testToken += 1
        let token = testToken
        let key = trimmedKey
        let aliasNow = trimmedAlias
        let providerNow = provider
        let urlNow = baseURL
        testing = true
        testResult = ""
        availableModels = []
        let client = AgentModelClient()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = client.listModels(url: url, apiKey: key)
            DispatchQueue.main.async {
                guard token == self.testToken else { return }
                self.testing = false
                switch result {
                case .success(let ids):
                    guard !ids.isEmpty else {
                        self.testResult = strings.noModels
                        return
                    }
                    self.testedAlias = aliasNow
                    self.testedProvider = providerNow
                    self.testedURL = urlNow
                    self.testedKey = key
                    self.availableModels = ids
                    self.testResult = strings.connected
                case .failure(let error):
                    self.testResult = strings.connectionFailed + " " + error.message
                }
            }
        }
    }

    private func save(_ strings: AgentFeatureStrings) {
        switch catalog.adding(alias: trimmedAlias, provider: provider, customURL: baseURL,
                              modelIDs: availableModels) {
        case .failure(.aliasTaken):
            testResult = strings.aliasTaken
        case .failure:
            return
        case .success(let addition):
            if !trimmedKey.isEmpty,
               !AgentKeychain.save(trimmedKey, account: addition.keychainAccount) {
                testResult = strings.connectionFailed
                return
            }
            AgentModelStore.save(addition.catalog)
            dismiss()
        }
    }
}

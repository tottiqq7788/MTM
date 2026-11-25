// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct AgentSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var agent = AgentService.shared
    @AppStorage(DefaultsKey.agentEnabled) private var enabled = false
    @AppStorage(DefaultsKey.agentProvider) private var provider = AgentProvider.custom.rawValue
    @AppStorage(DefaultsKey.agentBaseURL) private var baseURL = ""
    @AppStorage(DefaultsKey.agentRequireConfirmation) private var requireConfirmation = true
    @AppStorage(DefaultsKey.agentModel) private var model = ""
    @AppStorage(DefaultsKey.agentMaxToolCalls) private var maxCalls = AgentLimits.defaultMaxToolCalls
    @AppStorage(DefaultsKey.agentConfirmationSeconds) private var confirmationSeconds = AgentLimits.defaultConfirmationSeconds
    @AppStorage(DefaultsKey.agentInstructions) private var instructions = ""
    @AppStorage(DefaultsKey.agentShortcutEnabled) private var shortcutEnabled = true
    @AppStorage(DefaultsKey.panelUtilityAgent) private var showInPanel = true
    @AppStorage(DefaultsKey.agentHistoryEnabled) private var saveHistory = true
    @AppStorage(DefaultsKey.agentHistoryRetentionDays) private var retentionDays = 30

    @State private var keyDraft = ""
    @State private var revealKey = false
    @State private var hasKey = false
    @State private var testing = false
    @State private var testResult = ""
    @State private var testToken = 0
    @State private var testedKey = ""
    @State private var availableModels: [String] = []
    @State private var sessionCount = 0
    @State private var sessionBytes = 0

    var body: some View {
        let strings = FeatureStrings.agent(l10n.language)
        Form {
            Section {
                Toggle(strings.enable, isOn: $enabled)
                    .onChange(of: enabled) { _, _ in agent.syncWithPreferences() }
            }
            Section {
                Picker(strings.provider, selection: $provider) {
                    ForEach(AgentProvider.allCases) { item in
                        Text(item.title(script: providerScript,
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
                            if !revealKey, keyDraft.isEmpty, let stored = AgentKeychain.load() {
                                keyDraft = stored
                            }
                            revealKey.toggle()
                        }
                        .fixedSize()
                        Button(strings.clearKey) {
                            AgentKeychain.delete()
                            keyDraft = ""
                            hasKey = false
                            revealKey = false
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
                    Picker(strings.modelName, selection: $model) {
                        if model.isEmpty || !availableModels.contains(model) {
                            Text(strings.chooseModel).tag("")
                        }
                        ForEach(availableModels, id: \.self) { id in
                            Text(id).tag(id)
                        }
                    }
                }
            } header: {
                Text(strings.modelName)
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
            if AgentProvider(rawValue: provider) == nil {
                provider = AgentProvider.custom.rawValue
            }
            hasKey = AgentKeychain.hasSecret
            refreshUsage()
        }
        .onChange(of: provider) { _, _ in invalidateModelChoices() }
        .onChange(of: baseURL) { _, _ in invalidateModelChoices() }
        .onChange(of: keyDraft) { _, newValue in
            if newValue.trimmingCharacters(in: .whitespacesAndNewlines) != testedKey {
                invalidateModelChoices()
            }
        }
        .onSubmit { commitKey() }
        .onDisappear { commitKey() }
    }

    private var sessionKilobytes: Int {
        sessionBytes == 0 ? 0 : max(1, (sessionBytes + 1023) / 1024)
    }

    private var selectedProvider: AgentProvider {
        AgentProvider.sanitized(provider)
    }

    private var providerScript: AgentProvider.Script {
        switch l10n.language {
        case .zhHans: return .hans
        case .zhTW, .zhHK: return .hant
        default: return .latin
        }
    }

    private var activeEndpoint: String {
        AgentProvider.resolvedEndpoint(provider: provider, customURL: baseURL)
    }

    private var hasUsableKey: Bool {
        !keyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasKey
    }

    private var endpointIsLocal: Bool {
        guard let host = AgentSupport.modelsURL(from: activeEndpoint)?.host?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1"
    }

    /// A remote provider needs a key. A model name is not part of this check.
    private var canTest: Bool {
        guard !testing, AgentSupport.modelsURL(from: activeEndpoint) != nil else { return false }
        return hasUsableKey || endpointIsLocal
    }

    private func commitKey() {
        let trimmed = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        hasKey = AgentKeychain.save(trimmed)
    }

    private func invalidateModelChoices() {
        testToken += 1
        testing = false
        availableModels = []
        testResult = ""
    }

    private func test(_ strings: AgentFeatureStrings) {
        commitKey()
        let key = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (AgentKeychain.load() ?? "") : keyDraft
        guard let url = AgentSupport.modelsURL(from: activeEndpoint) else {
            testResult = strings.endpointRejected
            return
        }
        testToken += 1
        let token = testToken
        let chosen = model
        testing = true
        testResult = ""
        availableModels = []
        let client = AgentModelClient()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = client.listModels(url: url, apiKey: key)
            DispatchQueue.main.async {
                guard token == testToken else { return }
                testing = false
                switch result {
                case .success(let ids):
                    guard !ids.isEmpty else {
                        testResult = strings.noModels
                        return
                    }
                    testedKey = key
                    availableModels = ids
                    if !ids.contains(chosen) { model = "" }
                    testResult = strings.connected
                case .failure(let error):
                    testResult = strings.connectionFailed + " " + error.message
                }
            }
        }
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

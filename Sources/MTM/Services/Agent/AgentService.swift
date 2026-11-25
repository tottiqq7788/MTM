// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

struct AgentChatStep: Identifiable, Equatable {
    var id = UUID()
    var command: String
    var args: String
    var outcome: String
    var detail: String
}

struct AgentChatTurn: Identifiable, Equatable {
    var id = UUID()
    var user: String
    var steps: [AgentChatStep]
    var answer: String
}

enum AgentWindowMetrics {
    static let defaultWidth: CGFloat = 1120
    static let defaultHeight: CGFloat = 780
    static let minimumWidth: CGFloat = 760
    static let minimumHeight: CGFloat = 520
    static let screenMargin: CGFloat = 16
}

struct AgentPendingConfirm: Equatable {
    var command: String
    var args: String
    var summary: String
    var remaining: Int
}

/// The session window. It is an ordinary window, like Settings. Created when
/// the feature is installed, and asked once on uninstall whether to delete
/// sessions and every saved API key.
final class AgentService: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = AgentService()
    private static var alive = false
    static var isAlive: Bool { alive }

    @Published var draft = ""
    @Published var turns: [AgentChatTurn] = []
    @Published var pending: AgentPendingConfirm?
    @Published var running = false
    @Published var status = ""
    @Published private(set) var summaries: [AgentSessionSummary] = []
    @Published private(set) var shortcutRegistrationFailed = false

    private let hotkey = QuickToolHotkey(id: 85)
    private let client = AgentModelClient()
    private let confirmLock = NSLock()
    private var window: NSWindow?
    private var keepsAppRegular = false
    private var engaged = false
    private var cancelled = false
    @Published private(set) var sessionID = UUID()
    @Published private(set) var pinned = false
    private var transcript: [AgentWireMessage] = []
    private var confirmFinish: ((AgentConfirmChoice) -> Void)?
    private var countdown: Timer?

    private override init() {
        super.init()
        Self.alive = true
        hotkey.onPress = { [weak self] in self?.toggle() }
    }

    func syncWithPreferences() {
        AgentModelStore.migrateSavedModelIfNeeded()
        let available = AppFeature.agent.isAvailable
        guard available else {
            hotkey.unregister()
            hide()
            if engaged {
                engaged = false
                offerErase()
            }
            return
        }
        engaged = true
        let enabled = UserDefaults.standard.bool(forKey: DefaultsKey.agentEnabled)
        let shortcutOn = enabled && UserDefaults.standard.bool(forKey: DefaultsKey.agentShortcutEnabled)
        let shortcut = GlobalShortcut.saved(for: DefaultsKey.agentShortcut, fallback: .agentDefault)
        shortcutRegistrationFailed = !hotkey.sync(enabled: shortcutOn, shortcut: shortcut,
                                                  storageKey: DefaultsKey.agentShortcut)
        if !enabled { hide() }
        refreshSummaries()
    }

    func show() {
        guard AppFeature.agent.isAvailable,
              UserDefaults.standard.bool(forKey: DefaultsKey.agentEnabled) else { return }
        syncWithPreferences()
        let created = window == nil
        let window = ensureWindow()
        if created { place(window) }
        if !keepsAppRegular {
            keepsAppRegular = true
            WindowActivationPolicy.retain()
        }
        applyPin()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func hide() {
        window?.orderOut(nil)
        guard keepsAppRegular else { return }
        keepsAppRegular = false
        WindowActivationPolicy.release()
    }

    func toggle() {
        if window?.isVisible == true, window?.isKeyWindow == true { hide() } else { show() }
    }

    func openSettings() {
        SettingsRouter.shared.request(FeatureSettingsDestination(.agent))
        appDelegate()?.openSettingsWindow()
    }

    /// Pinned keeps the window above ordinary windows. Unpinned lets them cover it.
    func togglePin() {
        pinned.toggle()
        UserDefaults.standard.set(pinned, forKey: DefaultsKey.agentWindowPinned)
        applyPin()
    }

    func newSession() {
        guard !running else { return }
        persist()
        AgentModelStore.save(AgentModelStore.load().startingNewSession())
        sessionID = UUID()
        transcript = []
        turns = []
        pending = nil
        status = ""
        refreshSummaries()
    }

    func openSession(_ id: UUID) {
        guard !running, id != sessionID,
              let container = PrivateFileStore.containerURL,
              let session = AgentHistoryStore.load(id, container: container) else { return }
        persist()
        sessionID = session.id
        transcript = session.messages
        turns = Self.turns(from: session.messages)
        pending = nil
        status = ""
        refreshSummaries()
    }

    func deleteSession(_ id: UUID) {
        guard let container = PrivateFileStore.containerURL else { return }
        if id == sessionID {
            guard !running else { return }
            AgentHistoryStore.delete(id, container: container)
            sessionID = UUID()
            transcript = []
            turns = []
            pending = nil
            status = ""
        } else {
            AgentHistoryStore.delete(id, container: container)
        }
        refreshSummaries()
    }

    func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !running else { return }
        let strings = FeatureStrings.agent(L10n.shared.language)
        let catalog = AgentModelStore.load()
        guard let record = catalog.activeRecord else {
            turns.append(AgentChatTurn(user: text, steps: [], answer: strings.modelRequired))
            draft = ""
            return
        }
        let endpoint = AgentProvider.resolvedEndpoint(provider: record.provider, customURL: record.customURL)
        guard let url = AgentSupport.chatURL(from: endpoint) else {
            turns.append(AgentChatTurn(user: text, steps: [], answer: strings.endpointRejected))
            draft = ""
            return
        }
        let modelName = record.modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !modelName.isEmpty else {
            turns.append(AgentChatTurn(user: text, steps: [], answer: strings.modelRequired))
            draft = ""
            return
        }
        let keyAccount = AgentModelCatalog.keychainAccount(for: record.credentialID)
        draft = ""
        running = true
        cancelled = false
        status = strings.thinking
        turns.append(AgentChatTurn(user: text, steps: [], answer: ""))
        let history = transcript
        let instructions = UserDefaults.standard.string(forKey: DefaultsKey.agentInstructions) ?? ""
        let maxCalls = AgentSupport.sanitizedMaxToolCalls(
            UserDefaults.standard.integer(forKey: DefaultsKey.agentMaxToolCalls))
        let wait = AgentSupport.sanitizedConfirmationSeconds(
            UserDefaults.standard.integer(forKey: DefaultsKey.agentConfirmationSeconds))
        let requireConfirmation = UserDefaults.standard.object(forKey: DefaultsKey.agentRequireConfirmation) as? Bool ?? true
        let bundleID = Bundle.main.bundleIdentifier ?? "com.mtm.app"
        let executable = AgentMTMTool.executableURL()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let catalogJSON = self.runTool(["capabilities"], confirm: false, executable: executable, bundleID: bundleID)
            let catalog = AgentSupport.parseCatalog(catalogJSON)
            let key = AgentKeychain.load(account: keyAccount) ?? ""
            let result = AgentLoop.run(
                history: history,
                userText: text,
                catalogPrompt: catalog.prompt,
                instructions: instructions,
                allowed: catalog.ids,
                summaries: catalog.summaries,
                maxToolCalls: maxCalls,
                requireConfirmation: requireConfirmation,
                model: { messages in
                    self.client.complete(url: url, model: modelName, apiKey: key, messages: messages)
                },
                tool: { arguments, confirm in
                    self.runTool(arguments, confirm: confirm, executable: executable, bundleID: bundleID)
                },
                confirm: { command, args, summary in
                    self.waitForConfirm(command: command, args: args, summary: summary, seconds: wait)
                },
                isCancelled: { self.cancelled },
                onEvent: { event in
                    DispatchQueue.main.async { self.apply(event) }
                })
            DispatchQueue.main.async {
                self.transcript = result.messages
                self.running = false
                self.status = ""
                self.pending = nil
                self.persist()
                self.refreshSummaries()
            }
        }
    }

    func stop() {
        cancelled = true
        client.cancel()
        resolveConfirm(.stopped)
        status = FeatureStrings.agent(L10n.shared.language).stopped
    }

    func allowPending() { resolveConfirm(.allow) }
    func declinePending() { resolveConfirm(.decline) }

    private func resolveConfirm(_ choice: AgentConfirmChoice) {
        confirmLock.lock()
        let finish = confirmFinish
        confirmFinish = nil
        confirmLock.unlock()
        DispatchQueue.main.async {
            self.pending = nil
            self.countdown?.invalidate()
        }
        finish?(choice)
    }

    private func waitForConfirm(command: String, args: String, summary: String, seconds: Int) -> AgentConfirmChoice {
        if cancelled { return .stopped }
        let box = AgentChoiceBox()
        let semaphore = DispatchSemaphore(value: 0)
        DispatchQueue.main.async {
            if self.cancelled {
                box.choice = .stopped
                semaphore.signal()
                return
            }
            self.pending = AgentPendingConfirm(command: command, args: args, summary: summary, remaining: seconds)
            self.status = FeatureStrings.agent(L10n.shared.language).confirmTitle
            self.countdown?.invalidate()
            self.countdown = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
                guard let self, var pending = self.pending else {
                    timer.invalidate()
                    return
                }
                pending.remaining = max(0, pending.remaining - 1)
                self.pending = pending
            }
            let finish: (AgentConfirmChoice) -> Void = { choice in
                box.choice = choice
                semaphore.signal()
            }
            self.confirmLock.lock()
            if self.cancelled {
                self.confirmLock.unlock()
                box.choice = .stopped
                semaphore.signal()
                return
            }
            self.confirmFinish = finish
            self.confirmLock.unlock()
        }
        let result = semaphore.wait(timeout: .now() + .seconds(seconds))
        confirmLock.lock()
        confirmFinish = nil
        confirmLock.unlock()
        DispatchQueue.main.async {
            self.pending = nil
            self.countdown?.invalidate()
        }
        if cancelled || box.choice == .stopped { return .stopped }
        if result == .timedOut { return .timeout }
        return box.choice
    }

    private func runTool(_ arguments: [String], confirm: Bool, executable: URL?, bundleID: String) -> String {
        guard let executable else {
            return AgentSupport.failureJSON(id: arguments.first ?? "", code: "failed",
                                            message: "The mtm command is not in the app.")
        }
        return AgentMTMTool.run(arguments: arguments, confirm: confirm,
                                executable: executable, bundleID: bundleID)
    }

    private func apply(_ event: AgentLoopEvent) {
        guard var turn = turns.last else { return }
        switch event {
        case .thinking:
            status = FeatureStrings.agent(L10n.shared.language).thinking
        case .waiting(let command, _, _):
            status = String(format: FeatureStrings.agent(L10n.shared.language).runningFormat, command)
        case .step(let command, let args, let outcome, let detail):
            turn.steps.append(AgentChatStep(command: command, args: args, outcome: outcome, detail: detail))
            turns[turns.count - 1] = turn
            status = String(format: FeatureStrings.agent(L10n.shared.language).runningFormat, command)
        case .answer(let text):
            turn.answer = text
            turns[turns.count - 1] = turn
        }
    }

    private func persist() {
        guard UserDefaults.standard.bool(forKey: DefaultsKey.agentHistoryEnabled),
              !transcript.isEmpty,
              let container = PrivateFileStore.containerURL else { return }
        let title = AgentHistoryStore.title(for: turns.first?.user ?? "")
        let session = AgentSession(id: sessionID, title: title, updatedAt: Date(), messages: transcript)
        let days = UserDefaults.standard.integer(forKey: DefaultsKey.agentHistoryRetentionDays)
        _ = AgentHistoryStore.save(session, container: container, retentionDays: days)
    }

    private func refreshSummaries() {
        guard let container = PrivateFileStore.containerURL else {
            summaries = []
            return
        }
        let days = UserDefaults.standard.integer(forKey: DefaultsKey.agentHistoryRetentionDays)
        summaries = AgentHistoryStore.summaries(container: container, retentionDays: days)
    }

    private func offerErase() {
        let strings = FeatureStrings.agent(L10n.shared.language)
        let alert = NSAlert()
        alert.messageText = strings.eraseTitle
        alert.informativeText = strings.eraseMessage
        alert.addButton(withTitle: strings.erase)
        alert.addButton(withTitle: strings.keep)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        if let container = PrivateFileStore.containerURL {
            AgentHistoryStore.clear(container: container)
        }
        AgentModelStore.erase()
        transcript = []
        turns = []
        summaries = []
    }

    private func ensureWindow() -> NSWindow {
        if let window { return window }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0,
                                                   width: AgentWindowMetrics.defaultWidth,
                                                   height: AgentWindowMetrics.defaultHeight),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = FeatureStrings.agent(L10n.shared.language).pageTitle
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = false
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.hidesOnDeactivate = false
        pinned = UserDefaults.standard.object(forKey: DefaultsKey.agentWindowPinned) as? Bool ?? false
        window.minSize = NSSize(width: AgentWindowMetrics.minimumWidth, height: AgentWindowMetrics.minimumHeight)
        window.delegate = self
        let host = NSHostingController(rootView: AgentChatView())
        host.sizingOptions = []
        window.contentViewController = host
        self.window = window
        applyPin()
        return window
    }

    /// Pin is the only reason this window leaves the normal level. An ordinary
    /// window stays on its Space and can be covered.
    private func applyPin() {
        guard let window else { return }
        if pinned {
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        } else {
            window.level = .normal
            window.collectionBehavior = [.managed, .participatesInCycle]
        }
    }

    /// Opens at the default size on the screen under the pointer, shrunk to fit
    /// a small display. The frame is not remembered.
    private func place(_ panel: NSWindow) {
        let visible = NSScreen.pointerVisibleFrame
        let margin = AgentWindowMetrics.screenMargin
        let width = min(AgentWindowMetrics.defaultWidth, max(1, visible.width - margin * 2))
        let height = min(AgentWindowMetrics.defaultHeight, max(1, visible.height - margin * 2))
        panel.minSize = NSSize(width: min(AgentWindowMetrics.minimumWidth, width),
                               height: min(AgentWindowMetrics.minimumHeight, height))
        panel.setFrame(NSRect(x: visible.minX + (visible.width - width) / 2,
                              y: visible.minY + (visible.height - height) * 0.55,
                              width: width, height: height),
                       display: false)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hide()
        return false
    }

    static func turns(from messages: [AgentWireMessage]) -> [AgentChatTurn] {
        var turns: [AgentChatTurn] = []
        var index = 0
        while index < messages.count {
            let message = messages[index]
            guard message.role == "user" else {
                index += 1
                continue
            }
            var turn = AgentChatTurn(user: message.content ?? "", steps: [], answer: "")
            index += 1
            while index < messages.count, messages[index].role != "user" {
                let current = messages[index]
                if current.role == "assistant" {
                    if let calls = current.toolCalls, !calls.isEmpty {
                        for call in calls {
                            let detail = messages.dropFirst(index + 1).first {
                                $0.role == "tool" && $0.toolCallID == call.id
                            }?.content ?? ""
                            let outcome: String
                            if AgentSupport.needsConfirmation(detail) {
                                outcome = "failed"
                            } else if detail.contains("user_declined") {
                                outcome = "declined"
                            } else if detail.contains("confirmation_timeout") {
                                outcome = "timedOut"
                            } else if AgentSupport.succeeded(detail) {
                                outcome = "success"
                            } else if detail.contains("\"code\":\"usage\"") {
                                outcome = "rejected"
                            } else {
                                outcome = "failed"
                            }
                            turn.steps.append(AgentChatStep(
                                command: call.command,
                                args: AgentSupport.argsLine(AgentSupport.plan(
                                    command: call.command, args: call.arguments,
                                    allowed: [call.command]).argumentsValue),
                                outcome: outcome,
                                detail: detail))
                        }
                    } else {
                        turn.answer = current.content ?? ""
                    }
                }
                index += 1
            }
            turns.append(turn)
        }
        return turns
    }
}

private extension AgentPlan {
    var argumentsValue: [String] {
        if case .arguments(let values) = self { return values }
        return []
    }
}

private final class AgentChoiceBox: @unchecked Sendable {
    var choice: AgentConfirmChoice = .timeout
}


// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct AgentChatView: View {
    @ObservedObject private var agent = AgentService.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var openSteps: Set<UUID> = []

    var body: some View {
        let strings = FeatureStrings.agent(l10n.language)
        VStack(spacing: 0) {
            header(strings)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(agent.turns) { turn in
                            turnView(turn, strings: strings)
                                .id(turn.id)
                        }
                        if let pending = agent.pending {
                            AgentConfirmCard(pending: pending,
                                             allow: { agent.allowPending() },
                                             decline: { agent.declinePending() })
                        }
                    }
                    .padding(16)
                }
                .onChange(of: agent.turns.count) { _, _ in
                    if let id = agent.turns.last?.id {
                        proxy.scrollTo(id, anchor: .bottom)
                    }
                }
            }
            if !agent.status.isEmpty {
                Text(agent.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
            }
            Divider()
            input(strings)
        }
        .frame(minWidth: 560, minHeight: 420)
    }

    private func header(_ strings: AgentFeatureStrings) -> some View {
        HStack(spacing: 8) {
            Text(strings.pageTitle).font(.headline)
            Spacer()
            Menu(strings.historyMenu) {
                if agent.summaries.isEmpty {
                    Button(strings.historyMenu) {}.disabled(true)
                }
                ForEach(agent.summaries) { item in
                    Button(item.title) { agent.openSession(item.id) }
                }
            }
            .fixedSize()
            Button(strings.newSession) { agent.newSession() }
            Button(strings.settings) { agent.openSettings() }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func turnView(_ turn: AgentChatTurn, strings: AgentFeatureStrings) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(turn.user)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(turn.steps) { step in
                DisclosureGroup(isExpanded: expanded(step.id)) {
                    Text(step.detail.isEmpty ? strings.notRun : step.detail)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 4)
                } label: {
                    HStack {
                        Text(stepLine(step, strings))
                            .font(.callout.monospaced())
                        Spacer()
                        Text(outcome(step.outcome, strings))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !turn.answer.isEmpty {
                Text(turn.answer)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
    }

    private func input(_ strings: AgentFeatureStrings) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(strings.placeholder, text: $agent.draft, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .onSubmit { agent.send() }
            if agent.running {
                Button(strings.stop) { agent.stop() }
            }
            Button(strings.send) { agent.send() }
                .disabled(agent.running || agent.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
        }
        .padding(12)
    }

    private func expanded(_ id: UUID) -> Binding<Bool> {
        Binding {
            openSteps.contains(id)
        } set: { open in
            if open { openSteps.insert(id) } else { openSteps.remove(id) }
        }
    }

    private func stepLine(_ step: AgentChatStep, _ strings: AgentFeatureStrings) -> String {
        let base = step.args.isEmpty ? step.command : "\(step.command)  \(step.args)"
        switch step.outcome {
        case "confirmed":
            return "\(base) (\(strings.confirmed))"
        case "declined":
            return "\(base)  \(strings.declined)"
        case "timedOut":
            return "\(base)  \(strings.timedOut)"
        default:
            return base
        }
    }

    private func outcome(_ outcome: String, _ strings: AgentFeatureStrings) -> String {
        switch outcome {
        case "success", "confirmed": return strings.success
        case "declined", "timedOut": return strings.notRun
        case "rejected", "failed": return strings.failed
        default: return strings.notRun
        }
    }
}

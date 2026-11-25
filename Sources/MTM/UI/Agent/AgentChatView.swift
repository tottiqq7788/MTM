// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Session list on the left, conversation on the right. Colors and controls
/// come from the to-do window so the two windows read as one family.
struct AgentChatView: View {
    @ObservedObject private var agent = AgentService.shared
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.agentModels) private var catalogJSON = ""
    @State private var sidebarOpen = true
    @State private var query = ""
    @State private var openSteps: Set<UUID> = []
    @FocusState private var inputFocused: Bool

    private var strings: AgentFeatureStrings { FeatureStrings.agent(l10n.language) }
    private static let column: CGFloat = 760
    private static let bottomID = "agent-bottom"

    var body: some View {
        HStack(spacing: 0) {
            if sidebarOpen {
                sidebar
                    .frame(width: 260)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                TodoChrome.separator.frame(width: TodoChrome.line)
            }
            VStack(spacing: 0) {
                header
                conversation
                composer
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(TodoChrome.card)
        }
        .animation(TodoMotion.standard, value: sidebarOpen)
        .foregroundStyle(TodoChrome.ink)
        .background(TodoChrome.canvas)
        .ignoresSafeArea()
        .onAppear { inputFocused = true }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(height: 52)
                .frame(maxWidth: .infinity)
                .background(TodoDragHandle())

            Button { agent.newSession(); inputFocused = true } label: {
                Label(strings.newSession, systemImage: "square.and.pencil")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(TodoStrokedButton())
            .disabled(agent.running)
            .padding(.horizontal, 12)

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(TodoChrome.muted)
                TextField(strings.searchSessions, text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(TodoChrome.inputBackground))
            .padding(.horizontal, 12)
            .padding(.top, 12)

            Text(strings.recentSessions)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(TodoChrome.muted)
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 6)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if filteredSessions.isEmpty {
                        Text(strings.noSessions)
                            .font(.system(size: 13))
                            .foregroundStyle(TodoChrome.muted)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                    }
                    ForEach(filteredSessions) { item in
                        sessionRow(item)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }

        }
        .background(TodoChrome.canvas)
    }

    private var filteredSessions: [AgentSessionSummary] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return agent.summaries }
        return agent.summaries.filter { $0.title.localizedCaseInsensitiveContains(needle) }
    }

    private func sessionRow(_ item: AgentSessionSummary) -> some View {
        let selected = item.id == agent.sessionID
        return Hovering { hovering in
            HStack(spacing: 6) {
                Text(item.title)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if hovering && !(selected && agent.running) {
                    Button { agent.deleteSession(item.id) } label: {
                        Image(systemName: "trash").font(.system(size: 11))
                    }
                    .buttonStyle(TodoIconButton(size: 24))
                    .help(strings.deleteSession)
                }
            }
            .font(.system(size: 13))
            .foregroundStyle(selected || hovering ? TodoChrome.inkStrong : TodoChrome.navText)
            .padding(.leading, 12)
            .padding(.trailing, 4)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 6)
                .fill(selected ? TodoChrome.selected : hovering ? TodoChrome.hover : .clear))
            .contentShape(Rectangle())
            .onTapGesture { agent.openSession(item.id) }
            .contextMenu {
                Button(strings.deleteSession, role: .destructive) { agent.deleteSession(item.id) }
            }
        }
    }

    private var sidebarToggle: some View {
        Button { sidebarOpen.toggle() } label: { Image(systemName: "sidebar.left") }
            .buttonStyle(TodoIconButton(size: 30))
            .help(strings.toggleSidebar)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 4) {
            sidebarToggle
            if !sidebarOpen {
                Button { agent.newSession(); inputFocused = true } label: { Image(systemName: "square.and.pencil") }
                    .buttonStyle(TodoIconButton(size: 30))
                    .disabled(agent.running)
                    .help(strings.newSession)
            }
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(TodoChrome.inkStrong)
                .lineLimit(1)
                .padding(.leading, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .overlay(TodoDragHandle())
            Button { agent.togglePin() } label: {
                Image(systemName: agent.pinned ? "pin.fill" : "pin")
            }
            .buttonStyle(TodoIconButton(size: 32, tint: agent.pinned ? TodoChrome.today : TodoChrome.muted))
            .help(agent.pinned ? strings.unpin : strings.pin)
            Button { agent.openSettings() } label: { Image(systemName: "gearshape") }
                .buttonStyle(TodoIconButton(size: 32))
                .help(strings.settings)
        }
        .padding(.leading, sidebarOpen ? 8 : 78)
        .padding(.trailing, 8)
        .frame(height: 52)
    }

    private var title: String {
        guard let first = agent.turns.first?.user, !first.isEmpty else { return strings.pageTitle }
        return AgentHistoryStore.title(for: first)
    }

    // MARK: Conversation

    @ViewBuilder
    private var conversation: some View {
        if agent.turns.isEmpty && agent.pending == nil {
            welcome
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 28) {
                        ForEach(agent.turns) { turn in
                            turnView(turn, isLast: turn.id == agent.turns.last?.id)
                        }
                        if let pending = agent.pending {
                            AgentConfirmCard(pending: pending,
                                             allow: { agent.allowPending() },
                                             decline: { agent.declinePending() })
                                .padding(.leading, 40)
                        }
                        Color.clear.frame(height: 1).id(Self.bottomID)
                    }
                    .frame(maxWidth: Self.column)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity)
                }
                .onAppear { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                .onChange(of: agent.turns) { _, _ in
                    withAnimation(TodoMotion.standard) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
                .onChange(of: agent.pending != nil) { _, _ in
                    withAnimation(TodoMotion.standard) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
            }
        }
    }

    private var welcome: some View {
        VStack(spacing: 14) {
            Spacer()
            AgentAvatar(size: 48)
            Text(strings.greeting)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(TodoChrome.inkStrong)
                .multilineTextAlignment(.center)
            Text(strings.greetingNote)
                .font(.system(size: 13))
                .foregroundStyle(TodoChrome.muted)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                ForEach([strings.suggestionAsk, strings.suggestionVolume, strings.suggestionTodos], id: \.self) { text in
                    Button {
                        agent.draft = text
                        inputFocused = true
                    } label: {
                        Text(text).lineLimit(1)
                    }
                    .buttonStyle(AgentChipButton())
                }
            }
            .padding(.top, 8)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func turnView(_ turn: AgentChatTurn, isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Spacer(minLength: 80)
                Text(turn.user)
                    .font(.system(size: 14))
                    .foregroundStyle(TodoChrome.inkStrong)
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.accentColor.opacity(0.13)))
            }
            HStack(alignment: .top, spacing: 12) {
                AgentAvatar(size: 28)
                VStack(alignment: .leading, spacing: 10) {
                    if !turn.steps.isEmpty {
                        stepsBlock(turn)
                    }
                    if !turn.answer.isEmpty {
                        answerView(turn.answer)
                    } else if isLast && agent.running {
                        AgentThinking(status: agent.status)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func stepsBlock(_ turn: AgentChatTurn) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Hovering { hovering in
                Button {
                    withAnimation(TodoMotion.standard) {
                        if openSteps.contains(turn.id) { openSteps.remove(turn.id) } else { openSteps.insert(turn.id) }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "terminal")
                            .font(.system(size: 12))
                        Text(String(format: strings.stepsFormat, turn.steps.count))
                            .font(.system(size: 12, weight: .medium))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .rotationEffect(.degrees(openSteps.contains(turn.id) ? 90 : 0))
                    }
                    .foregroundStyle(hovering ? TodoChrome.ink : TodoChrome.muted)
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .background(Capsule().fill(TodoChrome.inputBackground))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            if openSteps.contains(turn.id) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(turn.steps) { step in
                        stepRow(step)
                    }
                }
                .padding(.top, 8)
                .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(turn.steps) { step in
                        HStack(spacing: 6) {
                            outcomeIcon(step.outcome)
                            Text(stepLine(step))
                                .font(.system(size: 12).monospaced())
                                .foregroundStyle(TodoChrome.muted)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }
                .padding(.top, 8)
            }
        }
    }

    private func stepRow(_ step: AgentChatStep) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                outcomeIcon(step.outcome)
                Text(stepLine(step))
                    .font(.system(size: 12, weight: .medium).monospaced())
                    .foregroundStyle(TodoChrome.ink)
                    .lineLimit(2)
                Spacer(minLength: 8)
                Text(outcome(step.outcome))
                    .font(.system(size: 11))
                    .foregroundStyle(TodoChrome.muted)
            }
            Text(step.detail.isEmpty ? strings.notRun : step.detail)
                .font(.system(size: 11).monospaced())
                .foregroundStyle(TodoChrome.muted)
                .textSelection(.enabled)
                .lineLimit(12)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(TodoChrome.inputBackground))
    }

    private func answerView(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Self.markdown(text))
                .font(.system(size: 14))
                .lineSpacing(4)
                .foregroundStyle(TodoChrome.inkStrong)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            } label: { Image(systemName: "doc.on.doc").font(.system(size: 11)) }
                .buttonStyle(TodoIconButton(size: 26))
                .help(strings.copy)
        }
    }

    private static func markdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    @ViewBuilder
    private func outcomeIcon(_ outcome: String) -> some View {
        switch outcome {
        case "success", "confirmed":
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                .font(.system(size: 12))
        case "declined", "timedOut":
            Image(systemName: "minus.circle.fill").foregroundStyle(TodoChrome.muted)
                .font(.system(size: 12))
        default:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                .font(.system(size: 12))
        }
    }

    private func stepLine(_ step: AgentChatStep) -> String {
        let base = step.args.isEmpty ? step.command : "\(step.command)  \(step.args)"
        switch step.outcome {
        case "confirmed": return "\(base) (\(strings.confirmed))"
        case "declined": return "\(base)  \(strings.declined)"
        case "timedOut": return "\(base)  \(strings.timedOut)"
        default: return base
        }
    }

    private func outcome(_ outcome: String) -> String {
        switch outcome {
        case "success", "confirmed": return strings.success
        case "declined", "timedOut": return strings.notRun
        case "rejected", "failed": return strings.failed
        default: return strings.notRun
        }
    }

    // MARK: Composer

    private var modelCatalog: AgentModelCatalog {
        AgentModelCatalog.decoded(catalogJSON)
    }

    private var modelTitle: String {
        modelCatalog.activeRecord?.label ?? strings.chooseModel
    }

    @ViewBuilder
    private var modelControl: some View {
        if modelCatalog.records.isEmpty {
            Button { agent.openSettings() } label: {
                modelChipText
            }
            .buttonStyle(AgentChipButton(compact: true))
            .help(strings.settings)
        } else {
            Menu {
                ForEach(modelCatalog.records) { record in
                    Button {
                        AgentModelStore.save(AgentModelStore.load().selecting(record.id))
                    } label: {
                        if modelCatalog.activeRecord?.id == record.id {
                            Label(record.label, systemImage: "checkmark")
                        } else {
                            Text(record.label)
                        }
                    }
                }
            } label: {
                modelChipText
                    .font(.system(size: 12))
                    .foregroundStyle(TodoChrome.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Capsule().fill(TodoChrome.inputBackground))
                    .overlay(Capsule().strokeBorder(TodoChrome.divider))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(agent.running)
            .help(strings.chooseModel)
        }
    }

    private var modelChipText: some View {
        HStack(spacing: 5) {
            Image(systemName: "cpu").font(.system(size: 11))
            Text(modelTitle)
                .lineLimit(1)
                .frame(maxWidth: 240, alignment: .leading)
        }
    }

    private var canSend: Bool {
        !agent.running && !agent.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var composer: some View {
        VStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 10) {
                TextField(strings.placeholder, text: $agent.draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .lineLimit(1...8)
                    .focused($inputFocused)
                    .onSubmit { if canSend { agent.send() } }
                    .onKeyPress(.return, phases: .down) { press in
                        guard press.modifiers.contains(.shift) else { return .ignored }
                        NSApp.sendAction(#selector(NSText.insertNewlineIgnoringFieldEditor(_:)), to: nil, from: nil)
                        return .handled
                    }
                HStack(spacing: 8) {
                    modelControl
                    Spacer()
                    Text(strings.inputHint)
                        .font(.system(size: 11))
                        .foregroundStyle(TodoChrome.muted)
                        .lineLimit(1)
                    if agent.running {
                        Button { agent.stop() } label: {
                            Image(systemName: "stop.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(TodoChrome.inkStrong))
                        }
                        .buttonStyle(.plain)
                        .help(strings.stop)
                    } else {
                        Button { agent.send() } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(canSend ? Color.accentColor : TodoChrome.muted.opacity(0.4)))
                        }
                        .buttonStyle(.plain)
                        .disabled(!canSend)
                        .keyboardShortcut(.return, modifiers: .command)
                        .help(strings.send)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(TodoChrome.raised))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(inputFocused ? Color.accentColor.opacity(0.45) : TodoChrome.divider))
            .shadow(color: .black.opacity(0.06), radius: 10, y: 2)
            .contentShape(Rectangle())
            .onTapGesture { inputFocused = true }

            Text(strings.panelCaption)
                .font(.system(size: 11))
                .foregroundStyle(TodoChrome.muted)
        }
        .frame(maxWidth: Self.column)
        .padding(.horizontal, 24)
        .padding(.bottom, 14)
        .padding(.top, 6)
        .frame(maxWidth: .infinity)
    }
}

struct AgentAvatar: View {
    var size: CGFloat

    var body: some View {
        Image(systemName: "sparkles")
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(LinearGradient(
                colors: [TodoChrome.today, TodoChrome.project],
                startPoint: .topLeading, endPoint: .bottomTrailing)))
    }
}

struct AgentThinking: View {
    var status: String

    var body: some View {
        HStack(spacing: 10) {
            TimelineView(.animation(minimumInterval: 0.05)) { context in
                let phase = context.date.timeIntervalSinceReferenceDate * 3
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(TodoChrome.muted)
                            .frame(width: 6, height: 6)
                            .opacity(0.35 + 0.65 * max(0, sin(phase - Double(index) * 0.7)))
                    }
                }
            }
            if !status.isEmpty {
                Text(status)
                    .font(.system(size: 12))
                    .foregroundStyle(TodoChrome.muted)
                    .lineLimit(1)
            }
        }
        .frame(height: 28)
    }
}

struct AgentChipButton: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        Hovering { hovering in
            configuration.label
                .font(.system(size: compact ? 12 : 13))
                .foregroundStyle(hovering ? TodoChrome.inkStrong : TodoChrome.ink)
                .padding(.horizontal, compact ? 10 : 14)
                .frame(height: compact ? 26 : 34)
                .background(Capsule().fill(hovering || configuration.isPressed ? TodoChrome.hover : TodoChrome.inputBackground))
                .overlay(Capsule().strokeBorder(TodoChrome.divider))
                .contentShape(Capsule())
                .modifier(TodoPressScale(pressed: configuration.isPressed))
        }
    }
}

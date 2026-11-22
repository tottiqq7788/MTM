// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Carbon.HIToolbox
import SwiftUI

struct KeyMappingSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @ObservedObject private var service = KeyMappingService.shared
    @AppStorage(DefaultsKey.keyMappings) private var stored = "[]"
    @State private var creating = false
    @State private var newMappingID = UUID()
    @State private var editing: KeyMapping?

    private var text: KeyMappingStrings { FeatureStrings.keyMapping(l10n.language) }
    private var mappings: [KeyMapping] { KeyMappingStore.load(from: stored) }

    var body: some View {
        Form {
            Section {
                Text(text.caption)
                Text(text.tottiHint)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Section {
                if mappings.isEmpty {
                    Text(text.emptyList)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(mappings) { mapping in
                    Button {
                        editing = mapping
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mapping.name)
                                .fontWeight(.medium)
                            Text(rowDetail(mapping))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    newMappingID = UUID()
                    creating = true
                } label: {
                    Label(text.addButton, systemImage: "plus")
                }
            }

            if !mappings.isEmpty, permissions.accessibility, service.isRunning {
                Section {
                    Label(text.activeNow, systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
            if !mappings.isEmpty, permissions.accessibility, !service.isRunning {
                Section {
                    Label(text.tapStopped, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            if !mappings.isEmpty, !permissions.accessibility {
                Section(l10n.s.permissionRequired) {
                    Text(text.accessibilityCaption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    PermissionRow(kind: .accessibility)
                }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $creating) {
            KeyMappingEditor(text: text, draft: KeyMappingDraft(id: newMappingID), isNew: true) { draft in
                commit(draft)
            }
        }
        .sheet(item: $editing) { mapping in
            KeyMappingEditor(text: text, draft: KeyMappingDraft(mapping), isNew: false,
                             onDelete: { remove(mapping.id) }) { draft in
                commit(draft)
            }
        }
    }

    private func rowDetail(_ mapping: KeyMapping) -> String {
        "\(mapping.source.shortcut.displayString)  →  \(mapping.target.shortcut.displayString)"
    }

    /// Nil means the editor can close. A failure stays on the sheet.
    /// Missing Accessibility leaves the rules saved; the page explains why
    /// they are not active, and the permission row is what opens Settings.
    private func commit(_ draft: KeyMappingDraft) -> KeyMappingFailure? {
        switch KeyMappingStore.updated(mappings, with: draft) {
        case .failure(let failure):
            return failure
        case .success(let next):
            stored = KeyMappingStore.encode(next)
            KeyMappingService.shared.syncWithPreferences()
            TrackpadTapMonitor.refresh()
            return nil
        }
    }

    private func remove(_ id: UUID) {
        stored = KeyMappingStore.encode(KeyMappingStore.deleting(id, from: mappings))
        TrackpadTapAssignments.removeStored(TrackpadTapTarget.keyMappingKey(id))
        KeyMappingService.shared.syncWithPreferences()
    }
}

private struct KeyMappingEditor: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var l10n = L10n.shared

    let text: KeyMappingStrings
    let isNew: Bool
    let onDelete: (() -> Void)?
    let commit: (KeyMappingDraft) -> KeyMappingFailure?

    @State private var name: String
    @State private var source: GlobalShortcut?
    @State private var target: GlobalShortcut?
    @State private var failure: KeyMappingFailure?
    @State private var committed = false

    init(text: KeyMappingStrings, draft: KeyMappingDraft, isNew: Bool,
         onDelete: (() -> Void)? = nil,
         commit: @escaping (KeyMappingDraft) -> KeyMappingFailure?) {
        self.text = text
        self.isNew = isNew
        self.onDelete = onDelete
        self.commit = commit
        _name = State(initialValue: draft.name)
        _source = State(initialValue: draft.source)
        _target = State(initialValue: draft.target)
        self.draftID = draft.id
    }

    private let draftID: UUID?

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && source != nil && target != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isNew ? text.newTitle : text.editTitle)
                .font(.headline)
            Form {
                TextField(text.nameLabel, text: $name, prompt: Text(text.namePlaceholder))
                    .onChange(of: name) { _, _ in failure = nil }
                recorder(text.sourceLabel, shortcut: source, empty: text.sourceEmpty,
                        caption: text.sourceCaption, rejectBareSpace: true,
                        tapKey: draftID.map(TrackpadTapTarget.keyMappingKey)) {
                    source = $0
                } clear: {
                    source = nil
                }
                recorder(text.targetLabel, shortcut: target, empty: text.targetEmpty,
                        caption: text.targetCaption, rejectBareSpace: false) {
                    target = $0
                } clear: {
                    target = nil
                }
            }
            .formStyle(.columns)
            if let failure {
                Text(text.message(failure))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            HStack {
                if let onDelete {
                    Button(role: .destructive) {
                        onDelete()
                        dismiss()
                    } label: {
                        Text(text.deleteButton)
                    }
                }
                Spacer()
                Button(l10n.s.uninstallerCancel) { dismiss() }
                Button(text.saveButton) { save() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
        }
        .padding(18)
        .frame(width: 440)
        .onDisappear {
            guard isNew, !committed, let draftID else { return }
            TrackpadTapAssignments.removeStored(TrackpadTapTarget.keyMappingKey(draftID))
        }
    }

    private func recorder(_ title: String, shortcut: GlobalShortcut?, empty: String, caption: String,
                          rejectBareSpace: Bool,
                          tapKey: String? = nil,
                          capture: @escaping (GlobalShortcut) -> Void,
                          clear: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            HStack(alignment: .center, spacing: 8) {
            ShortcutRecorderButton(
                shortcut: shortcut ?? GlobalShortcut(keyCode: Int64(kVK_ANSI_A), modifiers: []),
                isEnabled: true,
                waitingTitle: l10n.s.shortcutPressKeys,
                requiresModifier: false,
                emptyTitle: shortcut == nil ? empty : nil,
                clearAction: {
                    clear()
                    failure = nil
                },
                invalidAction: {},
                captureAction: { captured in
                    if rejectBareSpace, KeyMappingStore.isBareSpace(captured) {
                        failure = .bareSpace
                        return
                    }
                    capture(captured)
                    failure = nil
                }
            )
            if let tapKey {
                TrackpadTapControl(storageKey: tapKey)
            }
            }
            if let tapKey {
                TrackpadTapPermissionNote(storageKey: tapKey)
            }
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func save() {
        let draft = KeyMappingDraft(id: draftID, name: name, source: source, target: target)
        if let failure = commit(draft) {
            self.failure = failure
            return
        }
        committed = true
        dismiss()
    }
}

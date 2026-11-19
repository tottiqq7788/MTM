// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct FinderPanelSection: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var panelFocus = MenuPanelFocus.shared
    @State private var placement: FinderCreatePlacement = .missing
    @State private var directory: String?
    @State private var naming: FinderNewFileFormat?
    @State private var draft = ""
    @State private var notice: String?
    @State private var creating = false
    var collapsible = true

    private var text: FinderActionsFeatureStrings {
        FeatureStrings.finder(l10n.language)
    }

    var body: some View {
        PanelSection(.finder, title: text.pageTitle, collapsible: collapsible) {
            VStack(alignment: .leading, spacing: 10) {
                Text(statusLine)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let naming {
                    nameEditor(naming)
                } else {
                    Text(text.newFile).font(.headline)
                    formatButtons
                    actionButton(text.copyPath) { copyPath() }
                    actionButton(text.jumpToClipboard) { jump() }
                    actionButton(text.showHiddenFiles) { toggleHiddenFiles() }
                }
                if let notice {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 4)
            .onAppear { refresh() }
            .onChange(of: panelFocus.popoverIsVisible) { _, visible in
                if visible {
                    refresh()
                } else {
                    naming = nil
                    notice = nil
                    creating = false
                }
            }
        }
    }

    private var statusLine: String {
        switch placement {
        case .directory(_, let displayName, let besideFile):
            return String(format: besideFile ? text.createBeside : text.createInFolder, displayName)
        case .multiple:
            return text.multipleSelection
        case .missing:
            return text.noLocation
        }
    }

    private var formatButtons: some View {
        let columns = [GridItem(.adaptive(minimum: 64), spacing: 8)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(FinderNewFileFormat.allCases, id: \.self) { format in
                Button(format.rawValue) { beginNaming(format) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(directory == nil)
            }
        }
    }

    private func nameEditor(_ format: FinderNewFileFormat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(text.newFile) \(format.rawValue)")
                .font(.headline)
            TextField(text.nameLabel, text: $draft)
                .textFieldStyle(.roundedBorder)
                .onSubmit { create(format) }
            HStack {
                Button(text.cancel) {
                    naming = nil
                    notice = nil
                }
                Spacer()
                Button(text.create) { create(format) }
                    .buttonStyle(.borderedProminent)
                    .disabled(creating || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .controlSize(.small)
    }

    private func refresh() {
        FinderActionsService.shared.refreshContext { placement in
            self.placement = placement
            if case .directory(let path, _, _) = placement {
                directory = path
            } else {
                directory = nil
            }
        }
    }

    private func beginNaming(_ format: FinderNewFileFormat) {
        guard directory != nil else { return }
        draft = text.defaultBaseName + "." + format.filenameExtension
        notice = nil
        naming = format
    }

    private func create(_ format: FinderNewFileFormat) {
        guard let directory, !creating else { return }
        creating = true
        FinderActionsService.shared.create(format: format, draft: draft, directory: directory) { result in
            creating = false
            switch result {
            case .success:
                naming = nil
                notice = nil
            case .failure(let error):
                notice = message(error)
            }
        }
    }

    private func copyPath() {
        FinderActionsService.shared.copySelectionPaths { result in
            switch result {
            case .success:
                notice = nil
            case .failure(let error):
                notice = message(error)
            }
        }
    }

    private func jump() {
        FinderActionsService.shared.jumpToClipboard { error in
            notice = error.map(message)
        }
    }

    private func toggleHiddenFiles() {
        FinderActionsService.shared.toggleHiddenFiles { ok in
            notice = ok ? nil : text.actionFailed
        }
    }

    private func message(_ error: FinderActionError) -> String {
        switch error {
        case .multiple: return text.multipleSelection
        case .missing: return text.noLocation
        case .invalidName: return text.invalidName
        case .nameConflict: return text.nameConflict
        case .nothingSelected: return text.nothingSelected
        case .clipboardMissing: return text.clipboardMissing
        case .failed: return text.actionFailed
        }
    }
}

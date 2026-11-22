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
    @State private var dotFilesShown = false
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
                    sectionTitle(text.newFile)
                    formatButtons
                    sectionTitle(text.pathsTitle)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            actionChip(text.copyPath) { copyPath() }
                            actionChip(text.jumpToClipboard) { jump() }
                            Spacer(minLength: 0)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            actionChip(text.copyPath) { copyPath() }
                            actionChip(text.jumpToClipboard) { jump() }
                        }
                    }
                    sectionTitle(text.displayTitle)
                    HStack(spacing: 8) {
                        actionChip(dotFilesShown ? text.hideDotFiles : text.showDotFiles) {
                            toggleHiddenFiles()
                        }
                        Spacer(minLength: 0)
                    }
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

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.headline)
    }

    /// A bordered button in a plain stack stretches across the panel. Fixing
    /// the width keeps it a chip the size of its title.
    private func actionChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .controlSize(.small)
            .fixedSize(horizontal: true, vertical: true)
    }

    private func refresh() {
        dotFilesShown = FinderHiddenFiles.isShown()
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
                dismissPanel()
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
                dismissPanel()
            case .failure(let error):
                notice = message(error)
            }
        }
    }

    private func jump() {
        FinderActionsService.shared.jumpToClipboard { error in
            if let error {
                notice = message(error)
            } else {
                notice = nil
                dismissPanel()
            }
        }
    }

    private func toggleHiddenFiles() {
        // The Finder has to quit before it can read the new value. Close first
        // so that quit does not leave this window sitting over an empty desktop.
        dismissPanel()
        FinderActionsService.shared.toggleHiddenFiles { _ in }
    }

    private func dismissPanel() {
        appDelegate()?.closePopover()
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

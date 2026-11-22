// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import SwiftUI

struct TodoView: View {
    @ObservedObject private var service = TodoService.shared
    @ObservedObject private var l10n = L10n.shared
    @FocusState private var projectNameFocused: Bool

    private var text: TodoFeatureStrings { FeatureStrings.todos(l10n.language) }

    var body: some View {
        VStack(spacing: 0) {
            header
            if service.loadFailed || service.saveFailed {
                Text(service.loadFailed ? text.loadFailed : text.saveFailed)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            GeometryReader { geo in
                HStack(spacing: 0) {
                    tree
                        .frame(width: max(180, geo.size.width / 3))
                    Divider().opacity(0.45)
                    list
                }
            }
        }
        .frame(minWidth: 560, minHeight: 360)
        .background { HUDBackdrop(cornerRadius: 14, contrast: .high) }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .alert(alertTitle, isPresented: alertPresented) {
            Button(text.cancel, role: .cancel) { service.cancelPendingDelete() }
            Button(text.deleteAction, role: .destructive) { service.confirmPendingDelete() }
        } message: {
            Text(alertMessage)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(text.pageTitle)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .overlay(TodoDragHandle())
            Button(action: service.togglePin) {
                Image(systemName: service.closesOnClickOutside ? "pin" : "pin.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(service.closesOnClickOutside ? Color.secondary : Color.accentColor)
            .help(service.closesOnClickOutside ? text.pinKeepOpen : text.pinCloseOnClickOutside)
            Button(action: service.hide) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(l10n.s.menuClose)
        }
        .padding(.trailing, 12)
        .frame(height: 34)
    }

    private var tree: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                if let root = service.document.root {
                    projectRow(root, depth: 0)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func projectRow(_ project: TodoProject, depth: Int) -> AnyView {
        AnyView(VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if service.renamingProjectID == project.id, !project.isRoot {
                    TextField(text.newProject, text: $service.renameText)
                        .focused($projectNameFocused)
                        .onAppear { projectNameFocused = true }
                        .onSubmit(service.commitRename)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                } else {
                    Text(TodoLibrary.displayName(project, rootName: text.rootName))
                        .font(.system(size: 12, weight: service.selectedProjectID == project.id ? .semibold : .regular))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button {
                    service.addChild(to: project.id)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(text.addChild)
            }
            .padding(.leading, CGFloat(depth) * 14)
            .padding(.horizontal, 6)
            .frame(height: 26)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(service.selectedProjectID == project.id ? Color.accentColor.opacity(0.16) : Color.clear)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if NSEvent.modifierFlags.contains(.command) {
                    service.requestDeleteProject(project.id)
                } else if service.selectedProjectID == project.id, !project.isRoot {
                    service.beginRename(project.id)
                } else {
                    service.select(project.id)
                }
            }

            ForEach(TodoLibrary.children(service.document, of: project.id)) { child in
                projectRow(child, depth: depth + 1)
            }
        })
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(listedRows) { listed in
                    row(listed.row)
                }
            }
            .padding(.vertical, 8)
        }
    }

    private var listedRows: [ListedTodoRow] {
        service.rows.map { row in
            switch row {
            case .item(let item, _):
                return ListedTodoRow(id: item.id.uuidString, row: row)
            case .draft(let draft):
                return ListedTodoRow(id: "draft-\(draft.projectID.uuidString)", row: row)
            }
        }
    }

    @ViewBuilder
    private func row(_ row: TodoRow) -> some View {
        switch row {
        case .item(let item, let showsProjectName):
            itemRow(item, showsProjectName: showsProjectName)
        case .draft(let draft):
            draftRow(draft)
        }
    }

    private func itemRow(_ item: TodoItem, showsProjectName: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            checkbox(item)
            if service.editingItemID == item.id {
                TodoLineEditor(text: $service.editingText, wantsFocus: true,
                               onSubmit: service.submitEditing,
                               onCommandClick: { service.requestDeleteItem(item.id) })
            } else {
                Text(item.title)
                    .font(.system(size: 13))
                    .foregroundStyle(item.isCompleted ? Color.secondary : Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if NSEvent.modifierFlags.contains(.command) {
                            service.requestDeleteItem(item.id)
                        } else {
                            service.beginEdit(item.id)
                        }
                    }
            }
            if showsProjectName, let project = TodoLibrary.project(service.document, id: item.projectID) {
                Text(TodoLibrary.displayName(project, rootName: text.rootName))
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .onTapGesture {
                        if NSEvent.modifierFlags.contains(.command) {
                            service.requestDeleteItem(item.id)
                        }
                    }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private func draftRow(_ draft: TodoDraft) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "circle")
                .font(.system(size: 14))
                .foregroundStyle(.tertiary)
                .frame(width: 18, height: 18)
            TodoLineEditor(text: draftText, placeholder: text.placeholder,
                           wantsFocus: service.renamingProjectID == nil,
                           onSubmit: service.submitEditing,
                           onCommandClick: {})
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private var draftText: Binding<String> {
        Binding(
            get: { service.draft?.text ?? "" },
            set: { newValue in
                guard var draft = service.draft else { return }
                draft.text = newValue
                service.draft = draft
            }
        )
    }

    private func checkbox(_ item: TodoItem) -> some View {
        Button {
            if NSEvent.modifierFlags.contains(.command) {
                service.requestDeleteItem(item.id)
            } else {
                service.toggleComplete(item.id)
            }
        } label: {
            Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14))
                .foregroundStyle(item.isCompleted ? Color.accentColor : Color.secondary)
                .frame(width: 18, height: 18)
        }
        .buttonStyle(.plain)
    }

    private var alertPresented: Binding<Bool> {
        Binding(get: { service.pendingDelete != nil },
                set: { presented in
                    guard !presented else { return }
                    // The delete button confirms in this turn. Clearing here
                    // first would drop that confirmation.
                    DispatchQueue.main.async { service.cancelPendingDelete() }
                })
    }

    private var alertTitle: String {
        switch service.pendingDelete?.kind {
        case .project: return text.deleteProjectTitle
        default: return text.deleteItemTitle
        }
    }

    private var alertMessage: String {
        switch service.pendingDelete?.kind {
        case .item(let id):
            let title = service.document.items.first { $0.id == id }?.title ?? ""
            return String(format: text.deleteItemMessageFormat, firstLine(title))
        case .project(let id):
            let name = service.document.projects.first { $0.id == id }
                .map { TodoLibrary.displayName($0, rootName: text.rootName) } ?? ""
            return String(format: text.deleteProjectMessageFormat, name)
        case nil:
            return ""
        }
    }

    private func firstLine(_ title: String) -> String {
        title.split(whereSeparator: \.isNewline).first.map(String.init) ?? title
    }
}

private struct ListedTodoRow: Identifiable {
    let id: String
    let row: TodoRow
}

private struct TodoDragHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

private struct TodoLineEditor: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String = ""
    var wantsFocus = false
    var onSubmit: () -> Void
    var onCommandClick: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.borderType = .noBorder
        let textView = LineTextView()
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.font = .systemFont(ofSize: 13)
        textView.textColor = .labelColor
        textView.backgroundColor = .clear
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.heightTracksTextView = false
        textView.textContainerInset = NSSize(width: 0, height: 1)
        textView.delegate = context.coordinator
        textView.placeholder = placeholder
        textView.onSubmit = onSubmit
        textView.onCommandClick = onCommandClick
        textView.string = text
        scroll.documentView = textView
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let textView = scroll.documentView as? LineTextView else { return }
        context.coordinator.parent = self
        textView.onSubmit = onSubmit
        textView.onCommandClick = onCommandClick
        textView.placeholder = placeholder
        if textView.string != text {
            let editing = textView.window?.firstResponder === textView
            if !editing || text.isEmpty {
                textView.string = text
            }
        }
        if wantsFocus, !context.coordinator.didFocus {
            context.coordinator.didFocus = true
            DispatchQueue.main.async { textView.window?.makeFirstResponder(textView) }
        }
        if !wantsFocus { context.coordinator.didFocus = false }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TodoLineEditor
        var didFocus = false
        init(_ parent: TodoLineEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
        }
    }
}

private final class LineTextView: NSTextView {
    var onSubmit: () -> Void = {}
    var onCommandClick: () -> Void = {}
    var placeholder = ""

    override func keyDown(with event: NSEvent) {
        guard event.keyCode == UInt16(kVK_Return) else {
            super.keyDown(with: event)
            return
        }
        if event.modifierFlags.contains(.shift) {
            insertNewline(nil)
            return
        }
        onSubmit()
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            onCommandClick()
            return
        }
        super.mouseDown(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !placeholder.isEmpty else { return }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? .systemFont(ofSize: 13),
            .foregroundColor: NSColor.tertiaryLabelColor,
        ]
        placeholder.draw(at: NSPoint(x: textContainerInset.width + 5, y: textContainerInset.height),
                         withAttributes: attributes)
    }
}

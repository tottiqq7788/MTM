// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import SwiftUI

struct TodoView: View {
    @ObservedObject private var service = TodoService.shared
    @ObservedObject private var l10n = L10n.shared
    @FocusState private var projectNameFocused: Bool
    @State private var hoveredProjectID: UUID?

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
        .frame(minWidth: TodoWindowMetrics.minimumWidth, minHeight: TodoWindowMetrics.minimumHeight)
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
                    .fill(projectFill(project))
            }
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering {
                    hoveredProjectID = project.id
                } else if hoveredProjectID == project.id {
                    hoveredProjectID = nil
                }
            }
            .overlay(TodoDropCatcher(mode: .project(project.id, isRoot: project.isRoot)))
            .modifier(TodoRowDrag(enabled: !project.isRoot, provider: {
                service.beginProjectDrag(project.id)
                return NSItemProvider(object: project.id.uuidString as NSString)
            }))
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
        VStack(spacing: 0) {
            filterBar
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(listedRows) { listed in
                        row(listed.row)
                    }
                }
                .padding(.vertical, 8)
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 4) {
            filterChip(.all, text.filterAll)
            filterChip(.open, text.filterOpen)
            filterChip(.done, text.filterDone)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func filterChip(_ filter: TodoListFilter, _ title: String) -> some View {
        let selected = service.listFilter == filter
        return Button {
            service.setListFilter(filter)
        } label: {
            Text(title)
                .font(.system(size: 12, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Color.primary : Color.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(selected ? Color.accentColor.opacity(0.16) : Color.clear)
                }
        }
        .buttonStyle(.plain)
    }

    private func projectFill(_ project: TodoProject) -> Color {
        if service.selectedProjectID == project.id {
            return Color.accentColor.opacity(0.16)
        }
        if hoveredProjectID == project.id {
            return Color.primary.opacity(0.06)
        }
        return .clear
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
        .overlay {
            if !item.isCompleted {
                TodoDropCatcher(mode: .item(item.id))
            }
        }
        .modifier(TodoRowDrag(enabled: !item.isCompleted, provider: {
            service.beginItemDrag(item.id)
            return NSItemProvider(object: item.id.uuidString as NSString)
        }))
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
        let scroll = EditingScrollView()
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

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        guard let textView = nsView.documentView as? LineTextView else { return nil }
        let width = proposal.width ?? nsView.bounds.width
        let resolved = width > 1 ? width : 240
        let height = textView.measuredHeight(fitting: resolved)
        if let scroll = nsView as? EditingScrollView, scroll.measuredHeight != height {
            scroll.measuredHeight = height
            scroll.invalidateIntrinsicContentSize()
        }
        return CGSize(width: resolved, height: height)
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
        let width = scroll.bounds.width > 1 ? scroll.bounds.width : 240
        let height = textView.measuredHeight(fitting: width)
        textView.frame.size = NSSize(width: width, height: height)
        if let editing = scroll as? EditingScrollView, editing.measuredHeight != height {
            editing.measuredHeight = height
            editing.invalidateIntrinsicContentSize()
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

private final class EditingScrollView: NSScrollView {
    var measuredHeight: CGFloat = 18

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: measuredHeight)
    }
}

private final class LineTextView: NSTextView {
    var onSubmit: () -> Void = {}
    var onCommandClick: () -> Void = {}
    var placeholder = ""

    func measuredHeight(fitting width: CGFloat) -> CGFloat {
        guard let container = textContainer, let manager = layoutManager else { return 18 }
        let inset = textContainerInset
        let contentWidth = max(1, width - inset.width * 2 - container.lineFragmentPadding * 2)
        container.containerSize = NSSize(width: contentWidth, height: .greatestFiniteMagnitude)
        manager.ensureLayout(for: container)
        let used = manager.usedRect(for: container)
        let line = ceil((font ?? .systemFont(ofSize: 13)).boundingRectForFont.height)
        return max(line, ceil(used.height)) + inset.height * 2
    }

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

private struct TodoRowDrag: ViewModifier {
    var enabled: Bool
    var provider: () -> NSItemProvider

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.onDrag(provider)
        } else {
            content
        }
    }
}

private enum TodoDropZone: Equatable {
    case before
    case after
    case inside
}

private enum TodoDropMode: Equatable {
    case project(UUID, isRoot: Bool)
    case item(UUID)
}

/// Sits on a row and only takes the hit while a todo drag is in progress, so
/// ordinary clicks still select, rename and edit.
private struct TodoDropCatcher: NSViewRepresentable {
    var mode: TodoDropMode

    func makeNSView(context: Context) -> TodoDropView {
        let view = TodoDropView()
        view.mode = mode
        return view
    }

    func updateNSView(_ view: TodoDropView, context: Context) {
        view.mode = mode
    }
}

private final class TodoDropView: NSView {
    var mode: TodoDropMode = .item(UUID())
    private var zone: TodoDropZone?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.string])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.string])
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard bounds.contains(point), dragIsOurs else { return nil }
        return self
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let zone else { return }
        let accent = NSColor.controlAccentColor
        switch zone {
        case .before, .after:
            accent.setFill()
            let y: CGFloat = zone == .before ? bounds.maxY - 2 : 0
            NSRect(x: 4, y: y, width: max(0, bounds.width - 8), height: 2).fill()
        case .inside:
            accent.setStroke()
            let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 3), xRadius: 6, yRadius: 6)
            path.lineWidth = 1.5
            path.stroke()
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        let point = convert(sender.draggingLocation, from: nil)
        guard let next = proposedZone(at: point), accepts(next) else {
            show(nil)
            return []
        }
        show(next)
        return .move
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { show(nil) }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        draggingUpdated(sender) != []
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let point = convert(sender.draggingLocation, from: nil)
        let chosen = zone ?? proposedZone(at: point)
        show(nil)
        guard let chosen, accepts(chosen) else { return false }
        let service = TodoService.shared
        switch mode {
        case .project(let targetID, _):
            guard let dragging = service.draggedProjectID else { return false }
            service.moveProject(dragging, to: projectDrop(chosen, targetID: targetID))
        case .item(let targetID):
            guard let dragging = service.draggedItemID, chosen != .inside else { return false }
            let drop: TodoItemDrop = chosen == .before ? .before(targetID) : .after(targetID)
            service.moveItem(dragging, to: drop)
        }
        return true
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) { show(nil) }

    private var dragIsOurs: Bool {
        switch mode {
        case .project: return TodoService.shared.draggedProjectID != nil
        case .item: return TodoService.shared.draggedItemID != nil
        }
    }

    private func proposedZone(at point: NSPoint) -> TodoDropZone? {
        let height = max(bounds.height, 1)
        switch mode {
        case .project(_, let isRoot):
            if isRoot { return .inside }
            if point.y > height * 0.75 { return .before }
            if point.y < height * 0.25 { return .after }
            return .inside
        case .item:
            return point.y >= height * 0.5 ? .before : .after
        }
    }

    private func accepts(_ zone: TodoDropZone) -> Bool {
        let service = TodoService.shared
        switch mode {
        case .project(let targetID, _):
            guard let dragging = service.draggedProjectID, dragging != targetID else { return false }
            var copy = service.document
            if case .success = TodoLibrary.moveProject(&copy, id: dragging,
                                                       to: projectDrop(zone, targetID: targetID)) {
                return true
            }
            return false
        case .item(let targetID):
            guard zone != .inside,
                  let draggingID = service.draggedItemID,
                  let dragging = service.document.items.first(where: { $0.id == draggingID }),
                  let target = service.document.items.first(where: { $0.id == targetID }) else { return false }
            return !dragging.isCompleted && !target.isCompleted
                && dragging.projectID == target.projectID && dragging.id != target.id
        }
    }

    private func projectDrop(_ zone: TodoDropZone, targetID: UUID) -> TodoProjectDrop {
        switch zone {
        case .before: return .before(targetID)
        case .after: return .after(targetID)
        case .inside: return .inside(targetID)
        }
    }

    private func show(_ zone: TodoDropZone?) {
        guard zone != self.zone else { return }
        self.zone = zone
        needsDisplay = true
    }
}

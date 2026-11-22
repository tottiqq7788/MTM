// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import SwiftUI

struct TodoPendingDelete: Identifiable, Equatable {
    enum Kind: Equatable {
        case item(UUID)
        case project(UUID)
    }

    var kind: Kind
    var id: String {
        switch kind {
        case .item(let id): return "item-\(id.uuidString)"
        case .project(let id): return "project-\(id.uuidString)"
        }
    }
}

/// The floating todo window and the file behind it. Created only when the
/// feature is installed or is being uninstalled.
final class TodoService: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = TodoService()

    @Published private(set) var document = TodoLibrary.fresh()
    @Published private(set) var selectedProjectID: UUID?
    @Published var draft: TodoDraft?
    @Published var editingItemID: UUID?
    @Published var editingText = ""
    @Published var renamingProjectID: UUID?
    @Published var renameText = ""
    @Published var pendingDelete: TodoPendingDelete?
    @Published private(set) var closesOnClickOutside = true
    @Published private(set) var saveFailed = false
    @Published private(set) var loadFailed = false
    @Published private(set) var shortcutRegistrationFailed = false

    private let hotkey = QuickToolHotkey(id: 84)
    private var panel: NSPanel?
    private var keyMonitor: Any?
    private var localClickMonitor: Any?
    private var outsideClickMonitor: Any?
    private var writesEnabled = false
    private var rememberFrames = false
    private var deletePrompt = TodoDeletePrompt()

    var isVisible: Bool { panel?.isVisible == true }

    private override init() {
        super.init()
        hotkey.onPress = { [weak self] in self?.toggle() }
    }

    func syncWithPreferences() {
        let available = AppFeature.todos.isAvailable
        let enabled = available && UserDefaults.standard.bool(forKey: DefaultsKey.todosShortcutEnabled)
        let shortcut = GlobalShortcut.saved(for: DefaultsKey.todosShortcut, fallback: .todosDefault)
        shortcutRegistrationFailed = !hotkey.sync(enabled: enabled, shortcut: shortcut,
                                                  storageKey: DefaultsKey.todosShortcut)
        guard available else {
            hide()
            panel = nil
            return
        }
        if !writesEnabled && !loadFailed { reload() }
    }

    func suspend() {
        hotkey.unregister()
        hide()
    }

    func show() {
        guard AppFeature.todos.isAvailable else { return }
        if !writesEnabled && !loadFailed { reload() }
        let panel = ensurePanel()
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }) {
            center(panel)
        }
        closesOnClickOutside = UserDefaults.standard.object(forKey: DefaultsKey.todosCloseOnClickOutside) as? Bool ?? true
        panel.orderFrontRegardless()
        panel.makeKey()
        rememberFrames = true
        installMonitors(for: panel)
    }

    func hide() {
        commitRename()
        commitEditing()
        rememberFrames = false
        panel?.orderOut(nil)
        removeMonitors()
    }

    func toggle() {
        if isVisible, panel?.isKeyWindow == true {
            hide()
        } else {
            show()
        }
    }

    func togglePin() {
        closesOnClickOutside.toggle()
        UserDefaults.standard.set(closesOnClickOutside, forKey: DefaultsKey.todosCloseOnClickOutside)
    }

    var rows: [TodoRow] {
        guard let selectedProjectID else { return [] }
        return TodoLibrary.rows(document, projectID: selectedProjectID, scope: .subtree, draft: draft)
    }

    func select(_ id: UUID) {
        guard TodoLibrary.project(document, id: id) != nil else { return }
        commitRename()
        commitEditing()
        selectedProjectID = id
        ensureDraft()
    }

    func addChild(to parentID: UUID) {
        commitRename()
        commitEditing()
        let name = FeatureStrings.todos(L10n.shared.language).newProject
        guard case .success(let project) = TodoLibrary.addProject(&document, parentID: parentID, name: name),
              persist() else { return }
        selectedProjectID = project.id
        renamingProjectID = project.id
        renameText = project.name
        ensureDraft()
    }

    func beginRename(_ id: UUID) {
        guard let project = TodoLibrary.project(document, id: id), !project.isRoot else { return }
        renamingProjectID = id
        renameText = project.name
    }

    func commitRename() {
        guard let id = renamingProjectID else { return }
        renamingProjectID = nil
        guard TodoLibrary.hasVisibleText(renameText) else { return }
        guard case .success = TodoLibrary.renameProject(&document, id: id, name: renameText) else { return }
        _ = persist()
    }

    func beginEdit(_ id: UUID) {
        guard let item = document.items.first(where: { $0.id == id }) else { return }
        if editingItemID != id { commitEditing() }
        editingItemID = id
        editingText = item.title
        draft = nil
    }

    func submitEditing() {
        if let id = editingItemID {
            guard let item = document.items.first(where: { $0.id == id }) else {
                editingItemID = nil
                return
            }
            guard TodoLibrary.hasVisibleText(editingText) else {
                editingItemID = nil
                ensureDraft()
                return
            }
            guard case .success = TodoLibrary.updateTitle(&document, id: id, title: editingText), persist() else { return }
            editingItemID = nil
            draft = TodoDraft(projectID: item.projectID, afterItemID: id, text: "")
            return
        }
        guard let draft else { return }
        guard TodoLibrary.hasVisibleText(draft.text) else {
            self.draft = nil
            ensureDraft()
            return
        }
        guard case .success(let item) = TodoLibrary.addItem(&document, projectID: draft.projectID,
                                                            title: draft.text, after: draft.afterItemID, now: Date()),
              persist() else { return }
        self.draft = TodoDraft(projectID: item.projectID, afterItemID: item.id, text: "")
    }

    func commitEditing() {
        if let id = editingItemID {
            if TodoLibrary.hasVisibleText(editingText) {
                _ = TodoLibrary.updateTitle(&document, id: id, title: editingText)
                _ = persist()
            }
            editingItemID = nil
        } else if let draft, TodoLibrary.hasVisibleText(draft.text) {
            _ = TodoLibrary.addItem(&document, projectID: draft.projectID, title: draft.text,
                                   after: draft.afterItemID, now: Date())
            self.draft = nil
            _ = persist()
        } else {
            draft = nil
        }
    }

    func toggleComplete(_ id: UUID) {
        if editingItemID == id { commitEditing() }
        guard let item = document.items.first(where: { $0.id == id }) else { return }
        if item.isCompleted {
            _ = TodoLibrary.reopen(&document, id: id)
        } else {
            _ = TodoLibrary.complete(&document, id: id, now: Date())
        }
        _ = persist()
    }

    func requestDeleteItem(_ id: UUID) {
        guard document.items.contains(where: { $0.id == id }) else { return }
        if deletePrompt.needsPrompt(at: Date()) {
            pendingDelete = TodoPendingDelete(kind: .item(id))
        } else {
            removeItem(id)
        }
    }

    func requestDeleteProject(_ id: UUID) {
        guard let project = TodoLibrary.project(document, id: id), !project.isRoot else { return }
        pendingDelete = TodoPendingDelete(kind: .project(id))
    }

    func confirmPendingDelete() {
        guard let pending = pendingDelete else { return }
        pendingDelete = nil
        switch pending.kind {
        case .item(let id):
            deletePrompt.confirm(at: Date())
            removeItem(id)
        case .project(let id):
            removeProject(id)
        }
    }

    func cancelPendingDelete() {
        pendingDelete = nil
    }

    // MARK: CLI

    func cliProjects(rootName: String) -> CLIValue? {
        guard prepareForCLI() else { return nil }
        return .array(document.projects.map { project in
            .object([
                "id": .string(project.id.uuidString),
                "parent": project.parentID.map { .string($0.uuidString) } ?? .null,
                "name": .string(TodoLibrary.displayName(project, rootName: rootName)),
                "order": .int(project.order),
                "root": .bool(project.isRoot),
            ])
        })
    }

    func cliItems(projectID: UUID, scope: TodoScope) -> Result<CLIValue, TodoFailure>? {
        guard prepareForCLI() else { return nil }
        guard TodoLibrary.project(document, id: projectID) != nil else { return .failure(.missing) }
        let rows = TodoLibrary.visibleItems(document, projectID: projectID, scope: scope)
        return .success(.array(rows.map { row in
            .object([
                "id": .string(row.item.id.uuidString),
                "project": .string(row.item.projectID.uuidString),
                "title": .string(row.item.title),
                "completed": .bool(row.item.isCompleted),
            ])
        }))
    }

    func cliAddProject(parentID: UUID?, name: String) -> Result<TodoProject, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        guard let parentID = parentID ?? document.root?.id else { return .failure(.unreadable) }
        let result = TodoLibrary.addProject(&document, parentID: parentID, name: name)
        if case .success = result { _ = persist() }
        return result
    }

    func cliRenameProject(id: UUID, name: String) -> Result<TodoProject, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.renameProject(&document, id: id, name: name)
        if case .success = result { _ = persist() }
        return result
    }

    func cliDeleteProject(id: UUID) -> Result<Void, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.deleteProject(&document, id: id)
        if case .success = result {
            if selectedProjectID == id || (selectedProjectID.map { TodoLibrary.project(document, id: $0) == nil } ?? false) {
                selectedProjectID = document.root?.id
            }
            _ = persist()
            ensureDraft()
        }
        return result
    }

    func cliAddItem(projectID: UUID, title: String) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.addItem(&document, projectID: projectID, title: title, after: nil, now: Date())
        if case .success = result { _ = persist() }
        return result
    }

    func cliUpdate(id: UUID, title: String) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.updateTitle(&document, id: id, title: title)
        if case .success = result { _ = persist() }
        return result
    }

    func cliComplete(id: UUID) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.complete(&document, id: id, now: Date())
        if case .success = result { _ = persist() }
        return result
    }

    func cliReopen(id: UUID) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.reopen(&document, id: id)
        if case .success = result { _ = persist() }
        return result
    }

    func cliDeleteItem(id: UUID) -> Result<Void, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.deleteItem(&document, id: id)
        if case .success = result { _ = persist() }
        return result
    }

    // MARK: - File

    private func prepareForCLI() -> Bool {
        guard AppFeature.todos.isAvailable else { return false }
        if !writesEnabled && !loadFailed { reload() }
        return writesEnabled
    }

    private func reload() {
        guard let directory = PrivateFileStore.containerURL else {
            loadFailed = true
            writesEnabled = false
            return
        }
        switch TodoStore.load(from: directory) {
        case .document(let loaded):
            document = loaded
            loadFailed = false
            writesEnabled = true
        case .missing:
            document = TodoLibrary.fresh()
            loadFailed = false
            writesEnabled = persist()
        case .unreadable:
            loadFailed = true
            writesEnabled = false
        }
        selectedProjectID = document.root?.id
        draft = nil
        editingItemID = nil
        ensureDraft()
    }

    @discardableResult
    private func persist() -> Bool {
        guard writesEnabled || !loadFailed, let directory = PrivateFileStore.containerURL else {
            saveFailed = true
            return false
        }
        let saved = TodoStore.save(document, to: directory)
        saveFailed = !saved
        if saved { writesEnabled = true }
        return saved
    }

    private func ensureDraft() {
        guard draft == nil, editingItemID == nil, let selectedProjectID else { return }
        if !document.items.contains(where: { $0.projectID == selectedProjectID }) {
            draft = TodoDraft(projectID: selectedProjectID, afterItemID: nil, text: "")
        }
    }

    private func removeItem(_ id: UUID) {
        _ = TodoLibrary.deleteItem(&document, id: id)
        if editingItemID == id { editingItemID = nil }
        if draft?.afterItemID == id { draft?.afterItemID = nil }
        _ = persist()
        ensureDraft()
    }

    private func removeProject(_ id: UUID) {
        let parent = TodoLibrary.project(document, id: id)?.parentID
        _ = TodoLibrary.deleteProject(&document, id: id)
        if selectedProjectID == id || selectedProjectID.flatMap({ TodoLibrary.project(document, id: $0) }) == nil {
            selectedProjectID = parent ?? document.root?.id
        }
        if renamingProjectID == id { renamingProjectID = nil }
        _ = persist()
        ensureDraft()
    }

    // MARK: - Panel

    private final class KeyableTodoPanel: OverlayPanel {
        override var canBecomeKey: Bool { true }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let panel = KeyableTodoPanel(contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
                                     styleMask: [.borderless, .nonactivatingPanel, .resizable],
                                     backing: .buffered, defer: false)
        panel.title = "MTM"
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentMinSize = NSSize(width: 560, height: 360)
        panel.minSize = NSSize(width: 560, height: 360)
        panel.delegate = self
        let host = NSHostingController(rootView: TodoView())
        host.sizingOptions = []
        panel.contentViewController = host
        if !restoreFrame(of: panel) {
            panel.setContentSize(NSSize(width: 760, height: 520))
            center(panel)
        }
        self.panel = panel
        rememberFrames = true
        return panel
    }

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(width: max(560, frameSize.width), height: max(360, frameSize.height))
    }

    func windowDidMove(_ notification: Notification) { rememberFrame() }
    func windowDidResize(_ notification: Notification) { rememberFrame() }

    private func center(_ panel: NSPanel) {
        let size = panel.frame.size
        let screen = NSScreen.pointerVisibleFrame
        let x = screen.midX - size.width / 2
        let y = screen.minY + (screen.height - size.height) * 0.58
        panel.setFrame(NSRect(x: max(screen.minX + 16, min(x, screen.maxX - size.width - 16)),
                              y: max(screen.minY + 16, min(y, screen.maxY - size.height - 16)),
                              width: size.width, height: size.height),
                       display: true, animate: false)
    }

    private func restoreFrame(of panel: NSPanel) -> Bool {
        guard let raw = UserDefaults.standard.string(forKey: DefaultsKey.todosWindowFrame) else { return false }
        let parts = raw.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 4 else { return false }
        let frame = NSRect(x: parts[0], y: parts[1], width: max(560, parts[2]), height: max(360, parts[3]))
        panel.setFrame(frame, display: false)
        return true
    }

    private func rememberFrame() {
        guard rememberFrames, let panel else { return }
        let frame = panel.frame
        let raw = "\(frame.origin.x),\(frame.origin.y),\(frame.size.width),\(frame.size.height)"
        UserDefaults.standard.set(raw, forKey: DefaultsKey.todosWindowFrame)
    }

    private func installMonitors(for panel: NSPanel) {
        removeMonitors()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak panel] event in
            guard let self, let panel, event.window === panel else { return event }
            if event.keyCode == UInt16(kVK_Escape) {
                if let textView = panel.firstResponder as? NSTextView, textView.hasMarkedText() { return event }
                if self.pendingDelete != nil { return event }
                self.hide()
                return nil
            }
            return event
        }
        let mouseEvents: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: mouseEvents) { [weak self, weak panel] event in
            guard let self, let panel, panel.isVisible, self.closesOnClickOutside else { return event }
            if event.window !== panel, !Self.mouseIsInside(panel) { self.hide() }
            return event
        }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: mouseEvents) { [weak self, weak panel] _ in
            guard let self, let panel, panel.isVisible, self.closesOnClickOutside else { return }
            if !Self.mouseIsInside(panel), !AssistiveKeyboard.ownsCocoaPoint(NSEvent.mouseLocation) {
                self.hide()
            }
        }
    }

    private static func mouseIsInside(_ panel: NSPanel) -> Bool {
        panel.frame.insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation)
    }

    private func removeMonitors() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let localClickMonitor { NSEvent.removeMonitor(localClickMonitor) }
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        keyMonitor = nil
        localClickMonitor = nil
        outsideClickMonitor = nil
    }
}

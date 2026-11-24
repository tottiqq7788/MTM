// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Carbon.HIToolbox
import SwiftUI

enum TodoScreen: Hashable {
    case today
    case inbox
    case planner
    case schedule
    case project(UUID)
    case tag(UUID)

    var page: TodoPage? {
        switch self {
        case .today: return .today
        case .inbox: return .inbox
        case .project(let id): return .project(id)
        case .tag(let id): return .tag(id)
        case .planner, .schedule: return nil
        }
    }
}

struct TodoFocusRun: Equatable {
    enum Phase: Equatable { case work, breakTime }
    var phase: Phase
    var taskID: UUID
    var remaining: TimeInterval
    var endsAt: Date?
    var paused: Bool
    var workSeconds: TimeInterval

    func shown(at now: Date) -> TimeInterval {
        guard !paused, let endsAt else { return remaining }
        return max(0, endsAt.timeIntervalSince(now))
    }
}

struct TodoPendingDelete: Identifiable, Equatable {
    enum Kind: Equatable {
        case item(UUID)
        case project(UUID)
        case tag(UUID)
    }

    var kind: Kind
    var id: String {
        switch kind {
        case .item(let id): return "item-\(id.uuidString)"
        case .project(let id): return "project-\(id.uuidString)"
        case .tag(let id): return "tag-\(id.uuidString)"
        }
    }
}

/// The floating todo window and the file behind it. Created only when the
/// feature is installed or is being uninstalled.
final class TodoService: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = TodoService()

    @Published private(set) var document = TodoLibrary.fresh()
    @Published var screen: TodoScreen = .today
    @Published var activeItemID: UUID?
    @Published var detailID: UUID?
    @Published private(set) var completing: Set<UUID> = []
    @Published var editingTitleID: UUID?
    @Published var captureOpen = false
    @Published var captureText = ""
    @Published var scheduleDay = ""
    @Published var sideCompact = false
    @Published var focus: TodoFocusRun?
    @Published var finishOpen = false
    @Published var finishSelection: Set<UUID> = []
    @Published var finishStart: Date?
    @Published var finishEnd: Date?
    @Published var renamingProjectID: UUID?
    @Published var renameText = ""
    @Published var pendingDelete: TodoPendingDelete?
    @Published private(set) var closesOnClickOutside = true
    @Published private(set) var saveFailed = false
    @Published private(set) var loadFailed = false
    @Published private(set) var shortcutRegistrationFailed = false
    @Published private(set) var clock = Date()

    private let hotkey = QuickToolHotkey(id: 84)
    private var panel: NSPanel?
    private var keyMonitor: Any?
    private var localClickMonitor: Any?
    private var outsideClickMonitor: Any?
    private var ticker: Timer?
    private var writesEnabled = false
    private var rememberFrames = false
    private var deletePrompt = TodoDeletePrompt()

    var isVisible: Bool { panel?.isVisible == true }

    private override init() {
        super.init()
        scheduleDay = TodoLibrary.dayString(clock)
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
            let frame = panel.frame
            place(panel, saved: TodoWindowPlacement(x: frame.minX, y: frame.minY,
                                                    width: frame.width, height: frame.height))
        }
        closesOnClickOutside = UserDefaults.standard.object(forKey: DefaultsKey.todosCloseOnClickOutside) as? Bool ?? true
        panel.orderFrontRegardless()
        panel.makeKey()
        rememberFrames = true
        installMonitors(for: panel)
        ensureTicking()
    }

    func hide() {
        commitRename()
        rememberFrames = false
        panel?.orderOut(nil)
        removeMonitors()
        stopTickingIfIdle()
    }

    func toggle() {
        if isVisible, panel?.isKeyWindow == true { hide() } else { show() }
    }

    func togglePin() {
        closesOnClickOutside.toggle()
        UserDefaults.standard.set(closesOnClickOutside, forKey: DefaultsKey.todosCloseOnClickOutside)
    }

    func showScreen(_ screen: TodoScreen) {
        commitRename()
        self.screen = screen
    }

    var today: String { TodoLibrary.dayString(clock) }

    func item(_ id: UUID) -> TodoItem? { document.items.first { $0.id == id } }

    func spent(_ item: TodoItem) -> TimeInterval {
        var total = item.timeSpent
        if document.trackingTaskID == item.id, let start = document.trackingStartedAt {
            total += max(0, clock.timeIntervalSince(start))
        }
        return total
    }

    func openCapture() {
        captureText = ""
        captureOpen = true
    }

    func cancelCapture() {
        captureOpen = false
        captureText = ""
    }

    func submitCapture() {
        guard let inbox = document.inbox else { return }
        var raw = captureText
        if case .tag(let id) = screen, let tag = document.tags.first(where: { $0.id == id }) {
            raw += " #\(tag.name)"
        }
        let fallback = fallbackProjectID() ?? inbox.id
        let result = TodoLibrary.capture(&document, raw: raw, fallbackProject: fallback,
                                         pinToToday: screen == .today, today: clock, now: clock,
                                         inboxDisplayName: inboxTitle())
        guard case .success(let created) = result else { return }
        _ = persist()
        captureText = ""
        activeItemID = created.id
    }

    func openDetail(_ id: UUID) {
        activeItemID = id
        detailID = id
    }

    func closeDetail() { detailID = nil }

    func selectItem(_ id: UUID) { activeItemID = id }

    func shows(completed item: TodoItem) -> Bool {
        item.isCompleted || completing.contains(item.id)
    }

    /// Shows the check first and moves the task to Done a moment later, the way Super Productivity does.
    /// Clicking again before it lands cancels it.
    func checkOff(_ id: UUID) {
        guard let item = item(id) else { return }
        if completing.remove(id) != nil { return }
        guard !item.isCompleted else {
            toggleComplete(id)
            return
        }
        completing.insert(id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { [weak self] in
            guard let self, self.completing.remove(id) != nil else { return }
            if self.activeItemID == id { self.activeItemID = self.neighbor(of: id) }
            if self.detailID == id, self.item(id)?.parentID == nil { self.detailID = nil }
            self.toggleComplete(id)
        }
    }

    /// Ids in the order the current list shows them, used by the arrow keys.
    var visibleItemIDs: [UUID] {
        guard let page = screen.page else { return [] }
        return [false, true].flatMap { completed in
            TodoLibrary.pageItems(document, page: page, today: today, completed: completed).flatMap { item in
                [item.id] + TodoLibrary.subtasks(document, of: item.id).map(\.id)
            }
        }
    }

    private func neighbor(of id: UUID) -> UUID? {
        let open = visibleItemIDs.filter { self.item($0)?.isCompleted == false && !completing.contains($0) }
        guard let index = open.firstIndex(of: id) else { return activeItemID }
        if index + 1 < open.count { return open[index + 1] }
        return index > 0 ? open[index - 1] : nil
    }

    private func moveSelection(by step: Int) {
        let ids = visibleItemIDs
        guard !ids.isEmpty else { return }
        let next: UUID
        if let current = activeItemID, let index = ids.firstIndex(of: current) {
            next = ids[min(max(index + step, 0), ids.count - 1)]
        } else {
            next = step > 0 ? ids[0] : ids[ids.count - 1]
        }
        activeItemID = next
        if detailID != nil { detailID = next }
    }

    func toggleComplete(_ id: UUID) {
        completing.remove(id)
        guard let item = item(id) else { return }
        if item.isCompleted {
            _ = TodoLibrary.reopen(&document, id: id)
        } else {
            _ = TodoLibrary.complete(&document, id: id, now: clock)
            if focus?.taskID == id { focus = nil }
        }
        _ = persist()
    }

    func changeTitle(_ id: UUID, _ title: String) {
        guard case .success = TodoLibrary.updateTitle(&document, id: id, title: title) else { return }
        _ = persist()
    }

    func changeNotes(_ id: UUID, _ notes: String) {
        guard case .success = TodoLibrary.updateNotes(&document, id: id, notes: notes) else { return }
        _ = persist()
    }

    func changePriority(_ id: UUID, _ priority: TodoPriority?) {
        guard case .success = TodoLibrary.updatePriority(&document, id: id, priority: priority) else { return }
        _ = persist()
    }

    func changeEstimate(_ id: UUID, _ seconds: TimeInterval) {
        guard case .success = TodoLibrary.updateEstimate(&document, id: id, seconds: seconds) else { return }
        _ = persist()
    }

    func changeProject(_ id: UUID, _ projectID: UUID) {
        guard case .success = TodoLibrary.setProject(&document, id: id, projectID: projectID) else { return }
        _ = persist()
    }

    func toggleTag(_ id: UUID, _ tagID: UUID) {
        guard var item = item(id) else { return }
        if item.tagIDs.contains(tagID) { item.tagIDs.removeAll { $0 == tagID } }
        else { item.tagIDs.append(tagID) }
        guard case .success = TodoLibrary.setTags(&document, id: id, tagIDs: item.tagIDs) else { return }
        _ = persist()
    }

    func addTag(named name: String, to itemID: UUID?) {
        guard case .success(let tag) = TodoLibrary.addTag(&document, name: name) else { return }
        if let itemID {
            var ids = item(itemID)?.tagIDs ?? []
            if !ids.contains(tag.id) { ids.append(tag.id) }
            _ = TodoLibrary.setTags(&document, id: itemID, tagIDs: ids)
        }
        _ = persist()
        if itemID == nil { screen = .tag(tag.id) }
    }

    func changeDue(id: UUID, day: String?) {
        if let day {
            guard case .success = TodoLibrary.planDay(&document, id: id, day: day, today: today) else { return }
        } else {
            guard case .success = TodoLibrary.clearDue(&document, id: id) else { return }
        }
        _ = persist()
    }

    func changeTime(id: UUID, minute: Int?) {
        guard var item = item(id) else { return }
        if let minute {
            let day = item.dueDay ?? today
            guard case .success = TodoLibrary.scheduleTime(&document, id: id, day: day, minute: minute, today: today) else { return }
        } else if item.dueDay != nil {
            item.dueMinute = nil
            guard let index = document.items.firstIndex(where: { $0.id == id }) else { return }
            document.items[index].dueMinute = nil
        }
        _ = persist()
    }

    func addSubtask(to parentID: UUID, title: String) {
        guard case .success = TodoLibrary.addSubtask(&document, parentID: parentID, title: title, now: clock) else { return }
        _ = persist()
    }

    func plan(_ id: UUID, day: String) {
        guard case .success = TodoLibrary.planDay(&document, id: id, day: day, today: today) else { return }
        _ = persist()
    }

    func schedule(_ id: UUID, day: String, minute: Int) {
        guard case .success = TodoLibrary.scheduleTime(&document, id: id, day: day, minute: minute, today: today) else { return }
        scheduleDay = day
        _ = persist()
    }

    func shiftSchedule(by days: Int) {
        guard let shifted = TodoLibrary.shifting(scheduleDay, by: days) else { return }
        scheduleDay = shifted
    }

    func toggleTracking(_ id: UUID? = nil) {
        guard let target = id ?? preferredTaskID() else { return }
        if document.trackingTaskID == target {
            _ = TodoLibrary.stopTracking(&document, now: clock)
        } else {
            _ = TodoLibrary.startTracking(&document, id: target, now: clock)
            ensureTicking()
        }
        _ = persist()
    }

    func startFocus(_ id: UUID? = nil) {
        guard let target = id ?? preferredTaskID(), item(target)?.isCompleted == false else { return }
        if focus != nil { closeFocus(record: true) }
        _ = TodoLibrary.startTracking(&document, id: target, now: clock)
        focus = TodoFocusRun(phase: .work, taskID: target, remaining: TodoDocument.focusWork,
                             endsAt: clock.addingTimeInterval(TodoDocument.focusWork), paused: false, workSeconds: 0)
        _ = persist()
        ensureTicking()
    }

    func pauseFocus() {
        guard var run = focus, !run.paused else { return }
        if run.phase == .work { let elapsed = stoppedElapsed()
            run.workSeconds += elapsed
            _ = persist()
        }
        if let ends = run.endsAt { run.remaining = max(0, ends.timeIntervalSince(clock)) }
        run.endsAt = nil
        run.paused = true
        focus = run
    }

    func resumeFocus() {
        guard var run = focus, run.paused else { return }
        run.paused = false
        run.endsAt = clock.addingTimeInterval(run.remaining)
        if run.phase == .work { _ = TodoLibrary.startTracking(&document, id: run.taskID, now: clock); _ = persist() }
        focus = run
        ensureTicking()
    }

    func completeFocus() {
        guard let run = focus else { return }
        if run.phase == .work {
            var seconds = run.workSeconds
            if !run.paused { seconds += stoppedElapsed() }
            TodoLibrary.recordFocus(&document, day: today, seconds: seconds)
        }
        _ = TodoLibrary.complete(&document, id: run.taskID, now: clock)
        _ = persist()
        focus = nil
        stopTickingIfIdle()
    }

    func closeFocus() { closeFocus(record: true) }

    func skipBreak() {
        guard focus?.phase == .breakTime else { return }
        focus = nil
        stopTickingIfIdle()
    }

    func openFinish() {
        let summary = TodoLibrary.summary(document, today: today, now: clock)
        finishSelection = Set(summary.leftovers)
        finishStart = summary.start
        finishEnd = summary.end ?? clock
        finishOpen = true
    }

    func toggleFinish(_ id: UUID) {
        if finishSelection.contains(id) { finishSelection.remove(id) } else { finishSelection.insert(id) }
    }

    func confirmFinish() {
        guard let tomorrow = TodoLibrary.shifting(today, by: 1) else { return }
        if let run = focus, run.phase == .work {
            var seconds = run.workSeconds
            if !run.paused { seconds += stoppedElapsed() }
            TodoLibrary.recordFocus(&document, day: today, seconds: seconds)
        } else if document.trackingTaskID != nil {
            _ = TodoLibrary.stopTracking(&document, now: clock)
        }
        focus = nil
        TodoLibrary.setDayBound(&document, day: today, start: finishStart, end: finishEnd ?? clock)
        _ = TodoLibrary.finishDay(&document, today: today, tomorrow: tomorrow, move: finishSelection)
        _ = persist()
        finishOpen = false
        screen = .today
        stopTickingIfIdle()
    }

    func cancelFinish() { finishOpen = false }

    func addProject(parentID: UUID? = nil) {
        commitRename()
        guard let parent = parentID ?? document.inbox?.id else { return }
        let name = FeatureStrings.todos(L10n.shared.language).newProject
        guard case .success(let project) = TodoLibrary.addProject(&document, parentID: parent, name: name) else { return }
        _ = persist()
        screen = .project(project.id)
        renamingProjectID = project.id
        renameText = project.name
    }

    func beginRename(_ id: UUID) {
        guard let project = TodoLibrary.project(document, id: id) else { return }
        renamingProjectID = id
        renameText = TodoLibrary.displayName(project, rootName: inboxTitle())
    }

    func commitRename() {
        guard let id = renamingProjectID else { return }
        renamingProjectID = nil
        guard TodoLibrary.hasVisibleText(renameText) else { return }
        guard case .success = TodoLibrary.renameProject(&document, id: id, name: renameText) else { return }
        _ = persist()
    }

    func requestDeleteItem(_ id: UUID) {
        guard document.items.contains(where: { $0.id == id }) else { return }
        if deletePrompt.needsPrompt(at: clock) {
            pendingDelete = TodoPendingDelete(kind: .item(id))
        } else {
            removeItem(id)
        }
    }

    func requestDeleteProject(_ id: UUID) {
        guard TodoLibrary.project(document, id: id)?.isInbox == false else { return }
        pendingDelete = TodoPendingDelete(kind: .project(id))
    }

    func requestDeleteTag(_ id: UUID) {
        guard document.tags.contains(where: { $0.id == id }) else { return }
        pendingDelete = TodoPendingDelete(kind: .tag(id))
    }

    func confirmPendingDelete() {
        guard let pending = pendingDelete else { return }
        pendingDelete = nil
        switch pending.kind {
        case .item(let id):
            deletePrompt.confirm(at: clock)
            removeItem(id)
        case .project(let id):
            removeProject(id)
        case .tag(let id):
            guard case .success = TodoLibrary.deleteTag(&document, id: id) else { return }
            if case .tag(let current) = screen, current == id { screen = .today }
            _ = persist()
        }
    }

    func cancelPendingDelete() { pendingDelete = nil }

    func preferredTaskID() -> UUID? {
        if let detailID, item(detailID)?.isCompleted == false { return detailID }
        if let activeItemID, item(activeItemID)?.isCompleted == false { return activeItemID }
        if let tracking = document.trackingTaskID, item(tracking)?.isCompleted == false { return tracking }
        if let first = TodoLibrary.pageItems(document, page: .today, today: today, completed: false).first { return first.id }
        if document.inbox != nil {
            return TodoLibrary.pageItems(document, page: .inbox, today: today, completed: false).first?.id
        }
        return nil
    }

    // MARK: CLI

    /// Fields a caller may set on `todo.add` or `todo.update`. Omitted fields stay as they are.
    struct TodoFieldPatch {
        var notes: String?
        var priority: TodoPriority?
        var clearPriority = false
        var estimate: TimeInterval?
        var dueDay: String?
        var clearDue = false
        var minute: Int?
        var pinned: Bool?

        var isEmpty: Bool {
            notes == nil && priority == nil && !clearPriority && estimate == nil
                && dueDay == nil && !clearDue && minute == nil && pinned == nil
        }
    }

    static func cliValue(for item: TodoItem) -> CLIValue {
        let fields = TodoLibrary.fields(item)
        return .object([
            "id": .string(fields.id),
            "project": .string(fields.project),
            "parent": fields.parent.map { .string($0) } ?? .null,
            "title": .string(fields.title),
            "notes": .string(fields.notes),
            "completed": .bool(fields.completed),
            "priority": fields.priority.map { .string($0) } ?? .null,
            "estimate": .int(fields.estimate),
            "spent": .int(fields.spent),
            "due": fields.due.map { .string($0) } ?? .null,
            "minute": fields.minute.map { .int($0) } ?? .null,
            "pinned": .bool(fields.pinned),
            "tags": .array(fields.tags.map { .string($0) }),
        ])
    }

    func cliProjects(rootName: String) -> CLIValue? {
        guard prepareForCLI() else { return nil }
        return .array(document.projects.map { project in
            .object([
                "id": .string(project.id.uuidString),
                "parent": project.parentID.map { .string($0.uuidString) } ?? .null,
                "name": .string(TodoLibrary.displayName(project, rootName: rootName)),
                "order": .int(project.order),
                "root": .bool(project.isInbox),
            ])
        })
    }

    func cliItems(projectID: UUID, scope: TodoScope) -> Result<CLIValue, TodoFailure>? {
        guard prepareForCLI() else { return nil }
        guard TodoLibrary.project(document, id: projectID) != nil else { return .failure(.missing) }
        let rows = TodoLibrary.visibleItems(document, projectID: projectID, scope: scope)
        return .success(.array(rows.map { Self.cliValue(for: $0.item) }))
    }

    func cliAddProject(parentID: UUID?, name: String) -> Result<TodoProject, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        guard let parentID = parentID ?? document.inbox?.id else { return .failure(.unreadable) }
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
        let result = TodoLibrary.deleteProject(&document, id: id, now: clock)
        if case .success = result {
            if case .project(let current) = screen, TodoLibrary.project(document, id: current) == nil {
                screen = .today
            }
            _ = persist()
        }
        return result
    }

    func cliAddItem(projectID: UUID, title: String, patch: TodoFieldPatch) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let created = TodoLibrary.addItem(&document, projectID: projectID, title: title, after: nil, now: clock)
        guard case .success(let item) = created else { return created }
        guard !patch.isEmpty else {
            _ = persist()
            return .success(item)
        }
        let result = apply(patch, to: item.id)
        if case .failure = result {
            _ = TodoLibrary.deleteItem(&document, id: item.id, now: clock)
            return result
        }
        _ = persist()
        return result
    }

    func cliUpdate(id: UUID, title: String?, patch: TodoFieldPatch) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        guard let index = document.items.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        let previous = document.items[index]
        if let title, case .failure(let failure) = TodoLibrary.updateTitle(&document, id: id, title: title) {
            return .failure(failure)
        }
        let result = apply(patch, to: id)
        if case .failure = result {
            if let index = document.items.firstIndex(where: { $0.id == id }) {
                document.items[index] = previous
            }
            return result
        }
        _ = persist()
        return result
    }

    func cliComplete(id: UUID) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.complete(&document, id: id, now: clock)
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
        let result = TodoLibrary.deleteItem(&document, id: id, now: clock)
        if case .success = result { _ = persist() }
        return result
    }

    func cliToday() -> CLIValue? {
        guard prepareForCLI() else { return nil }
        let open = TodoLibrary.pageItems(document, page: .today, today: today, completed: false)
        let summary = TodoLibrary.summary(document, today: today, now: clock)
        let remaining = open.reduce(0.0) { $0 + max(0, $1.estimate - spent($1)) }
        return .object([
            "items": .array(open.map(Self.cliValue(for:))),
            "remaining": .int(Int(remaining.rounded())),
            "worked": .int(Int(summary.spent.rounded())),
            "done": .int(summary.completed),
        ])
    }

    func cliPlanner() -> CLIValue? {
        guard prepareForCLI() else { return nil }
        let today = today
        let overdue = TodoLibrary.overdue(document, today: today)
        let days = (0..<7).compactMap { TodoLibrary.shifting(today, by: $0) }
        return .object([
            "overdue": .array(overdue.map(Self.cliValue(for:))),
            "days": .array(days.map { day in
                .object([
                    "day": .string(day),
                    "items": .array(plannerItems(on: day, today: today).map(Self.cliValue(for:))),
                ])
            }),
        ])
    }

    func cliSchedule(day requested: String?) -> Result<CLIValue, TodoFailure>? {
        guard prepareForCLI() else { return nil }
        let day = requested ?? today
        guard TodoLibrary.isDay(day) else { return .failure(.refused) }
        return .success(.object([
            "day": .string(day),
            "scheduled": .array(TodoLibrary.scheduled(on: day, document).map(Self.cliValue(for:))),
            "unscheduled": .array(TodoLibrary.unscheduled(on: day, document).map(Self.cliValue(for:))),
        ]))
    }

    func cliTags() -> CLIValue? {
        guard prepareForCLI() else { return nil }
        return .array(document.tags.map { tag in
            .object([
                "id": .string(tag.id.uuidString),
                "name": .string(tag.name),
                "color": .string(tag.color),
            ])
        })
    }

    func cliMove(id: UUID, projectID: UUID) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        return saved(TodoLibrary.setProject(&document, id: id, projectID: projectID))
    }

    func cliPlan(id: UUID, day: String?) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        if let day {
            return saved(TodoLibrary.planDay(&document, id: id, day: day, today: today))
        }
        return saved(TodoLibrary.clearDue(&document, id: id))
    }

    func cliSchedule(id: UUID, day: String, minute: Int) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        return saved(TodoLibrary.scheduleTime(&document, id: id, day: day, minute: minute, today: today))
    }

    func cliPin(id: UUID, pinned: Bool) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        return saved(TodoLibrary.setPinned(&document, id: id, pinned: pinned))
    }

    func cliAddSubtask(parentID: UUID, title: String) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        return saved(TodoLibrary.addSubtask(&document, parentID: parentID, title: title, now: clock))
    }

    func cliAddTag(name: String) -> Result<TodoTag, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        return saved(TodoLibrary.addTag(&document, name: name))
    }

    func cliRenameTag(id: UUID, name: String) -> Result<TodoTag, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        return saved(TodoLibrary.renameTag(&document, id: id, name: name))
    }

    func cliDeleteTag(id: UUID) -> Result<Void, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        let result = TodoLibrary.deleteTag(&document, id: id)
        if case .success = result {
            if case .tag(let current) = screen, current == id { screen = .today }
            _ = persist()
        }
        return result
    }

    func cliSetTags(id: UUID, tagIDs: [UUID]) -> Result<TodoItem, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        return saved(TodoLibrary.setTags(&document, id: id, tagIDs: tagIDs))
    }

    func cliTrack(id: UUID?, start: Bool) -> Result<CLIValue, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        if start {
            guard let id else { return .failure(.missing) }
            return saved(TodoLibrary.startTracking(&document, id: id, now: clock)).map { item in
                .object(["id": .string(item.id.uuidString), "tracking": .bool(true)])
            }
        }
        return saved(TodoLibrary.stopTracking(&document, now: clock)).map { elapsed in
            .object(["tracking": .bool(false), "elapsed": .int(Int(elapsed.rounded()))])
        }
    }

    func cliFinish(move: Set<UUID>) -> Result<CLIValue, TodoFailure> {
        guard prepareForCLI() else { return .failure(.unreadable) }
        guard let tomorrow = TodoLibrary.shifting(today, by: 1) else { return .failure(.refused) }
        for id in move {
            guard let moving = item(id) else { return .failure(.missing) }
            guard !moving.isCompleted, moving.parentID == nil else { return .failure(.refused) }
        }
        if document.trackingTaskID != nil { _ = TodoLibrary.stopTracking(&document, now: clock) }
        focus = nil
        let summary = TodoLibrary.summary(document, today: today, now: clock)
        TodoLibrary.setDayBound(&document, day: today, start: summary.start, end: summary.end ?? clock)
        let result = TodoLibrary.finishDay(&document, today: today, tomorrow: tomorrow, move: move)
        if case .success = result {
            _ = persist()
            finishOpen = false
            stopTickingIfIdle()
        }
        return result.map { _ in .object(["moved": .int(move.count), "tomorrow": .string(tomorrow)]) }
    }

    /// The today column also shows tasks pinned to today that have no due day.
    private func plannerItems(on day: String, today: String) -> [TodoItem] {
        var items = TodoLibrary.planned(on: day, document)
        guard day == today else { return items }
        let known = Set(items.map(\.id))
        let pinned = document.items.filter {
            $0.parentID == nil && !$0.isCompleted && $0.pinnedToToday && $0.dueDay == nil && !known.contains($0.id)
        }.sorted { $0.order < $1.order }
        items.append(contentsOf: pinned)
        return items
    }

    private func apply(_ patch: TodoFieldPatch, to id: UUID) -> Result<TodoItem, TodoFailure> {
        if let notes = patch.notes, case .failure(let failure) = TodoLibrary.updateNotes(&document, id: id, notes: notes) {
            return .failure(failure)
        }
        if patch.clearPriority, case .failure(let failure) = TodoLibrary.updatePriority(&document, id: id, priority: nil) {
            return .failure(failure)
        } else if let priority = patch.priority,
                  case .failure(let failure) = TodoLibrary.updatePriority(&document, id: id, priority: priority) {
            return .failure(failure)
        }
        if let estimate = patch.estimate,
           case .failure(let failure) = TodoLibrary.updateEstimate(&document, id: id, seconds: estimate) {
            return .failure(failure)
        }
        if patch.clearDue {
            if case .failure(let failure) = TodoLibrary.clearDue(&document, id: id) { return .failure(failure) }
        } else if let day = patch.dueDay {
            let minute = patch.minute ?? item(id)?.dueMinute
            let scheduled: Result<TodoItem, TodoFailure> = minute.map {
                TodoLibrary.scheduleTime(&document, id: id, day: day, minute: $0, today: today)
            } ?? TodoLibrary.planDay(&document, id: id, day: day, today: today)
            if case .failure(let failure) = scheduled { return .failure(failure) }
        } else if let minute = patch.minute {
            let day = item(id)?.dueDay ?? today
            if case .failure(let failure) = TodoLibrary.scheduleTime(&document, id: id, day: day, minute: minute, today: today) {
                return .failure(failure)
            }
        }
        if let pinned = patch.pinned, case .failure(let failure) = TodoLibrary.setPinned(&document, id: id, pinned: pinned) {
            return .failure(failure)
        }
        guard let item = item(id) else { return .failure(.missing) }
        return .success(item)
    }

    private func saved<T>(_ result: Result<T, TodoFailure>) -> Result<T, TodoFailure> {
        if case .success = result { _ = persist() }
        return result
    }

    // MARK: - File

    private func stoppedElapsed() -> TimeInterval {
        if case .success(let elapsed) = TodoLibrary.stopTracking(&document, now: clock) { return elapsed }
        return 0
    }

    private func inboxTitle() -> String {
        FeatureStrings.todos(L10n.shared.language).rootName
    }

    private func fallbackProjectID() -> UUID? {
        switch screen {
        case .project(let id): return id
        case .inbox: return document.inbox?.id
        case .today, .planner, .schedule, .tag: return document.inbox?.id
        }
    }

    private func closeFocus(record: Bool) {
        guard let run = focus else { return }
        if run.phase == .work {
            var seconds = run.workSeconds
            if !run.paused { seconds += stoppedElapsed() }
            if record { TodoLibrary.recordFocus(&document, day: today, seconds: seconds) }
            _ = persist()
        }
        focus = nil
        stopTickingIfIdle()
    }

    private func tick() {
        clock = Date()
        advanceFocus()
        stopTickingIfIdle()
    }

    private func advanceFocus() {
        guard var run = focus, !run.paused, let ends = run.endsAt, clock >= ends else { return }
        if run.phase == .work {
            run.workSeconds += stoppedElapsed()
            TodoLibrary.recordFocus(&document, day: TodoLibrary.dayString(clock), seconds: run.workSeconds)
            _ = persist()
            run.phase = .breakTime
            run.workSeconds = 0
            run.remaining = TodoDocument.focusBreak
            run.endsAt = clock.addingTimeInterval(run.remaining)
            run.paused = false
            focus = run
        } else {
            focus = nil
        }
    }

    private func ensureTicking() {
        guard ticker == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func stopTickingIfIdle() {
        let busy = isVisible || document.trackingTaskID != nil || focus != nil
        guard !busy else { return }
        ticker?.invalidate()
        ticker = nil
    }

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
        screen = .today
        scheduleDay = today
        detailID = nil
        captureOpen = false
        finishOpen = false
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

    private func removeItem(_ id: UUID) {
        _ = TodoLibrary.deleteItem(&document, id: id, now: clock)
        if activeItemID == id { activeItemID = nil }
        if detailID == id { detailID = nil }
        if focus?.taskID == id { focus = nil }
        _ = persist()
    }

    private func removeProject(_ id: UUID) {
        _ = TodoLibrary.deleteProject(&document, id: id, now: clock)
        if case .project(let current) = screen, current == id || TodoLibrary.project(document, id: current) == nil {
            screen = .today
        }
        if renamingProjectID == id { renamingProjectID = nil }
        _ = persist()
    }

    // MARK: - Panel

    private final class KeyableTodoPanel: OverlayPanel {
        override var canBecomeKey: Bool { true }
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let panel = KeyableTodoPanel(contentRect: NSRect(x: 0, y: 0,
                                                         width: TodoWindowMetrics.defaultWidth,
                                                         height: TodoWindowMetrics.defaultHeight),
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
        panel.delegate = self
        let host = NSHostingController(rootView: TodoView())
        host.sizingOptions = []
        panel.contentViewController = host
        place(panel)
        self.panel = panel
        rememberFrames = true
        return panel
    }

    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        let visible = sender.screen?.visibleFrame ?? NSScreen.pointerVisibleFrame
        let floor = TodoWindowMetrics.resizeFloor(visibleWidth: visible.width, visibleHeight: visible.height)
        return NSSize(width: max(floor.width, frameSize.width), height: max(floor.height, frameSize.height))
    }

    func windowDidMove(_ notification: Notification) { rememberFrame() }
    func windowDidResize(_ notification: Notification) { rememberFrame() }

    func windowDidChangeScreen(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        applyResizeFloor(to: window)
    }

    private func place(_ panel: NSPanel, saved: TodoWindowPlacement? = nil) {
        let visible = NSScreen.pointerVisibleFrame
        let placed = TodoWindowMetrics.placed(
            saved: saved ?? savedPlacement(),
            visibleX: visible.minX, visibleY: visible.minY,
            visibleWidth: visible.width, visibleHeight: visible.height)
        panel.setFrame(NSRect(x: placed.x, y: placed.y, width: placed.width, height: placed.height),
                       display: false)
        applyResizeFloor(to: panel, visible: visible)
    }

    private func savedPlacement() -> TodoWindowPlacement? {
        guard let raw = UserDefaults.standard.string(forKey: DefaultsKey.todosWindowFrame) else { return nil }
        let parts = raw.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 4 else { return nil }
        return TodoWindowPlacement(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    }

    private func applyResizeFloor(to window: NSWindow, visible: NSRect? = nil) {
        let screen = visible ?? window.screen?.visibleFrame ?? NSScreen.pointerVisibleFrame
        let floor = TodoWindowMetrics.resizeFloor(visibleWidth: screen.width, visibleHeight: screen.height)
        let size = NSSize(width: floor.width, height: floor.height)
        window.contentMinSize = size
        window.minSize = size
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
                if self.editingTitleID != nil { self.editingTitleID = nil; return nil }
                if self.finishOpen { self.cancelFinish(); return nil }
                if self.captureOpen { self.cancelCapture(); return nil }
                if self.detailID != nil { self.closeDetail(); return nil }
                if self.focus != nil { self.closeFocus(); return nil }
                self.hide()
                return nil
            }
            if event.keyCode == UInt16(kVK_ANSI_N), event.modifierFlags.contains(.command),
               !event.modifierFlags.contains(.shift), !self.captureOpen, self.focus == nil {
                self.openCapture()
                return nil
            }
            if self.handleListKey(event, in: panel) { return nil }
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

    /// Super Productivity's list keys: arrows or j/k select, space or d checks off, return edits the title, i toggles details,
    /// delete asks before removing, and y starts or pauses tracking.
    private func handleListKey(_ event: NSEvent, in panel: NSPanel) -> Bool {
        guard screen.page != nil, !captureOpen, !finishOpen, focus == nil, pendingDelete == nil,
              renamingProjectID == nil, editingTitleID == nil, !(panel.firstResponder is NSTextView) else { return false }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option])
        guard modifiers.isEmpty else { return false }
        switch Int(event.keyCode) {
        case kVK_DownArrow, kVK_ANSI_J:
            moveSelection(by: 1)
        case kVK_UpArrow, kVK_ANSI_K:
            moveSelection(by: -1)
        case kVK_Space, kVK_ANSI_D:
            guard let id = activeItemID else { return false }
            checkOff(id)
        case kVK_Return:
            guard let id = activeItemID else { return false }
            editingTitleID = id
        case kVK_ANSI_I:
            guard let id = activeItemID else { return false }
            if detailID == id { closeDetail() } else { openDetail(id) }
        case kVK_Delete, kVK_ForwardDelete:
            guard let id = activeItemID else { return false }
            requestDeleteItem(id)
        case kVK_ANSI_Y:
            toggleTracking(activeItemID)
        default:
            return false
        }
        return true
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

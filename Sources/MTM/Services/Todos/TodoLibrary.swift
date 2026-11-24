// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// One project in the tree. The root is created with the file and cannot be
/// renamed or deleted. `name` is empty for the root; the window and CLI supply
/// the localized title.
struct TodoProject: Codable, Equatable, Identifiable {
    var id: UUID
    var parentID: UUID?
    var name: String
    var isRoot: Bool
    var order: Int
}

struct TodoItem: Codable, Equatable, Identifiable {
    var id: UUID
    var projectID: UUID
    var title: String
    var completedAt: Date?
    var createdAt: Date
    var order: Int

    var isCompleted: Bool { completedAt != nil }
}

struct TodoDocument: Codable, Equatable {
    static let schema = 1

    var schema: Int
    var projects: [TodoProject]
    var items: [TodoItem]

    var root: TodoProject? { projects.first(where: \.isRoot) }
}

/// An unsaved row. It lives in the window, not in the file.
struct TodoDraft: Equatable {
    var projectID: UUID
    var afterItemID: UUID?
    var text: String
}

enum TodoRow: Equatable {
    case item(TodoItem, showsProjectName: Bool)
    case draft(TodoDraft)
}

enum TodoScope: String, Equatable {
    case project
    case subtree
}

/// Which rows the window shows. The file and the CLI keep every item; this is
/// only a view. `open` is the window's default.
enum TodoListFilter: String, Equatable {
    case all
    case open
    case done

    static func saved(_ raw: String?) -> TodoListFilter {
        guard let raw, let filter = TodoListFilter(rawValue: raw) else { return .open }
        return filter
    }
}

enum TodoProjectDrop: Equatable {
    case before(UUID)
    case after(UUID)
    case inside(UUID)
}

enum TodoItemDrop: Equatable {
    case before(UUID)
    case after(UUID)
}

/// A window rectangle in screen points. Kept as plain numbers so placement can
/// be tested without opening a panel.
struct TodoWindowPlacement: Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double
}

enum TodoWindowMetrics {
    static let defaultWidth = 1292.0
    static let defaultHeight = 884.0
    static let minimumWidth = 952.0
    static let minimumHeight = 612.0
    static let screenMargin = 16.0

    /// Raises a saved size up to the new default, then shrinks it so the
    /// rectangle stays inside the visible screen. A side already larger than
    /// the default is left alone. No saved rectangle uses the default size.
    static func placed(saved: TodoWindowPlacement?,
                       visibleX: Double, visibleY: Double,
                       visibleWidth: Double, visibleHeight: Double) -> TodoWindowPlacement {
        var width = saved.map { max($0.width, defaultWidth) } ?? defaultWidth
        var height = saved.map { max($0.height, defaultHeight) } ?? defaultHeight
        let limitWidth = max(1, visibleWidth - screenMargin * 2)
        let limitHeight = max(1, visibleHeight - screenMargin * 2)
        width = min(width, limitWidth)
        height = min(height, limitHeight)
        let fallbackX = visibleX + (visibleWidth - width) / 2
        let fallbackY = visibleY + (visibleHeight - height) * 0.58
        var x = saved?.x ?? fallbackX
        var y = saved?.y ?? fallbackY
        let minX = visibleX + screenMargin
        let minY = visibleY + screenMargin
        let maxX = max(minX, visibleX + visibleWidth - width - screenMargin)
        let maxY = max(minY, visibleY + visibleHeight - height - screenMargin)
        x = min(max(x, minX), maxX)
        y = min(max(y, minY), maxY)
        return TodoWindowPlacement(x: x, y: y, width: width, height: height)
    }

    /// The smallest size the user can drag to. A screen smaller than the
    /// nominal minimum wins, so the panel can still sit inside that display.
    static func resizeFloor(visibleWidth: Double, visibleHeight: Double) -> (width: Double, height: Double) {
        let limitWidth = max(1, visibleWidth - screenMargin * 2)
        let limitHeight = max(1, visibleHeight - screenMargin * 2)
        return (min(minimumWidth, limitWidth), min(minimumHeight, limitHeight))
    }
}

enum TodoFailure: Error, Equatable {
    case missing
    case blank
    case root
    case unreadable
    case cycle
    case refused
}

/// The 5-minute delete window. It is memory only: cancelling does not start
/// it, and nothing here is written to settings.
struct TodoDeletePrompt: Equatable {
    static let window: TimeInterval = 5 * 60

    private(set) var confirmedAt: Date?

    func needsPrompt(at now: Date) -> Bool {
        guard let confirmedAt else { return true }
        return now.timeIntervalSince(confirmedAt) >= Self.window
    }

    mutating func confirm(at now: Date) {
        confirmedAt = now
    }
}

enum TodoLibrary {
    static func fresh(now: Date = Date()) -> TodoDocument {
        TodoDocument(schema: TodoDocument.schema,
                     projects: [TodoProject(id: UUID(), parentID: nil, name: "", isRoot: true, order: 0)],
                     items: [])
    }

    static func hasVisibleText(_ text: String) -> Bool {
        text.unicodeScalars.contains { !CharacterSet.whitespacesAndNewlines.contains($0) }
    }

    static func trimmedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func displayName(_ project: TodoProject, rootName: String) -> String {
        project.isRoot ? rootName : project.name
    }

    static func project(_ document: TodoDocument, id: UUID) -> TodoProject? {
        document.projects.first { $0.id == id }
    }

    static func children(_ document: TodoDocument, of parentID: UUID) -> [TodoProject] {
        document.projects.filter { $0.parentID == parentID }.sorted { $0.order < $1.order }
    }

    /// The project and every descendant, parents before children, siblings by order.
    static func subtree(_ document: TodoDocument, of projectID: UUID) -> [TodoProject] {
        var result: [TodoProject] = []
        func walk(_ id: UUID) {
            guard let project = project(document, id: id) else { return }
            result.append(project)
            for child in children(document, of: id) { walk(child.id) }
        }
        walk(projectID)
        return result
    }

    static func visibleItems(_ document: TodoDocument, projectID: UUID, scope: TodoScope,
                             filter: TodoListFilter = .all) -> [(item: TodoItem, showsProjectName: Bool)] {
        let projects = scope == .project
            ? project(document, id: projectID).map { [$0] } ?? []
            : subtree(document, of: projectID)
        func items(in project: TodoProject, completed: Bool) -> [TodoItem] {
            document.items.filter { $0.projectID == project.id && $0.isCompleted == completed }
                .sorted { lhs, rhs in
                    if completed {
                        let left = lhs.completedAt ?? .distantPast
                        let right = rhs.completedAt ?? .distantPast
                        if left != right { return left < right }
                    }
                    return lhs.order < rhs.order
                }
        }
        var rows: [(item: TodoItem, showsProjectName: Bool)] = []
        for completed in [false, true] {
            for node in projects {
                for item in items(in: node, completed: completed) {
                    rows.append((item, node.id != projectID))
                }
            }
        }
        switch filter {
        case .all: return rows
        case .open: return rows.filter { !$0.item.isCompleted }
        case .done: return rows.filter { $0.item.isCompleted }
        }
    }

    /// Puts the unsaved row into the incomplete section: after the anchor when
    /// that anchor is an incomplete item, otherwise at the end of the draft's
    /// own project. The done filter has no place for that row.
    static func rows(_ document: TodoDocument, projectID: UUID, scope: TodoScope,
                     filter: TodoListFilter = .all, draft: TodoDraft?) -> [TodoRow] {
        let visible = visibleItems(document, projectID: projectID, scope: scope, filter: filter)
        var incomplete: [TodoRow] = visible.filter { !$0.item.isCompleted }
            .map { .item($0.item, showsProjectName: $0.showsProjectName) }
        let completed: [TodoRow] = visible.filter { $0.item.isCompleted }
            .map { .item($0.item, showsProjectName: $0.showsProjectName) }
        if filter != .done, let draft {
            let index = draftIndex(in: incomplete, draft: draft, document: document, viewedProjectID: projectID)
            incomplete.insert(.draft(draft), at: index)
        }
        switch filter {
        case .done: return completed
        case .open: return incomplete
        case .all: return incomplete + completed
        }
    }

    /// After the incomplete anchor, otherwise at the end of that project's own
    /// incomplete run. A project with nothing incomplete still keeps its place
    /// in the tree, so the row does not jump to the top of a parent.
    private static func draftIndex(in incomplete: [TodoRow], draft: TodoDraft,
                                  document: TodoDocument, viewedProjectID: UUID) -> Int {
        func projectID(_ row: TodoRow) -> UUID? {
            if case .item(let item, _) = row { return item.projectID }
            return nil
        }
        if let after = draft.afterItemID,
           let anchor = incomplete.firstIndex(where: { projectID($0) != nil && itemID($0) == after }) {
            return anchor + 1
        }
        if let own = incomplete.lastIndex(where: { projectID($0) == draft.projectID }) {
            return own + 1
        }
        let order = subtree(document, of: viewedProjectID).map(\.id)
        let preceding = Set(order.prefix(order.firstIndex(of: draft.projectID) ?? 0))
        if let earlier = incomplete.lastIndex(where: { projectID($0).map(preceding.contains) == true }) {
            return earlier + 1
        }
        return 0
    }

    private static func itemID(_ row: TodoRow) -> UUID? {
        if case .item(let item, _) = row { return item.id }
        return nil
    }

    @discardableResult
    static func addProject(_ document: inout TodoDocument, parentID: UUID, name: String) -> Result<TodoProject, TodoFailure> {
        guard project(document, id: parentID) != nil else { return .failure(.missing) }
        let trimmed = trimmedName(name)
        guard hasVisibleText(trimmed) else { return .failure(.blank) }
        let order = (children(document, of: parentID).map(\.order).max() ?? -1) + 1
        let project = TodoProject(id: UUID(), parentID: parentID, name: trimmed, isRoot: false, order: order)
        document.projects.append(project)
        return .success(project)
    }

    @discardableResult
    static func renameProject(_ document: inout TodoDocument, id: UUID, name: String) -> Result<TodoProject, TodoFailure> {
        guard let index = document.projects.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        guard !document.projects[index].isRoot else { return .failure(.root) }
        let trimmed = trimmedName(name)
        guard hasVisibleText(trimmed) else { return .failure(.blank) }
        document.projects[index].name = trimmed
        return .success(document.projects[index])
    }

    /// Removes the project, every descendant, and their items. The root is refused.
    @discardableResult
    static func deleteProject(_ document: inout TodoDocument, id: UUID) -> Result<Void, TodoFailure> {
        guard let project = project(document, id: id) else { return .failure(.missing) }
        guard !project.isRoot else { return .failure(.root) }
        let ids = Set(subtree(document, of: id).map(\.id))
        document.projects.removeAll { ids.contains($0.id) }
        document.items.removeAll { ids.contains($0.projectID) }
        return .success(())
    }

    @discardableResult
    static func addItem(_ document: inout TodoDocument, projectID: UUID, title: String,
                        after itemID: UUID?, now: Date) -> Result<TodoItem, TodoFailure> {
        guard project(document, id: projectID) != nil else { return .failure(.missing) }
        guard hasVisibleText(title) else { return .failure(.blank) }
        let order = insertionOrder(&document, projectID: projectID, after: itemID)
        let item = TodoItem(id: UUID(), projectID: projectID, title: title,
                            completedAt: nil, createdAt: now, order: order)
        document.items.append(item)
        return .success(item)
    }

    @discardableResult
    static func updateTitle(_ document: inout TodoDocument, id: UUID, title: String) -> Result<TodoItem, TodoFailure> {
        guard let index = document.items.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        guard hasVisibleText(title) else { return .failure(.blank) }
        document.items[index].title = title
        return .success(document.items[index])
    }

    @discardableResult
    static func complete(_ document: inout TodoDocument, id: UUID, now: Date) -> Result<TodoItem, TodoFailure> {
        guard let index = document.items.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        if document.items[index].completedAt == nil {
            document.items[index].completedAt = now
        }
        return .success(document.items[index])
    }

    @discardableResult
    static func reopen(_ document: inout TodoDocument, id: UUID) -> Result<TodoItem, TodoFailure> {
        guard let index = document.items.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        let projectID = document.items[index].projectID
        let next = (document.items.filter { $0.projectID == projectID && !$0.isCompleted }.map(\.order).max() ?? -1) + 1
        document.items[index].completedAt = nil
        document.items[index].order = next
        return .success(document.items[index])
    }

    @discardableResult
    static func deleteItem(_ document: inout TodoDocument, id: UUID) -> Result<Void, TodoFailure> {
        guard document.items.contains(where: { $0.id == id }) else { return .failure(.missing) }
        document.items.removeAll { $0.id == id }
        return .success(())
    }

    /// Moves a project among its siblings, or into another project as the last
    /// child. Items stay on the project they were created in. The root cannot
    /// move, and a project cannot move into itself or into its own descendant.
    @discardableResult
    static func moveProject(_ document: inout TodoDocument, id: UUID,
                            to drop: TodoProjectDrop) -> Result<Void, TodoFailure> {
        guard let moving = project(document, id: id) else { return .failure(.missing) }
        guard !moving.isRoot else { return .failure(.root) }

        let destinationParent: UUID
        let destinationIndex: Int
        switch drop {
        case .before(let targetID), .after(let targetID):
            guard targetID != id else { return .success(()) }
            guard let target = project(document, id: targetID) else { return .failure(.missing) }
            guard let parent = target.parentID else { return .failure(.root) }
            let siblings = children(document, of: parent).map(\.id).filter { $0 != id }
            guard let targetIndex = siblings.firstIndex(of: targetID) else { return .failure(.missing) }
            destinationParent = parent
            if case .after = drop {
                destinationIndex = targetIndex + 1
            } else {
                destinationIndex = targetIndex
            }
        case .inside(let targetID):
            guard project(document, id: targetID) != nil else { return .failure(.missing) }
            destinationParent = targetID
            destinationIndex = children(document, of: targetID).filter { $0.id != id }.count
        }

        if subtree(document, of: id).contains(where: { $0.id == destinationParent }) {
            return .failure(.cycle)
        }

        let oldParent = moving.parentID
        guard let movingIndex = document.projects.firstIndex(where: { $0.id == id }) else {
            return .failure(.missing)
        }
        document.projects[movingIndex].parentID = destinationParent
        var siblings = children(document, of: destinationParent).map(\.id).filter { $0 != id }
        siblings.insert(id, at: min(max(0, destinationIndex), siblings.count))
        assignProjectOrder(&document, ids: siblings)
        if let oldParent, oldParent != destinationParent {
            assignProjectOrder(&document, ids: children(document, of: oldParent).map(\.id))
        }
        return .success(())
    }

    /// Reorders one incomplete item among the incomplete items of its own
    /// project. A completed item, or a target in another project, is refused
    /// and the document is left untouched.
    @discardableResult
    static func moveItem(_ document: inout TodoDocument, id: UUID,
                         to drop: TodoItemDrop) -> Result<Void, TodoFailure> {
        guard let moving = document.items.first(where: { $0.id == id }) else { return .failure(.missing) }
        let targetID: UUID
        let placeAfter: Bool
        switch drop {
        case .before(let target):
            targetID = target
            placeAfter = false
        case .after(let target):
            targetID = target
            placeAfter = true
        }
        guard let target = document.items.first(where: { $0.id == targetID }) else { return .failure(.missing) }
        guard !moving.isCompleted, !target.isCompleted,
              moving.projectID == target.projectID, moving.id != target.id else {
            return .failure(.refused)
        }
        var incomplete = document.items
            .filter { $0.projectID == moving.projectID && !$0.isCompleted }
            .sorted { $0.order < $1.order }
        incomplete.removeAll { $0.id == id }
        guard let targetIndex = incomplete.firstIndex(where: { $0.id == targetID }) else {
            return .failure(.refused)
        }
        incomplete.insert(moving, at: placeAfter ? targetIndex + 1 : targetIndex)
        for (order, item) in incomplete.enumerated() {
            guard let index = document.items.firstIndex(where: { $0.id == item.id }) else { continue }
            document.items[index].order = order
        }
        return .success(())
    }

    static func isReadable(_ document: TodoDocument) -> Bool {
        guard document.schema == TodoDocument.schema else { return false }
        let roots = document.projects.filter(\.isRoot)
        guard roots.count == 1, roots[0].parentID == nil else { return false }
        let ids = document.projects.map(\.id)
        guard Set(ids).count == ids.count else { return false }
        let projectIDs = Set(ids)
        let itemIDs = document.items.map(\.id)
        guard Set(itemIDs).count == itemIDs.count else { return false }
        for project in document.projects where !project.isRoot {
            guard let parentID = project.parentID, projectIDs.contains(parentID), !project.name.isEmpty else { return false }
        }
        for item in document.items where !projectIDs.contains(item.projectID) || !hasVisibleText(item.title) {
            return false
        }
        return !hasCycle(document)
    }

    private static func hasCycle(_ document: TodoDocument) -> Bool {
        let parents = Dictionary(uniqueKeysWithValues: document.projects.map { ($0.id, $0.parentID) })
        for start in document.projects.map(\.id) {
            var seen = Set<UUID>()
            var current: UUID? = start
            while let id = current {
                if !seen.insert(id).inserted { return true }
                current = parents[id] ?? nil
            }
        }
        return false
    }

    private static func assignProjectOrder(_ document: inout TodoDocument, ids: [UUID]) {
        for (order, id) in ids.enumerated() {
            guard let index = document.projects.firstIndex(where: { $0.id == id }) else { continue }
            document.projects[index].order = order
        }
    }

    /// Incomplete items at and after the insertion point move down one. A
    /// completed anchor, or no anchor, appends to the incomplete group.
    private static func insertionOrder(_ document: inout TodoDocument, projectID: UUID, after itemID: UUID?) -> Int {
        let anchor = itemID.flatMap { id in
            document.items.first { $0.id == id && $0.projectID == projectID && !$0.isCompleted }
        }
        let order = (anchor?.order ?? document.items.filter { $0.projectID == projectID && !$0.isCompleted }.map(\.order).max() ?? -1) + 1
        if anchor != nil {
            for index in document.items.indices
            where document.items[index].projectID == projectID
                && !document.items[index].isCompleted
                && document.items[index].order >= order {
                document.items[index].order += 1
            }
        }
        return order
    }
}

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

enum TodoFailure: Error, Equatable {
    case missing
    case blank
    case root
    case unreadable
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

    static func visibleItems(_ document: TodoDocument, projectID: UUID, scope: TodoScope) -> [(item: TodoItem, showsProjectName: Bool)] {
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
        return rows
    }

    /// Puts the unsaved row into the incomplete section: after the anchor when
    /// that anchor is an incomplete item, otherwise at the end of the draft's
    /// own project.
    static func rows(_ document: TodoDocument, projectID: UUID, scope: TodoScope, draft: TodoDraft?) -> [TodoRow] {
        let visible = visibleItems(document, projectID: projectID, scope: scope)
        var incomplete: [TodoRow] = visible.filter { !$0.item.isCompleted }
            .map { .item($0.item, showsProjectName: $0.showsProjectName) }
        let completed: [TodoRow] = visible.filter { $0.item.isCompleted }
            .map { .item($0.item, showsProjectName: $0.showsProjectName) }
        if let draft {
            let index = draftIndex(in: incomplete, draft: draft, document: document, viewedProjectID: projectID)
            incomplete.insert(.draft(draft), at: index)
        }
        return incomplete + completed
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

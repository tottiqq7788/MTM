// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum TodoPriority: String, Codable, Equatable, CaseIterable {
    case low, medium, high
}

struct TodoProject: Codable, Equatable, Identifiable {
    var id: UUID
    var parentID: UUID?
    var name: String
    var isInbox: Bool
    var order: Int
}

struct TodoTag: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var color: String
}

struct TodoItem: Codable, Equatable, Identifiable {
    var id: UUID
    var projectID: UUID
    var title: String
    var notes: String
    var tagIDs: [UUID]
    var parentID: UUID?
    var completedAt: Date?
    var createdAt: Date
    var order: Int
    var dueDay: String?
    var dueMinute: Int?
    var estimate: TimeInterval
    var timeSpent: TimeInterval
    var timeSpentOnDay: [String: TimeInterval]
    var priority: TodoPriority?
    var pinnedToToday: Bool

    var isCompleted: Bool { completedAt != nil }
}

/// The fields a CLI listing returns for one to-do. Callers that only read the old
/// id, title and completion fields can ignore the rest.
struct TodoItemFields: Equatable {
    var id: String
    var project: String
    var parent: String?
    var title: String
    var notes: String
    var completed: Bool
    var priority: String?
    var estimate: Int
    var spent: Int
    var due: String?
    var minute: Int?
    var pinned: Bool
    var tags: [String]
}

struct TodoDayBound: Codable, Equatable {
    var start: Date?
    var end: Date?
}

struct TodoDocument: Codable, Equatable {
    static let schema = 2
    static let focusWork: TimeInterval = 25 * 60
    static let focusBreak: TimeInterval = 5 * 60

    var schema: Int
    var projects: [TodoProject]
    var tags: [TodoTag]
    var items: [TodoItem]
    var trackingTaskID: UUID?
    var trackingStartedAt: Date?
    var focusCountOnDay: [String: Int]
    var focusSecondsOnDay: [String: TimeInterval]
    var dayBounds: [String: TodoDayBound]

    var inbox: TodoProject? { projects.first(where: \.isInbox) }
}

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

enum TodoListFilter: String, Equatable {
    case all, open, done

    static func saved(_ raw: String?) -> TodoListFilter {
        guard let raw, let filter = TodoListFilter(rawValue: raw) else { return .open }
        return filter
    }
}

enum TodoPage: Equatable {
    case today
    case inbox
    case project(UUID)
    case tag(UUID)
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

struct TodoParsedCapture: Equatable {
    var title: String
    var projectName: String?
    var tagNames: [String]
    var dueDay: String?
    var dueMinute: Int?
    var estimate: TimeInterval
    var spent: TimeInterval
}

struct TodoDaySummary: Equatable {
    var completed: Int
    var remaining: Int
    var spent: TimeInterval
    var estimate: TimeInterval
    var focusCount: Int
    var focusSeconds: TimeInterval
    var start: Date?
    var end: Date?
    var leftovers: [UUID]
}

struct TodoLegacyDocument: Decodable {
    struct Project: Decodable {
        var id: UUID
        var parentID: UUID?
        var name: String
        var isRoot: Bool
        var order: Int
    }

    struct Item: Decodable {
        var id: UUID
        var projectID: UUID
        var title: String
        var completedAt: Date?
        var createdAt: Date
        var order: Int
    }

    var schema: Int
    var projects: [Project]
    var items: [Item]
}

enum TodoLibrary {
    static let tagColors = ["#5C6BC0", "#26A69A", "#EF6C00", "#8E24AA", "#039BE5", "#D81B60"]

    static func fresh(now: Date = Date()) -> TodoDocument {
        _ = now
        return TodoDocument(schema: TodoDocument.schema,
                            projects: [TodoProject(id: UUID(), parentID: nil, name: "", isInbox: true, order: 0)],
                            tags: [],
                            items: [],
                            trackingTaskID: nil,
                            trackingStartedAt: nil,
                            focusCountOnDay: [:],
                            focusSecondsOnDay: [:],
                            dayBounds: [:])
    }

    static func migrated(_ legacy: TodoLegacyDocument) -> TodoDocument? {
        guard legacy.schema == 1 else { return nil }
        let projects = legacy.projects.map {
            TodoProject(id: $0.id, parentID: $0.parentID, name: $0.name, isInbox: $0.isRoot, order: $0.order)
        }
        let items = legacy.items.map {
            TodoItem(id: $0.id, projectID: $0.projectID, title: $0.title, notes: "", tagIDs: [],
                     parentID: nil, completedAt: $0.completedAt, createdAt: $0.createdAt, order: $0.order,
                     dueDay: nil, dueMinute: nil, estimate: 0, timeSpent: 0, timeSpentOnDay: [:],
                     priority: nil, pinnedToToday: false)
        }
        let document = TodoDocument(schema: TodoDocument.schema, projects: projects, tags: [], items: items,
                                    trackingTaskID: nil, trackingStartedAt: nil, focusCountOnDay: [:],
                                    focusSecondsOnDay: [:], dayBounds: [:])
        return isReadable(document) ? document : nil
    }

    static func hasVisibleText(_ text: String) -> Bool {
        text.unicodeScalars.contains { !CharacterSet.whitespacesAndNewlines.contains($0) }
    }

    static func trimmedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func displayName(_ project: TodoProject, rootName: String) -> String {
        if project.isInbox { return hasVisibleText(project.name) ? project.name : rootName }
        return project.name
    }

    static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func shifting(_ day: String, by days: Int, calendar: Calendar = .current) -> String? {
        guard let date = dayDate(day, calendar: calendar),
              let shifted = calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        return dayString(shifted, calendar: calendar)
    }

    static func isDay(_ value: String, calendar: Calendar = .current) -> Bool {
        guard let date = dayDate(value, calendar: calendar) else { return false }
        return dayString(date, calendar: calendar) == value
    }

    static func project(_ document: TodoDocument, id: UUID) -> TodoProject? {
        document.projects.first { $0.id == id }
    }

    static func children(_ document: TodoDocument, of parentID: UUID) -> [TodoProject] {
        document.projects.filter { $0.parentID == parentID }.sorted { $0.order < $1.order }
    }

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

    /// Projects under the inbox, parents before children. The inbox itself is not listed.
    static func projectTree(_ document: TodoDocument) -> [(project: TodoProject, depth: Int)] {
        guard let inbox = document.inbox else { return [] }
        var result: [(TodoProject, Int)] = []
        func walk(_ parent: UUID, _ depth: Int) {
            for child in children(document, of: parent) where !child.isInbox {
                result.append((child, depth))
                walk(child.id, depth + 1)
            }
        }
        walk(inbox.id, 0)
        return result
    }

    static func subtasks(_ document: TodoDocument, of parentID: UUID) -> [TodoItem] {
        document.items.filter { $0.parentID == parentID }.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
            return lhs.order < rhs.order
        }
    }

    static func isTodayMember(_ item: TodoItem, today: String) -> Bool {
        !item.isCompleted && item.parentID == nil && (item.pinnedToToday || item.dueDay == today)
    }

    static func pageItems(_ document: TodoDocument, page: TodoPage, today: String,
                          completed: Bool, calendar: Calendar = .current) -> [TodoItem] {
        let pool: [TodoItem]
        switch page {
        case .today:
            if completed {
                pool = document.items.filter {
                    $0.parentID == nil && $0.completedAt.map { dayString($0, calendar: calendar) == today } == true
                }
            } else {
                pool = document.items.filter { isTodayMember($0, today: today) }
            }
        case .inbox:
            guard let inbox = document.inbox else { return [] }
            pool = owned(document, projectID: inbox.id, completed: completed)
        case .project(let id):
            pool = owned(document, projectID: id, completed: completed)
        case .tag(let id):
            pool = document.items.filter {
                $0.parentID == nil && $0.tagIDs.contains(id) && $0.isCompleted == completed
            }
        }
        return pool.sorted { lhs, rhs in
            if completed {
                let left = lhs.completedAt ?? .distantPast
                let right = rhs.completedAt ?? .distantPast
                if left != right { return left < right }
            }
            return lhs.order < rhs.order
        }
    }

    static func planned(on day: String, _ document: TodoDocument) -> [TodoItem] {
        document.items.filter { $0.parentID == nil && !$0.isCompleted && $0.dueDay == day }
            .sorted { $0.order < $1.order }
    }

    static func overdue(_ document: TodoDocument, today: String) -> [TodoItem] {
        document.items.filter { item in
            guard item.parentID == nil, !item.isCompleted, let due = item.dueDay else { return false }
            return due < today
        }.sorted { ($0.dueDay ?? "") < ($1.dueDay ?? "") }
    }

    static func scheduled(on day: String, _ document: TodoDocument) -> [TodoItem] {
        document.items.filter { $0.parentID == nil && !$0.isCompleted && $0.dueDay == day && $0.dueMinute != nil }
            .sorted { ($0.dueMinute ?? 0) < ($1.dueMinute ?? 0) }
    }

    static func unscheduled(on day: String, _ document: TodoDocument) -> [TodoItem] {
        document.items.filter { $0.parentID == nil && !$0.isCompleted && $0.dueDay == day && $0.dueMinute == nil }
            .sorted { $0.order < $1.order }
    }

    static func estimateTotal(_ items: [TodoItem]) -> TimeInterval {
        items.reduce(0) { $0 + max(0, $1.estimate) }
    }

    static func fields(_ item: TodoItem) -> TodoItemFields {
        TodoItemFields(id: item.id.uuidString,
                       project: item.projectID.uuidString,
                       parent: item.parentID?.uuidString,
                       title: item.title,
                       notes: item.notes,
                       completed: item.isCompleted,
                       priority: item.priority?.rawValue,
                       estimate: Int(item.estimate.rounded()),
                       spent: Int(item.timeSpent.rounded()),
                       due: item.dueDay,
                       minute: item.dueMinute,
                       pinned: item.pinnedToToday,
                       tags: item.tagIDs.map(\.uuidString))
    }

    static func summary(_ document: TodoDocument, today: String, now: Date,
                        calendar: Calendar = .current) -> TodoDaySummary {
        let members = document.items.filter { isTodayMember($0, today: today) }
        let done = document.items.filter {
            $0.parentID == nil && $0.completedAt.map { dayString($0, calendar: calendar) == today } == true
        }
        var spent = document.items.reduce(0.0) { $0 + ($1.timeSpentOnDay[today] ?? 0) }
        if document.trackingTaskID != nil, dayString(now, calendar: calendar) == today,
           let start = document.trackingStartedAt {
            spent += max(0, now.timeIntervalSince(start))
        }
        var estimatedIDs = Set(members.map(\.id) + done.map(\.id))
        for item in document.items where item.parentID == nil && (item.timeSpentOnDay[today] ?? 0) > 0 {
            estimatedIDs.insert(item.id)
        }
        let estimate = document.items.filter { estimatedIDs.contains($0.id) }.reduce(0.0) { $0 + max(0, $1.estimate) }
        let bounds = document.dayBounds[today]
        return TodoDaySummary(completed: done.count,
                              remaining: members.count,
                              spent: spent,
                              estimate: estimate,
                              focusCount: document.focusCountOnDay[today] ?? 0,
                              focusSeconds: document.focusSecondsOnDay[today] ?? 0,
                              start: bounds?.start,
                              end: bounds?.end,
                              leftovers: members.map(\.id))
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

    @discardableResult
    static func addProject(_ document: inout TodoDocument, parentID: UUID, name: String) -> Result<TodoProject, TodoFailure> {
        guard project(document, id: parentID) != nil else { return .failure(.missing) }
        let trimmed = trimmedName(name)
        guard hasVisibleText(trimmed) else { return .failure(.blank) }
        let order = (children(document, of: parentID).map(\.order).max() ?? -1) + 1
        let created = TodoProject(id: UUID(), parentID: parentID, name: trimmed, isInbox: false, order: order)
        document.projects.append(created)
        return .success(created)
    }

    @discardableResult
    static func renameProject(_ document: inout TodoDocument, id: UUID, name: String) -> Result<TodoProject, TodoFailure> {
        guard let index = document.projects.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        let trimmed = trimmedName(name)
        guard hasVisibleText(trimmed) else { return .failure(.blank) }
        document.projects[index].name = trimmed
        return .success(document.projects[index])
    }

    @discardableResult
    static func deleteProject(_ document: inout TodoDocument, id: UUID, now: Date = Date()) -> Result<Void, TodoFailure> {
        guard let target = project(document, id: id) else { return .failure(.missing) }
        guard !target.isInbox else { return .failure(.root) }
        let ids = Set(subtree(document, of: id).map(\.id))
        if let tracking = document.trackingTaskID,
           document.items.contains(where: { $0.id == tracking && ids.contains($0.projectID) }) {
            _ = stopTracking(&document, now: now)
        }
        document.projects.removeAll { ids.contains($0.id) }
        document.items.removeAll { ids.contains($0.projectID) }
        return .success(())
    }

    @discardableResult
    static func addItem(_ document: inout TodoDocument, projectID: UUID, title: String,
                        after itemID: UUID?, now: Date, pinToToday: Bool = false) -> Result<TodoItem, TodoFailure> {
        guard project(document, id: projectID) != nil else { return .failure(.missing) }
        guard hasVisibleText(title) else { return .failure(.blank) }
        let order = insertionOrder(&document, projectID: projectID, parentID: nil, after: itemID)
        let item = makeItem(projectID: projectID, title: title, parentID: nil, now: now, order: order, pinToToday: pinToToday)
        document.items.append(item)
        return .success(item)
    }

    @discardableResult
    static func addSubtask(_ document: inout TodoDocument, parentID: UUID, title: String,
                           now: Date) -> Result<TodoItem, TodoFailure> {
        guard let parent = document.items.first(where: { $0.id == parentID }) else { return .failure(.missing) }
        guard parent.parentID == nil else { return .failure(.refused) }
        guard hasVisibleText(title) else { return .failure(.blank) }
        let order = (subtasks(document, of: parentID).map(\.order).max() ?? -1) + 1
        let item = makeItem(projectID: parent.projectID, title: title, parentID: parentID, now: now, order: order, pinToToday: false)
        document.items.append(item)
        return .success(item)
    }

    @discardableResult
    static func updateTitle(_ document: inout TodoDocument, id: UUID, title: String) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        guard hasVisibleText(title) else { return .failure(.blank) }
        document.items[index].title = title
        return .success(document.items[index])
    }

    @discardableResult
    static func updateNotes(_ document: inout TodoDocument, id: UUID, notes: String) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        document.items[index].notes = notes
        return .success(document.items[index])
    }

    @discardableResult
    static func updatePriority(_ document: inout TodoDocument, id: UUID, priority: TodoPriority?) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        document.items[index].priority = priority
        return .success(document.items[index])
    }

    @discardableResult
    static func updateEstimate(_ document: inout TodoDocument, id: UUID, seconds: TimeInterval) -> Result<TodoItem, TodoFailure> {
        guard seconds >= 0 else { return .failure(.refused) }
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        document.items[index].estimate = seconds
        return .success(document.items[index])
    }

    @discardableResult
    static func setProject(_ document: inout TodoDocument, id: UUID, projectID: UUID) -> Result<TodoItem, TodoFailure> {
        guard project(document, id: projectID) != nil else { return .failure(.missing) }
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        guard document.items[index].parentID == nil else { return .failure(.refused) }
        document.items[index].projectID = projectID
        for child in document.items.indices where document.items[child].parentID == id {
            document.items[child].projectID = projectID
        }
        return .success(document.items[index])
    }

    @discardableResult
    static func setTags(_ document: inout TodoDocument, id: UUID, tagIDs: [UUID]) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        let known = Set(document.tags.map(\.id))
        guard tagIDs.allSatisfy(known.contains) else { return .failure(.missing) }
        document.items[index].tagIDs = tagIDs
        return .success(document.items[index])
    }

    @discardableResult
    static func addTag(_ document: inout TodoDocument, name: String) -> Result<TodoTag, TodoFailure> {
        let trimmed = trimmedName(name)
        guard hasVisibleText(trimmed) else { return .failure(.blank) }
        if let existing = document.tags.first(where: { trimmedName($0.name).caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return .success(existing)
        }
        let color = tagColors[document.tags.count % tagColors.count]
        let tag = TodoTag(id: UUID(), name: trimmed, color: color)
        document.tags.append(tag)
        return .success(tag)
    }

    @discardableResult
    static func renameTag(_ document: inout TodoDocument, id: UUID, name: String) -> Result<TodoTag, TodoFailure> {
        guard let index = document.tags.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        let trimmed = trimmedName(name)
        guard hasVisibleText(trimmed) else { return .failure(.blank) }
        document.tags[index].name = trimmed
        return .success(document.tags[index])
    }

    @discardableResult
    static func deleteTag(_ document: inout TodoDocument, id: UUID) -> Result<Void, TodoFailure> {
        guard document.tags.contains(where: { $0.id == id }) else { return .failure(.missing) }
        document.tags.removeAll { $0.id == id }
        for index in document.items.indices {
            document.items[index].tagIDs.removeAll { $0 == id }
        }
        return .success(())
    }

    /// Planning a day sets the date and clears the clock time.
    @discardableResult
    static func planDay(_ document: inout TodoDocument, id: UUID, day: String,
                        today: String? = nil) -> Result<TodoItem, TodoFailure> {
        guard isDay(day) else { return .failure(.refused) }
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        guard document.items[index].parentID == nil else { return .failure(.refused) }
        document.items[index].dueDay = day
        document.items[index].dueMinute = nil
        if let today {
            document.items[index].pinnedToToday = day == today
        }
        return .success(document.items[index])
    }

    @discardableResult
    static func clearDue(_ document: inout TodoDocument, id: UUID) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        document.items[index].dueDay = nil
        document.items[index].dueMinute = nil
        return .success(document.items[index])
    }

    @discardableResult
    static func scheduleTime(_ document: inout TodoDocument, id: UUID, day: String, minute: Int,
                             today: String? = nil) -> Result<TodoItem, TodoFailure> {
        guard isDay(day), (0..<(24 * 60)).contains(minute) else { return .failure(.refused) }
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        guard document.items[index].parentID == nil else { return .failure(.refused) }
        document.items[index].dueDay = day
        document.items[index].dueMinute = minute
        if let today {
            document.items[index].pinnedToToday = day == today
        }
        return .success(document.items[index])
    }

    @discardableResult
    static func setPinned(_ document: inout TodoDocument, id: UUID, pinned: Bool) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        document.items[index].pinnedToToday = pinned
        return .success(document.items[index])
    }

    @discardableResult
    static func complete(_ document: inout TodoDocument, id: UUID, now: Date) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        if document.trackingTaskID == id { _ = stopTracking(&document, now: now) }
        if document.items[index].completedAt == nil { document.items[index].completedAt = now }
        document.items[index].pinnedToToday = false
        return .success(document.items[index])
    }

    @discardableResult
    static func reopen(_ document: inout TodoDocument, id: UUID) -> Result<TodoItem, TodoFailure> {
        guard let index = index(of: id, in: document) else { return .failure(.missing) }
        let projectID = document.items[index].projectID
        let parentID = document.items[index].parentID
        let next = (document.items.filter {
            $0.projectID == projectID && $0.parentID == parentID && !$0.isCompleted
        }.map(\.order).max() ?? -1) + 1
        document.items[index].completedAt = nil
        document.items[index].order = next
        return .success(document.items[index])
    }

    @discardableResult
    static func deleteItem(_ document: inout TodoDocument, id: UUID, now: Date = Date()) -> Result<Void, TodoFailure> {
        guard document.items.contains(where: { $0.id == id }) else { return .failure(.missing) }
        let ids = Set([id] + document.items.filter { $0.parentID == id }.map(\.id))
        if let tracking = document.trackingTaskID, ids.contains(tracking) {
            _ = stopTracking(&document, now: now)
        }
        document.items.removeAll { ids.contains($0.id) }
        return .success(())
    }

    @discardableResult
    static func startTracking(_ document: inout TodoDocument, id: UUID, now: Date,
                              calendar: Calendar = .current) -> Result<TodoItem, TodoFailure> {
        guard let item = document.items.first(where: { $0.id == id }) else { return .failure(.missing) }
        guard !item.isCompleted else { return .failure(.refused) }
        if document.trackingTaskID != nil { _ = stopTracking(&document, now: now, calendar: calendar) }
        document.trackingTaskID = id
        document.trackingStartedAt = now
        let day = dayString(now, calendar: calendar)
        if document.dayBounds[day]?.start == nil {
            var bound = document.dayBounds[day] ?? TodoDayBound(start: nil, end: nil)
            bound.start = now
            document.dayBounds[day] = bound
        }
        return .success(item)
    }

    @discardableResult
    static func stopTracking(_ document: inout TodoDocument, now: Date,
                             calendar: Calendar = .current) -> Result<TimeInterval, TodoFailure> {
        guard let id = document.trackingTaskID, let start = document.trackingStartedAt else {
            document.trackingTaskID = nil
            document.trackingStartedAt = nil
            return .success(0)
        }
        guard let index = index(of: id, in: document) else {
            document.trackingTaskID = nil
            document.trackingStartedAt = nil
            return .failure(.missing)
        }
        let elapsed = max(0, now.timeIntervalSince(start))
        document.items[index].timeSpent += elapsed
        let day = dayString(now, calendar: calendar)
        document.items[index].timeSpentOnDay[day, default: 0] += elapsed
        document.trackingTaskID = nil
        document.trackingStartedAt = nil
        return .success(elapsed)
    }

    static func recordFocus(_ document: inout TodoDocument, day: String, seconds: TimeInterval) {
        guard isDay(day), seconds > 0 else { return }
        document.focusCountOnDay[day, default: 0] += 1
        document.focusSecondsOnDay[day, default: 0] += seconds
    }

    static func setDayBound(_ document: inout TodoDocument, day: String, start: Date?, end: Date?) {
        guard isDay(day) else { return }
        document.dayBounds[day] = TodoDayBound(start: start, end: end)
    }

    /// Moves the checked leftovers to tomorrow and takes the today pin off them.
    @discardableResult
    static func finishDay(_ document: inout TodoDocument, today: String, tomorrow: String,
                          move: Set<UUID>) -> Result<Void, TodoFailure> {
        guard isDay(today), isDay(tomorrow) else { return .failure(.refused) }
        for index in document.items.indices {
            let item = document.items[index]
            guard move.contains(item.id), !item.isCompleted, item.parentID == nil else { continue }
            document.items[index].dueDay = tomorrow
            document.items[index].pinnedToToday = false
        }
        return .success(())
    }

    static func parseCapture(_ raw: String, today: Date, calendar: Calendar = .current) -> TodoParsedCapture {
        var spent: TimeInterval = 0
        var estimate: TimeInterval = 0
        var dueDay: String?
        var dueMinute: Int?
        var projectName: String?
        var tags: [String] = []
        var text = raw
        text = rewrite(#"(?:^|\s)(\d+(?:\.\d+)?[mh])(?:\s*/\s*(\d+(?:\.\d+)?[mh]))?(?=\s|$)"#, in: text) { match, source in
            let first = source.substring(with: match.range(at: 1))
            if match.range(at: 2).location != NSNotFound {
                spent = seconds(from: first)
                estimate = seconds(from: source.substring(with: match.range(at: 2)))
            } else {
                estimate = seconds(from: first)
            }
            return " "
        }
        text = rewrite(#"@((?:今天|明天|后天|today|tomorrow|\d{4}-\d{2}-\d{2}))(?:\s+(\d{1,2}:\d{2}|\d{1,2}(?::\d{2})?\s*[ap]m))?"#,
                       options: [.caseInsensitive], in: text) { match, source in
            let word = source.substring(with: match.range(at: 1))
            guard let day = dayToken(word, today: today, calendar: calendar) else {
                return source.substring(with: match.range)
            }
            dueDay = day
            if match.range(at: 2).location != NSNotFound {
                dueMinute = minute(from: source.substring(with: match.range(at: 2)))
            }
            return " "
        }
        text = rewrite(#"(?:^|\s)\+([^\s#+@]+)"#, in: text) { match, source in
            projectName = source.substring(with: match.range(at: 1))
            return " "
        }
        text = rewrite(#"(?:^|\s)#([^\s#+@]+)"#, in: text) { match, source in
            let name = source.substring(with: match.range(at: 1))
            if !tags.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
                tags.append(name)
            }
            return " "
        }
        let title = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return TodoParsedCapture(title: title, projectName: projectName, tagNames: Array(tags.reversed()),
                                 dueDay: dueDay, dueMinute: dueMinute, estimate: estimate, spent: spent)
    }

    @discardableResult
    static func capture(_ document: inout TodoDocument, raw: String, fallbackProject: UUID,
                        pinToToday: Bool, today: Date, now: Date, calendar: Calendar = .current,
                        inboxDisplayName: String) -> Result<TodoItem, TodoFailure> {
        let parsed = parseCapture(raw, today: today, calendar: calendar)
        guard hasVisibleText(parsed.title) else { return .failure(.blank) }
        let projectID: UUID
        if let name = parsed.projectName {
            if let existing = project(named: name, in: document, inboxDisplayName: inboxDisplayName) {
                projectID = existing.id
            } else {
                guard let inbox = document.inbox else { return .failure(.unreadable) }
                switch addProject(&document, parentID: inbox.id, name: name) {
                case .success(let created): projectID = created.id
                case .failure(let failure): return .failure(failure)
                }
            }
        } else {
            guard project(document, id: fallbackProject) != nil else { return .failure(.missing) }
            projectID = fallbackProject
        }
        var tagIDs: [UUID] = []
        for name in parsed.tagNames {
            switch addTag(&document, name: name) {
            case .success(let tag): tagIDs.append(tag.id)
            case .failure(let failure): return .failure(failure)
            }
        }
        switch addItem(&document, projectID: projectID, title: parsed.title, after: nil, now: now, pinToToday: pinToToday) {
        case .failure(let failure): return .failure(failure)
        case .success(let created):
            guard let index = index(of: created.id, in: document) else { return .failure(.missing) }
            document.items[index].tagIDs = tagIDs
            document.items[index].dueDay = parsed.dueDay
            document.items[index].dueMinute = parsed.dueDay == nil ? nil : parsed.dueMinute
            document.items[index].estimate = parsed.estimate
            document.items[index].timeSpent = parsed.spent
            if parsed.spent > 0 {
                document.items[index].timeSpentOnDay[dayString(now, calendar: calendar), default: 0] += parsed.spent
            }
            document.items[index].pinnedToToday = pinToToday
            return .success(document.items[index])
        }
    }

    @discardableResult
    static func moveProject(_ document: inout TodoDocument, id: UUID,
                            to drop: TodoProjectDrop) -> Result<Void, TodoFailure> {
        guard let moving = project(document, id: id) else { return .failure(.missing) }
        guard !moving.isInbox else { return .failure(.root) }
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
            destinationIndex = (drop == .after(targetID)) ? targetIndex + 1 : targetIndex
        case .inside(let targetID):
            guard project(document, id: targetID) != nil else { return .failure(.missing) }
            destinationParent = targetID
            destinationIndex = children(document, of: targetID).filter { $0.id != id }.count
        }
        if subtree(document, of: id).contains(where: { $0.id == destinationParent }) { return .failure(.cycle) }
        let oldParent = moving.parentID
        guard let movingIndex = document.projects.firstIndex(where: { $0.id == id }) else { return .failure(.missing) }
        document.projects[movingIndex].parentID = destinationParent
        var siblings = children(document, of: destinationParent).map(\.id).filter { $0 != id }
        siblings.insert(id, at: min(max(0, destinationIndex), siblings.count))
        assignProjectOrder(&document, ids: siblings)
        if let oldParent, oldParent != destinationParent {
            assignProjectOrder(&document, ids: children(document, of: oldParent).map(\.id))
        }
        return .success(())
    }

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
              moving.projectID == target.projectID, moving.parentID == target.parentID,
              moving.id != target.id else { return .failure(.refused) }
        var incomplete = document.items.filter {
            $0.projectID == moving.projectID && $0.parentID == moving.parentID && !$0.isCompleted
        }.sorted { $0.order < $1.order }
        incomplete.removeAll { $0.id == id }
        guard let targetIndex = incomplete.firstIndex(where: { $0.id == targetID }) else { return .failure(.refused) }
        incomplete.insert(moving, at: placeAfter ? targetIndex + 1 : targetIndex)
        for (order, item) in incomplete.enumerated() {
            guard let index = index(of: item.id, in: document) else { continue }
            document.items[index].order = order
        }
        return .success(())
    }

    static func isReadable(_ document: TodoDocument) -> Bool {
        guard document.schema == TodoDocument.schema else { return false }
        let inboxes = document.projects.filter(\.isInbox)
        guard inboxes.count == 1, inboxes[0].parentID == nil else { return false }
        let ids = document.projects.map(\.id)
        guard Set(ids).count == ids.count else { return false }
        let projectIDs = Set(ids)
        let itemIDs = document.items.map(\.id)
        guard Set(itemIDs).count == itemIDs.count else { return false }
        let tagIDs = document.tags.map(\.id)
        guard Set(tagIDs).count == tagIDs.count else { return false }
        let knownTags = Set(tagIDs)
        for project in document.projects where !project.isInbox {
            guard let parentID = project.parentID, projectIDs.contains(parentID), hasVisibleText(project.name) else { return false }
        }
        let itemsByID = Dictionary(uniqueKeysWithValues: document.items.map { ($0.id, $0) })
        for item in document.items {
            guard projectIDs.contains(item.projectID), hasVisibleText(item.title) else { return false }
            guard item.tagIDs.allSatisfy(knownTags.contains) else { return false }
            guard item.estimate >= 0, item.timeSpent >= 0 else { return false }
            guard item.timeSpentOnDay.values.allSatisfy({ $0 >= 0 }) else { return false }
            if let due = item.dueDay, !isDay(due) { return false }
            if let minute = item.dueMinute, !(0..<(24 * 60)).contains(minute) { return false }
            if let parentID = item.parentID {
                guard let parent = itemsByID[parentID], parent.parentID == nil, parent.projectID == item.projectID else { return false }
            }
        }
        if document.focusCountOnDay.values.contains(where: { $0 < 0 }) { return false }
        if document.focusSecondsOnDay.values.contains(where: { $0 < 0 }) { return false }
        switch (document.trackingTaskID, document.trackingStartedAt) {
        case (nil, nil): break
        case (let id?, _) where itemsByID[id] != nil && document.trackingStartedAt != nil: break
        default: return false
        }
        return !hasCycle(document)
    }

    private static func owned(_ document: TodoDocument, projectID: UUID, completed: Bool) -> [TodoItem] {
        document.items.filter { $0.projectID == projectID && $0.parentID == nil && $0.isCompleted == completed }
    }

    private static func index(of id: UUID, in document: TodoDocument) -> Int? {
        document.items.firstIndex { $0.id == id }
    }

    private static func makeItem(projectID: UUID, title: String, parentID: UUID?, now: Date,
                                order: Int, pinToToday: Bool) -> TodoItem {
        TodoItem(id: UUID(), projectID: projectID, title: title, notes: "", tagIDs: [], parentID: parentID,
                 completedAt: nil, createdAt: now, order: order, dueDay: nil, dueMinute: nil,
                 estimate: 0, timeSpent: 0, timeSpentOnDay: [:], priority: nil, pinnedToToday: pinToToday)
    }

    private static func project(named name: String, in document: TodoDocument, inboxDisplayName: String) -> TodoProject? {
        let key = trimmedName(name)
        guard hasVisibleText(key) else { return nil }
        if let inbox = document.inbox {
            let stored = trimmedName(inbox.name)
            if key.caseInsensitiveCompare(trimmedName(inboxDisplayName)) == .orderedSame
                || (hasVisibleText(stored) && key.caseInsensitiveCompare(stored) == .orderedSame) {
                return inbox
            }
        }
        return document.projects.first {
            hasVisibleText($0.name) && trimmedName($0.name).caseInsensitiveCompare(key) == .orderedSame
        }
    }

    private static func dayDate(_ value: String, calendar: Calendar) -> Date? {
        let parts = value.split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = calendar.timeZone
        components.year = year
        components.month = month
        components.day = day
        guard let date = calendar.date(from: components) else { return nil }
        let back = calendar.dateComponents([.year, .month, .day], from: date)
        guard back.year == year, back.month == month, back.day == day else { return nil }
        return date
    }

    private static func dayToken(_ word: String, today: Date, calendar: Calendar) -> String? {
        switch word.lowercased() {
        case "今天", "today": return dayString(today, calendar: calendar)
        case "明天", "tomorrow":
            guard let date = calendar.date(byAdding: .day, value: 1, to: today) else { return nil }
            return dayString(date, calendar: calendar)
        case "后天":
            guard let date = calendar.date(byAdding: .day, value: 2, to: today) else { return nil }
            return dayString(date, calendar: calendar)
        default:
            return isDay(word, calendar: calendar) ? word : nil
        }
    }

    static func parseDuration(_ token: String) -> TimeInterval? {
        let trimmed = trimmedName(token).lowercased()
        guard trimmed.range(of: #"^\d+(?:\.\d+)?[mh]$"#, options: .regularExpression) != nil else { return nil }
        return seconds(from: trimmed)
    }

    private static func seconds(from token: String) -> TimeInterval {
        let trimmed = token.trimmingCharacters(in: .whitespaces)
        guard let value = Double(trimmed.dropLast()) else { return 0 }
        return trimmed.lowercased().hasSuffix("h") ? value * 3600 : value * 60
    }

    private static func minute(from token: String) -> Int? {
        let raw = token.lowercased().replacingOccurrences(of: " ", with: "")
        let pm = raw.hasSuffix("pm")
        let am = raw.hasSuffix("am")
        let clock = raw.replacingOccurrences(of: "pm", with: "").replacingOccurrences(of: "am", with: "")
        let pieces = clock.split(separator: ":")
        guard let hour = Int(pieces[0]) else { return nil }
        let mins = pieces.count > 1 ? Int(pieces[1]) ?? -1 : 0
        guard (0...59).contains(mins) else { return nil }
        var normalized = hour
        if am || pm {
            guard (1...12).contains(hour) else { return nil }
            if hour == 12 { normalized = pm ? 12 : 0 }
            else if pm { normalized = hour + 12 }
        } else if !(0...23).contains(hour) {
            return nil
        }
        return normalized * 60 + mins
    }

    private static func rewrite(_ pattern: String, options: NSRegularExpression.Options = [], in text: String,
                                _ body: (NSTextCheckingResult, NSString) -> String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return text }
        let source = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: source.length))
        var result = text
        for match in matches.reversed() {
            let replacement = body(match, source)
            result = (result as NSString).replacingCharacters(in: match.range, with: replacement)
        }
        return result
    }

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
        if let own = incomplete.lastIndex(where: { projectID($0) == draft.projectID }) { return own + 1 }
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

    private static func insertionOrder(_ document: inout TodoDocument, projectID: UUID, parentID: UUID?, after itemID: UUID?) -> Int {
        let anchor = itemID.flatMap { id in
            document.items.first { $0.id == id && $0.projectID == projectID && $0.parentID == parentID && !$0.isCompleted }
        }
        let order = (anchor?.order ?? document.items.filter {
            $0.projectID == projectID && $0.parentID == parentID && !$0.isCompleted
        }.map(\.order).max() ?? -1) + 1
        if anchor != nil {
            for index in document.items.indices
            where document.items[index].projectID == projectID
                && document.items[index].parentID == parentID
                && !document.items[index].isCompleted
                && document.items[index].order >= order {
                document.items[index].order += 1
            }
        }
        return order
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum TodoTests {
    static func run(_ suite: TestSuite) {
        var document = TodoLibrary.fresh(now: date(0))
        let root = document.inbox!
        suite.expect(TodoLibrary.renameProject(&document, id: root.id, name: "收集").value?.name == "收集",
                     "the inbox can be renamed")
        suite.expect(TodoLibrary.deleteProject(&document, id: root.id).failure == .root,
                     "the inbox cannot be deleted")
        suite.expect(TodoLibrary.addItem(&document, projectID: root.id, title: " \n ", after: nil, now: date(1)).failure == .blank,
                     "a title of only whitespace is not saved")

        let work = TodoLibrary.addProject(&document, parentID: root.id, name: " 工作 ").value!
        let week = TodoLibrary.addProject(&document, parentID: work.id, name: "本周").value!
        suite.expect(work.name == "工作" && week.parentID == work.id,
                     "a child project keeps its trimmed name and its parent")

        let mail = TodoLibrary.addItem(&document, projectID: root.id, title: "回邮件\n把附件补上",
                                       after: nil, now: date(2)).value!
        let outline = TodoLibrary.addItem(&document, projectID: root.id, title: "写提纲",
                                          after: mail.id, now: date(3)).value!
        let battery = TodoLibrary.addItem(&document, projectID: work.id, title: "买电池",
                                          after: nil, now: date(4)).value!
        let report = TodoLibrary.addItem(&document, projectID: week.id, title: "写周报",
                                         after: nil, now: date(5)).value!
        suite.expect(mail.title == "回邮件\n把附件补上",
                     "a newline stays inside one title")
        suite.expect(outline.order > mail.order,
                     "return inserts the next item after the current one")

        let rootItems = TodoLibrary.visibleItems(document, projectID: root.id, scope: .subtree)
        suite.expect(rootItems.map(\.item.id) == [mail.id, outline.id, battery.id, report.id],
                     "a parent lists its own items before each child, incomplete first")
        suite.expect(rootItems.map(\.showsProjectName) == [false, false, true, true],
                     "only a descendant's row names its project")
        suite.expect(TodoLibrary.visibleItems(document, projectID: work.id, scope: .project).map(\.item.id) == [battery.id],
                     "project scope hides descendants")

        suite.expect(TodoLibrary.complete(&document, id: battery.id, now: date(4.5)).failure == nil,
                     "a child item can be completed on its own")
        let childDraft = TodoLibrary.rows(document, projectID: root.id, scope: .subtree,
                                          draft: TodoDraft(projectID: work.id, afterItemID: battery.id, text: ""))
        suite.expect(childDraft.map { row in
            switch row {
            case .item(let item, _): return item.id.uuidString
            case .draft: return "draft"
            }
        } == [mail.id.uuidString, outline.id.uuidString, "draft", report.id.uuidString, battery.id.uuidString],
                     "return on a child project stays in that project's place")
        suite.expect(TodoLibrary.reopen(&document, id: battery.id).failure == nil,
                     "the child item can be reopened for the remaining checks")

        suite.expect(TodoLibrary.complete(&document, id: mail.id, now: date(6)).value?.isCompleted == true,
                     "checking an item completes it")
        let afterComplete = TodoLibrary.visibleItems(document, projectID: root.id, scope: .project)
        suite.expect(afterComplete.map(\.item.id) == [outline.id, mail.id],
                     "a completed item moves below the incomplete ones")
        let inserted = TodoLibrary.addItem(&document, projectID: root.id, title: "补一句",
                                           after: mail.id, now: date(6.5)).value!
        suite.expect(TodoLibrary.visibleItems(document, projectID: root.id, scope: .project).map(\.item.id)
                        == [outline.id, inserted.id, mail.id],
                     "return on a completed row appends to the incomplete group")
        let draftRows = TodoLibrary.rows(document, projectID: root.id, scope: .project,
                                         draft: TodoDraft(projectID: root.id, afterItemID: mail.id, text: ""))
        suite.expect(draftRows.map { row in
            switch row {
            case .item(let item, _): return item.id.uuidString
            case .draft: return "draft"
            }
        } == [outline.id.uuidString, inserted.id.uuidString, "draft", mail.id.uuidString],
                     "the new row stays out of the completed group")
        suite.expect(TodoLibrary.deleteItem(&document, id: inserted.id).failure == nil,
                     "the insertion fixture can be removed")
        suite.expect(TodoLibrary.reopen(&document, id: mail.id).value?.isCompleted == false,
                     "checking again reopens the item")
        suite.expect(TodoLibrary.visibleItems(document, projectID: root.id, scope: .project).map(\.item.id) == [outline.id, mail.id],
                     "a reopened item returns to the end of the incomplete group")

        let later = TodoLibrary.complete(&document, id: outline.id, now: date(7)).value!
        _ = TodoLibrary.complete(&document, id: mail.id, now: date(8))
        suite.expect(TodoLibrary.visibleItems(document, projectID: root.id, scope: .project).map(\.item.id) == [later.id, mail.id],
                     "completed items sit in completion order, the later one lower")

        var prompt = TodoDeletePrompt()
        suite.expect(prompt.needsPrompt(at: date(10)), "the first delete asks")
        prompt.confirm(at: date(10))
        suite.expect(!prompt.needsPrompt(at: date(10).addingTimeInterval(299)),
                     "a delete inside five minutes does not ask")
        suite.expect(prompt.needsPrompt(at: date(10).addingTimeInterval(300)),
                     "a delete after five minutes asks again")
        let cancelled = TodoDeletePrompt()
        suite.expect(cancelled.needsPrompt(at: date(11)), "cancelling a prompt does not start the window")

        suite.expect(TodoLibrary.deleteProject(&document, id: work.id).failure == nil,
                     "deleting a project is allowed")
        suite.expect(TodoLibrary.project(document, id: week.id) == nil
                     && !document.items.contains { $0.id == battery.id || $0.id == report.id },
                     "deleting a project removes its descendants and their items")

        guard let data = TodoStore.encode(document),
              let decoded = TodoStore.decode(data),
              TodoLibrary.isReadable(decoded) else {
            suite.expect(false, "a document survives a file round trip")
            return
        }
        suite.expect(decoded == document, "a document survives a file round trip")

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("mtm-todos-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        suite.expect(TodoStore.load(from: directory) == .missing, "a missing file is not an error")
        suite.expect(TodoStore.save(document, to: directory), "the file is written")
        if case .document(let loaded) = TodoStore.load(from: directory) {
            suite.expect(loaded == document, "the file reads back as the same document")
        } else {
            suite.expect(false, "the file reads back as the same document")
        }
        let broken = TodoStore.fileURL(in: directory)
        try? Data("{}".utf8).write(to: broken)
        suite.expect(TodoStore.load(from: directory) == .unreadable, "a file this version cannot read is left alone")
        suite.expect(TodoStore.save(document, to: directory), "the readable document is written back")
        var unreadable = document
        unreadable.schema = 99
        suite.expect(!TodoStore.save(unreadable, to: directory),
                     "an unreadable schema is not written over the file")
        if case .document(let kept) = TodoStore.load(from: directory) {
            suite.expect(kept == document, "a refused save leaves the previous file in place")
        } else {
            suite.expect(false, "a refused save leaves the previous file in place")
        }
        dragFilterAndWindow(suite)
        dayLoop(suite)
    }

    private static func dragFilterAndWindow(_ suite: TestSuite) {
        var document = TodoLibrary.fresh(now: date(0))
        let root = document.inbox!
        let work = TodoLibrary.addProject(&document, parentID: root.id, name: "工作").value!
        let home = TodoLibrary.addProject(&document, parentID: root.id, name: "家里").value!
        let week = TodoLibrary.addProject(&document, parentID: work.id, name: "本周").value!
        let first = TodoLibrary.addItem(&document, projectID: work.id, title: "先做", after: nil, now: date(1)).value!
        let second = TodoLibrary.addItem(&document, projectID: work.id, title: "再做", after: first.id, now: date(2)).value!
        let third = TodoLibrary.addItem(&document, projectID: work.id, title: "最后", after: second.id, now: date(3)).value!
        let elsewhere = TodoLibrary.addItem(&document, projectID: home.id, title: "别的项目", after: nil, now: date(4)).value!
        let done = TodoLibrary.complete(&document, id: third.id, now: date(5)).value!
        let itemProjects = document.items.map { "\($0.id)|\($0.projectID)|\($0.completedAt?.timeIntervalSince1970 ?? -1)" }

        suite.expect(TodoLibrary.moveProject(&document, id: root.id, to: .before(work.id)).failure == .root,
                     "the root project cannot be dragged")
        suite.expect(TodoLibrary.moveProject(&document, id: work.id, to: .inside(week.id)).failure == .cycle,
                     "a project cannot be dragged into its own descendant")
        suite.expect(TodoLibrary.moveProject(&document, id: work.id, to: .before(root.id)).failure == .root,
                     "nothing can be placed beside the root")

        suite.expect(TodoLibrary.moveProject(&document, id: home.id, to: .before(work.id)).failure == nil,
                     "a project can move before its sibling")
        suite.expect(TodoLibrary.children(document, of: root.id).map(\.id) == [home.id, work.id],
                     "sibling order follows the drop")
        suite.expect(TodoLibrary.moveProject(&document, id: home.id, to: .inside(work.id)).failure == nil,
                     "a project can move inside another project")
        suite.expect(TodoLibrary.project(document, id: home.id)?.parentID == work.id
                     && TodoLibrary.project(document, id: week.id)?.parentID == work.id,
                     "moving a project keeps its own children where they were")
        suite.expect(document.items.map { "\($0.id)|\($0.projectID)|\($0.completedAt?.timeIntervalSince1970 ?? -1)" } == itemProjects,
                     "moving a project leaves every to-do on its project")

        let beforeMove = document
        suite.expect(TodoLibrary.moveItem(&document, id: first.id, to: .before(elsewhere.id)).failure == .refused,
                     "a to-do cannot move into another project")
        suite.expect(TodoLibrary.moveItem(&document, id: done.id, to: .before(first.id)).failure == .refused,
                     "a completed to-do cannot be dragged")
        suite.expect(TodoLibrary.moveItem(&document, id: first.id, to: .after(done.id)).failure == .refused,
                     "dropping beside a completed to-do does nothing")
        suite.expect(document == beforeMove, "a refused to-do drag leaves the document alone")

        suite.expect(TodoLibrary.moveItem(&document, id: third.id, to: .before(first.id)).failure == .refused,
                     "a completed to-do stays in completion order")
        suite.expect(TodoLibrary.moveItem(&document, id: second.id, to: .before(first.id)).failure == nil,
                     "an incomplete to-do can move above another in the same project")
        let openIDs = TodoLibrary.visibleItems(document, projectID: work.id, scope: .project, filter: .open).map(\.item.id)
        suite.expect(openIDs == [second.id, first.id],
                     "incomplete to-dos follow the new order")
        let doneIDs = TodoLibrary.visibleItems(document, projectID: work.id, scope: .project, filter: .done).map(\.item.id)
        suite.expect(doneIDs == [third.id],
                     "completed to-dos stay in completion order")
        suite.expect(document.items.first { $0.id == third.id }?.completedAt == done.completedAt
                     && document.items.first { $0.id == third.id }?.projectID == work.id,
                     "reordering does not change completion or the owning project")

        let draft = TodoDraft(projectID: work.id, afterItemID: first.id, text: "")
        func rowIDs(_ filter: TodoListFilter) -> [String] {
            TodoLibrary.rows(document, projectID: work.id, scope: .project, filter: filter, draft: draft).map { row in
                switch row {
                case .item(let item, _): return item.id.uuidString
                case .draft: return "draft"
                }
            }
        }
        suite.expect(rowIDs(.open) == [second.id.uuidString, first.id.uuidString, "draft"],
                     "the incomplete filter hides completed rows and keeps the draft")
        suite.expect(rowIDs(.done) == [third.id.uuidString],
                     "the completed filter has no draft row")
        suite.expect(rowIDs(.all) == [second.id.uuidString, first.id.uuidString, "draft", third.id.uuidString],
                     "all keeps incomplete rows above completed ones")

        let raised = TodoWindowMetrics.placed(
            saved: TodoWindowPlacement(x: 40, y: 50, width: 760, height: 520),
            visibleX: 0, visibleY: 0, visibleWidth: 2000, visibleHeight: 1400)
        suite.expect(raised.width == TodoWindowMetrics.defaultWidth && raised.height == TodoWindowMetrics.defaultHeight,
                     "a saved window smaller than the new default grows to it")
        let kept = TodoWindowMetrics.placed(
            saved: TodoWindowPlacement(x: 40, y: 50, width: 1500, height: 1000),
            visibleX: 0, visibleY: 0, visibleWidth: 2000, visibleHeight: 1400)
        suite.expect(kept.width == 1500 && kept.height == 1000,
                     "a side already larger than the default stays")
        let fitted = TodoWindowMetrics.placed(
            saved: nil,
            visibleX: 0, visibleY: 0, visibleWidth: 800, visibleHeight: 600)
        suite.expect(fitted.width <= 800 - TodoWindowMetrics.screenMargin * 2
                     && fitted.height <= 600 - TodoWindowMetrics.screenMargin * 2
                     && fitted.x >= TodoWindowMetrics.screenMargin
                     && fitted.y >= TodoWindowMetrics.screenMargin,
                     "a window shrinks to stay inside a small screen")
        suite.expect(TodoListFilter.saved(nil) == .open && TodoListFilter.saved("nope") == .open,
                     "the list opens on incomplete when nothing valid is saved")
    }

    private static func dayLoop(_ suite: TestSuite) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = date(0)
        let today = TodoLibrary.dayString(now, calendar: calendar)
        let tomorrow = TodoLibrary.shifting(today, by: 1, calendar: calendar)!
        var document = TodoLibrary.fresh(now: now)
        let inbox = document.inbox!

        let captured = TodoLibrary.capture(&document, raw: "给安娜打电话 +私人 #电话 @明天 15:00 30m/1h",
                                           fallbackProject: inbox.id, pinToToday: true, today: now, now: now,
                                           calendar: calendar, inboxDisplayName: "Inbox").value!
        suite.expect(captured.title == "给安娜打电话" && captured.pinnedToToday
                     && captured.dueDay == tomorrow && captured.dueMinute == 15 * 60
                     && captured.estimate == 3600 && captured.timeSpent == 1800,
                     "capture reads the project, tag, day, clock time, spent time and estimate")
        suite.expect(document.projects.contains { $0.name == "私人" }
                     && document.tags.contains { $0.name == "电话" },
                     "capture creates a missing project and tag")
        suite.expect(TodoLibrary.pageItems(document, page: .today, today: today, completed: false, calendar: calendar).map(\.id) == [captured.id],
                     "a task pinned to today is on the today list even when its date is tomorrow")
        suite.expect(TodoLibrary.pageItems(document, page: .project(TodoLibrary.project(document, id: captured.projectID)!.id),
                                           today: today, completed: false, calendar: calendar).map(\.id) == [captured.id]
                     && TodoLibrary.pageItems(document, page: .inbox, today: today, completed: false, calendar: calendar).isEmpty,
                     "a project page shows only its own tasks")

        let child = TodoLibrary.addSubtask(&document, parentID: captured.id, title: "查地址", now: now).value!
        suite.expect(TodoLibrary.addSubtask(&document, parentID: child.id, title: "再下一层", now: now).failure == .refused,
                     "a subtask cannot contain another subtask")
        suite.expect(!TodoLibrary.pageItems(document, page: .today, today: today, completed: false, calendar: calendar).contains { $0.id == child.id },
                     "a subtask stays under its parent instead of joining today alone")

        suite.expect(TodoLibrary.planDay(&document, id: captured.id, day: tomorrow, today: today).value?.dueMinute == nil
                     && document.items.first { $0.id == captured.id }?.pinnedToToday == false,
                     "planning another day clears the clock time and the today pin")
        suite.expect(TodoLibrary.planned(on: tomorrow, document).map(\.id) == [captured.id],
                     "the planner column is the tasks due that day")
        suite.expect(TodoLibrary.scheduleTime(&document, id: captured.id, day: tomorrow, minute: 9 * 60).value?.dueMinute == 9 * 60,
                     "the schedule writes both the day and the minute")
        suite.expect(TodoLibrary.overdue(document, today: today).isEmpty,
                     "dropping onto a day does not invent an overdue state")

        suite.expect(TodoLibrary.startTracking(&document, id: captured.id, now: now, calendar: calendar).failure == nil,
                     "one task can start tracking")
        let other = TodoLibrary.addItem(&document, projectID: inbox.id, title: "另一件", after: nil, now: now).value!
        suite.expect(TodoLibrary.startTracking(&document, id: other.id, now: now.addingTimeInterval(120), calendar: calendar).failure == nil,
                     "starting a second task stops the first")
        suite.expect(document.items.first { $0.id == captured.id }?.timeSpent == 1800 + 120
                     && document.trackingTaskID == other.id,
                     "the stopped task keeps the elapsed time and only one task is tracking")
        suite.expect(TodoLibrary.stopTracking(&document, now: now.addingTimeInterval(180), calendar: calendar).value == 60,
                     "stopping records the remaining minute")

        _ = TodoLibrary.planDay(&document, id: other.id, day: today)
        _ = TodoLibrary.setPinned(&document, id: other.id, pinned: true)
        let before = TodoLibrary.summary(document, today: today, now: now.addingTimeInterval(180), calendar: calendar)
        suite.expect(before.leftovers.contains(other.id), "an unfinished today task is offered to tomorrow")
        suite.expect(TodoLibrary.finishDay(&document, today: today, tomorrow: tomorrow, move: [other.id]).failure == nil,
                     "finishing the day accepts the checked leftovers")
        suite.expect(document.items.first { $0.id == other.id }?.dueDay == tomorrow
                     && document.items.first { $0.id == other.id }?.pinnedToToday == false,
                     "a leftover moves to tomorrow and leaves today")
        suite.expect(TodoLibrary.pageItems(document, page: .today, today: tomorrow, completed: false, calendar: calendar).map(\.id).contains(other.id),
                     "the moved task is on tomorrow's list")

        let legacy = """
        {"items":[{"createdAt":"2023-11-14T22:13:20Z","id":"\(other.id.uuidString)","order":0,"projectID":"\(inbox.id.uuidString)","title":"旧条目"}],
        "projects":[{"id":"\(inbox.id.uuidString)","isRoot":true,"name":"","order":0}],
        "schema":1}
        """.data(using: .utf8)!
        guard let migrated = TodoStore.decode(legacy), TodoLibrary.isReadable(migrated) else {
            suite.expect(false, "schema 1 becomes an inbox document")
            return
        }
        suite.expect(migrated.schema == 2 && migrated.inbox?.id == inbox.id
                     && migrated.items.first?.projectID == inbox.id && migrated.items.first?.title == "旧条目",
                     "schema 1 keeps the root id as the inbox and keeps its items")

        var listed = TodoLibrary.fresh(now: date(0))
        let box = listed.inbox!
        let task = TodoLibrary.addItem(&listed, projectID: box.id, title: "带字段", after: nil, now: date(1)).value!
        let tag = TodoLibrary.addTag(&listed, name: "家").value!
        _ = TodoLibrary.updateNotes(&listed, id: task.id, notes: "备注")
        _ = TodoLibrary.updatePriority(&listed, id: task.id, priority: .high)
        _ = TodoLibrary.updateEstimate(&listed, id: task.id, seconds: 1800)
        _ = TodoLibrary.scheduleTime(&listed, id: task.id, day: "2026-11-26", minute: 540, today: "2026-11-25")
        _ = TodoLibrary.setPinned(&listed, id: task.id, pinned: true)
        _ = TodoLibrary.setTags(&listed, id: task.id, tagIDs: [tag.id])
        let subtask = TodoLibrary.addSubtask(&listed, parentID: task.id, title: "子任务", now: date(2)).value!
        let fields = TodoLibrary.fields(listed.items.first { $0.id == task.id }!)
        suite.expect(fields.id == task.id.uuidString && fields.title == "带字段" && fields.completed == false
                     && fields.project == box.id.uuidString,
                     "a listed to-do keeps its id, title and completion")
        suite.expect(fields.notes == "备注" && fields.priority == "high" && fields.estimate == 1800
                     && fields.spent == 0 && fields.due == "2026-11-26" && fields.minute == 540
                     && fields.pinned && fields.tags == [tag.id.uuidString] && fields.parent == nil,
                     "a listed to-do includes its notes, schedule, estimate and tags")
        suite.expect(TodoLibrary.fields(listed.items.first { $0.id == subtask.id }!).parent == task.id.uuidString,
                     "a listed subtask names its parent")
    }

    private static func date(_ offset: TimeInterval) -> Date {
        Date(timeIntervalSince1970: 1_700_000_000 + offset)
    }
}

private extension Result where Failure == TodoFailure {
    var value: Success? {
        if case .success(let value) = self { return value }
        return nil
    }

    var failure: TodoFailure? {
        if case .failure(let failure) = self { return failure }
        return nil
    }
}

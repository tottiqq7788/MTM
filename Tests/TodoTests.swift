// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum TodoTests {
    static func run(_ suite: TestSuite) {
        var document = TodoLibrary.fresh(now: date(0))
        let root = document.root!
        suite.expect(TodoLibrary.renameProject(&document, id: root.id, name: "别处").failure == .root,
                     "the root project cannot be renamed")
        suite.expect(TodoLibrary.deleteProject(&document, id: root.id).failure == .root,
                     "the root project cannot be deleted")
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
        suite.expect(!TodoStore.save(TodoDocument(schema: 2, projects: document.projects, items: document.items), to: directory),
                     "an unreadable schema is not written over the file")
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

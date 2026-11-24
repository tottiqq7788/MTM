// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// Super Productivity's done toggle: the ring fills and the check pops in before the row leaves.
struct TodoCheck: View {
    var checked: Bool
    var hovering: Bool
    var tint: Color
    var size: CGFloat = 20

    var body: some View {
        ZStack {
            Circle().strokeBorder(checked ? tint : TodoChrome.muted.opacity(hovering ? 1 : 0.6), lineWidth: 1.5)
            Circle().fill(tint).scaleEffect(checked ? 1 : 0.2).opacity(checked ? 1 : 0)
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.45, weight: .bold))
                .foregroundStyle(checked ? Color.white : TodoChrome.muted)
                .scaleEffect(checked ? 1 : hovering ? 0.85 : 0.4)
                .opacity(checked || hovering ? 1 : 0)
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .animation(TodoMotion.check, value: checked)
        .animation(TodoMotion.hover, value: hovering)
    }
}

struct TodoWorkView: View {
    @ObservedObject private var service = TodoService.shared
    var page: TodoPage
    var loop: TodoLoopStrings
    var text: TodoFeatureStrings
    var han: Bool
    var brand: Color
    @State private var doneOpen = true
    @Namespace private var rows

    var body: some View {
        let open = TodoLibrary.pageItems(service.document, page: page, today: service.today, completed: false)
        let done = TodoLibrary.pageItems(service.document, page: page, today: service.today, completed: true)
        GeometryReader { proxy in
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 0) {
                        if page == .today { status(open) } else { Color.clear.frame(height: 16) }
                        if open.isEmpty {
                            empty(allDone: !done.isEmpty)
                                .transition(.opacity)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(open) { item in taskBlock(item) }
                            }
                            .overlay(alignment: .bottom) { TodoChrome.separator.frame(height: TodoChrome.line) }
                        }
                        if !done.isEmpty { doneSection(done) }
                        if page == .today && !(open.isEmpty && done.isEmpty) {
                            Button { service.openFinish() } label: {
                                Label(loop.finish, systemImage: "flag.checkered")
                            }
                            .buttonStyle(TodoStrokedButton(tint: brand))
                            .padding(.top, 24)
                        }
                    }
                    .frame(width: min(max(proxy.size.width - 48, 320), 960))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: service.activeItemID) { _, id in
                    guard let id else { return }
                    withAnimation(TodoMotion.standard) { scroller.scrollTo(id) }
                }
            }
        }
        .animation(TodoMotion.standard, value: open.map(\.id))
        .animation(TodoMotion.standard, value: done.map(\.id))
    }

    private var showsProject: Bool {
        switch page {
        case .today, .tag: return true
        case .inbox, .project: return false
        }
    }

    @ViewBuilder
    private func status(_ open: [TodoItem]) -> some View {
        let remaining = open.reduce(0.0) { $0 + max(0, $1.estimate - service.spent($1)) }
        let worked = TodoLibrary.summary(service.document, today: service.today, now: service.clock).spent
        let zero = TodoChrome.duration(0, han: han)
        if TodoChrome.duration(remaining, han: han) != zero || TodoChrome.duration(worked, han: han) != zero {
            HStack(spacing: 24) {
                statusItem(loop.remaining, "~" + TodoChrome.duration(remaining, han: han), "hourglass")
                statusItem(loop.worked, TodoChrome.duration(worked, han: han), "timer")
            }
            .font(.system(size: 12))
            .foregroundStyle(TodoChrome.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        } else {
            Color.clear.frame(height: 16)
        }
    }

    private func statusItem(_ label: String, _ value: String, _ symbol: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
            Text(value).fontWeight(.bold).foregroundStyle(TodoChrome.ink).monospacedDigit()
            Image(systemName: symbol).font(.system(size: 12))
        }
    }

    private func empty(allDone: Bool) -> some View {
        VStack(spacing: 16) {
            Image(systemName: allDone ? "checkmark.seal" : "sunrise")
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(brand.opacity(0.55))
                .padding(.top, 40)
            Text(allDone ? loop.allDone : loop.noPlanned)
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(TodoChrome.ink)
            Button { service.openCapture() } label: {
                Label(loop.addTask, systemImage: "plus")
            }
            .buttonStyle(TodoStrokedButton(tint: brand))
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 24)
    }

    private func doneSection(_ done: [TodoItem]) -> some View {
        VStack(spacing: 0) {
            Button { withAnimation(.easeOut(duration: 0.18)) { doneOpen.toggle() } } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .rotationEffect(.degrees(doneOpen ? 90 : 0))
                    Text("\(loop.done) (\(done.count))")
                    Spacer()
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(TodoChrome.muted)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 20)
            if doneOpen {
                VStack(spacing: 0) {
                    ForEach(done) { item in taskBlock(item) }
                }
                .overlay(alignment: .bottom) { TodoChrome.separator.frame(height: TodoChrome.line) }
                .transition(.opacity)
            }
        }
    }

    private func taskBlock(_ item: TodoItem) -> some View {
        VStack(spacing: 0) {
            TodoTaskRow(item: item, showsProject: showsProject, indent: 0, loop: loop, text: text, han: han, brand: brand)
            ForEach(TodoLibrary.subtasks(service.document, of: item.id)) { child in
                TodoTaskRow(item: child, showsProject: false, indent: 28, loop: loop, text: text, han: han, brand: brand)
                    .id(child.id)
                    .transition(.opacity)
            }
        }
        .id(item.id)
        .matchedGeometryEffect(id: item.id, in: rows)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: -8)), removal: .opacity))
    }
}

/// Super Productivity's in-place title edit: return or clicking away saves, escape discards.
struct TodoTitleEditor: View {
    @ObservedObject private var service = TodoService.shared
    var item: TodoItem
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("", text: $draft, axis: .vertical)
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            .focused($focused)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 4).fill(TodoChrome.card))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(TodoChrome.today, lineWidth: 1))
            .background(TodoEditDismiss { dismiss() })
            .padding(.horizontal, -7)
            .padding(.vertical, -4)
            .onSubmit(commit)
            .onAppear {
                draft = item.title
                focused = true
            }
            .onChange(of: focused) { _, now in if !now { commit() } }
    }

    /// Clicking anywhere outside the field keeps the typed title and leaves edit mode.
    /// The exit itself waits until the click has been delivered, so it can still open another row.
    private func dismiss() {
        guard service.editingTitleID == item.id else { return }
        save()
        let id = item.id
        DispatchQueue.main.async {
            if self.service.editingTitleID == id { self.service.editingTitleID = nil }
        }
    }

    private func commit() {
        guard service.editingTitleID == item.id else { return }
        save()
        service.editingTitleID = nil
    }

    private func save() {
        if draft.trimmingCharacters(in: .whitespacesAndNewlines) != item.title {
            service.changeTitle(item.id, draft)
        }
    }
}

/// Ends in-place title editing when the click lands outside the field.
/// A click inside this window still reaches its target; a click in another app ends editing too.
private struct TodoEditDismiss: NSViewRepresentable {
    var dismiss: () -> Void

    func makeNSView(context: Context) -> Watcher {
        let view = Watcher()
        view.dismiss = dismiss
        return view
    }

    func updateNSView(_ view: Watcher, context: Context) {
        view.dismiss = dismiss
    }

    final class Watcher: NSView {
        var dismiss: (() -> Void)?
        private var local: Any?
        private var global: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stop()
            guard window != nil else { return }
            let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            local = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
                guard let self, let window = self.window, event.window === window else { return event }
                if let editor = window.firstResponder as? NSTextView, editor.hasMarkedText() { return event }
                let box = self.convert(self.bounds, to: nil)
                if !box.contains(event.locationInWindow) { self.dismiss?() }
                return event
            }
            global = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
                DispatchQueue.main.async { self?.dismiss?() }
            }
        }

        deinit { stop() }

        override func removeFromSuperview() {
            stop()
            super.removeFromSuperview()
        }

        private func stop() {
            if let local { NSEvent.removeMonitor(local) }
            if let global { NSEvent.removeMonitor(global) }
            local = nil
            global = nil
        }
    }
}

struct TodoTaskRow: View {
    @ObservedObject private var service = TodoService.shared
    var item: TodoItem
    var showsProject: Bool
    var indent: CGFloat
    var loop: TodoLoopStrings
    var text: TodoFeatureStrings
    var han: Bool
    var brand: Color
    @State private var hovering = false

    var body: some View {
        let tracking = service.document.trackingTaskID == item.id
        let selected = service.activeItemID == item.id || service.detailID == item.id
        let checked = service.shows(completed: item)
        HStack(alignment: .top, spacing: 10) {
            Button { service.checkOff(item.id) } label: {
                TodoCheck(checked: checked, hovering: hovering, tint: brand)
            }
            .buttonStyle(.plain)
            .padding(.top, 8)

            VStack(alignment: .leading, spacing: 4) {
                if service.editingTitleID == item.id {
                    TodoTitleEditor(item: item)
                } else {
                    Text(item.title)
                        .font(.system(size: 14))
                        .foregroundStyle(checked ? TodoChrome.muted : TodoChrome.ink)
                        .strikethrough(checked, color: TodoChrome.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            service.selectItem(item.id)
                            if !item.isCompleted { service.editingTitleID = item.id }
                        }
                        .help(loop.rename)
                }
                if hasMeta { meta }
            }
            .padding(.vertical, 9)

            HStack(spacing: 2) {
                if item.estimate > 0 || TodoChrome.duration(service.spent(item), han: han) != TodoChrome.duration(0, han: han) {
                    Text(timeLabel)
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(tracking ? TodoChrome.accent : TodoChrome.muted)
                        .padding(.trailing, 4)
                }
                if !item.isCompleted {
                    Button { service.toggleTracking(item.id) } label: {
                        Image(systemName: tracking ? "pause.fill" : "play.fill").font(.system(size: 11))
                    }
                    .buttonStyle(TodoIconButton(size: 28, tint: tracking ? TodoChrome.accent : TodoChrome.muted))
                    .help(tracking ? loop.pause : loop.start)
                }
                Button { service.detailID == item.id ? service.closeDetail() : service.openDetail(item.id) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .rotationEffect(.degrees(service.detailID == item.id ? 180 : 0))
                }
                .buttonStyle(TodoIconButton(size: 28, tint: service.detailID == item.id ? brand : TodoChrome.muted))
            }
            .padding(.top, 6)
        }
        .padding(.leading, 12 + indent)
        .padding(.trailing, 6)
        .frame(minHeight: 44)
        .opacity(item.isCompleted ? 0.55 : 1)
        .background(rowBackground(tracking: tracking, selected: selected))
        .overlay(alignment: .leading) {
            if selected { TodoChrome.ink.opacity(0.65).frame(width: 3).transition(.opacity) }
        }
        .overlay(alignment: .top) { TodoChrome.separator.frame(height: TodoChrome.line) }
        .contentShape(Rectangle())
        .animation(TodoMotion.hover, value: hovering)
        .animation(TodoMotion.hover, value: selected)
        .animation(TodoMotion.standard, value: checked)
        .onHover { hovering = $0 }
        .onTapGesture {
            // A second click of a double click arrives here too; reading the count keeps single clicks instant.
            if (NSApp.currentEvent?.clickCount ?? 1) >= 2 {
                service.openDetail(item.id)
            } else {
                service.selectItem(item.id)
            }
        }
        .modifier(TodoTaskDrag(id: item.id))
        .contextMenu {
            Button(loop.focus) { service.startFocus(item.id) }
            Button(text.deleteAction, role: .destructive) { service.requestDeleteItem(item.id) }
        }
    }

    private func rowBackground(tracking: Bool, selected: Bool) -> Color {
        if tracking { return TodoChrome.accent.opacity(0.08) }
        if selected { return brand.opacity(0.1) }
        if hovering { return TodoChrome.hover }
        return .clear
    }

    private var timeLabel: String {
        let spent = service.spent(item)
        if item.estimate > 0 {
            return "\(TodoChrome.duration(spent, han: han)) / \(TodoChrome.duration(item.estimate, han: han))"
        }
        return TodoChrome.duration(spent, han: han)
    }

    private var hasMeta: Bool {
        showsProject || item.dueDay != nil || !item.tagIDs.isEmpty || item.priority != nil
    }

    private var meta: some View {
        HStack(spacing: 6) {
            if showsProject, let project = TodoLibrary.project(service.document, id: item.projectID) {
                badge(TodoLibrary.displayName(project, rootName: text.rootName), TodoChrome.project, symbol: project.isInbox ? "tray" : "folder")
            }
            ForEach(item.tagIDs, id: \.self) { id in
                if let tag = service.document.tags.first(where: { $0.id == id }) {
                    badge(tag.name, TodoChrome.color(tag.color), symbol: "number")
                }
            }
            if let due = item.dueDay {
                badge(due + (item.dueMinute.map { " " + TodoChrome.clock($0) } ?? ""),
                      due < service.today && !item.isCompleted ? Color.red : TodoChrome.muted, symbol: "calendar")
            }
            if let priority = item.priority {
                badge(priorityLabel(priority), priorityColor(priority), symbol: "flag.fill")
            }
        }
    }

    private func badge(_ title: String, _ tint: Color, symbol: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 9))
            Text(title).lineLimit(1)
        }
        .font(.system(size: 11))
        .foregroundStyle(tint)
        .padding(.horizontal, 6)
        .frame(height: 18)
        .background(Capsule().fill(tint.opacity(0.12)))
    }

    private func priorityLabel(_ priority: TodoPriority) -> String {
        switch priority {
        case .low: return loop.low
        case .medium: return loop.medium
        case .high: return loop.high
        }
    }

    private func priorityColor(_ priority: TodoPriority) -> Color {
        switch priority {
        case .low: return TodoChrome.today
        case .medium: return .orange
        case .high: return .red
        }
    }
}

/// Super Productivity's task detail panel: a bold title band over a stack of rounded field cards.
struct TodoDetailView: View {
    @ObservedObject private var service = TodoService.shared
    var item: TodoItem
    var loop: TodoLoopStrings
    var text: TodoFeatureStrings
    var han: Bool
    var brand: Color = TodoChrome.today
    @State private var title = ""
    @State private var notes = ""
    @State private var estimate = ""
    @State private var subtask = ""
    @State private var tagName = ""
    @FocusState private var focus: Field?

    private enum Field: Hashable { case title, notes, estimate, subtask, tag }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 8) {
                    timeCard
                    dueCard
                    if item.parentID == nil {
                        card("folder", loop.project) { projectMenu }
                    }
                    card("flag", loop.priority) { priorityMenu }
                    section("number", loop.tags) { tags }
                    if item.parentID == nil {
                        section("checklist", loop.subtasks, trailing: subtaskProgress) { subtasks }
                    }
                    section("text.alignleft", loop.notes) { notesEditor }
                }
                .padding(.horizontal, 10)
                .padding(.top, 4)
                .padding(.bottom, 16)
            }
        }
        .font(.system(size: 13))
        .background(TodoChrome.canvas)
        .onAppear { sync() }
        .onChange(of: item.id) { _, _ in sync() }
        .onChange(of: item.title) { _, value in if focus != .title { title = value } }
        .onChange(of: focus) { old, _ in commit(old) }
        .onDisappear {
            commit(.title)
            commit(.notes)
            commit(.estimate)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top, spacing: 6) {
            TodoCheck(checked: service.shows(completed: item), hovering: false, tint: brand, size: 22)
                .onTapGesture { service.checkOff(item.id) }
                .padding(.top, 3)
            TextField(loop.placeholder, text: $title, axis: .vertical)
                .font(.system(size: 17, weight: .semibold))
                .textFieldStyle(.plain)
                .focused($focus, equals: .title)
                .onSubmit { focus = nil }
            Button { service.closeDetail() } label: { Image(systemName: "xmark") }
                .buttonStyle(TodoIconButton(size: 28))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 8).fill(TodoChrome.card))
        .overlay(alignment: .bottom) { brand.frame(height: 2).padding(.horizontal, 1) }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(10)
    }

    // MARK: Cards

    private var timeCard: some View {
        card("hourglass", loop.estimate) {
            HStack(spacing: 6) {
                Text(TodoChrome.duration(service.spent(item), han: han))
                    .monospacedDigit()
                    .foregroundStyle(service.document.trackingTaskID == item.id ? TodoChrome.accent : TodoChrome.ink)
                    .help(loop.spent)
                Text("/").foregroundStyle(TodoChrome.muted)
                TextField("30m", text: $estimate)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($focus, equals: .estimate)
                    .onSubmit { focus = nil }
                    .frame(width: 56)
                    .modifier(TodoFieldBox(focused: focus == .estimate))
            }
        }
    }

    private var dueCard: some View {
        card("calendar", loop.due) {
            if let day = item.dueDay, let date = TodoPlannerView.parse(day) {
                HStack(spacing: 4) {
                    DatePicker("", selection: dayBinding(date), displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                        .foregroundStyle(day < service.today && !item.isCompleted ? Color.red : TodoChrome.ink)
                    if let minute = item.dueMinute {
                        DatePicker("", selection: timeBinding(minute), displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .datePickerStyle(.field)
                    } else {
                        Button { service.changeTime(id: item.id, minute: 9 * 60) } label: { Image(systemName: "clock") }
                            .buttonStyle(TodoIconButton(size: 24))
                            .help(loop.addTime)
                    }
                    Button {
                        service.changeDue(id: item.id, day: nil)
                    } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 12)) }
                        .buttonStyle(TodoIconButton(size: 24))
                }
            } else {
                HStack(spacing: 6) {
                    chipButton(loop.today) { service.changeDue(id: item.id, day: service.today) }
                    chipButton(loop.tomorrow) {
                        service.changeDue(id: item.id, day: TodoLibrary.shifting(service.today, by: 1))
                    }
                }
            }
        }
    }

    private var projectMenu: some View {
        Menu {
            ForEach(service.document.projects) { project in
                Button {
                    service.changeProject(item.id, project.id)
                } label: {
                    if project.id == item.projectID {
                        Label(TodoLibrary.displayName(project, rootName: text.rootName), systemImage: "checkmark")
                    } else {
                        Text(TodoLibrary.displayName(project, rootName: text.rootName))
                    }
                }
            }
        } label: {
            menuLabel(projectName, symbol: TodoLibrary.project(service.document, id: item.projectID)?.isInbox == true ? "tray" : "folder",
                      tint: TodoChrome.project)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private var priorityMenu: some View {
        Menu {
            Button(loop.none) { service.changePriority(item.id, nil) }
            Button(loop.low) { service.changePriority(item.id, .low) }
            Button(loop.medium) { service.changePriority(item.id, .medium) }
            Button(loop.high) { service.changePriority(item.id, .high) }
        } label: {
            menuLabel(priorityName, symbol: item.priority == nil ? "flag" : "flag.fill", tint: priorityTint)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private var tags: some View {
        TodoFlow(spacing: 6) {
            ForEach(service.document.tags) { tag in
                let on = item.tagIDs.contains(tag.id)
                let tint = TodoChrome.color(tag.color)
                Button { service.toggleTag(item.id, tag.id) } label: {
                    Label(tag.name, systemImage: on ? "checkmark" : "number")
                        .font(.system(size: 12))
                        .foregroundStyle(on ? Color.white : tint)
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(Capsule().fill(on ? tint : tint.opacity(0.1)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .animation(TodoMotion.hover, value: on)
            }
            TextField(loop.newTag, text: $tagName)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .focused($focus, equals: .tag)
                .frame(width: 90)
                .modifier(TodoFieldBox(focused: focus == .tag, height: 24))
                .onSubmit {
                    service.addTag(named: tagName, to: item.id)
                    tagName = ""
                }
        }
    }

    private var subtaskProgress: String? {
        let children = TodoLibrary.subtasks(service.document, of: item.id)
        guard !children.isEmpty else { return nil }
        return "\(children.filter(\.isCompleted).count)/\(children.count)"
    }

    private var subtasks: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(TodoLibrary.subtasks(service.document, of: item.id)) { child in
                Hovering { hovering in
                    HStack(spacing: 8) {
                        TodoCheck(checked: service.shows(completed: child), hovering: hovering, tint: brand, size: 16)
                            .onTapGesture { service.checkOff(child.id) }
                        Text(child.title)
                            .strikethrough(service.shows(completed: child), color: TodoChrome.muted)
                            .foregroundStyle(service.shows(completed: child) ? TodoChrome.muted : TodoChrome.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button { service.openDetail(child.id) } label: {
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                        }
                        .buttonStyle(TodoIconButton(size: 22))
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 4).fill(hovering ? TodoChrome.hover : .clear))
                }
                .transition(.opacity)
            }
            HStack(spacing: 8) {
                Image(systemName: "plus").font(.system(size: 11)).foregroundStyle(TodoChrome.muted).frame(width: 16)
                TextField(loop.addSubtask, text: $subtask)
                    .textFieldStyle(.plain)
                    .focused($focus, equals: .subtask)
                    .onSubmit {
                        service.addSubtask(to: item.id, title: subtask)
                        subtask = ""
                        focus = .subtask
                    }
            }
            .padding(.horizontal, 6)
            .frame(height: 30)
        }
        .animation(TodoMotion.standard, value: TodoLibrary.subtasks(service.document, of: item.id).map(\.id))
    }

    private var notesEditor: some View {
        TextEditor(text: $notes)
            .font(.system(size: 13))
            .scrollContentBackground(.hidden)
            .focused($focus, equals: .notes)
            .frame(minHeight: 90)
            .padding(6)
            .overlay(alignment: .topLeading) {
                if notes.isEmpty && focus != .notes {
                    Text(loop.notes).foregroundStyle(TodoChrome.muted).padding(.horizontal, 11).padding(.vertical, 6)
                        .allowsHitTesting(false)
                }
            }
            .modifier(TodoFieldBox(focused: focus == .notes, height: nil))
    }

    // MARK: Building blocks

    private func card<Content: View>(_ symbol: String, _ label: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        let body = content()
        return Hovering { hovering in
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14))
                    .foregroundStyle(TodoChrome.muted)
                    .frame(width: 18)
                Text(label).foregroundStyle(TodoChrome.navText)
                Spacer(minLength: 8)
                body
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 8).fill(hovering ? TodoChrome.raised : TodoChrome.card))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(TodoChrome.divider))
        }
    }

    private func section<Content: View>(_ symbol: String, _ label: String, trailing: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14))
                    .foregroundStyle(TodoChrome.muted)
                    .frame(width: 18)
                Text(label).foregroundStyle(TodoChrome.navText)
                Spacer()
                if let trailing {
                    Text(trailing).font(.system(size: 12)).monospacedDigit().foregroundStyle(TodoChrome.muted)
                }
            }
            .frame(height: 24)
            content()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(TodoChrome.card))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(TodoChrome.divider))
    }

    private func menuLabel(_ title: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 11))
            Text(title).lineLimit(1)
            Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(TodoChrome.muted)
        }
        .font(.system(size: 13))
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(Capsule().fill(tint.opacity(0.1)))
    }

    private func chipButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "plus")
                .font(.system(size: 12))
                .foregroundStyle(brand)
                .padding(.horizontal, 9)
                .frame(height: 24)
                .background(Capsule().strokeBorder(TodoChrome.divider))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var projectName: String {
        guard let project = TodoLibrary.project(service.document, id: item.projectID) else { return loop.none }
        return TodoLibrary.displayName(project, rootName: text.rootName)
    }

    private var priorityName: String {
        switch item.priority {
        case .low: return loop.low
        case .medium: return loop.medium
        case .high: return loop.high
        case nil: return loop.none
        }
    }

    private var priorityTint: Color {
        switch item.priority {
        case .low: return TodoChrome.today
        case .medium: return .orange
        case .high: return .red
        case nil: return TodoChrome.muted
        }
    }

    private func dayBinding(_ date: Date) -> Binding<Date> {
        Binding(get: { date }, set: { picked in
            let minute = item.dueMinute
            service.changeDue(id: item.id, day: TodoLibrary.dayString(picked))
            if let minute { service.changeTime(id: item.id, minute: minute) }
        })
    }

    private func timeBinding(_ minute: Int) -> Binding<Date> {
        let start = Calendar.current.startOfDay(for: service.clock)
        return Binding(get: { start.addingTimeInterval(TimeInterval(minute * 60)) }, set: { picked in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: picked)
            service.changeTime(id: item.id, minute: (parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        })
    }

    private func commit(_ field: Field?) {
        switch field {
        case .title:
            if title.trimmingCharacters(in: .whitespacesAndNewlines) != item.title { service.changeTitle(item.id, title) }
        case .notes:
            if notes != item.notes { service.changeNotes(item.id, notes) }
        case .estimate:
            if estimate.trimmingCharacters(in: .whitespaces).isEmpty {
                if item.estimate != 0 { service.changeEstimate(item.id, 0) }
            } else if let seconds = TodoLibrary.parseDuration(estimate), seconds != item.estimate {
                service.changeEstimate(item.id, seconds)
            }
        default:
            break
        }
    }

    private func sync() {
        title = item.title
        notes = item.notes
        estimate = item.estimate > 0 ? TodoChrome.duration(item.estimate, han: false) : ""
    }
}

/// A rounded input well that lights up in the brand color while focused.
private struct TodoFieldBox: ViewModifier {
    var focused: Bool
    var height: CGFloat? = 26

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 7)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 6).fill(TodoChrome.inputBackground))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(focused ? TodoChrome.today : .clear, lineWidth: 1.5))
            .animation(TodoMotion.hover, value: focused)
    }
}

/// Wraps chips onto as many lines as they need.
private struct TodoFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(width: bounds.width, subviews: subviews) {
            for (index, x) in zip(row.indices, row.xs) {
                subviews[index].place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + row.y), proposal: .unspecified)
            }
        }
    }

    private struct Row {
        var indices: [Int] = []
        var xs: [CGFloat] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty, rows[rows.count - 1].width + spacing + size.width > width {
                let last = rows[rows.count - 1]
                rows.append(Row(y: last.y + last.height + spacing))
            }
            var row = rows[rows.count - 1]
            let x = row.indices.isEmpty ? 0 : row.width + spacing
            row.indices.append(index)
            row.xs.append(x)
            row.width = x + size.width
            row.height = max(row.height, size.height)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

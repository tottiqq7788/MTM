// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

struct TodoView: View {
    @ObservedObject private var service = TodoService.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var projectsOpen = true
    @State private var tagsOpen = true
    @State private var dropProjectID: UUID?

    private var text: TodoFeatureStrings { FeatureStrings.todos(l10n.language) }
    private var loop: TodoLoopStrings { TodoLoopStrings.resolve(l10n.language) }
    private var han: Bool { TodoChrome.han(l10n.language) }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                sidebar
                TodoChrome.separator.frame(width: TodoChrome.line)
                VStack(spacing: 0) {
                    header
                    if service.loadFailed || service.saveFailed {
                        Text(service.loadFailed ? text.loadFailed : text.saveFailed)
                            .font(.system(size: 12))
                            .foregroundStyle(TodoChrome.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    HStack(spacing: 0) {
                        content
                            .id(service.screen)
                            .transition(.opacity)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if let detailID = service.detailID, let item = service.item(detailID), service.focus == nil {
                            HStack(spacing: 0) {
                                TodoChrome.separator.frame(width: TodoChrome.line)
                                TodoDetailView(item: item, loop: loop, text: text, han: han, brand: brand)
                                    .id(detailID)
                                    .frame(width: 340)
                            }
                            .transition(TodoMotion.panel)
                        }
                    }
                    .clipped()
                }
            }
            if service.captureOpen {
                TodoCaptureView(loop: loop, han: han, brand: brand)
                    .transition(TodoMotion.overlay)
                    .zIndex(1)
            }
            if service.focus != nil {
                TodoFocusView(loop: loop, han: han)
                    .transition(TodoMotion.card)
                    .zIndex(2)
            }
            if service.finishOpen {
                TodoFinishView(loop: loop, text: text, han: han, brand: brand)
                    .transition(TodoMotion.overlay)
                    .zIndex(3)
            }
        }
        .animation(TodoMotion.standard, value: service.screen)
        .animation(TodoMotion.enter, value: service.detailID != nil)
        .animation(TodoMotion.standard, value: service.captureOpen)
        .animation(TodoMotion.standard, value: service.focus != nil)
        .animation(TodoMotion.standard, value: service.finishOpen)
        .foregroundStyle(TodoChrome.ink)
        .background(TodoChrome.canvas)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(TodoChrome.divider, lineWidth: 1))
        .alert(alertTitle, isPresented: alertPresented) {
            Button(text.cancel, role: .cancel) { service.cancelPendingDelete() }
            Button(text.deleteAction, role: .destructive) { service.confirmPendingDelete() }
        } message: {
            Text(alertMessage)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 4) {
            Text(screenTitle)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(TodoChrome.inkStrong)
                .lineLimit(1)
                .padding(.leading, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .overlay(TodoDragHandle())
            if let tracked = service.document.trackingTaskID.flatMap(service.item) {
                Button { service.openDetail(tracked.id) } label: {
                    HStack(spacing: 6) {
                        Text(tracked.title).lineLimit(1)
                        Text(TodoChrome.duration(service.spent(tracked), han: han))
                            .monospacedDigit()
                            .foregroundStyle(TodoChrome.muted)
                    }
                    .font(.system(size: 13))
                    .frame(maxWidth: 280)
                }
                .buttonStyle(.plain)
                .padding(.trailing, 4)
            }
            playButton
            Button { service.openCapture() } label: { Image(systemName: "plus") }
                .buttonStyle(TodoIconButton())
                .help(loop.add)
            Button { service.startFocus() } label: { Image(systemName: "scope") }
                .buttonStyle(TodoIconButton())
                .help(loop.focus)
            TodoChrome.divider.frame(width: 1, height: 20).padding(.horizontal, 6)
            Button { service.togglePin() } label: {
                Image(systemName: service.closesOnClickOutside ? "pin" : "pin.fill")
            }
            .buttonStyle(TodoIconButton(size: 32, tint: service.closesOnClickOutside ? TodoChrome.muted : TodoChrome.today))
            .help(service.closesOnClickOutside ? text.pinKeepOpen : text.pinCloseOnClickOutside)
            Button { service.hide() } label: { Image(systemName: "xmark") }
                .buttonStyle(TodoIconButton(size: 32))
                .help(l10n.s.menuClose)
        }
        .padding(.trailing, 10)
        .frame(height: 56)
    }

    private var playButton: some View {
        let tracking = service.document.trackingTaskID != nil
        return Button { service.toggleTracking() } label: {
            Image(systemName: tracking ? "pause.fill" : "play.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Circle().fill(tracking ? TodoChrome.accent : brand))
                .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                .background(alignment: .center) {
                    if tracking {
                        Circle().fill(TodoChrome.accent.opacity(0.35)).frame(width: 48, height: 48)
                    }
                }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .help(loop.start)
    }

    // MARK: Side nav

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                Button { withAnimation(.easeOut(duration: 0.2)) { service.sideCompact.toggle() } } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 13))
                        .foregroundStyle(TodoChrome.muted)
                        .frame(width: 30, height: 28)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(TodoChrome.separator))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if service.sideCompact { Spacer() }
            }
            .padding(.horizontal, 8)
            .frame(height: 48)
            .background(TodoDragHandle())

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    navLink(.today, "sun.max", loop.today)
                    navLink(.inbox, "tray", inboxName)
                        .modifier(projectDrop(service.document.inbox?.id))
                    navLink(.planner, "calendar", loop.planner)
                    navLink(.schedule, "clock", loop.schedule)
                    navSeparator
                    group(loop.projects, open: $projectsOpen) { service.addProject() }
                    if projectsOpen || service.sideCompact {
                        ForEach(TodoLibrary.projectTree(service.document), id: \.project.id) { row in
                            projectLink(row.project, depth: row.depth)
                        }
                    }
                    navSeparator
                    group(loop.tags, open: $tagsOpen) { service.addTag(named: loop.newTag, to: nil) }
                    if tagsOpen || service.sideCompact {
                        ForEach(service.document.tags) { tag in
                            navLink(.tag(tag.id), "number", tag.name, tint: TodoChrome.color(tag.color))
                                .contextMenu {
                                    Button(text.deleteAction, role: .destructive) { service.requestDeleteTag(tag.id) }
                                }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }
        }
        .frame(width: service.sideCompact ? 56 : 260)
    }

    private var navSeparator: some View {
        TodoChrome.separator.frame(height: TodoChrome.line).padding(.horizontal, 8).padding(.vertical, 12)
    }

    private func navRow(selected: Bool, hovering: Bool) -> some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(selected ? brand.opacity(0.18) : hovering ? TodoChrome.hover : .clear)
    }

    private func navLink(_ screen: TodoScreen, _ symbol: String, _ title: String, tint: Color? = nil) -> some View {
        let selected = service.screen == screen
        return Hovering { hovering in
            Button { service.showScreen(screen) } label: {
                HStack(spacing: 16) {
                    Image(systemName: symbol)
                        .font(.system(size: 15))
                        .foregroundStyle(tint ?? (selected ? TodoChrome.inkStrong : TodoChrome.muted))
                        .frame(width: 20)
                    if !service.sideCompact {
                        Text(title)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .font(.system(size: 14))
                .foregroundStyle(selected || hovering ? TodoChrome.inkStrong : TodoChrome.navText)
                .padding(.horizontal, service.sideCompact ? 0 : 12)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: service.sideCompact ? .center : .leading)
                .background(navRow(selected: selected, hovering: hovering))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(service.sideCompact ? title : "")
        }
    }

    private func projectDrop(_ projectID: UUID?) -> TodoProjectDropTarget {
        TodoProjectDropTarget(projectID: projectID, target: $dropProjectID, tint: TodoChrome.project)
    }

    private func group(_ title: String, open: Binding<Bool>, add: @escaping () -> Void) -> some View {
        Hovering { hovering in
            HStack(spacing: 16) {
                Button { withAnimation(.easeOut(duration: 0.18)) { open.wrappedValue.toggle() } } label: {
                    HStack(spacing: 16) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .rotationEffect(.degrees(open.wrappedValue ? 90 : 0))
                            .frame(width: 20)
                        if !service.sideCompact {
                            Text(title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .font(.system(size: 14))
                    .foregroundStyle(hovering ? TodoChrome.inkStrong : TodoChrome.navText)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if !service.sideCompact {
                    Button(action: add) {
                        Image(systemName: "plus").font(.system(size: 13))
                    }
                    .buttonStyle(TodoIconButton(size: 28))
                    .opacity(hovering ? 1 : 0)
                }
            }
            .padding(.leading, service.sideCompact ? 0 : 12)
            .padding(.trailing, 2)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: service.sideCompact ? .center : .leading)
            .background(navRow(selected: false, hovering: hovering))
        }
    }

    private func projectLink(_ project: TodoProject, depth: Int) -> some View {
        let selected = service.screen == .project(project.id)
        return Hovering { hovering in
            HStack(spacing: 16) {
                Image(systemName: "folder")
                    .font(.system(size: 14))
                    .foregroundStyle(TodoChrome.project)
                    .frame(width: 20)
                if !service.sideCompact {
                    if service.renamingProjectID == project.id {
                        TextField(text.newProject, text: $service.renameText)
                            .textFieldStyle(.plain)
                            .onSubmit(service.commitRename)
                    } else {
                        Text(project.name).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .font(.system(size: 14))
            .foregroundStyle(selected || hovering ? TodoChrome.inkStrong : TodoChrome.navText)
            .padding(.leading, service.sideCompact ? 0 : CGFloat(12 + depth * 16))
            .padding(.trailing, 12)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: service.sideCompact ? .center : .leading)
            .background(navRow(selected: selected, hovering: hovering))
            .contentShape(Rectangle())
            .modifier(projectDrop(project.id))
            .onTapGesture { service.showScreen(.project(project.id)) }
            .help(service.sideCompact ? project.name : "")
            .contextMenu {
                Button(text.addChild) { service.addProject(parentID: project.id) }
                Button(loop.rename) { service.beginRename(project.id) }
                Button(text.deleteAction, role: .destructive) { service.requestDeleteProject(project.id) }
            }
        }
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        switch service.screen {
        case .planner:
            TodoPlannerView(loop: loop, han: han)
        case .schedule:
            TodoScheduleView(loop: loop, han: han)
        default:
            if let page = service.screen.page {
                TodoWorkView(page: page, loop: loop, text: text, han: han, brand: brand)
            }
        }
    }

    private var brand: Color {
        switch service.screen {
        case .today, .planner, .schedule: return TodoChrome.today
        case .inbox, .project: return TodoChrome.project
        case .tag(let id):
            return service.document.tags.first { $0.id == id }.map { TodoChrome.color($0.color) } ?? TodoChrome.today
        }
    }

    private var screenTitle: String {
        switch service.screen {
        case .today: return loop.today
        case .inbox: return inboxName
        case .planner: return loop.planner
        case .schedule: return loop.schedule
        case .project(let id):
            guard let project = TodoLibrary.project(service.document, id: id) else { return loop.projects }
            return TodoLibrary.displayName(project, rootName: inboxName)
        case .tag(let id):
            return service.document.tags.first { $0.id == id }.map { "#" + $0.name } ?? loop.tags
        }
    }

    private var inboxName: String {
        guard let inbox = service.document.inbox else { return text.rootName }
        return TodoLibrary.displayName(inbox, rootName: text.rootName)
    }

    private var alertPresented: Binding<Bool> {
        Binding(get: { service.pendingDelete != nil }, set: { if !$0 { service.cancelPendingDelete() } })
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
            return String(format: text.deleteItemMessageFormat, service.item(id)?.title ?? "")
        case .project(let id):
            return String(format: text.deleteProjectMessageFormat, TodoLibrary.project(service.document, id: id)?.name ?? "")
        case .tag(let id):
            return String(format: text.deleteItemMessageFormat, service.document.tags.first { $0.id == id }?.name ?? "")
        case nil:
            return ""
        }
    }
}

/// Lets a task dragged from any list land on a sidebar project, which moves it there.
struct TodoProjectDropTarget: ViewModifier {
    @ObservedObject private var service = TodoService.shared
    var projectID: UUID?
    @Binding var target: UUID?
    var tint: Color

    func body(content: Content) -> some View {
        let targeted = projectID != nil && target == projectID
        content
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .fill(tint.opacity(targeted ? 0.14 : 0))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(tint.opacity(targeted ? 0.8 : 0), lineWidth: 1.5))
                    .allowsHitTesting(false)
            }
            .scaleEffect(targeted ? 1.02 : 1)
            .animation(TodoMotion.hover, value: targeted)
            .onDrop(of: [.plainText], isTargeted: Binding(
                get: { targeted },
                set: { inside in
                    if inside { target = projectID } else if target == projectID { target = nil }
                })) { providers in
                guard let projectID else { return false }
                return TodoChrome.acceptDrop(providers) { id in
                    withAnimation(TodoMotion.standard) { service.changeProject(id, projectID) }
                }
            }
    }
}

struct TodoCaptureView: View {
    @ObservedObject private var service = TodoService.shared
    var loop: TodoLoopStrings
    var han: Bool
    var brand: Color
    @FocusState private var focused: Bool
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.12).onTapGesture { service.cancelCapture() }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "plus").foregroundStyle(TodoChrome.muted)
                    TextField(loop.placeholder, text: $service.captureText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .focused($focused)
                        .onSubmit(service.submitCapture)
                    Button(loop.add, action: service.submitCapture)
                        .buttonStyle(TodoFilledButton(tint: brand))
                        .keyboardShortcut(.defaultAction)
                }
                let parsed = TodoLibrary.parseCapture(service.captureText, today: service.clock)
                if parsed.projectName != nil || !parsed.tagNames.isEmpty || parsed.dueDay != nil || parsed.estimate > 0 {
                    HStack(spacing: 6) {
                        if let project = parsed.projectName { chip("folder", project, TodoChrome.project) }
                        ForEach(parsed.tagNames, id: \.self) { chip("number", $0, TodoChrome.muted) }
                        if let day = parsed.dueDay {
                            chip("calendar", day + (parsed.dueMinute.map { " " + TodoChrome.clock($0) } ?? ""), TodoChrome.muted)
                        }
                        if parsed.estimate > 0 {
                            chip("hourglass", TodoChrome.duration(parsed.estimate, han: han), TodoChrome.muted)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 640)
            .background(RoundedRectangle(cornerRadius: 8).fill(TodoChrome.raised))
            .shadow(color: .black.opacity(0.24), radius: 16, y: 6)
            .animation(TodoMotion.standard, value: chipsShown)
            .offset(y: shown ? 0 : -16)
            .padding(.top, 72)
            .padding(.horizontal, 40)
        }
        .onAppear {
            focused = true
            withAnimation(TodoMotion.enter) { shown = true }
        }
    }

    private var chipsShown: Bool {
        let parsed = TodoLibrary.parseCapture(service.captureText, today: service.clock)
        return parsed.projectName != nil || !parsed.tagNames.isEmpty || parsed.dueDay != nil || parsed.estimate > 0
    }

    private func chip(_ symbol: String, _ value: String, _ tint: Color) -> some View {
        Label(value, systemImage: symbol)
            .font(.system(size: 12))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(Capsule().fill(TodoChrome.inputBackground))
    }
}

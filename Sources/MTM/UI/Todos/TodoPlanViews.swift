// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI
import UniformTypeIdentifiers

struct TodoPlannerView: View {
    @ObservedObject private var service = TodoService.shared
    var loop: TodoLoopStrings
    var han: Bool
    @State private var targetDay: String?
    @Namespace private var cards

    var body: some View {
        let today = service.today
        let days = (0..<7).compactMap { TodoLibrary.shifting(today, by: $0) }
        let overdue = TodoLibrary.overdue(service.document, today: today)
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 16) {
                if !overdue.isEmpty {
                    column(title: loop.overdue, subtitle: nil, day: nil, items: overdue, warn: true)
                }
                ForEach(days, id: \.self) { day in
                    column(title: weekday(day, today: today), subtitle: TodoPlannerView.shortDate(day),
                           day: day, items: columnItems(day, today: today), warn: false)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(TodoMotion.standard, value: service.document.items.map { "\($0.id)\($0.dueDay ?? "")\($0.pinnedToToday)" })
        .animation(TodoMotion.hover, value: targetDay)
    }

    private func columnItems(_ day: String, today: String) -> [TodoItem] {
        var items = TodoLibrary.planned(on: day, service.document)
        guard day == today else { return items }
        let known = Set(items.map(\.id))
        let pinned = service.document.items.filter {
            $0.parentID == nil && !$0.isCompleted && $0.pinnedToToday && $0.dueDay == nil && !known.contains($0.id)
        }.sorted { $0.order < $1.order }
        items.append(contentsOf: pinned)
        return items
    }

    private func column(title: String, subtitle: String?, day: String?, items: [TodoItem], warn: Bool) -> some View {
        let isToday = day == service.today
        let targeted = day != nil && targetDay == day
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                    .font(.system(size: 15, weight: isToday ? .semibold : .medium))
                    .foregroundStyle(warn ? Color.red : isToday ? TodoChrome.today : TodoChrome.inkStrong)
                if let subtitle {
                    Text(subtitle).font(.system(size: 13)).foregroundStyle(TodoChrome.muted)
                }
                Spacer()
                Text(TodoChrome.duration(TodoLibrary.estimateTotal(items), han: han))
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(TodoChrome.muted)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 10)
            .overlay(alignment: .bottom) {
                (isToday ? TodoChrome.today : TodoChrome.separator).frame(height: isToday ? 2 : TodoChrome.line)
            }
            VStack(spacing: 8) {
                ForEach(items) { item in card(item) }
            }
            .padding(.top, 12)
            Spacer(minLength: 40)
        }
        .padding(8)
        .frame(width: 240, alignment: .topLeading)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 8).fill(targeted ? TodoChrome.today.opacity(0.08) : .clear))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(targeted ? TodoChrome.today.opacity(0.6) : .clear, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
        .onDrop(of: [.plainText], isTargeted: Binding(get: { targeted }, set: { targetDay = $0 ? day : (targetDay == day ? nil : targetDay) })) { providers in
            guard let day else { return false }
            return TodoChrome.acceptDrop(providers) { service.plan($0, day: day) }
        }
    }

    private func card(_ item: TodoItem) -> some View {
        Hovering { hovering in
            HStack(spacing: 8) {
                TodoChrome.project.frame(width: 3)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.system(size: 13))
                        .foregroundStyle(TodoChrome.ink)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if item.estimate > 0 || item.dueMinute != nil {
                        HStack(spacing: 8) {
                            if let minute = item.dueMinute { Label(TodoChrome.clock(minute), systemImage: "clock") }
                            if item.estimate > 0 { Label(TodoChrome.duration(item.estimate, han: han), systemImage: "hourglass") }
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(TodoChrome.muted)
                    }
                }
                .padding(.vertical, 8)
                .padding(.trailing, 8)
            }
            .background(TodoChrome.card)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .shadow(color: TodoChrome.taskShadow, radius: hovering ? 6 : 2, y: hovering ? 2 : 1)
            .overlay {
                if service.detailID == item.id {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(TodoChrome.today, lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { service.openDetail(item.id) }
            .modifier(TodoTaskDrag(id: item.id))
        }
        .matchedGeometryEffect(id: item.id, in: cards)
        .transition(.opacity)
    }

    private func weekday(_ day: String, today: String) -> String {
        if day == today { return loop.today }
        if day == TodoLibrary.shifting(today, by: 1) { return loop.tomorrow }
        guard let date = TodoPlannerView.parse(day) else { return day }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: L10n.shared.language.rawValue)
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        return formatter.string(from: date)
    }

    static func shortDate(_ day: String) -> String {
        guard let date = parse(day) else { return day }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: L10n.shared.language.rawValue)
        formatter.setLocalizedDateFormatFromTemplate("Md")
        return formatter.string(from: date)
    }

    static func longDate(_ day: String) -> String {
        guard let date = parse(day) else { return day }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: L10n.shared.language.rawValue)
        formatter.setLocalizedDateFormatFromTemplate("yMMMdEEE")
        return formatter.string(from: date)
    }

    static func parse(_ day: String) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: day)
    }
}

struct TodoScheduleView: View {
    @ObservedObject private var service = TodoService.shared
    var loop: TodoLoopStrings
    var han: Bool
    @State private var targetHour: Int?

    private let hourHeight: CGFloat = 56

    var body: some View {
        let day = service.scheduleDay.isEmpty ? service.today : service.scheduleDay
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button { service.shiftSchedule(by: -1) } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(TodoIconButton(size: 32))
                Button { service.shiftSchedule(by: 1) } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(TodoIconButton(size: 32))
                Text(TodoPlannerView.longDate(day))
                    .font(.system(size: 15, weight: .medium))
                    .padding(.leading, 6)
                Spacer()
                Button(loop.today) { service.scheduleDay = service.today }
                    .buttonStyle(TodoStrokedButton(tint: TodoChrome.today))
                    .disabled(day == service.today)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            unscheduled(day)
            TodoChrome.separator.frame(height: TodoChrome.line)
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(0..<24, id: \.self) { hour in
                            hourRow(hour, day: day).id(hour)
                        }
                    }
                    .padding(.bottom, 16)
                }
                .onAppear { reader.scrollTo(8, anchor: .top) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(TodoMotion.standard, value: service.document.items.map { "\($0.id)\($0.dueDay ?? "")\($0.dueMinute ?? -1)" })
        .animation(TodoMotion.hover, value: targetHour)
        .onAppear { if service.scheduleDay.isEmpty { service.scheduleDay = service.today } }
    }

    private func unscheduled(_ day: String) -> some View {
        let items = TodoLibrary.unscheduled(on: day, service.document)
        return HStack(alignment: .center, spacing: 8) {
            Text(loop.unscheduled)
                .font(.system(size: 12))
                .foregroundStyle(TodoChrome.muted)
            if items.isEmpty {
                Text("—").foregroundStyle(TodoChrome.muted)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(items) { item in
                        Text(item.title)
                            .font(.system(size: 12))
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(RoundedRectangle(cornerRadius: 4).fill(TodoChrome.card))
                            .shadow(color: TodoChrome.taskShadow, radius: 2, y: 1)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                            .onTapGesture { service.openDetail(item.id) }
                            .modifier(TodoTaskDrag(id: item.id))
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private func hourRow(_ hour: Int, day: String) -> some View {
        let blocks = TodoLibrary.scheduled(on: day, service.document).filter { ($0.dueMinute ?? 0) / 60 == hour }
        let isNow = day == service.today && Calendar.current.component(.hour, from: service.clock) == hour
        return HStack(alignment: .top, spacing: 12) {
            Text(TodoChrome.hourLabel(hour))
                .font(.system(size: 11))
                .monospacedDigit()
                .foregroundStyle(isNow ? Color.red : TodoChrome.muted)
                .frame(width: 44, alignment: .trailing)
                .offset(y: -7)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(blocks) { item in block(item) }
            }
            .frame(maxWidth: .infinity, minHeight: hourHeight, alignment: .topLeading)
            .padding(.vertical, 2)
            .overlay(alignment: .top) { TodoChrome.divider.frame(height: TodoChrome.line) }
            .background(targetHour == hour ? TodoChrome.today.opacity(0.1) : .clear)
        }
        .padding(.horizontal, 20)
        .contentShape(Rectangle())
        .onDrop(of: [.plainText], isTargeted: Binding(get: { targetHour == hour },
                                                      set: { targetHour = $0 ? hour : (targetHour == hour ? nil : targetHour) })) { providers in
            TodoChrome.acceptDrop(providers) { service.schedule($0, day: day, minute: hour * 60) }
        }
    }

    private func block(_ item: TodoItem) -> some View {
        let minutes = item.estimate > 0 ? item.estimate / 60 : 30
        return VStack(alignment: .leading, spacing: 2) {
            Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(2)
            Text(subtitle(item)).font(.system(size: 11)).opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: max(28, min(CGFloat(minutes) / 60 * hourHeight, hourHeight * 3) - 4), alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 4).fill(TodoChrome.project))
        .overlay {
            if service.detailID == item.id {
                RoundedRectangle(cornerRadius: 4).strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { service.openDetail(item.id) }
        .modifier(TodoTaskDrag(id: item.id))
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    private func subtitle(_ item: TodoItem) -> String {
        let start = item.dueMinute.map(TodoChrome.clock) ?? ""
        let length = TodoChrome.duration(item.estimate > 0 ? item.estimate : 30 * 60, han: han)
        return "\(start) · \(length)"
    }
}

struct TodoFocusView: View {
    @ObservedObject private var service = TodoService.shared
    var loop: TodoLoopStrings
    var han: Bool

    var body: some View {
        let run = service.focus
        let title = run.flatMap { service.item($0.taskID)?.title } ?? ""
        let onBreak = run?.phase == .breakTime
        let total = onBreak ? TodoDocument.focusBreak : TodoDocument.focusWork
        let shown = run?.shown(at: service.clock) ?? 0
        let tint = onBreak ? TodoChrome.project : TodoChrome.today
        ZStack(alignment: .topTrailing) {
            TodoChrome.canvas
            VStack(spacing: 28) {
                Spacer()
                VStack(spacing: 6) {
                    Text(onBreak ? loop.onBreak : loop.focus)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(TodoChrome.muted)
                    Text(onBreak ? "" : title)
                        .font(.system(size: 20, weight: .medium))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .frame(maxWidth: 480)
                }
                ZStack {
                    Circle().stroke(TodoChrome.divider, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(1, shown / total))))
                        .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: shown)
                    Text(TodoChrome.clockRemaining(shown))
                        .font(.system(size: 64, weight: .thin))
                        .monospacedDigit()
                        .foregroundStyle(TodoChrome.inkStrong)
                }
                .frame(width: 260, height: 260)
                HStack(spacing: 16) {
                    if onBreak {
                        Button(loop.skip) { service.skipBreak() }
                            .buttonStyle(TodoStrokedButton(tint: tint))
                    } else {
                        Button { run?.paused == true ? service.resumeFocus() : service.pauseFocus() } label: {
                            Image(systemName: run?.paused == true ? "play.fill" : "pause.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 56, height: 56)
                                .background(Circle().fill(tint))
                                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        }
                        .buttonStyle(.plain)
                        .help(run?.paused == true ? loop.resume : loop.pause)
                        Button { service.completeFocus() } label: {
                            Label(loop.complete, systemImage: "checkmark")
                        }
                        .buttonStyle(TodoStrokedButton(tint: tint))
                    }
                }
                Spacer()
            }
            .frame(maxWidth: .infinity)
            Button { service.closeFocus() } label: { Image(systemName: "xmark") }
                .buttonStyle(TodoIconButton())
                .padding(16)
        }
    }
}

struct TodoFinishView: View {
    @ObservedObject private var service = TodoService.shared
    var loop: TodoLoopStrings
    var text: TodoFeatureStrings
    var han: Bool
    var brand: Color

    var body: some View {
        let summary = TodoLibrary.summary(service.document, today: service.today, now: service.clock)
        ZStack {
            TodoChrome.scrim.onTapGesture { service.cancelFinish() }
            VStack(alignment: .leading, spacing: 0) {
                Text(loop.summaryTitle)
                    .font(.system(size: 20, weight: .medium))
                    .padding(.bottom, 16)
                HStack(spacing: 0) {
                    stat(loop.schedule, range(summary))
                    stat(loop.done, "\(summary.completed) / \(summary.completed + summary.remaining)")
                }
                HStack(spacing: 0) {
                    stat(loop.spent, "\(TodoChrome.duration(summary.spent, han: han)) / \(TodoChrome.duration(summary.estimate, han: han))")
                    stat(loop.focus, "\(summary.focusCount) · \(TodoChrome.duration(summary.focusSeconds, han: han))")
                }
                if !summary.leftovers.isEmpty {
                    Text(loop.moveTomorrow)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TodoChrome.muted)
                        .padding(.top, 16)
                        .padding(.bottom, 6)
                    VStack(spacing: 0) {
                        ForEach(summary.leftovers, id: \.self) { id in
                            if let item = service.item(id) {
                                Button { service.toggleFinish(id) } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: service.finishSelection.contains(id) ? "checkmark.square.fill" : "square")
                                            .foregroundStyle(service.finishSelection.contains(id) ? brand : TodoChrome.muted)
                                        Text(item.title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .font(.system(size: 14))
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .overlay(alignment: .top) { TodoChrome.divider.frame(height: TodoChrome.line) }
                            }
                        }
                    }
                }
                HStack(spacing: 8) {
                    Spacer()
                    Button(text.cancel) { service.cancelFinish() }
                        .buttonStyle(TodoStrokedButton())
                    Button(loop.confirm) { service.confirmFinish() }
                        .buttonStyle(TodoFilledButton(tint: brand))
                }
                .padding(.top, 20)
            }
            .padding(24)
            .frame(width: 440)
            .background(RoundedRectangle(cornerRadius: 12).fill(TodoChrome.raised))
            .shadow(color: .black.opacity(0.24), radius: 20, y: 8)
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 12)).foregroundStyle(TodoChrome.muted)
            Text(value).font(.system(size: 16, weight: .medium)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }

    private func range(_ summary: TodoDaySummary) -> String {
        let start = service.finishStart ?? summary.start
        let end = service.finishEnd ?? summary.end
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let left = start.map { formatter.string(from: $0) } ?? "—"
        let right = end.map { formatter.string(from: $0) } ?? "—"
        return "\(left) – \(right)"
    }
}

private extension TodoChrome {
    static func clockRemaining(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

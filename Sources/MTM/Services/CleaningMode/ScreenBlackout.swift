// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Which displays are covered, and what one request does to that set.
/// The windows, the hotkey and the secure-input check sit outside this type,
/// so a test can walk the rules without a screen or a keyboard.
enum ScreenBlackout {
    enum Command<Screen: Hashable>: Equatable {
        /// The settings button or the shortcut. Covers every screen in the
        /// set. A screen that is already covered stays as it is.
        case trigger(screens: Set<Screen>)
        /// A click on one cover. Other covers stay up.
        case click(Screen)
        /// A display was connected or unplugged. Covered screens that are
        /// gone come down. A new screen stays clear until the next trigger.
        case reconcile(present: Set<Screen>)
        case keyDown
        case mouseMove
        /// Uninstall, quit, the lock screen, or a session that is already
        /// asking for a password.
        case forceDismiss
    }

    struct Change<Screen: Hashable>: Equatable {
        var added: Set<Screen> = []
        var removed: Set<Screen> = []
        var isEmpty: Bool { added.isEmpty && removed.isEmpty }
    }

    /// `blocked` is a password field or the lock screen. A trigger adds
    /// nothing while that is true. A cover that is already up is removed by
    /// `forceDismiss`, not by refusing the trigger here.
    static func step<Screen: Hashable>(
        covered: Set<Screen>,
        command: Command<Screen>,
        blocked: Bool
    ) -> (covered: Set<Screen>, change: Change<Screen>) {
        switch command {
        case .trigger(let screens):
            guard !blocked else { return (covered, Change()) }
            let added = screens.subtracting(covered)
            guard !added.isEmpty else { return (covered, Change()) }
            return (covered.union(added), Change(added: added))
        case .click(let screen):
            guard covered.contains(screen) else { return (covered, Change()) }
            var next = covered
            next.remove(screen)
            return (next, Change(removed: [screen]))
        case .reconcile(let present):
            let removed = covered.subtracting(present)
            guard !removed.isEmpty else { return (covered, Change()) }
            return (covered.intersection(present), Change(removed: removed))
        case .keyDown, .mouseMove:
            return (covered, Change())
        case .forceDismiss:
            guard !covered.isEmpty else { return (covered, Change()) }
            return ([], Change(removed: covered))
        }
    }

    /// Keys are discarded only when every connected display is covered. One
    /// clear display has to keep receiving what the person types.
    static func swallowsKeys<Screen: Hashable>(covered: Set<Screen>, present: Set<Screen>) -> Bool {
        !present.isEmpty && covered.isSuperset(of: present)
    }
}

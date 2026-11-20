// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Whether the temporary black cover is up, and what one request does to it.
/// The windows, the hotkey and the secure-input check sit outside this type,
/// so a test can walk the rules without a screen or a keyboard.
enum ScreenBlackout {
    enum Phase: Equatable {
        case hidden
        case shown
    }

    enum Command: Equatable {
        /// The settings button. A second press while the cover is up does nothing.
        case button
        /// The shortcut. Pressing it again lifts the cover.
        case shortcut
        case keyDown
        case mouseDown
        case mouseMove
        /// Uninstall, quit, or a session that is already asking for a password.
        case forceDismiss
    }

    enum Change: Equatable {
        case none
        case show
        case dismiss
    }

    /// `blocked` is a password field or the lock screen. The cover never goes
    /// up over either. A cover that is already up still lifts.
    static func step(phase: Phase, command: Command, blocked: Bool) -> (phase: Phase, change: Change) {
        switch command {
        case .button:
            guard phase == .hidden, !blocked else { return (phase, .none) }
            return (.shown, .show)
        case .shortcut:
            if phase == .shown { return (.hidden, .dismiss) }
            guard !blocked else { return (.hidden, .none) }
            return (.shown, .show)
        case .keyDown, .mouseDown:
            guard phase == .shown else { return (phase, .none) }
            return (.hidden, .dismiss)
        case .mouseMove:
            return (phase, .none)
        case .forceDismiss:
            guard phase == .shown else { return (.hidden, .none) }
            return (.hidden, .dismiss)
        }
    }
}

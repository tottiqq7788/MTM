// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Decides what to do with the Dock’s hover delay. It never reads the Dock
/// or restarts it: the caller supplies the current delay and reports whether
/// a write or a restart worked.
/// The preview service calls this when it lets go of the Dock. The app
/// service installs the real follow-up; tests leave it empty.
enum DockPopupRestrictFollowUp {
    static var notePreviewEnded: () -> Void = {}
}

enum DockPopupRestrict {
    /// Long enough that resting the pointer on the screen edge does not
    /// reveal an auto-hidden Dock.
    static let restrictedDelay = 1000.0

    enum Delay: Equatable {
        /// The Dock preference was absent, so restoring it removes the key.
        case absent
        case seconds(Double)
    }

    struct Memory: Equatable {
        var enabled = false
        /// The delay to put back. Nil means nothing is waiting to be restored.
        var backup: Delay? = nil
        /// A preview is holding the Dock on screen, so the restart waits.
        var pendingRestart = false
    }

    struct World: Equatable {
        var autohide = false
        var delay: Delay = .absent
        var previewHolding = false
        var writeOK = true
        var restartOK = true
    }

    enum Command: Equatable {
        case turnOn
        case turnOff
        case launch
        case quit
        case previewReleased
    }

    enum Effect: Equatable {
        case write(Delay)
        case restart
    }

    enum Failure: Equatable {
        case autohideRequired
        case writeFailed
        case restartFailed
    }

    struct Step: Equatable {
        var memory: Memory
        var effects: [Effect] = []
        var failure: Failure? = nil
    }

    static func apply(_ memory: Memory, world: World, command: Command) -> Step {
        switch command {
        case .turnOn:
            return turnOn(memory, world)
        case .turnOff:
            return turnOff(memory, world)
        case .launch:
            if !memory.enabled {
                return memory.backup == nil
                    ? Step(memory: memory)
                    : turnOff(memory, world)
            }
            return reapply(memory, world, snapOffOnFailure: true)
        case .quit:
            guard memory.enabled, memory.backup != nil else {
                return memory.backup == nil
                    ? Step(memory: memory)
                    : turnOff(memory, world)
            }
            return restore(memory, world, keepEnabled: true, keepBackup: true)
        case .previewReleased:
            guard memory.pendingRestart else { return Step(memory: memory) }
            if memory.enabled {
                guard world.autohide else {
                    return Step(memory: Memory(enabled: true, backup: memory.backup, pendingRestart: false))
                }
                return reapply(memory, world, snapOffOnFailure: true)
            }
            return turnOff(memory, world)
        }
    }

    private static var restricted: Delay { .seconds(restrictedDelay) }

    private static func turnOn(_ memory: Memory, _ world: World) -> Step {
        guard world.autohide else {
            return Step(memory: memory, failure: .autohideRequired)
        }
        let remembered = memory.backup ?? world.delay
        guard world.writeOK else {
            return Step(memory: memory, failure: .writeFailed)
        }
        if world.previewHolding {
            return Step(memory: Memory(enabled: true, backup: remembered, pendingRestart: true),
                        effects: [.write(restricted)])
        }
        guard world.restartOK else {
            return Step(memory: Memory(enabled: false, backup: nil, pendingRestart: false),
                        effects: [.write(restricted), .write(remembered)],
                        failure: .restartFailed)
        }
        return Step(memory: Memory(enabled: true, backup: remembered, pendingRestart: false),
                    effects: [.write(restricted), .restart])
    }

    private static func turnOff(_ memory: Memory, _ world: World) -> Step {
        guard let backup = memory.backup else {
            return Step(memory: Memory(enabled: false, backup: nil, pendingRestart: false))
        }
        guard world.writeOK else {
            return Step(memory: Memory(enabled: false, backup: backup, pendingRestart: true),
                        failure: .writeFailed)
        }
        if world.previewHolding {
            return Step(memory: Memory(enabled: false, backup: backup, pendingRestart: true),
                        effects: [.write(backup)])
        }
        guard world.restartOK else {
            return Step(memory: Memory(enabled: false, backup: backup, pendingRestart: true),
                        effects: [.write(backup)],
                        failure: .restartFailed)
        }
        return Step(memory: Memory(enabled: false, backup: nil, pendingRestart: false),
                    effects: [.write(backup), .restart])
    }

    /// Puts the long delay back while the switch stays on. A failed restart
    /// puts the saved delay back and turns the switch off when asked.
    private static func reapply(_ memory: Memory, _ world: World, snapOffOnFailure: Bool) -> Step {
        guard world.autohide else {
            return Step(memory: Memory(enabled: true, backup: memory.backup, pendingRestart: false))
        }
        var backup = memory.backup
        if backup == nil, world.delay != restricted {
            backup = world.delay
        }
        let writesRestricted = world.delay != restricted
        guard world.writeOK || !writesRestricted else {
            return Step(memory: memory, failure: .writeFailed)
        }
        if world.previewHolding {
            return Step(memory: Memory(enabled: true, backup: backup, pendingRestart: true),
                        effects: writesRestricted ? [.write(restricted)] : [])
        }
        guard world.restartOK else {
            guard snapOffOnFailure else {
                return Step(memory: Memory(enabled: true, backup: backup, pendingRestart: true),
                            effects: writesRestricted ? [.write(restricted)] : [],
                            failure: .restartFailed)
            }
            return Step(memory: Memory(enabled: false, backup: nil, pendingRestart: false),
                        effects: backup.map { [.write($0)] } ?? [],
                        failure: .restartFailed)
        }
        var effects: [Effect] = []
        if writesRestricted { effects.append(.write(restricted)) }
        effects.append(.restart)
        return Step(memory: Memory(enabled: true, backup: backup, pendingRestart: false),
                    effects: effects)
    }

    /// Writes the saved delay and restarts, leaving the switch and the backup
    /// in place so the next launch can restrict again.
    private static func restore(_ memory: Memory, _ world: World,
                                keepEnabled: Bool, keepBackup: Bool) -> Step {
        guard let backup = memory.backup else {
            return Step(memory: Memory(enabled: keepEnabled, backup: nil, pendingRestart: false))
        }
        guard world.writeOK else {
            return Step(memory: Memory(enabled: keepEnabled, backup: backup, pendingRestart: true),
                        failure: .writeFailed)
        }
        if world.previewHolding {
            return Step(memory: Memory(enabled: keepEnabled, backup: backup, pendingRestart: true),
                        effects: [.write(backup)])
        }
        guard world.restartOK else {
            return Step(memory: Memory(enabled: keepEnabled, backup: backup, pendingRestart: true),
                        effects: [.write(backup)],
                        failure: .restartFailed)
        }
        return Step(memory: Memory(enabled: keepEnabled,
                                   backup: keepBackup ? backup : nil,
                                   pendingRestart: false),
                    effects: [.write(backup), .restart])
    }
}

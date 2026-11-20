// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Reads and writes the Dock’s hover delay, then restarts the Dock so it
/// notices. The decision of when to do that lives in `DockPopupRestrict`.
struct DockPopupSystem {
    var readAutohide: () -> Bool
    var readDelay: () -> DockPopupRestrict.Delay
    var writeDelay: (DockPopupRestrict.Delay) -> Bool
    var restartDock: () -> Bool
    var previewHolding: () -> Bool
}

extension DockPopupSystem {
    static let live = DockPopupSystem(
        readAutohide: { DockPopupPreferences.autohide },
        readDelay: { DockPopupPreferences.delay },
        writeDelay: { DockPopupPreferences.write($0) },
        restartDock: {
            let status = Shell.run("/usr/bin/killall", ["Dock"]).status
            // No Dock process still counts: launchd starts it when one is killed,
            // and a missing one will read the preference on its next start.
            return status == 0 || status == 1
        },
        previewHolding: { DockPreviewService.isHoldingDockAutohide }
    )
}

enum DockPopupPreferences {
    private static let domain = "com.apple.dock" as CFString
    private static let autohideKey = "autohide" as CFString
    private static let delayKey = "autohide-delay" as CFString

    static var autohide: Bool {
        (copy(autohideKey) as? NSNumber)?.boolValue ?? false
    }

    static var delay: DockPopupRestrict.Delay {
        guard let number = copy(delayKey) as? NSNumber else { return .absent }
        return .seconds(number.doubleValue)
    }

    static func write(_ delay: DockPopupRestrict.Delay) -> Bool {
        let value: CFPropertyList?
        switch delay {
        case .absent:
            value = nil
        case .seconds(let seconds):
            value = NSNumber(value: seconds)
        }
        CFPreferencesSetValue(delayKey, value, domain,
                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    private static func copy(_ key: CFString) -> CFTypeRef? {
        _ = CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return CFPreferencesCopyValue(key, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}

/// Keeps the Dock from popping out at the screen edge by stretching the
/// hover delay, and puts the old delay back on quit. The switch itself is
/// remembered. A Dock Preview that is holding the Dock on screen postpones
/// the restart until it lets go.
final class DockPopupRestrictService: ObservableObject {
    static let shared = DockPopupRestrictService()
    /// Quit restores the delay itself, so a preview ending on the way out
    /// must not restart the Dock a second time.
    static var suppressPreviewFollowUp = false

    @Published private(set) var isEnabled = false
    @Published private(set) var autohide = false
    @Published private(set) var failure: DockPopupRestrict.Failure?

    private var memory = DockPopupRestrict.Memory()
    private let system: DockPopupSystem
    private let defaults: UserDefaults

    private init() {
        system = .live
        defaults = .standard
        load()
        autohide = system.readAutohide()
        isEnabled = defaults.bool(forKey: DefaultsKey.dockPopupRestrictEnabled)
        DockPopupRestrictFollowUp.notePreviewEnded = {
            DockPopupRestrictService.shared.notePreviewEnded()
        }
    }

    /// A crash can leave the long delay behind with the switch off, or with
    /// the feature uninstalled. Put the saved delay back before anything else
    /// decides to restrict again.
    static func recoverIfNeeded() {
        let defaults = UserDefaults.standard
        let hasBackup = defaults.bool(forKey: DefaultsKey.dockPopupRestrictHasBackup)
        let available = AppFeature.dockPopupRestrict.isAvailable
        let enabled = defaults.bool(forKey: DefaultsKey.dockPopupRestrictEnabled)
        guard hasBackup, !available || !enabled else { return }
        shared.syncWithPreferences()
    }

    func setEnabled(_ enabled: Bool) {
        guard AppFeature.dockPopupRestrict.isAvailable else { return }
        defaults.set(enabled, forKey: DefaultsKey.dockPopupRestrictEnabled)
        if enabled {
            perform(.turnOn, writeSwitch: true)
        } else {
            perform(.turnOff, writeSwitch: true)
        }
    }

    func syncWithPreferences() {
        let available = AppFeature.dockPopupRestrict.isAvailable
        let wanted = available && defaults.bool(forKey: DefaultsKey.dockPopupRestrictEnabled)
        if !available {
            if memory.enabled || memory.backup != nil {
                perform(.turnOff, writeSwitch: false)
            } else {
                isEnabled = defaults.bool(forKey: DefaultsKey.dockPopupRestrictEnabled)
            }
            return
        }
        if wanted && !memory.enabled {
            perform(.turnOn, writeSwitch: true)
        } else if !wanted && (memory.enabled || memory.backup != nil) {
            perform(.turnOff, writeSwitch: true)
        } else if wanted {
            perform(.launch, writeSwitch: true)
        }
    }

    func prepareForTermination() {
        Self.suppressPreviewFollowUp = true
        guard memory.enabled || memory.backup != nil else { return }
        perform(.quit, writeSwitch: false)
    }

    func notePreviewEnded() {
        guard memory.pendingRestart, !Self.suppressPreviewFollowUp else { return }
        perform(.previewReleased, writeSwitch: AppFeature.dockPopupRestrict.isAvailable)
    }

    func refreshAutohide() {
        autohide = system.readAutohide()
    }

    private func load() {
        let available = AppFeature.dockPopupRestrict.isAvailable
        memory.enabled = available && defaults.bool(forKey: DefaultsKey.dockPopupRestrictEnabled)
        guard defaults.bool(forKey: DefaultsKey.dockPopupRestrictHasBackup) else { return }
        if defaults.bool(forKey: DefaultsKey.dockPopupRestrictBackupAbsent) {
            memory.backup = .absent
        } else {
            memory.backup = .seconds(defaults.double(forKey: DefaultsKey.dockPopupRestrictBackupDelay))
        }
    }

    private func perform(_ command: DockPopupRestrict.Command, writeSwitch: Bool) {
        let world = DockPopupRestrict.World(
            autohide: system.readAutohide(),
            delay: system.readDelay(),
            previewHolding: system.previewHolding(),
            writeOK: true,
            restartOK: true)
        let original = memory
        let planned = DockPopupRestrict.apply(original, world: world, command: command)
        if carryOut(planned, original: original, world: world, command: command, writeSwitch: writeSwitch) {
            commit(planned, writeSwitch: writeSwitch)
        }
    }

    /// Runs the planned writes. A failed write or restart is decided again
    /// from the memory we had before this step, then saved. Returns whether
    /// the caller still has to save the planned success.
    private func carryOut(_ planned: DockPopupRestrict.Step,
                          original: DockPopupRestrict.Memory,
                          world: DockPopupRestrict.World,
                          command: DockPopupRestrict.Command,
                          writeSwitch: Bool) -> Bool {
        for effect in planned.effects {
            switch effect {
            case .write(let delay):
                guard system.writeDelay(delay) else {
                    var failed = world
                    failed.writeOK = false
                    commit(DockPopupRestrict.apply(original, world: failed, command: command),
                           writeSwitch: writeSwitch)
                    return false
                }
            case .restart:
                commit(planned, writeSwitch: writeSwitch)
                guard system.restartDock() else {
                    var failedWorld = world
                    failedWorld.restartOK = false
                    let failed = DockPopupRestrict.apply(original, world: failedWorld, command: command)
                    if let restore = failed.effects.lastWrite {
                        _ = system.writeDelay(restore)
                    }
                    commit(failed, writeSwitch: writeSwitch)
                    return false
                }
                return false
            }
        }
        return true
    }

    private func commit(_ step: DockPopupRestrict.Step, writeSwitch: Bool) {
        memory = step.memory
        if let backup = memory.backup {
            defaults.set(true, forKey: DefaultsKey.dockPopupRestrictHasBackup)
            switch backup {
            case .absent:
                defaults.set(true, forKey: DefaultsKey.dockPopupRestrictBackupAbsent)
                defaults.set(0.0, forKey: DefaultsKey.dockPopupRestrictBackupDelay)
            case .seconds(let value):
                defaults.set(false, forKey: DefaultsKey.dockPopupRestrictBackupAbsent)
                defaults.set(value, forKey: DefaultsKey.dockPopupRestrictBackupDelay)
            }
        } else {
            defaults.set(false, forKey: DefaultsKey.dockPopupRestrictHasBackup)
            defaults.set(false, forKey: DefaultsKey.dockPopupRestrictBackupAbsent)
            defaults.set(0.0, forKey: DefaultsKey.dockPopupRestrictBackupDelay)
        }
        if writeSwitch {
            defaults.set(memory.enabled, forKey: DefaultsKey.dockPopupRestrictEnabled)
        }
        isEnabled = defaults.bool(forKey: DefaultsKey.dockPopupRestrictEnabled)
        autohide = system.readAutohide()
        failure = step.failure
    }
}

private extension Array where Element == DockPopupRestrict.Effect {
    var lastWrite: DockPopupRestrict.Delay? {
        var found: DockPopupRestrict.Delay?
        for effect in self {
            if case .write(let delay) = effect { found = delay }
        }
        return found
    }
}

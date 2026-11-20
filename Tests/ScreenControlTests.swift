// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum ScreenControlTests {
    static func run(_ suite: TestSuite) {
        blackout(suite)
        dock(suite)
        wiring(suite)
    }

    private static func blackout(_ suite: TestSuite) {
        func step(_ phase: ScreenBlackout.Phase, _ command: ScreenBlackout.Command, blocked: Bool = false)
            -> (phase: ScreenBlackout.Phase, change: ScreenBlackout.Change) {
            ScreenBlackout.step(phase: phase, command: command, blocked: blocked)
        }

        suite.expect(step(.hidden, .button) == (.shown, .show),
                     "the button covers the screen")
        suite.expect(step(.shown, .button) == (.shown, .none),
                     "pressing the button again while covered does nothing")
        suite.expect(step(.hidden, .button, blocked: true) == (.hidden, .none),
                     "a password prompt or the lock screen refuses the cover")
        suite.expect(step(.hidden, .shortcut) == (.shown, .show),
                     "the shortcut covers the screen")
        suite.expect(step(.shown, .shortcut) == (.hidden, .dismiss),
                     "the shortcut lifts a cover that is already up")
        suite.expect(step(.hidden, .shortcut, blocked: true) == (.hidden, .none),
                     "the shortcut does not cover a password prompt")
        suite.expect(step(.shown, .keyDown) == (.hidden, .dismiss)
                     && step(.shown, .mouseDown) == (.hidden, .dismiss),
                     "a key or a click lifts the cover")
        suite.expect(step(.shown, .mouseMove) == (.shown, .none)
                     && step(.hidden, .keyDown) == (.hidden, .none)
                     && step(.hidden, .mouseDown) == (.hidden, .none),
                     "moving the pointer does nothing, and a key does nothing before the cover is up")
        suite.expect(step(.shown, .forceDismiss) == (.hidden, .dismiss)
                     && step(.hidden, .forceDismiss) == (.hidden, .none),
                     "quit and uninstall lift the cover and are harmless when it is already down")
    }

    private static func dock(_ suite: TestSuite) {
        let original = DockPopupRestrict.Delay.seconds(0.4)
        let off = DockPopupRestrict.Memory()
        var world = DockPopupRestrict.World(autohide: false, delay: original)

        let refused = DockPopupRestrict.apply(off, world: world, command: .turnOn)
        suite.expect(refused.memory == off && refused.effects.isEmpty
                     && refused.failure == .autohideRequired,
                     "turning the limit on without auto-hide leaves the switch off")

        world.autohide = true
        let on = DockPopupRestrict.apply(off, world: world, command: .turnOn)
        suite.expect(on.memory == DockPopupRestrict.Memory(enabled: true, backup: original, pendingRestart: false)
                     && on.effects == [.write(.seconds(DockPopupRestrict.restrictedDelay)), .restart]
                     && on.failure == nil,
                     "turning the limit on remembers the old wait and writes the long one")

        world.writeOK = false
        let writeFailed = DockPopupRestrict.apply(off, world: world, command: .turnOn)
        suite.expect(writeFailed.memory == off && writeFailed.effects.isEmpty
                     && writeFailed.failure == .writeFailed,
                     "a failed write leaves the Dock and the switch untouched")

        world.writeOK = true
        world.restartOK = false
        let restartFailed = DockPopupRestrict.apply(off, world: world, command: .turnOn)
        suite.expect(restartFailed.memory == off
                     && restartFailed.effects == [.write(.seconds(DockPopupRestrict.restrictedDelay)), .write(original)]
                     && restartFailed.failure == .restartFailed,
                     "a failed restart writes the old wait back and turns the switch off")

        world.restartOK = true
        world.previewHolding = true
        let held = DockPopupRestrict.apply(off, world: world, command: .turnOn)
        suite.expect(held.memory.pendingRestart && held.memory.enabled && held.memory.backup == original
                     && held.effects == [.write(.seconds(DockPopupRestrict.restrictedDelay))],
                     "a Dock preview that is holding the Dock postpones the restart")
        world.previewHolding = false
        let released = DockPopupRestrict.apply(held.memory, world: world, command: .previewReleased)
        suite.expect(released.memory.pendingRestart == false && released.memory.enabled
                     && released.effects == [.write(.seconds(DockPopupRestrict.restrictedDelay)), .restart],
                     "letting go of the preview restarts the Dock with the long wait")

        let quit = DockPopupRestrict.apply(on.memory, world: world, command: .quit)
        suite.expect(quit.memory.enabled && quit.memory.backup == original
                     && quit.effects == [.write(original), .restart] && quit.failure == nil,
                     "quitting restores the old wait and keeps the switch and the backup")

        let leftover = DockPopupRestrict.Memory(enabled: false, backup: original, pendingRestart: false)
        let recovered = DockPopupRestrict.apply(leftover, world: world, command: .launch)
        suite.expect(recovered.memory == DockPopupRestrict.Memory()
                     && recovered.effects == [.write(original), .restart],
                     "a launch with the switch off and a leftover backup writes that backup back")

        world.autohide = false
        let paused = DockPopupRestrict.apply(on.memory, world: world, command: .launch)
        suite.expect(paused.memory.enabled && paused.memory.backup == original
                     && paused.effects.isEmpty && paused.failure == nil,
                     "auto-hide being off later keeps the switch on and does not restart the Dock")
    }

    private static func wiring(_ suite: TestSuite) {
        let role = GlobalShortcutRole.screenBlackout
        suite.expect(role.feature == .cleaningMode && role.requiredEnableKeys.isEmpty
                     && role.supportsClearing && role.clearsByDefault
                     && role.storageKey == DefaultsKey.screenBlackoutShortcut,
                     "the blackout shortcut belongs to screen control and ships cleared")
        suite.expect(role.assignedShortcut(storedValue: { _ in nil }) == nil
                     && role.assignedShortcut(storedValue: { _ in "none" }) == nil
                     && role.assignedShortcut(storedValue: { _ in role.defaultShortcut.storageValue })
                        == role.defaultShortcut,
                     "an empty blackout shortcut stays empty until one is chosen")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.screenBlackoutShortcut] as? String == "none"
                     && Defaults.registeredDefaults[DefaultsKey.dockPopupRestrictEnabled] as? Bool == false
                     && Defaults.registeredDefaults[DefaultsKey.dockPopupRestrictHasBackup] as? Bool == false,
                     "screen control and the Dock limit ship off")
        let keys: Set<String> = [
            DefaultsKey.screenBlackoutShortcut,
            DefaultsKey.dockPopupRestrictEnabled,
            DefaultsKey.dockPopupRestrictHasBackup,
            DefaultsKey.dockPopupRestrictBackupAbsent,
            DefaultsKey.dockPopupRestrictBackupDelay,
        ]
        suite.expect(SettingsBackupSupport.exportKeys().isSuperset(of: keys),
                     "the shortcut and the saved Dock wait travel with a settings backup")
        suite.expect(!AppFeature.dockPopupRestrict.installedByDefault
                     && AppFeature.dockPopupRestrict.group == .windowsDock
                     && AppFeature.dockPopupRestrict.enabledKeys == [DefaultsKey.dockPopupRestrictEnabled]
                     && AppFeature.dockPopupRestrict.permissions.isEmpty
                     && AppFeature.cleaningMode.installedByDefault,
                     "only the Dock limit is a new feature, and it stays uninstalled on update")
        suite.expect(AppFeature.dockPopupRestrict.settingsDestination
                     == FeatureSettingsDestination(.dock, sectionAnchor: .dockPopupRestrict)
                     && AppFeature.cleaningMode.settingsDestination
                     == FeatureSettingsDestination(.quickTools, sectionAnchor: .cleaningMode),
                     "the Dock limit is its own row and the blackout stays on the cleaning row")
        let titles = ScreenControlStrings.localized(.zhHans)
        suite.expect(titles.pageTitle == "屏幕控制" && titles.blackoutTitle == "临时黑屏"
                     && titles.blackoutNow == "现在黑屏" && titles.dockTitle == "限制程序坞弹出"
                     && titles.dockFailed == "没能改好程序坞，开关已关闭。",
                     "the screen control and Dock limit titles stay the ones the page shows")
    }
}

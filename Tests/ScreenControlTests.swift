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
        func step(_ covered: Set<Int>, _ command: ScreenBlackout.Command<Int>, blocked: Bool = false)
            -> (covered: Set<Int>, change: ScreenBlackout.Change<Int>) {
            ScreenBlackout.step(covered: covered, command: command, blocked: blocked)
        }

        let screens: Set<Int> = [1, 2, 3]
        let shown = step([], .trigger(screens: screens))
        suite.expect(shown.covered == screens && shown.change.added == screens && shown.change.removed.isEmpty,
                     "a trigger covers every connected screen")
        let again = step(screens, .trigger(screens: screens))
        suite.expect(again.covered == screens && again.change.isEmpty,
                     "a second trigger does not stack another cover on a screen")
        let blocked = step([], .trigger(screens: screens), blocked: true)
        suite.expect(blocked.covered.isEmpty && blocked.change.isEmpty,
                     "a password prompt or the lock screen refuses a new cover")
        let kept = step(screens, .trigger(screens: screens), blocked: true)
        suite.expect(kept.covered == screens && kept.change.isEmpty,
                     "a blocked trigger adds nothing to covers that are already up")
        let one = step(screens, .click(2))
        suite.expect(one.covered == Set([1, 3]) && one.change.removed == Set([2]) && one.change.added.isEmpty,
                     "a click lifts only the cover that was clicked")
        let missing = step(Set([1, 3]), .click(2))
        suite.expect(missing.covered == Set([1, 3]) && missing.change.isEmpty,
                     "a click on a screen that is already clear does nothing")
        let filled = step(Set([1, 3]), .trigger(screens: screens))
        suite.expect(filled.covered == screens && filled.change.added == Set([2]) && filled.change.removed.isEmpty,
                     "triggering again restores only the screens that were uncovered")
        let keys = step(screens, .keyDown)
        let moved = step(screens, .mouseMove)
        suite.expect(keys.covered == screens && keys.change.isEmpty
                     && moved.covered == screens && moved.change.isEmpty,
                     "a key or a pointer move leaves every cover in place")
        let cleared = step(Set([1, 3]), .forceDismiss)
        let idle = step([], .forceDismiss)
        suite.expect(cleared.covered.isEmpty && cleared.change.removed == Set([1, 3])
                     && idle.covered.isEmpty && idle.change.isEmpty,
                     "quit and uninstall lift every cover and are harmless when none is up")
        let unplugged = step(screens, .reconcile(present: Set([1, 3])))
        suite.expect(unplugged.covered == Set([1, 3]) && unplugged.change.removed == Set([2]),
                     "unplugging a display lifts only that display")
        let arrived = step(Set([1, 3]), .reconcile(present: Set([1, 3, 4])))
        suite.expect(arrived.covered == Set([1, 3]) && arrived.change.isEmpty,
                     "a display connected while covers are up stays clear until the next trigger")
        suite.expect(ScreenBlackout.swallowsKeys(covered: screens, present: screens)
                     && !ScreenBlackout.swallowsKeys(covered: Set([1, 3]), present: screens)
                     && !ScreenBlackout.swallowsKeys(covered: [], present: screens),
                     "keys are swallowed only while every connected display is covered")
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

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Foundation

/// Finder preferences that only take effect after Finder restarts. Quick
/// toggles, the Finder panel and the CLI call this, so one of them does not
/// have to start the others.
enum FinderHiddenFiles {
    static func isShown() -> Bool {
        let value = CFPreferencesCopyAppValue(QuickTogglesSupport.showAllFilesKey as CFString,
                                              QuickTogglesSupport.finderDomain as CFString)
        return QuickTogglesSupport.finderFlag(value, default: false)
    }

    /// Writes the preference and restarts Finder so it reads the new value.
    /// Returns whether Finder was restarted.
    static func setShown(_ shown: Bool) -> Bool {
        CFPreferencesSetAppValue(QuickTogglesSupport.showAllFilesKey as CFString,
                                 shown as CFBoolean,
                                 QuickTogglesSupport.finderDomain as CFString)
        CFPreferencesAppSynchronize(QuickTogglesSupport.finderDomain as CFString)
        return restart()
    }

    static func desktopIconsAreShown() -> Bool {
        let value = CFPreferencesCopyAppValue(QuickTogglesSupport.createDesktopKey as CFString,
                                              QuickTogglesSupport.finderDomain as CFString)
        return QuickTogglesSupport.finderFlag(value, default: true)
    }

    /// Same contract as `setShown`: an unchanged value does not restart Finder.
    static func setDesktopIconsShown(_ shown: Bool) -> Bool {
        guard desktopIconsAreShown() != shown else { return true }
        CFPreferencesSetAppValue(QuickTogglesSupport.createDesktopKey as CFString,
                                 shown as CFBoolean,
                                 QuickTogglesSupport.finderDomain as CFString)
        CFPreferencesAppSynchronize(QuickTogglesSupport.finderDomain as CFString)
        return restart()
    }

    /// A granted Automation permission gets a normal quit. Otherwise killall
    /// stops the process. A clean quit does not come back on its own, so this
    /// always opens Finder again after it has exited. This is not the ⌘Q hide.
    static func restart() -> Bool {
        let quitCleanly = Permissions.automationStatus(for: .finder) == .granted
            && AppleScriptRunner.runDetailed(QuickTogglesSupport.quitFinderSource).ok
        if !quitCleanly {
            _ = Shell.run("/usr/bin/killall", ["Finder"])
        }
        guard waitForExit() else { return false }
        // Launch Services ignores an open that arrives in the same instant the
        // process disappears. One retry covers that gap.
        if launch() { return true }
        usleep(300_000)
        return launch()
    }

    /// Opens Finder in front. The panel and the quick toggles call this off the
    /// main queue, so the result can be waited on. On the main thread the open
    /// is only started, because waiting there would deadlock.
    private static func launch() -> Bool {
        let url = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        if Thread.isMainThread {
            NSWorkspace.shared.openApplication(at: url, configuration: configuration, completionHandler: nil)
            return true
        }
        let gate = DispatchSemaphore(value: 0)
        var opened = false
        DispatchQueue.main.async {
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { app, _ in
                opened = app != nil
                gate.signal()
            }
        }
        guard gate.wait(timeout: .now() + 4) == .success else { return false }
        return opened
    }

    private static func waitForExit() -> Bool {
        for _ in 0..<30 {
            if Shell.run("/usr/bin/pgrep", ["-x", "Finder"]).status != 0 {
                return true
            }
            usleep(100_000)
        }
        return false
    }
}

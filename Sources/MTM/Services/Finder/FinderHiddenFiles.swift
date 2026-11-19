// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Foundation

/// The hidden-files flag and the Finder restart it needs. Quick toggles and
/// the Finder panel both call this, so opening one does not start the other.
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

    /// A granted Automation permission gets a normal quit and our own relaunch.
    /// Otherwise killall restarts Finder without prompting. Either way the
    /// process comes back; this is not the ⌘Q hide.
    static func restart() -> Bool {
        if Permissions.automationStatus(for: .finder) == .granted,
           AppleScriptRunner.runDetailed(QuickTogglesSupport.quitFinderSource).ok,
           waitForExit() {
            let url = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            NSWorkspace.shared.openApplication(at: url, configuration: configuration)
            return true
        }
        return Shell.run("/usr/bin/killall", ["Finder"]).status == 0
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

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The two choices on the first-run purpose step. Applying one installs exactly
/// its features and uninstalls the rest. Settings and enable switches stay as
/// they are: a preset does not turn switches on, and nothing is deleted.
enum FeaturePreset: String, CaseIterable, Identifiable {
    case recommended, empty

    var id: String { rawValue }

    /// A clean install starts with nothing loaded, before any feature binding
    /// runs. Updates keep every existing availability choice, and an
    /// interrupted setup keeps the selection already applied on its purpose
    /// step. Keys declared by a settings file are left alone.
    static func prepareFirstRunAvailability(in defaults: UserDefaults = .standard,
                                            preserving configuredKeys: Set<String> = []) {
        guard !defaults.bool(forKey: DefaultsKey.hasOnboarded),
              defaults.integer(forKey: DefaultsKey.onboardingStep) == 0
        else { return }
        for feature in AppFeature.allCases where !configuredKeys.contains(feature.availabilityKey) {
            defaults.set(false, forKey: feature.availabilityKey)
        }
    }

    /// The features the preset keeps installed.
    ///
    /// Recommended is the Developer app's installed set on 2026-11-26.
    /// Left out on purpose: Agent (it stays out of the first-run preset),
    /// the Finder actions (they stay out of the first-run preset), fixed
    /// Space order (turning it on restarts the Dock), and fan control (it was
    /// not installed, and this Mac may have no controllable fan).
    var features: Set<AppFeature> {
        switch self {
        case .recommended:
            return [
                .switcher, .dockPreview, .dockClick, .windowMaximizer, .windowLayout, .autoQuit,
                .dockPopupRestrict,
                .scrollInverter, .scrollHorizontal, .scrollZoom, .focusFollowsMouse, .smoothScroll,
                .linearScroll, .scrollSpeed, .mouseAcceleration, .mouseNavigation,
                .mouseButtonShortcuts, .middleClick, .mouseClickDebounce, .keyboardDebounce,
                .textSnippets, .superKey, .quitWindowProtection,
                .clipboardHistory, .pastePlain, .shelf, .urlCleaner, .diskImageInstaller,
                .mixer, .soundOutputSwitcher, .audioPriority, .micMute, .musicBlock,
                .keepAwake, .brightness, .extraBrightness, .bluetoothSleep,
                .quickLauncher, .quickToggles, .quitApps, .colorPicker, .screenOCR, .cleaningMode,
                .mediaTools, .cleaner, .uninstaller, .homebrew, .appUpdates, .screenshot,
                .cameraPreview, .radialMenu, .scratchpad, .todos, .commandBar, .screenRecorder,
                .wallpaper, .killProcess, .portManager,
                .notch, .notchCalendar, .notchNotifications, .notchGestures, .notchTimer,
                .notchAccessories, .notchLyrics, .notchQueue, .notchLiveEqualizer,
                .notchDownloads, .notchWatch, .notchMascot,
                .monitorCPU, .monitorGPU, .monitorMemory, .monitorNetwork, .monitorDisk,
                .monitorPower, .connectedDevices,
            ]
        case .empty:
            return []
        }
    }

    /// Presets install features without forcing their switches on. Registered
    /// defaults keep doing that job, including leaving intrusive controls off.
    var enableKeys: [String] { [] }

    var symbolName: String {
        switch self {
        case .recommended: return "star.fill"
        case .empty: return "circle.dashed"
        }
    }
}

/// The honest, curated cost label each feature earns in the hub: what the
/// feature keeps alive WHILE IT IS ON. Uninstalled features load nothing at
/// all, which is the hub's own promise. Static by design — pretending to
/// measure per-feature cost live would be theater.
enum FeatureEnergyProfile: String {
    /// Nothing at rest: on-demand tools, shortcut-driven actions and
    /// system-notification listeners.
    case idle
    /// A mouse event tap (scrolls, clicks or pointer moves).
    case mouse
    /// A pointer gesture that works with either a trackpad or mouse.
    case pointer
    /// A keyboard event tap.
    case keyboard
    /// Both input taps.
    case inputs
    /// Samples or polls on an interval while active or visible.
    case periodic
}

extension AppFeature {
    var energyProfile: FeatureEnergyProfile {
        switch self {
        case .scrollInverter, .scrollHorizontal, .scrollZoom, .focusFollowsMouse, .smoothScroll, .linearScroll, .scrollSpeed, .windowMaximizer, .middleClick,
             .mouseNavigation, .mouseButtonShortcuts, .mouseClickDebounce,
             .dockPreview, .dockClick, .shelf:
            return .mouse
        case .keyboardDebounce, .finderCutPaste, .finderRename, .quitWindowProtection, .musicBlock:
            return .keyboard
        // The switcher's tap also takes clicks and scrolls, and the Super key
        // stamps its modifiers on mouse presses from a second tap.
        case .switcher, .superKey, .textSnippets, .autoQuit:
            return .inputs
        case .windowLayout:
            let edgeSnapRuns = UserDefaults.standard.bool(forKey: DefaultsKey.windowEdgeSnapEnabled)
                && !WindowEdgeSnapZone.enabledZones(
                    from: UserDefaults.standard.string(
                        forKey: DefaultsKey.windowEdgeSnapDisabledZones)
                ).isEmpty
            let pointerTapRuns = UserDefaults.standard.bool(forKey: DefaultsKey.windowGestureEnabled)
                || edgeSnapRuns
            let modifierTapRuns = UserDefaults.standard.bool(forKey: DefaultsKey.windowDirectionalEnabled)
                && UserDefaults.standard.string(forKey: DefaultsKey.windowDirectionalShortcut)
                    .flatMap(WindowDirectionalTrigger.init(storageValue:))
                    .map { if case .modifiers = $0 { return true }; return false } == true
            if modifierTapRuns { return .inputs }
            return pointerTapRuns ? .pointer : .idle
        case .finder:
            return UserDefaults.standard.bool(forKey: DefaultsKey.finderDismissEnabled) ? .keyboard : .idle
        case .radialMenu:
            // A side button or the trackpad tap on any wheel keeps an input
            // tap running; shortcut-only costs nothing at rest.
            return RadialMenuSupport.opensFromMouseOrTrackpad(
                UserDefaults.standard.data(forKey: DefaultsKey.radialMenuProfiles))
                ? .mouse : .idle
        case .notchNotifications, .notchGestures, .notchTimer, .notchQueue, .notchDownloads: return .idle
        // It reads only while something is being watched, and stops on its own.
        case .notchWatch: return .idle
        // A blink every few seconds and a visit every few minutes, both
        // drawn by Core Animation, with one timer waiting for the next visit.
        case .notchMascot: return .periodic
        case .notchAccessories: return .periodic
        // A timer keeps countdowns current while the section is on.
        case .notch, .notchCalendar, .notchLyrics, .notchLiveEqualizer: return .periodic
        case .clipboardHistory, .urlCleaner, .extraBrightness,
             .monitorCPU, .monitorGPU, .monitorMemory,
             .monitorNetwork, .monitorDisk, .monitorPower, .connectedDevices:
            return .periodic
        case .mixer:
            return UserDefaults.standard.bool(forKey: DefaultsKey.preciseVolumeRollerEnabled)
                ? .keyboard : .idle
        case .brightness:
            // Following the pointer, the overlay and a finer step answer the
            // brightness keys from a tap. Like Accessibility, the island's own
            // notices are counted under the island.
            let defaults = UserDefaults.standard
            return defaults.bool(forKey: DefaultsKey.brightnessKeysEnabled)
                || defaults.bool(forKey: DefaultsKey.brightnessOSDEnabled)
                || (defaults.bool(forKey: DefaultsKey.displayVolumeEnabled)
                    && defaults.bool(forKey: DefaultsKey.displayVolumeKeysEnabled))
                || BrightnessSupport.KeyStep.sanitized(
                    defaults.string(forKey: DefaultsKey.brightnessKeyStep)) != .standard
                ? .keyboard : .idle
        case .mouseAcceleration, .spacesOrder, .dockPopupRestrict, .pastePlain, .soundOutputSwitcher, .audioPriority, .micMute,
             .bluetoothSleep, .keepAwake, .quickLauncher, .quickToggles, .quitApps, .colorPicker,
             .screenOCR, .cleaningMode, .mediaTools, .cleaner, .uninstaller, .homebrew, .screenshot,
             .cameraPreview, .scratchpad, .todos, .agent, .commandBar, .screenRecorder, .wallpaper, .fanControl,
             .diskImageInstaller, .killProcess, .portManager:
            return .idle
        case .appUpdates:
            // The list is on demand; only a background schedule keeps a timer.
            return AppUpdatesSupport.CheckFrequency.sanitized(
                UserDefaults.standard.string(forKey: DefaultsKey.appUpdatesCheckFrequency)) == .off
                ? .idle : .periodic
        }
    }
}

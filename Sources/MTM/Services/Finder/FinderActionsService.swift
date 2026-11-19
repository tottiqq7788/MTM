// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

/// Menu-bar Finder actions and the optional ⌘Q that hides Finder.
/// The keyboard tap exists only while ⌘Q is on and Accessibility is granted.
final class FinderActionsService: ObservableObject {
    static let shared = FinderActionsService()

    private let queue = DispatchQueue(label: "com.mtm.finder-actions", qos: .userInitiated)
    private let dismissLock = NSLock()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var dismissing = false

    private init() {
        SessionActivity.shared.onChange { [weak self] _ in self?.syncWithPreferences() }
    }

    func syncWithPreferences() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.syncWithPreferences() }
            return
        }
        let wanted = AppFeature.finder.isAvailable
            && UserDefaults.standard.bool(forKey: DefaultsKey.finderDismissEnabled)
        if SessionActivitySupport.tapShouldRun(featureWanted: wanted,
                                               accessibilityGranted: AXIsProcessTrusted(),
                                               sessionIsActive: SessionActivity.shared.isActive) {
            installTap()
        } else {
            removeTap()
        }
    }

    func suspend() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.suspend() }
            return
        }
        removeTap()
    }

    func refreshContext(completion: @escaping (FinderCreatePlacement) -> Void) {
        queue.async {
            let selection = FinderBridge.selectionURLs().map(Self.selection(for:))
            let front = selection.isEmpty ? FinderBridge.insertionLocationPath() : nil
            let placement = FinderActionsSupport.placement(selection: selection,
                                                           frontWindowDirectory: front)
            DispatchQueue.main.async { completion(placement) }
        }
    }

    func create(format: FinderNewFileFormat, draft: String, directory: String,
                completion: @escaping (Result<URL, FinderActionError>) -> Void) {
        queue.async {
            let result = Self.write(format: format, draft: draft, directory: directory)
            DispatchQueue.main.async {
                if case .success(let url) = result {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(url.path, forType: .string)
                }
                completion(result)
            }
        }
    }

    func copySelectionPaths(completion: @escaping (Result<String, FinderActionError>) -> Void) {
        queue.async {
            let paths = FinderBridge.selectionURLs().map(\.path)
            let text = FinderActionsSupport.copiedPaths(paths)
            DispatchQueue.main.async {
                guard !text.isEmpty else {
                    completion(.failure(.nothingSelected))
                    return
                }
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(text, forType: .string)
                completion(.success(text))
            }
        }
    }

    func jumpToClipboard(completion: @escaping (FinderActionError?) -> Void) {
        let text = NSPasteboard.general.string(forType: .string) ?? ""
        queue.async {
            let path = FinderActionsSupport.clipboardPath(text) { candidate in
                FileManager.default.fileExists(atPath: candidate)
            }
            DispatchQueue.main.async {
                guard let path else {
                    completion(.clipboardMissing)
                    return
                }
                let url = URL(fileURLWithPath: path)
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                switch FinderActionsSupport.reveal(isDirectory: values?.isDirectory == true,
                                                   isPackage: values?.isPackage == true) {
                case .openFolder:
                    NSWorkspace.shared.open(url)
                case .selectItem:
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                completion(nil)
            }
        }
    }

    func toggleHiddenFiles(completion: @escaping (Bool) -> Void) {
        queue.async {
            let ok = FinderHiddenFiles.setShown(!FinderHiddenFiles.isShown())
            DispatchQueue.main.async { completion(ok) }
        }
    }

    private static func write(format: FinderNewFileFormat, draft: String,
                              directory: String) -> Result<URL, FinderActionError> {
        guard let name = FinderActionsSupport.filename(draft: draft,
                                                       extension: format.filenameExtension) else {
            return .failure(.invalidName)
        }
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
        let existing = (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
        guard !FinderActionsSupport.conflicts(name, existing: Set(existing)) else {
            return .failure(.nameConflict)
        }
        let destination = folder.appendingPathComponent(name)
        let fd = open(destination.path, O_CREAT | O_EXCL | O_WRONLY, 0o644)
        guard fd >= 0 else {
            return .failure(errno == EEXIST ? .nameConflict : .failed)
        }
        let bytes = format.contents()
        let wrote = bytes.withUnsafeBytes { raw -> Bool in
            guard let base = raw.baseAddress else { return bytes.isEmpty }
            var remaining = raw.count
            var cursor = base
            while remaining > 0 {
                let count = Darwin.write(fd, cursor, remaining)
                if count < 0 {
                    if errno == EINTR { continue }
                    return false
                }
                if count == 0 { return false }
                remaining -= count
                cursor = cursor.advanced(by: count)
            }
            return true
        }
        close(fd)
        guard wrote else {
            try? FileManager.default.removeItem(at: destination)
            return .failure(.failed)
        }
        return .success(destination)
    }

    private static func selection(for url: URL) -> FinderSelection {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return FinderSelection(
            path: url.path,
            isDirectory: FinderActionsSupport.isCreateDirectory(
                isDirectory: values?.isDirectory == true,
                isPackage: values?.isPackage == true))
    }

    private func installTap() {
        guard tap == nil else { return }
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let service = Unmanaged<FinderActionsService>.fromOpaque(userInfo).takeUnretainedValue()
            return service.handle(type: type, event: event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1 << CGEventType.keyDown.rawValue),
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            return
        }
        self.tap = tap
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func removeTap() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CFMachPortInvalidate(tap)
        self.tap = nil
        runLoopSource = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                let wanted = AppFeature.finder.isAvailable
                    && UserDefaults.standard.bool(forKey: DefaultsKey.finderDismissEnabled)
                if SessionActivitySupport.tapShouldRun(featureWanted: wanted,
                                                       accessibilityGranted: AXIsProcessTrusted(),
                                                       sessionIsActive: SessionActivity.shared.isActive) {
                    CGEvent.tapEnable(tap: tap, enable: true)
                } else {
                    DispatchQueue.main.async { [weak self] in self?.syncWithPreferences() }
                }
            }
            return Unmanaged.passUnretained(event)
        }
        guard type == .keyDown else { return Unmanaged.passUnretained(event) }
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        event.keyboardGetUnicodeString(maxStringLength: 4,
                                       actualStringLength: &length,
                                       unicodeString: &characters)
        let unicode = length > 0 ? String(utf16CodeUnits: characters, count: length) : ""
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        // The tap sees every key. Only a bare ⌘Q is allowed to ask which app
        // is front and whether a text field has the keyboard focus.
        guard FinderActionsSupport.isQuitChord(keyCode: keyCode, unicode: unicode, flags: event.flags) else {
            return Unmanaged.passUnretained(event)
        }
        let dismiss = FinderActionsSupport.shouldDismissFinder(
            keyCode: keyCode,
            unicode: unicode,
            flags: event.flags,
            finderIsFrontmost: NSWorkspace.shared.frontmostApplication?.bundleIdentifier
                == FinderActionsSupport.finderBundleID,
            focusedRole: Self.focusedRole(),
            enabled: true)
        guard dismiss else { return Unmanaged.passUnretained(event) }
        dismissFinder()
        return nil
    }

    /// Closes every Finder window, then hides the process. The process stays.
    private func dismissFinder() {
        dismissLock.lock()
        if dismissing {
            dismissLock.unlock()
            return
        }
        dismissing = true
        dismissLock.unlock()
        queue.async { [weak self] in
            _ = AppleScriptRunner.consentToAutomate(bundleID: FinderActionsSupport.finderBundleID)
            _ = AppleScriptRunner.runDetailed(FinderActionsSupport.closeWindowsSource)
            DispatchQueue.main.async {
                // Hide even when the close did not land. The key is already
                // swallowed, and hiding is what keeps Finder from staying front.
                NSRunningApplication.runningApplications(
                    withBundleIdentifier: FinderActionsSupport.finderBundleID
                ).first?.hide()
                self?.endDismiss()
            }
        }
    }

    private func endDismiss() {
        dismissLock.lock()
        dismissing = false
        dismissLock.unlock()
    }

    private static func focusedRole() -> String? {
        let system = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let element = focused as! AXUIElement
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) == .success else {
            return nil
        }
        return role as? String
    }
}

enum FinderActionError: Error, Equatable {
    case multiple
    case missing
    case invalidName
    case nameConflict
    case nothingSelected
    case clipboardMissing
    case failed
}

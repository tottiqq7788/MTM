// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation
import PDFKit

enum FinderActionsTests {
    static func run(_ suite: TestSuite) {
        placement(suite)
        names(suite)
        clipboard(suite)
        dismiss(suite)
        documents(suite)
        catalog(suite)
        follow(suite)
    }

    private static func placement(_ suite: TestSuite) {
        let folder = FinderActionsSupport.placement(
            selection: [FinderSelection(path: "/Users/me/Documents", isDirectory: true)],
            frontWindowDirectory: "/tmp")
        suite.expect(folder == .directory(path: "/Users/me/Documents", displayName: "Documents", besideFile: false),
                     "a selected folder receives the new file")
        let file = FinderActionsSupport.placement(
            selection: [FinderSelection(path: "/Users/me/Documents/Report.docx", isDirectory: false)],
            frontWindowDirectory: nil)
        suite.expect(file == .directory(path: "/Users/me/Documents", displayName: "Report.docx", besideFile: true),
                     "a selected file creates beside it")
        let front = FinderActionsSupport.placement(selection: [], frontWindowDirectory: "/Users/me/Desktop")
        suite.expect(front == .directory(path: "/Users/me/Desktop", displayName: "Desktop", besideFile: false),
                     "no selection uses the front Finder window")
        suite.expect(FinderActionsSupport.placement(selection: [
            FinderSelection(path: "/a", isDirectory: true),
            FinderSelection(path: "/b", isDirectory: false),
        ], frontWindowDirectory: "/tmp") == .multiple, "several selections do not create")
        suite.expect(FinderActionsSupport.placement(selection: [], frontWindowDirectory: nil) == .missing,
                     "nothing selected and no window has nowhere to create")
        suite.expect(!FinderActionsSupport.isCreateDirectory(isDirectory: true, isPackage: true)
                        && FinderActionsSupport.isCreateDirectory(isDirectory: true, isPackage: false)
                        && !FinderActionsSupport.isCreateDirectory(isDirectory: false, isPackage: false),
                     "a package is not a folder that receives a new file")
        suite.expect(FinderActionsSupport.reveal(isDirectory: true, isPackage: false) == .openFolder
                        && FinderActionsSupport.reveal(isDirectory: true, isPackage: true) == .selectItem
                        && FinderActionsSupport.reveal(isDirectory: false, isPackage: false) == .selectItem,
                     "jumping opens a folder and selects a file or a package")
    }

    private static func names(_ suite: TestSuite) {
        suite.expect(FinderActionsSupport.filename(draft: "  笔记  ", extension: "md") == "笔记.md",
                     "a bare name gains the format extension")
        suite.expect(FinderActionsSupport.filename(draft: "notes.MD", extension: "md") == "notes.MD",
                     "an extension that already matches is kept")
        suite.expect(FinderActionsSupport.filename(draft: "a/b", extension: "txt") == nil
                        && FinderActionsSupport.filename(draft: "a:b", extension: "txt") == nil
                        && FinderActionsSupport.filename(draft: ".", extension: "txt") == nil
                        && FinderActionsSupport.filename(draft: "", extension: "txt") == nil,
                     "empty names and path separators are rejected")
        suite.expect(FinderActionsSupport.conflicts("Notes.md", existing: ["notes.md"]),
                     "an existing name conflicts regardless of case")
        suite.expect(!FinderActionsSupport.conflicts("other.md", existing: ["notes.md"]),
                     "a different name does not conflict")
        suite.expect(FinderActionsSupport.copiedPaths(["/a", "/b"]) == "/a\n/b",
                     "copied paths stay raw and one per line")
    }

    private static func clipboard(_ suite: TestSuite) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("mtm-finder-actions-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("note.txt")
        FileManager.default.createFile(atPath: file.path, contents: Data())
        let exists = { FileManager.default.fileExists(atPath: $0) }
        suite.expect(FinderActionsSupport.clipboardPath(file.path, exists: exists) == file.path,
                     "an existing path is accepted as written")
        suite.expect(FinderActionsSupport.clipboardPath("file://\(file.path)", exists: exists) == file.path,
                     "a file URL resolves to its path")
        suite.expect(FinderActionsSupport.clipboardPath("noise\n\(file.path)\n", exists: exists) == file.path,
                     "the first existing line is the path")
        suite.expect(FinderActionsSupport.clipboardPath("【\(file.path)】", exists: exists) == nil,
                     "a wrapped path is not a path")
        suite.expect(FinderActionsSupport.clipboardPath("/no/such/file", exists: exists) == nil,
                     "a missing path stays unresolved")
    }

    private static func dismiss(_ suite: TestSuite) {
        let command = CGEventFlags.maskCommand
        suite.expect(FinderActionsSupport.shouldDismissFinder(
            keyCode: 12, unicode: "q", flags: command,
            finderIsFrontmost: true, focusedRole: "AXWindow", enabled: true),
                     "bare command-Q in Finder is swallowed")
        suite.expect(!FinderActionsSupport.shouldDismissFinder(
            keyCode: 12, unicode: "q", flags: command,
            finderIsFrontmost: true, focusedRole: "AXTextField", enabled: true),
                     "a text field keeps command-Q")
        suite.expect(!FinderActionsSupport.shouldDismissFinder(
            keyCode: 12, unicode: "q", flags: [command, .maskShift],
            finderIsFrontmost: true, focusedRole: nil, enabled: true),
                     "an extra modifier is left alone")
        suite.expect(!FinderActionsSupport.shouldDismissFinder(
            keyCode: 12, unicode: "q", flags: command,
            finderIsFrontmost: false, focusedRole: nil, enabled: true),
                     "command-Q outside Finder is left alone")
        suite.expect(!FinderActionsSupport.shouldDismissFinder(
            keyCode: 12, unicode: "q", flags: command,
            finderIsFrontmost: true, focusedRole: nil, enabled: false),
                     "the switch starts off and stays off until chosen")
        suite.expect(FinderActionsSupport.shouldDismissFinder(
            keyCode: 12, unicode: "q", flags: [command, .maskAlphaShift],
            finderIsFrontmost: true, focusedRole: nil, enabled: true),
                     "caps lock does not count as another modifier")
        suite.expect(FinderActionsSupport.shouldDismissFinder(
            keyCode: 12, unicode: "", flags: command,
            finderIsFrontmost: true, focusedRole: nil, enabled: true),
                     "a Q key without a letter still counts")
        suite.expect(!FinderActionsSupport.shouldDismissFinder(
            keyCode: 0, unicode: "a", flags: command,
            finderIsFrontmost: true, focusedRole: nil, enabled: true),
                     "another letter is not command-Q")
        suite.expect(FinderActionsSupport.isQuitChord(keyCode: 12, unicode: "q", flags: command)
                        && !FinderActionsSupport.isQuitChord(keyCode: 0, unicode: "a", flags: command)
                        && !FinderActionsSupport.isQuitChord(keyCode: 12, unicode: "q",
                                                             flags: [command, .maskShift]),
                     "only a bare command-Q is worth asking which app is front")
        suite.expect(!FinderActionsSupport.closeWindowsSource.lowercased().contains("quit"),
                     "closing Finder windows does not quit Finder")
        let panel = (try? String(contentsOfFile: "Sources/MTM/UI/MenuPanel/FinderPanelSection.swift",
                                 encoding: .utf8)) ?? ""
        suite.expect(!panel.contains("QuickTogglesService"),
                     "the Finder panel does not start the quick-toggles service")
        suite.expect(panel.contains("dismissPanel()"),
                     "a finished Finder action closes the menu bar window")
        suite.expect(FeatureStrings.finder(.zhHans).showDotFiles == "显示「.」文件"
                        && FeatureStrings.finder(.zhHans).hideDotFiles == "隐藏「.」文件"
                        && FeatureStrings.finder(.zhHans).pathsTitle == "路径"
                        && FeatureStrings.finder(.zhHans).displayTitle == "显示",
                     "path and dot-file actions have their own titles")
        suite.expect(panel.contains("dotFilesShown ? text.hideDotFiles : text.showDotFiles")
                        && panel.contains("FinderHiddenFiles.isShown()"),
                     "the dot-file button names the action for the current visibility")
    }

    private static func documents(_ suite: TestSuite) {
        suite.expect(FinderNewFileFormat.txt.contents().isEmpty, "plain text may be empty")
        suite.expect(FinderNewFileFormat.json.contents() == Data("{\n}\n".utf8), "json is an empty object")
        for format in [FinderNewFileFormat.docx, .xlsx, .pptx] {
            suite.expect(!format.contents().isEmpty, "\(format.rawValue) is not a zero-byte file")
            suite.expect(zipLists(format.contents()), "\(format.rawValue) is a stored zip")
        }
        let pdf = FinderNewFileFormat.pdf.contents()
        let text = String(decoding: pdf, as: UTF8.self)
        suite.expect(text.hasPrefix("%PDF-1.4\n") && text.contains("%%EOF")
                        && PDFDocument(data: pdf)?.pageCount == 1,
                     "pdf opens as one page")
        suite.expect(textutilReads(FinderNewFileFormat.docx.contents(), fileExtension: "docx"),
                     "docx is a document the system can read")
    }

    private static func catalog(_ suite: TestSuite) {
        suite.expect(!AppFeature.finder.installedByDefault
                        && !FeaturePreset.empty.features.contains(.finder)
                        && FeaturePreset.recommended.features.isSuperset(of: [
                            .finder, .finderCutPaste, .finderRename,
                        ])
                        && AppFeature.finder.enabledKeys == [DefaultsKey.finderDismissEnabled]
                        && AppFeature.finder.onboardingPermissions.isEmpty,
                     "Finder stays out of an empty start; Totti推荐 installs the three Finder actions")
        let suiteName = "com.mtm.tests.finder-actions.\(UUID().uuidString)"
        let fresh = UserDefaults(suiteName: suiteName)!
        AppFeature.finder.enableOnFirstInstall(in: fresh, savedValues: [:])
        suite.expect(fresh.object(forKey: DefaultsKey.finderDismissEnabled) == nil,
                     "installing Finder does not turn command-Q on")
        fresh.removePersistentDomain(forName: suiteName)
        suite.expect(AppFeature.displayOrder(in: .finderFiles) == [
            .finder, .finderCutPaste, .finderRename, .shelf, .mediaTools,
        ], "Finder actions come before the file tools")
        suite.expect(AppFeature.clipboardHistory.group == .clipboardFiles
                        && AppFeature.pastePlain.group == .clipboardFiles
                        && AppFeature.urlCleaner.group == .clipboardFiles
                        && AppFeature.shelf.group == .finderFiles
                        && AppFeature.mediaTools.group == .finderFiles,
                     "clipboard stays outside Finder, and shelf and media sit with files")
        let previous = UserDefaults.standard.object(forKey: DefaultsKey.finderDismissEnabled)
        UserDefaults.standard.set(false, forKey: DefaultsKey.finderDismissEnabled)
        suite.expect(AppFeature.finder.energyProfile == .idle, "command-Q off costs nothing at rest")
        UserDefaults.standard.set(true, forKey: DefaultsKey.finderDismissEnabled)
        suite.expect(AppFeature.finder.energyProfile == .keyboard, "command-Q on keeps a keyboard tap")
        if let previous {
            UserDefaults.standard.set(previous, forKey: DefaultsKey.finderDismissEnabled)
        } else {
            UserDefaults.standard.removeObject(forKey: DefaultsKey.finderDismissEnabled)
        }
        let off = AppFeature.activeFeatures(using: .accessibility, isAvailable: { $0 == .finder },
                                             boolFor: { _ in false }, stringFor: { _ in nil })
        let on = AppFeature.activeFeatures(using: .accessibility, isAvailable: { $0 == .finder },
                                            boolFor: { $0 == DefaultsKey.finderDismissEnabled },
                                            stringFor: { _ in nil })
        suite.expect(off.isEmpty && on == [.finder],
                     "Accessibility counts only while command-Q is on")
        suite.expect(FeatureStrings.finder(.zhHans).hubDescription
                        == "在菜单栏里新建文件、复制路径、跳转到剪贴板路径，并可让 ⌘Q 关闭访达窗口。",
                     "the install row says what the menu bar does")
        let layout = (try? String(contentsOfFile: "Sources/MTM/UI/MenuPanel/PanelLayout.swift",
                                  encoding: .utf8)) ?? ""
        suite.expect(layout.contains("case .finder: return [.finder]"),
                     "the menu bar section exists only for the Finder feature")
    }

    private static func follow(_ suite: TestSuite) {
        suite.expect(!FinderActionsSupport.shouldFollowFinder(
            enabled: false, frontBundleID: "com.apple.finder", finderSectionVisible: true),
                     "follow stays off until the switch is on")
        suite.expect(!FinderActionsSupport.shouldFollowFinder(
            enabled: true, frontBundleID: "com.apple.Safari", finderSectionVisible: true),
                     "another frontmost app does not open the Finder tab")
        suite.expect(!FinderActionsSupport.shouldFollowFinder(
            enabled: true, frontBundleID: "com.apple.finder", finderSectionVisible: false),
                     "a hidden Finder section is not forced open")
        suite.expect(!FinderActionsSupport.shouldFollowFinder(
            enabled: true, frontBundleID: nil, finderSectionVisible: true),
                     "no frontmost app does not count as Finder")
        suite.expect(FinderActionsSupport.shouldFollowFinder(
            enabled: true, frontBundleID: FinderActionsSupport.finderBundleID, finderSectionVisible: true),
                     "Finder in front with the switch and the section visible opens that tab")
        let manual = FinderFollowSelection(selected: "mixer", saved: nil)
        let followed = manual.followed(finderSection: "finder")
        suite.expect(followed == FinderFollowSelection(selected: "finder", saved: "mixer")
                        && followed.followed(finderSection: "finder") == followed,
                     "following remembers the manual tab and a second follow keeps it")
        suite.expect(followed.closed(finderSection: "finder") == manual,
                     "closing without another choice restores the manual tab")
        suite.expect(followed.choosing("volume").closed(finderSection: "finder")
                        == FinderFollowSelection(selected: "volume", saved: nil),
                     "choosing a tab replaces the manual tab")
        suite.expect(FinderFollowSelection(selected: "finder", saved: nil)
                        .followed(finderSection: "finder")
                        .closed(finderSection: "finder").selected == "finder",
                     "following the tab already showing leaves it in place")
        suite.expect(Defaults.registeredDefaults[DefaultsKey.finderFollowEnabled] as? Bool == false,
                     "follow is off until the user turns it on")
        suite.expect(!AppFeature.finder.enabledKeys.contains(DefaultsKey.finderFollowEnabled),
                     "follow does not count as the command-Q permission")
        suite.expect(FeatureStrings.finder(.zhHans).settingsItemTitle == "访达增强"
                        && FeatureStrings.finder(.zhHans).followTitle == "访达跟随"
                        && FeatureStrings.finder(.zhHans).pageTitle == "访达"
                        && FeatureStrings.finder(.zhHans).hubTitle == "访达",
                     "the settings row is Enhanced Finder and the menu bar tab stays Finder")
    }

    private static func zipLists(_ data: Data) -> Bool {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("mtm-finder-\(UUID().uuidString).zip")
        do {
            try data.write(to: url)
            defer { try? FileManager.default.removeItem(at: url) }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
            process.arguments = ["-t", url.path]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    private static func textutilReads(_ data: Data, fileExtension: String) -> Bool {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("mtm-finder-\(UUID().uuidString).\(fileExtension)")
        do {
            try data.write(to: url)
            defer { try? FileManager.default.removeItem(at: url) }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/textutil")
            process.arguments = ["-convert", "txt", "-stdout", url.path]
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
}

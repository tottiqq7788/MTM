// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// A page or a directly selectable tool in the flat Settings sidebar.
struct SettingsSidebarItem: Identifiable {
    enum ID: Hashable {
        case page(SettingsPage)
        case feature(AppFeature)
        case setting(SettingsSectionAnchor)
        /// A non-selectable label inside a section. The string is a stable id.
        case heading(String)
    }

    let id: ID
    let destination: FeatureSettingsDestination
    let title: String
    let icon: String
}

/// A stable category in the sidebar; its title follows the selected language.
struct SettingsSidebarSection: Identifiable {
    let id: Int
    let title: String
    let items: [SettingsSidebarItem]
}

/// Builds one row per tool, even when several tools share one Settings card.
enum SettingsSidebarSupport {
    static func items(page: SettingsPage, title: String, icon: String,
                      preferredFeatures: [AppFeature], includePage: Bool,
                      isAvailable: (AppFeature) -> Bool,
                      featureTitle: (AppFeature) -> String) -> [SettingsSidebarItem] {
        guard FeatureVisibilitySupport.isPageVisible(page, isAvailable: isAvailable) else { return [] }
        let pageItem = SettingsSidebarItem(id: .page(page),
                                           destination: FeatureSettingsDestination(page),
                                           title: title, icon: icon)
        var rows = includePage ? [pageItem] : []
        var seenFeatures: Set<AppFeature> = []
        for feature in preferredFeatures + AppFeature.allCases {
            guard seenFeatures.insert(feature).inserted else { continue }
            let destination = feature.settingsDestination
            guard destination.page == page, destination.sectionAnchor != nil,
                  isAvailable(feature) else { continue }
            rows.append(SettingsSidebarItem(id: .feature(feature),
                                            destination: destination,
                                            title: featureTitle(feature),
                                            icon: feature.symbolName))
        }
        if rows.isEmpty { rows.append(pageItem) }
        return rows
    }

    /// Scrolling capture shares screenshot ownership but has its own destination.
    static func screenshotRows(_ rows: [SettingsSidebarItem], language: AppLanguage)
        -> [SettingsSidebarItem] {
        guard let index = rows.firstIndex(where: { $0.id == .feature(.screenshot) }) else {
            return rows
        }
        var result = rows
        result.insert(SettingsSidebarItem(
            id: .setting(.screenshotScrolling),
            destination: ScreenCaptureTool.scrolling.settingsDestination,
            title: FeatureStrings.screenshot(language).scrollingCaptureTitle,
            icon: ScreenCaptureTool.scrolling.systemImageName), at: index + 1)
        return result
    }

    /// Splits window and control rows, and takes input, file and sound tools
    /// out of Utilities, so the sidebar groups them as the Features page does.
    /// Rows of other groups, or of no feature, stay where they are.
    static func featureGroupRows(windowsControls: [SettingsSidebarItem],
                                 utilities: [SettingsSidebarItem])
        -> (windowsDock: [SettingsSidebarItem], mouseKeyboard: [SettingsSidebarItem],
            files: [SettingsSidebarItem], sound: [SettingsSidebarItem],
            utilities: [SettingsSidebarItem]) {
        func group(_ item: SettingsSidebarItem) -> FeatureGroup? {
            if case .feature(let feature) = item.id { return feature.group }
            return AppFeature.allCases.first { $0.settingsDestination == item.destination }?.group
        }
        func moved(_ target: FeatureGroup) -> [SettingsSidebarItem] {
            utilities.filter { group($0) == target }
        }
        return (windowsControls.filter { group($0) == .windowsDock },
                windowsControls.filter { group($0) != .windowsDock } + moved(.mouseKeyboard),
                moved(.clipboardFiles), moved(.sound),
                utilities.filter { ![.mouseKeyboard, .clipboardFiles, .sound].contains(group($0)) })
    }

    static func selection(for destination: FeatureSettingsDestination,
                          in items: [SettingsSidebarItem],
                          preferredID: SettingsSidebarItem.ID? = nil)
        -> SettingsSidebarItem.ID? {
        let items = items.filter { if case .heading = $0.id { return false }; return true }
        if let preferredID,
           items.contains(where: { $0.id == preferredID && $0.destination == destination }) {
            return preferredID
        }
        if destination.sectionAnchor != nil,
           let tool = items.first(where: { $0.destination == destination }) {
            return tool.id
        }
        if items.contains(where: { $0.id == .page(destination.page) }) {
            return .page(destination.page)
        }
        return items.first(where: { $0.destination.page == destination.page })?.id
    }

    /// Splits the old Files rows into Clipboard and Finder and files.
    /// Class labels are not selectable. A class with no rows is omitted.
    static func clipboardAndFinderSections(items: [SettingsSidebarItem],
                                           clipboardTitle: String,
                                           finderTitle: String,
                                           finderClassTitle: String,
                                           fileClassTitle: String)
        -> [SettingsSidebarSection] {
        var clipboard: [SettingsSidebarItem] = []
        var finder: [SettingsSidebarItem] = []
        var files: [SettingsSidebarItem] = []
        for item in items {
            switch bucket(item) {
            case .clipboard: clipboard.append(item)
            case .finder: finder.append(item)
            case .files: files.append(item)
            case nil: break
            }
        }
        var sections: [SettingsSidebarSection] = []
        if !clipboard.isEmpty {
            sections.append(SettingsSidebarSection(id: 2, title: clipboardTitle, items: clipboard))
        }
        var finderItems: [SettingsSidebarItem] = []
        if !finder.isEmpty {
            finderItems.append(heading("finder", title: finderClassTitle))
            finderItems.append(contentsOf: finder)
        }
        if !files.isEmpty {
            finderItems.append(heading("files", title: fileClassTitle))
            finderItems.append(contentsOf: files)
        }
        if !finderItems.isEmpty {
            sections.append(SettingsSidebarSection(id: 9, title: finderTitle, items: finderItems))
        }
        return sections
    }

    private enum RowBucket {
        case clipboard, finder, files
    }

    private static func bucket(_ item: SettingsSidebarItem) -> RowBucket? {
        switch item.id {
        case .feature(let feature):
            switch feature {
            case .clipboardHistory, .pastePlain, .urlCleaner: return .clipboard
            case .finder, .finderCutPaste, .finderRename: return .finder
            case .shelf, .mediaTools: return .files
            default: return nil
            }
        case .page(let page):
            switch page {
            case .clipboard, .urlCleaner: return .clipboard
            case .cutPaste, .finder: return .finder
            case .shelf, .media: return .files
            default: return nil
            }
        case .setting, .heading: return nil
        }
    }

    private static func heading(_ id: String, title: String) -> SettingsSidebarItem {
        SettingsSidebarItem(id: .heading(id),
                            destination: FeatureSettingsDestination(.features),
                            title: title, icon: "")
    }
}

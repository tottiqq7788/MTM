// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreGraphics
import Foundation

/// What a new file is. Office and PDF bytes are minimal documents that open;
/// plain text formats may be empty.
enum FinderNewFileFormat: String, CaseIterable {
    case txt, md, csv, json, docx, xlsx, pptx, pdf

    var filenameExtension: String { rawValue }

    func contents() -> Data {
        switch self {
        case .txt, .md, .csv: return Data()
        case .json: return Data("{\n}\n".utf8)
        case .docx: return FinderOfficePackage.docx()
        case .xlsx: return FinderOfficePackage.xlsx()
        case .pptx: return FinderOfficePackage.pptx()
        case .pdf: return FinderOfficePackage.pdf()
        }
    }
}

struct FinderSelection: Equatable {
    var path: String
    var isDirectory: Bool
}

/// `besideFile` is true when the selection is a file and the new file sits
/// next to it. The path is always the directory that receives the file.
enum FinderCreatePlacement: Equatable {
    case directory(path: String, displayName: String, besideFile: Bool)
    case multiple
    case missing
}

/// The tab shown for one menu-bar open, and the manual tab to put back.
/// `selected` and `saved` are section raw values. Following twice keeps the
/// first saved tab. Choosing a tab makes that the manual one. Closing restores
/// the saved tab only when the open is still on the Finder section.
struct FinderFollowSelection: Equatable {
    var selected: String
    var saved: String?

    func followed(finderSection: String) -> FinderFollowSelection {
        guard saved == nil else { return self }
        return FinderFollowSelection(selected: finderSection, saved: selected)
    }

    func choosing(_ section: String) -> FinderFollowSelection {
        FinderFollowSelection(selected: section, saved: nil)
    }

    func closed(finderSection: String) -> FinderFollowSelection {
        guard let saved else { return self }
        return FinderFollowSelection(selected: selected == finderSection ? saved : selected, saved: nil)
    }
}

enum FinderActionsSupport {
    /// Whether this menu-bar open should show the Finder section. The caller
    /// samples the frontmost app before this app activates, and passes whether
    /// the section can currently be drawn.
    static func shouldFollowFinder(enabled: Bool,
                                   frontBundleID: String?,
                                   finderSectionVisible: Bool) -> Bool {
        enabled && finderSectionVisible && frontBundleID == finderBundleID
    }

    /// ANSI Q. Used only when an event has no unicode letter.
    static let quitKeyCode: Int64 = 12
    static let finderBundleID = "com.apple.finder"
    /// Closes windows and leaves the process running. Hiding is separate.
    static let closeWindowsSource = "tell application \"Finder\" to close every window"

    static let textRoles: Set<String> = [
        "AXTextField", "AXTextArea", "AXComboBox", "AXSecureTextField",
    ]

    /// A package is a file for this feature: new files go beside it, and
    /// jumping to it selects it instead of opening or launching it.
    static func isCreateDirectory(isDirectory: Bool, isPackage: Bool) -> Bool {
        isDirectory && !isPackage
    }

    enum Reveal: Equatable {
        case openFolder
        case selectItem
    }

    static func reveal(isDirectory: Bool, isPackage: Bool) -> Reveal {
        isCreateDirectory(isDirectory: isDirectory, isPackage: isPackage) ? .openFolder : .selectItem
    }

    /// The key chord alone, before asking which app is front or where the
    /// keyboard focus is. Ordinary typing must not pay for either question.
    static func isQuitChord(keyCode: Int64, unicode: String, flags: CGEventFlags) -> Bool {
        let modifiers = flags.intersection([
            .maskShift, .maskControl, .maskAlternate, .maskCommand, .maskSecondaryFn,
        ])
        guard modifiers == .maskCommand else { return false }
        let letter = unicode.lowercased()
        return letter == "q" || (letter.isEmpty && keyCode == quitKeyCode)
    }

    /// One selected folder is the destination. One selected file uses its
    /// parent. Nothing selected uses the front Finder window. Several
    /// selections do not create.
    static func placement(selection: [FinderSelection],
                          frontWindowDirectory: String?) -> FinderCreatePlacement {
        switch selection.count {
        case 0:
            guard let frontWindowDirectory, !frontWindowDirectory.isEmpty else { return .missing }
            let name = URL(fileURLWithPath: frontWindowDirectory).lastPathComponent
            return .directory(path: frontWindowDirectory,
                              displayName: name.isEmpty ? frontWindowDirectory : name,
                              besideFile: false)
        case 1:
            let item = selection[0]
            let url = URL(fileURLWithPath: item.path)
            if item.isDirectory {
                let name = url.lastPathComponent
                return .directory(path: item.path,
                                  displayName: name.isEmpty ? item.path : name,
                                  besideFile: false)
            }
            let parent = url.deletingLastPathComponent().path
            guard !parent.isEmpty else { return .missing }
            return .directory(path: parent, displayName: url.lastPathComponent, besideFile: true)
        default:
            return .multiple
        }
    }

    /// Keeps a typed extension when it already matches. Rejects empty names
    /// and names that contain a slash or colon.
    static func filename(draft: String, extension ext: String) -> String? {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != ".", trimmed != ".." else { return nil }
        guard !trimmed.contains("/"), !trimmed.contains(":") else { return nil }
        guard !trimmed.unicodeScalars.contains(where: { $0.value < 32 }) else { return nil }
        let suffix = "." + ext.lowercased()
        let name = trimmed.lowercased().hasSuffix(suffix) ? trimmed : trimmed + "." + ext
        guard Data(name.utf8).count <= 255 else { return nil }
        return name
    }

    static func conflicts(_ name: String, existing: Set<String>) -> Bool {
        existing.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// Absolute paths, one per line, with no surrounding decoration.
    static func copiedPaths(_ paths: [String]) -> String {
        paths.joined(separator: "\n")
    }

    /// The first existing path in the clipboard text. `file://` URLs count.
    /// A wrapped path that is not itself a file stays unresolved.
    static func clipboardPath(_ text: String, exists: (String) -> Bool) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var candidates = [trimmed]
        candidates.append(contentsOf: trimmed.split(whereSeparator: \.isNewline).map {
            String($0).trimmingCharacters(in: .whitespacesAndNewlines)
        })
        for candidate in candidates where !candidate.isEmpty {
            let path = normalizedPath(candidate)
            if exists(path) { return path }
        }
        return nil
    }

    static func normalizedPath(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("file://"), let url = URL(string: trimmed) {
            return url.path
        }
        return trimmed
    }

    /// Bare ⌘Q while Finder is front and the key focus is not a text field.
    /// Caps Lock is ignored. Any other modifier, or a text field, passes through.
    static func shouldDismissFinder(keyCode: Int64,
                                    unicode: String,
                                    flags: CGEventFlags,
                                    finderIsFrontmost: Bool,
                                    focusedRole: String?,
                                    enabled: Bool) -> Bool {
        guard enabled, finderIsFrontmost, isQuitChord(keyCode: keyCode, unicode: unicode, flags: flags) else {
            return false
        }
        if let focusedRole, textRoles.contains(focusedRole) { return false }
        return true
    }
}

enum FinderOfficePackage {
    static func docx() -> Data { archive(docxEntries) }
    static func xlsx() -> Data { archive(xlsxEntries) }
    static func pptx() -> Data { archive(pptxEntries) }

    static func pdf() -> Data {
        let objects = [
            "<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R >>",
            "<< /Length 0 >>\nstream\nendstream",
        ]
        var body = "%PDF-1.4\n"
        var offsets = [0]
        for (index, object) in objects.enumerated() {
            offsets.append(body.utf8.count)
            body += "\(index + 1) 0 obj\n\(object)\nendobj\n"
        }
        let xrefAt = body.utf8.count
        body += "xref\n0 \(objects.count + 1)\n"
        body += "0000000000 65535 f \n"
        for offset in offsets.dropFirst() {
            body += String(format: "%010d 00000 n \n", offset)
        }
        body += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R >>\n"
        body += "startxref\n\(xrefAt)\n%%EOF\n"
        return Data(body.utf8)
    }

    private static func archive(_ entries: [String: String]) -> Data {
        StoredZip.archive(entries.keys.sorted().map { ($0, Data(entries[$0, default: ""].utf8)) })
    }

    private static let docxEntries = [
        "[Content_Types].xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
        </Types>
        """,
        "_rels/.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
        </Relationships>
        """,
        "word/document.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p/></w:body></w:document>
        """,
        "word/_rels/document.xml.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>
        """,
    ]

    private static let xlsxEntries = [
        "[Content_Types].xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
        <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
        </Types>
        """,
        "_rels/.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
        """,
        "xl/workbook.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets></workbook>
        """,
        "xl/_rels/workbook.xml.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
        </Relationships>
        """,
        "xl/worksheets/sheet1.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData/></worksheet>
        """,
    ]

    private static let pptxEntries = [
        "[Content_Types].xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
        <Override PartName="/ppt/slides/slide1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>
        <Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>
        <Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>
        <Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>
        </Types>
        """,
        "_rels/.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
        </Relationships>
        """,
        "ppt/presentation.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
        <p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>
        <p:sldIdLst><p:sldId id="256" r:id="rId2"/></p:sldIdLst>
        <p:sldSz cx="9144000" cy="6858000"/><p:notesSz cx="6858000" cy="9144000"/>
        </p:presentation>
        """,
        "ppt/_rels/presentation.xml.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>
        <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide1.xml"/>
        </Relationships>
        """,
        "ppt/slides/slide1.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
        <p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>
        <p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>
        </p:sld>
        """,
        "ppt/slides/_rels/slide1.xml.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
        </Relationships>
        """,
        "ppt/slideLayouts/slideLayout1.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank">
        <p:cSld name="Blank"><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>
        <p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>
        </p:sldLayout>
        """,
        "ppt/slideLayouts/_rels/slideLayout1.xml.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>
        </Relationships>
        """,
        "ppt/slideMasters/slideMaster1.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
        <p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr/></p:spTree></p:cSld>
        <p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>
        <p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>
        </p:sldMaster>
        """,
        "ppt/slideMasters/_rels/slideMaster1.xml.rels": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
        <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/>
        </Relationships>
        """,
        "ppt/theme/theme1.xml": """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="Office">
        <a:themeElements>
        <a:clrScheme name="Office"><a:dk1><a:sysClr val="windowText" lastClr="000000"/></a:dk1><a:lt1><a:sysClr val="window" lastClr="FFFFFF"/></a:lt1><a:dk2><a:srgbClr val="1F497D"/></a:dk2><a:lt2><a:srgbClr val="EEECE1"/></a:lt2><a:accent1><a:srgbClr val="4F81BD"/></a:accent1><a:accent2><a:srgbClr val="C0504D"/></a:accent2><a:accent3><a:srgbClr val="9BBB59"/></a:accent3><a:accent4><a:srgbClr val="8064A2"/></a:accent4><a:accent5><a:srgbClr val="4BACC6"/></a:accent5><a:accent6><a:srgbClr val="F79646"/></a:accent6><a:hlink><a:srgbClr val="0000FF"/></a:hlink><a:folHlink><a:srgbClr val="800080"/></a:folHlink></a:clrScheme>
        <a:fontScheme name="Office"><a:majorFont><a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/></a:majorFont><a:minorFont><a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/></a:minorFont></a:fontScheme>
        <a:fmtScheme name="Office"><a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst><a:lnStyleLst><a:ln w="6350"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln></a:lnStyleLst><a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst><a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst></a:fmtScheme>
        </a:themeElements>
        </a:theme>
        """,
    ]
}

private enum CRC32 {
    static func hash(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB8_8320 : crc >> 1
            }
        }
        return ~crc
    }
}

private enum StoredZip {
    static func archive(_ entries: [(name: String, data: Data)]) -> Data {
        var local = Data()
        var central = Data()
        var offset: UInt32 = 0
        for entry in entries {
            let name = Data(entry.name.utf8)
            let crc = CRC32.hash(entry.data)
            let size = UInt32(entry.data.count)
            var header = Data()
            header.appendLittle(UInt32(0x0403_4b50))
            header.appendLittle(UInt16(20))
            header.appendLittle(UInt16(0))
            header.appendLittle(UInt16(0))
            header.appendLittle(UInt16(0))
            header.appendLittle(UInt16(0))
            header.appendLittle(crc)
            header.appendLittle(size)
            header.appendLittle(size)
            header.appendLittle(UInt16(name.count))
            header.appendLittle(UInt16(0))
            header.append(name)
            header.append(entry.data)
            local.append(header)

            var directory = Data()
            directory.appendLittle(UInt32(0x0201_4b50))
            directory.appendLittle(UInt16(20))
            directory.appendLittle(UInt16(20))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(crc)
            directory.appendLittle(size)
            directory.appendLittle(size)
            directory.appendLittle(UInt16(name.count))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(UInt16(0))
            directory.appendLittle(UInt32(0))
            directory.appendLittle(offset)
            directory.append(name)
            central.append(directory)
            offset += UInt32(header.count)
        }
        var end = Data()
        end.appendLittle(UInt32(0x0605_4b50))
        end.appendLittle(UInt16(0))
        end.appendLittle(UInt16(0))
        end.appendLittle(UInt16(entries.count))
        end.appendLittle(UInt16(entries.count))
        end.appendLittle(UInt32(central.count))
        end.appendLittle(UInt32(local.count))
        end.appendLittle(UInt16(0))
        local.append(central)
        local.append(end)
        return local
    }
}

private extension Data {
    mutating func appendLittle(_ value: UInt16) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }

    mutating func appendLittle(_ value: UInt32) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }
}

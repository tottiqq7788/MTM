// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The todo file in the app's Application Support container. A missing file
/// becomes a new document. A file this version cannot read is left untouched.
enum TodoStore {
    static let fileName = "todos.json"

    enum Load: Equatable {
        case document(TodoDocument)
        case missing
        case unreadable
    }

    static func fileURL(in directory: URL) -> URL {
        directory.appendingPathComponent(fileName, isDirectory: false)
    }

    static func load(from directory: URL) -> Load {
        let url = fileURL(in: directory)
        guard FileManager.default.fileExists(atPath: url.path) else { return .missing }
        guard let data = try? Data(contentsOf: url),
              let document = decode(data),
              TodoLibrary.isReadable(document) else { return .unreadable }
        return .document(document)
    }

    @discardableResult
    static func save(_ document: TodoDocument, to directory: URL) -> Bool {
        guard TodoLibrary.isReadable(document),
              PrivateFileStore.createDirectory(at: directory, container: directory),
              let data = encode(document) else { return false }
        return PrivateFileStore.write(data, to: fileURL(in: directory))
    }

    static func encode(_ document: TodoDocument) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(document)
    }

    static func decode(_ data: Data) -> TodoDocument? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(TodoDocument.self, from: data)
    }
}

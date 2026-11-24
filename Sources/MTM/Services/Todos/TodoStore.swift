// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The todo file in the app's Application Support container. A missing file
/// becomes a new document. A file this version cannot read is left untouched.
/// Schema 1 is migrated into the inbox on read and written back as schema 2.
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
        guard let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let schema = envelope["schema"] as? Int else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if schema == 1 {
            guard let legacy = try? decoder.decode(TodoLegacyDocument.self, from: data) else { return nil }
            return TodoLibrary.migrated(legacy)
        }
        guard schema == TodoDocument.schema else { return nil }
        return try? decoder.decode(TodoDocument.self, from: data)
    }
}

// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct AgentSession: Codable, Equatable {
    var id: UUID
    var title: String
    var updatedAt: Date
    var messages: [AgentWireMessage]
}

struct AgentSessionSummary: Equatable, Identifiable {
    var id: UUID
    var title: String
    var updatedAt: Date
}

/// Sessions live under Application Support, owner-only. Clipboard text is
/// replaced before a file is written.
enum AgentHistoryStore {
    static func directory(in container: URL) -> URL {
        container.appendingPathComponent("agent", isDirectory: true)
            .appendingPathComponent("sessions", isDirectory: true)
    }

    @discardableResult
    static func save(_ session: AgentSession, container: URL, now: Date = Date(), retentionDays: Int = 30) -> Bool {
        let folder = directory(in: container)
        guard PrivateFileStore.createDirectory(at: folder, container: container) else { return false }
        var stored = session
        stored.messages = AgentSupport.redactTranscript(session.messages)
        stored.updatedAt = now
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(stored) else { return false }
        let url = folder.appendingPathComponent(stored.id.uuidString + ".json")
        guard PrivateFileStore.write(data, to: url) else { return false }
        purgeExpired(container: container, now: now, retentionDays: retentionDays)
        return true
    }

    static func load(_ id: UUID, container: URL) -> AgentSession? {
        let url = directory(in: container).appendingPathComponent(id.uuidString + ".json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(AgentSession.self, from: data)
    }

    static func summaries(container: URL, now: Date = Date(), retentionDays: Int = 30) -> [AgentSessionSummary] {
        purgeExpired(container: container, now: now, retentionDays: retentionDays)
        let folder = directory(in: container)
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return urls.compactMap { url -> AgentSessionSummary? in
            guard url.pathExtension == "json",
                  let data = try? Data(contentsOf: url),
                  let session = try? decoder.decode(AgentSession.self, from: data) else { return nil }
            return AgentSessionSummary(id: session.id, title: session.title, updatedAt: session.updatedAt)
        }.sorted { $0.updatedAt > $1.updatedAt }
    }

    static func usage(container: URL) -> (count: Int, bytes: Int) {
        let folder = directory(in: container)
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        var bytes = 0
        var count = 0
        for url in urls where url.pathExtension == "json" {
            count += 1
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            bytes += size
        }
        return (count, bytes)
    }

    static func fileMode(container: URL, id: UUID) -> Int? {
        let url = directory(in: container).appendingPathComponent(id.uuidString + ".json")
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let mode = attributes[.posixPermissions] as? Int else { return nil }
        return mode & 0o777
    }

    static func delete(_ id: UUID, container: URL) {
        let url = directory(in: container).appendingPathComponent(id.uuidString + ".json")
        try? FileManager.default.removeItem(at: url)
    }

    static func clear(container: URL) {
        let folder = directory(in: container)
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)) ?? []
        for url in urls where url.pathExtension == "json" {
            try? FileManager.default.removeItem(at: url)
        }
    }

    static func purgeExpired(container: URL, now: Date, retentionDays: Int) {
        let days = AgentSupport.sanitizedRetentionDays(retentionDays)
        let folder = directory(in: container)
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let lifetime = TimeInterval(days * 24 * 60 * 60)
        for url in urls where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let session = try? decoder.decode(AgentSession.self, from: data) else { continue }
            if now.timeIntervalSince(session.updatedAt) > lifetime {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    static func title(for text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Agent" }
        if trimmed.count <= 40 { return trimmed }
        return String(trimmed.prefix(40))
    }
}

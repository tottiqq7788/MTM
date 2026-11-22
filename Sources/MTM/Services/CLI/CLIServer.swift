// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation
import os

/// One local socket, owner-only, inside this app's Application Support container.
/// Each connection is one JSON request and one JSON response. Nothing listens on TCP.
final class CLIServer {
    static let shared = CLIServer()

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "mtm", category: "cli")
    private let queue = DispatchQueue(label: "com.mtm.app.cli", qos: .userInitiated)
    private let state = NSLock()
    private var listenFD: Int32 = -1
    private var socketPath: String?
    private var stopped = false

    private init() {}

    func start() {
        queue.async { [weak self] in self?.listen() }
    }

    func stop() {
        state.lock()
        stopped = true
        let fd = listenFD
        let path = socketPath
        listenFD = -1
        state.unlock()
        if fd >= 0 { close(fd) }
        if let path { unlink(path) }
    }

    private func listen() {
        guard let container = PrivateFileStore.containerURL,
              PrivateFileStore.createDirectory(at: container),
              let url = CLISocket.fileURL(bundleID: container.lastPathComponent),
              let address = CLISocket.prepareAddress(url.path) else {
            log.error("CLI socket path is unavailable")
            return
        }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            log.error("CLI socket failed")
            return
        }
        unlink(url.path)
        let bound: Int32 = withUnsafePointer(to: address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { raw in
                bind(fd, raw, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bound == 0 else {
            close(fd)
            log.error("CLI bind failed")
            return
        }
        chmod(url.path, 0o600)
        guard Darwin.listen(fd, 4) == 0 else {
            close(fd)
            unlink(url.path)
            log.error("CLI listen failed")
            return
        }
        state.lock()
        if stopped {
            state.unlock()
            close(fd)
            unlink(url.path)
            return
        }
        listenFD = fd
        socketPath = url.path
        state.unlock()

        while true {
            let client = accept(fd, nil, nil)
            if client < 0 {
                if errno == EINTR { continue }
                break
            }
            serve(client)
        }
    }

    private func serve(_ client: Int32) {
        defer { close(client) }
        var timeout = timeval(tv_sec: 10, tv_usec: 0)
        setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(client, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var uid: uid_t = 0
        var gid: gid_t = 0
        guard getpeereid(client, &uid, &gid) == 0,
              CLIPeer.accept(peerUID: uid, currentUID: getuid()) else {
            write(client, CLIResponse.failure("", .failed, "The caller is a different user."))
            return
        }
        guard let payload = readMessage(client), let request = CLICodec.decodeRequest(payload) else {
            write(client, CLIResponse.failure("", .usage, "The request is not one JSON object."))
            return
        }
        let result = CLIDispatcher.handle(request)
        write(client, result.response)
        if let followUp = result.afterResponse {
            DispatchQueue.main.async(execute: followUp)
        }
    }

    private func readMessage(_ client: Int32) -> Data? {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while data.count < CLISocket.maxMessageBytes {
            let count = read(client, &buffer, buffer.count)
            if count == 0 { break }
            if count < 0 {
                if errno == EINTR { continue }
                return nil
            }
            data.append(buffer, count: count)
            if data.contains(0x0A) { break }
        }
        guard let newline = data.firstIndex(of: 0x0A), data.count <= CLISocket.maxMessageBytes else {
            return nil
        }
        return Data(data[..<newline])
    }

    private func write(_ client: Int32, _ response: CLIResponse) {
        var bytes = Array(CLICodec.responseLine(response).utf8)
        bytes.append(0x0A)
        var sent = 0
        while sent < bytes.count {
            let count = bytes[sent...].withUnsafeBytes { raw -> Int in
                guard let base = raw.baseAddress else { return -1 }
                return Darwin.write(client, base, raw.count)
            }
            if count < 0 {
                if errno == EINTR { continue }
                return
            }
            sent += count
        }
    }
}

struct CLIDispatchResult {
    var response: CLIResponse
    var afterResponse: (() -> Void)?

    init(response: CLIResponse, afterResponse: (() -> Void)? = nil) {
        self.response = response
        self.afterResponse = afterResponse
    }
}

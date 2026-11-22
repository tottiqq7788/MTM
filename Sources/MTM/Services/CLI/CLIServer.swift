// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Darwin
import Foundation
import os

/// One local socket, owner-only, inside this app's Application Support container.
/// Each connection is one JSON request and one JSON response. Nothing listens on TCP.
final class CLIServer {
    static let shared = CLIServer()

    private enum Phase { case idle, listening, stopped }

    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "mtm", category: "cli")
    private let queue = DispatchQueue(label: "\(Bundle.main.bundleIdentifier ?? "mtm").cli.listen",
                                      qos: .userInitiated)
    /// Commands run here, one at a time, so accept is not stuck behind a port
    /// listing or a Finder restart. Serial on purpose: two mutations must not
    /// overlap, and a handler may block this queue while it waits for main.
    private let clients = DispatchQueue(label: "\(Bundle.main.bundleIdentifier ?? "mtm").cli.clients",
                                        qos: .userInitiated)
    private let state = NSLock()
    private var phase: Phase = .idle
    private var listenFD: Int32 = -1
    private var socketPath: String?

    private init() {}

    func start() {
        state.lock()
        guard phase == .idle else {
            state.unlock()
            return
        }
        phase = .listening
        state.unlock()
        queue.async { [weak self] in self?.listen() }
    }

    func stop() {
        state.lock()
        phase = .stopped
        let fd = listenFD
        let path = socketPath
        listenFD = -1
        socketPath = nil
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
            abandon(fd: -1, path: nil)
            return
        }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            log.error("CLI socket failed")
            abandon(fd: -1, path: nil)
            return
        }
        CLIChannel.disableSigpipe(fd)
        unlink(url.path)
        let bound: Int32 = withUnsafePointer(to: address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { raw in
                bind(fd, raw, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bound == 0 else {
            let code = errno
            close(fd)
            log.error("CLI bind failed: \(code)")
            abandon(fd: -1, path: nil)
            return
        }
        chmod(url.path, 0o600)
        guard Darwin.listen(fd, 16) == 0 else {
            let code = errno
            close(fd)
            unlink(url.path)
            log.error("CLI listen failed: \(code)")
            abandon(fd: -1, path: nil)
            return
        }
        state.lock()
        guard phase == .listening else {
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
            state.lock()
            let alive = phase == .listening && listenFD == fd
            state.unlock()
            guard alive else {
                close(client)
                break
            }
            clients.async { [weak self] in self?.serve(client) }
        }
    }

    /// A failed start must not stay in `.listening`, or a later stop is the
    /// only way to notice that nothing is bound.
    private func abandon(fd: Int32, path: String?) {
        if fd >= 0 { close(fd) }
        if let path { unlink(path) }
        state.lock()
        if phase == .listening && listenFD < 0 { phase = .stopped }
        state.unlock()
    }

    private func serve(_ client: Int32) {
        defer { close(client) }
        CLIChannel.disableSigpipe(client)
        CLIChannel.setTimeout(client, seconds: 10)
        var uid: uid_t = 0
        var gid: gid_t = 0
        guard getpeereid(client, &uid, &gid) == 0,
              CLIPeer.accept(peerUID: uid, currentUID: getuid()) else {
            write(client, CLIResponse.failure("", .failed, "The caller is a different user."))
            return
        }
        guard let payload = CLIChannel.readFrame(client), let request = CLICodec.decodeRequest(payload) else {
            write(client, CLIResponse.failure("", .usage, "The request is not one JSON object."))
            return
        }
        let result = CLIDispatcher.handle(request)
        write(client, result.response)
        if let followUp = result.afterResponse {
            DispatchQueue.main.async(execute: followUp)
        }
    }

    private func write(_ client: Int32, _ response: CLIResponse) {
        _ = CLIChannel.writeFrame(client, payload: Data(CLICodec.responseLine(response).utf8))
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

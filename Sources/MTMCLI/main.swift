// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Darwin
import Foundation

/// Thin client. Privacy permissions stay with the running menu-bar app.
@main
enum MTMCLI {
    static func main() {
        let invocation = CLIInvocation.parse(Array(CommandLine.arguments.dropFirst()))
        if let error = invocation.error {
            emit(.failure("", .usage, error))
        }
        if invocation.help {
            emit(.success("help", CLICodec.catalog()))
        }
        guard let command = invocation.command else {
            emit(.failure("", .usage, "Name a command. Run mtm help for the catalog."))
        }
        let request = CLIRequest(id: command.rawValue, args: invocation.args, confirm: invocation.confirm)
        switch resolve(invocation) {
        case .refused(let response):
            emit(response)
        case .path(let path):
            emit(exchange(path, request))
        }
    }

    private enum SocketTarget {
        case path(String)
        case refused(CLIResponse)
    }

    private static func resolve(_ invocation: CLIInvocation) -> SocketTarget {
        if let path = invocation.socketPath, !path.isEmpty {
            return .path(path)
        }
        let requested = invocation.bundleID.map { [$0] } ?? CLISocket.knownBundleIDs
        let running = requested.filter(isRunning)
        if running.isEmpty {
            return .refused(CLIResponse.failure("", .appNotRunning, "MTM is not running."))
        }
        if running.count > 1 {
            return .refused(CLIResponse.failure("", .usage,
                                                "More than one MTM is running. Pass --bundle-id \(running.joined(separator: " or "))."))
        }
        guard let url = CLISocket.fileURL(bundleID: running[0]) else {
            return .refused(CLIResponse.failure("", .failed, "The CLI socket path is unavailable."))
        }
        return .path(url.path)
    }

    private static func isRunning(_ bundleID: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    private static func exchange(_ path: String, _ request: CLIRequest) -> CLIResponse {
        guard let address = CLISocket.prepareAddress(path) else {
            return .failure(request.id, .failed, "The CLI socket path is too long.")
        }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            return .failure(request.id, .failed, "Could not open a socket.")
        }
        defer { close(fd) }
        var timeout = timeval(tv_sec: 15, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        let connected = withUnsafePointer(to: address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { raw in
                connect(fd, raw, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else {
            if CLISocket.knownBundleIDs.contains(where: isRunning) {
                return .failure(request.id, .failed,
                                "MTM is not accepting CLI connections. Restart MTM and try again.")
            }
            return .failure(request.id, .appNotRunning, "MTM is not running.")
        }
        var bytes = Array(CLICodec.encode(request))
        bytes.append(0x0A)
        var sent = 0
        while sent < bytes.count {
            let count = bytes[sent...].withUnsafeBytes { raw -> Int in
                guard let base = raw.baseAddress else { return -1 }
                return Darwin.write(fd, base, raw.count)
            }
            if count < 0 {
                if errno == EINTR { continue }
                return .failure(request.id, .failed, "The request was not written.")
            }
            sent += count
        }
        guard let payload = readMessage(fd), let response = CLICodec.decodeResponse(payload) else {
            return .failure(request.id, .failed, "MTM did not return JSON.")
        }
        return response
    }

    private static func readMessage(_ fd: Int32) -> Data? {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while data.count < CLISocket.maxMessageBytes {
            let count = read(fd, &buffer, buffer.count)
            if count == 0 { break }
            if count < 0 {
                if errno == EINTR { continue }
                return nil
            }
            data.append(buffer, count: count)
            if data.contains(0x0A) { break }
        }
        guard let newline = data.firstIndex(of: 0x0A) else { return nil }
        return Data(data[..<newline])
    }

    private static func emit(_ response: CLIResponse) -> Never {
        print(CLICodec.responseLine(response))
        exit(response.exitCode)
    }
}

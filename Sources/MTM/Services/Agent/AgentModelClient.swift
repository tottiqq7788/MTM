// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// One OpenAI-compatible chat completion. Cookies are not stored. The call
/// exists only while a message is being sent or the connection is being tested.
final class AgentModelClient {
    private let session: URLSession
    private let lock = NSLock()
    private var task: URLSessionDataTask?

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 60
            configuration.httpShouldSetCookies = false
            configuration.httpCookieAcceptPolicy = .never
            self.session = URLSession(configuration: configuration)
        }
    }

    func cancel() {
        lock.lock()
        task?.cancel()
        lock.unlock()
    }

    func complete(url: URL, model: String, apiKey: String, messages: [AgentWireMessage]) -> AgentModelOutcome {
        let body = AgentSupport.requestBody(model: model, messages: messages)
        switch send(url: url, apiKey: apiKey, body: body) {
        case .failure(let error):
            return .failed(error.message)
        case .success(let data):
            switch AgentSupport.parseModelReply(data) {
            case .failure(let error): return .failed(error.message)
            case .success(let reply): return .reply(reply)
            }
        }
    }

    func testConnection(url: URL, model: String, apiKey: String) -> Result<Void, AgentReplyError> {
        let probe = AgentWireMessage.user("Reply with ok.")
        var body = AgentSupport.requestBody(model: model, messages: [probe])
        if var object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
            object["max_tokens"] = 16
            body = (try? JSONSerialization.data(withJSONObject: object)) ?? body
        }
        switch send(url: url, apiKey: apiKey, body: body) {
        case .failure(let error):
            return .failure(error)
        case .success(let data):
            switch AgentSupport.parseModelReply(data) {
            case .failure(let error): return .failure(error)
            case .success: return .success(())
            }
        }
    }

    private func send(url: URL, apiKey: String, body: Data) -> Result<Data, AgentReplyError> {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let authorization = AgentSupport.authorizationHeader(apiKey: apiKey) {
            request.setValue(authorization, forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body
        let box = ResultBox()
        let semaphore = DispatchSemaphore(value: 0)
        let task = session.dataTask(with: request) { data, response, error in
            if let error = error as NSError?, error.code == NSURLErrorCancelled {
                box.result = .failure(AgentReplyError(message: "The request was stopped."))
            } else if let error {
                box.result = .failure(AgentReplyError(message: error.localizedDescription))
            } else if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                box.result = .failure(AgentReplyError(message: Self.httpFailure(status: http.statusCode, data: data)))
            } else if let data {
                box.result = .success(data)
            } else {
                box.result = .failure(AgentReplyError(message: "The model returned nothing."))
            }
            semaphore.signal()
        }
        lock.lock()
        self.task = task
        lock.unlock()
        task.resume()
        _ = semaphore.wait(timeout: .now() + 70)
        lock.lock()
        self.task = nil
        lock.unlock()
        return box.result ?? .failure(AgentReplyError(message: "The model did not answer in time."))
    }

    private static func httpFailure(status: Int, data: Data?) -> String {
        if let data, case .failure(let error) = AgentSupport.parseModelReply(data) {
            return error.message
        }
        return "The model service returned \(status)."
    }
}

private final class ResultBox: @unchecked Sendable {
    var result: Result<Data, AgentReplyError>?
}

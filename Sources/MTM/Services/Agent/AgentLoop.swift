// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum AgentLoopEvent: Equatable {
    case thinking
    case step(command: String, args: String, outcome: String, detail: String)
    case waiting(command: String, args: String, summary: String)
    case answer(String)
}

struct AgentLoopResult: Equatable {
    var reply: String
    var messages: [AgentWireMessage]
    var stopped: Bool
}

/// One user message, then tool calls, until the model answers, the cap is hit,
/// or the person stops the run. With confirmation on, `--yes` is added only
/// after the person allows that call. With it off, the loop adds `--yes`
/// itself once the command asks for confirmation. The model never supplies it.
enum AgentLoop {
    static func run(history: [AgentWireMessage],
                    userText: String,
                    catalogPrompt: String,
                    instructions: String,
                    allowed: Set<String>,
                    summaries: [String: String],
                    maxToolCalls: Int,
                    requireConfirmation: Bool = true,
                    model: ([AgentWireMessage]) -> AgentModelOutcome,
                    tool: (_ arguments: [String], _ confirm: Bool) -> String,
                    confirm: (_ command: String, _ argsLine: String, _ summary: String) -> AgentConfirmChoice,
                    isCancelled: () -> Bool,
                    onEvent: ((AgentLoopEvent) -> Void)? = nil) -> AgentLoopResult {
        let limit = AgentSupport.sanitizedMaxToolCalls(maxToolCalls)
        var transcript = history
        transcript.append(.user(userText))
        var working = [AgentWireMessage.system(AgentSupport.systemPrompt(
            catalogPrompt: catalogPrompt, instructions: instructions,
            asksConfirmation: requireConfirmation))] + transcript
        var used = 0

        while true {
            if isCancelled() {
                return finish(transcript, reply: "", stopped: true, onEvent: onEvent)
            }
            if used >= limit {
                let reply = "Stopped after \(limit) tool calls."
                transcript.append(.assistant(reply, calls: []))
                return finish(transcript, reply: reply, stopped: true, onEvent: onEvent)
            }
            onEvent?(.thinking)
            switch model(working) {
            case .failed(let message):
                transcript.append(.assistant(message, calls: []))
                return finish(transcript, reply: message, stopped: true, onEvent: onEvent)
            case .reply(let reply):
                if reply.calls.isEmpty {
                    let text = reply.content ?? ""
                    transcript.append(.assistant(text, calls: []))
                    working.append(.assistant(text, calls: []))
                    return finish(transcript, reply: text, stopped: false, onEvent: onEvent)
                }
                let assistant = AgentWireMessage.assistant(reply.content, calls: reply.calls)
                transcript.append(assistant)
                working.append(assistant)
                for call in reply.calls {
                    if isCancelled() {
                        return finish(transcript, reply: "", stopped: true, onEvent: onEvent)
                    }
                    if used >= limit {
                        let note = AgentSupport.failureJSON(
                            id: call.command, code: "failed",
                            message: "The tool-call limit was reached.")
                        let toolMessage = AgentWireMessage.tool(id: call.id, content: note)
                        transcript.append(toolMessage)
                        working.append(toolMessage)
                        let replyText = "Stopped after \(limit) tool calls."
                        transcript.append(.assistant(replyText, calls: []))
                        return finish(transcript, reply: replyText, stopped: true, onEvent: onEvent)
                    }
                    used += 1
                    let outcome = execute(call, allowed: allowed, summaries: summaries,
                                          requireConfirmation: requireConfirmation,
                                          tool: tool, confirm: confirm, isCancelled: isCancelled, onEvent: onEvent)
                    if outcome.stopped {
                        return finish(transcript, reply: "", stopped: true, onEvent: onEvent)
                    }
                    let toolMessage = AgentWireMessage.tool(id: call.id, content: outcome.detail)
                    transcript.append(toolMessage)
                    working.append(toolMessage)
                }
            }
        }
    }

    private struct Execution {
        var detail: String
        var stopped: Bool
    }

    private static func execute(_ call: AgentWireCall,
                                allowed: Set<String>,
                                summaries: [String: String],
                                requireConfirmation: Bool,
                                tool: (_ arguments: [String], _ confirm: Bool) -> String,
                                confirm: (_ command: String, _ argsLine: String, _ summary: String) -> AgentConfirmChoice,
                                isCancelled: () -> Bool,
                                onEvent: ((AgentLoopEvent) -> Void)?) -> Execution {
        let command = call.command == "mtm" ? "" : call.command
        switch AgentSupport.plan(command: command, args: call.arguments, allowed: allowed) {
        case .rejected(let json):
            onEvent?(.step(command: command, args: "", outcome: "rejected", detail: json))
            return Execution(detail: json, stopped: false)
        case .arguments(let arguments):
            let args = AgentSupport.argsLine(arguments)
            let summary = AgentSupport.summary(for: command, summaries: summaries)
            var detail = tool(arguments, false)
            var outcome = AgentSupport.succeeded(detail) ? "success" : "failed"
            if AgentSupport.needsConfirmation(detail), !requireConfirmation {
                detail = tool(arguments, true)
                outcome = AgentSupport.succeeded(detail) ? "confirmed" : "failed"
            } else if AgentSupport.needsConfirmation(detail) {
                onEvent?(.waiting(command: command, args: args, summary: summary))
                if isCancelled() { return Execution(detail: detail, stopped: true) }
                switch confirm(command, args, summary) {
                case .allow:
                    detail = tool(arguments, true)
                    outcome = AgentSupport.succeeded(detail) ? "confirmed" : "failed"
                case .decline:
                    detail = AgentSupport.personResult(command: command, timedOut: false)
                    outcome = "declined"
                case .timeout:
                    detail = AgentSupport.personResult(command: command, timedOut: true)
                    outcome = "timedOut"
                case .stopped:
                    return Execution(detail: detail, stopped: true)
                }
            }
            onEvent?(.step(command: command, args: args, outcome: outcome, detail: detail))
            return Execution(detail: detail, stopped: false)
        }
    }

    private static func finish(_ transcript: [AgentWireMessage],
                               reply: String,
                               stopped: Bool,
                               onEvent: ((AgentLoopEvent) -> Void)?) -> AgentLoopResult {
        if !reply.isEmpty { onEvent?(.answer(reply)) }
        return AgentLoopResult(reply: reply, messages: transcript, stopped: stopped)
    }
}

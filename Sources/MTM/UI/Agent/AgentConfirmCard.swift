// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct AgentConfirmCard: View {
    let pending: AgentPendingConfirm
    let allow: () -> Void
    let decline: () -> Void

    var body: some View {
        let strings = FeatureStrings.agent(L10n.shared.language)
        VStack(alignment: .leading, spacing: 10) {
            Text(strings.confirmTitle)
                .font(.headline)
            Text(pending.command)
                .font(.body.monospaced())
            if !pending.args.isEmpty {
                Text(pending.args)
                    .font(.callout.monospaced())
                    .foregroundStyle(.secondary)
            }
            Text(pending.summary)
                .font(.callout)
            HStack {
                Button(strings.decline, action: decline)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Text("\(pending.remaining)s")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button(strings.allowOnce, action: allow)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.35)))
    }
}

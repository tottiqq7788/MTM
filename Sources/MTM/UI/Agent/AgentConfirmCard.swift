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
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(.orange)
                Text(strings.confirmTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TodoChrome.inkStrong)
            }
            Text(pending.summary)
                .font(.system(size: 13))
                .foregroundStyle(TodoChrome.ink)
            VStack(alignment: .leading, spacing: 4) {
                Text(pending.command)
                    .font(.system(size: 12, weight: .medium).monospaced())
                if !pending.args.isEmpty {
                    Text(pending.args)
                        .font(.system(size: 12).monospaced())
                        .foregroundStyle(TodoChrome.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(TodoChrome.inputBackground))
            HStack(spacing: 10) {
                Button(strings.decline, action: decline)
                    .buttonStyle(TodoStrokedButton())
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Text("\(pending.remaining)s")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(TodoChrome.muted)
                Button(strings.allowOnce, action: allow)
                    .buttonStyle(TodoFilledButton(tint: .orange))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(TodoChrome.raised))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.orange.opacity(0.45)))
        .shadow(color: .black.opacity(0.06), radius: 8, y: 2)
    }
}

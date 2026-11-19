// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct FinderSettings: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var permissions = Permissions.shared
    @AppStorage(DefaultsKey.finderDismissEnabled) private var dismissEnabled = false

    private var text: FinderActionsFeatureStrings {
        FeatureStrings.finder(l10n.language)
    }

    var body: some View {
        Form {
            Section {
                Text(text.actionsNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                Toggle(text.dismissTitle, isOn: $dismissEnabled)
                    .onChange(of: dismissEnabled) { _, enabled in
                        FinderActionsService.shared.syncWithPreferences()
                        if enabled && !permissions.accessibility {
                            Permissions.shared.requestAccessibility()
                        }
                    }
                Text(text.dismissCaption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if dismissEnabled && !permissions.accessibility {
                    Button(l10n.s.permissionRequest) {
                        Permissions.shared.requestAccessibility()
                        Permissions.shared.openAccessibilitySettings()
                    }
                }
            }
            .settingsFormSectionAnchor(.finder)
        }
        .formStyle(.grouped)
    }
}

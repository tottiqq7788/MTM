// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

/// MTM does not rename or remove another application's bundle.
enum BundleMigration {
    @discardableResult
    static func run() -> Bool { false }
}

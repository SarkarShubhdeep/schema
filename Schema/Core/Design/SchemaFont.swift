//
//  SchemaFont.swift
//  Schema
//
//  Type styles. All text is SF Pro, the system font (#147): Apple tunes it
//  for each size, so it stays readable from 11pt labels to page titles and
//  matches the rest of macOS. Schema's character comes from its colors,
//  shapes and layout, not its typeface.
//

import SwiftUI

extension Font {
    /// SF Pro at a size from Schema's scale.
    static func schema(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    // MARK: Titles and numbers

    /// Once per screen: the dashboard date or the open page's title.
    static let schemaDisplay = schema(28, weight: .bold)
    /// Panel and section headings.
    static let schemaTitle = schema(15, weight: .semibold)
    /// Timers and countdowns.
    static let schemaCountdown = schema(56, weight: .medium).monospacedDigit()
    /// Stat tile figures.
    static let schemaNumeral = schema(26, weight: .semibold).monospacedDigit()
    /// Times, dates and counts beside rows, and keyboard keys.
    static let schemaMeta = schema(12).monospacedDigit()
    /// Count badges and status chips.
    static let schemaBadge = schema(11, weight: .semibold).monospacedDigit()
    /// Uppercase section labels; pair with `.textCase(.uppercase)` and `.tracking(0.9)`.
    static let schemaLabel = schema(11, weight: .semibold)

    // MARK: Text

    /// Task titles in rows.
    static let schemaTask = schema(14)
    /// Descriptions, notes, settings copy.
    static let schemaBody = schema(13)
    /// Buttons, sidebar items, menus.
    static let schemaControl = schema(13)
    /// Helper text.
    static let schemaCaption = schema(12)
}

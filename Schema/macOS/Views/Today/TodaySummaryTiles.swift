//
//  TodaySummaryTiles.swift
//  Schema
//
//  The stats at the top of Today, as one short strip (#166): Done today
//  (with the only progress bar), Due today with the next time, and This
//  week, split by thin dividers so the day's tasks start high on the page.
//  The strip takes the width it is offered, shared by weight.
//  In a narrow column the captions go and the strip stays one row.
//

import SwiftUI

struct TodaySummaryTiles: View {
    let stats: DayStats

    /// Below this width the captions ("next 3:00 PM", "done") drop.
    private static let captionMinWidth: CGFloat = 460

    @State private var width: CGFloat = 0

    private var showsCaptions: Bool { width == 0 || width >= Self.captionMinWidth }

    var body: some View {
        WeightedRow {
            cell(label: "Done today", weight: 1.3, accessibility: "Done today: \(stats.doneToday) of \(stats.totalToday)") {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    number(stats.doneToday)
                    Text(" / \(stats.totalToday)")
                        .font(.schema(13).monospacedDigit())
                        .foregroundStyle(SchemaTheme.inkMuted)
                }
                SchemaProgressBar(
                    value: stats.totalToday == 0 ? 0 : Double(stats.doneToday) / Double(stats.totalToday),
                    height: 4,
                    accessibilityText: "\(stats.doneToday) of \(stats.totalToday) done today"
                )
            }

            divider

            cell(label: "Due today", accessibility: "Due today: \(stats.dueToday). \(dueNote ?? "")") {
                numberLine(stats.dueToday, caption: dueNote)
            }

            divider

            cell(label: "This week", accessibility: "This week: \(stats.weekTotal) done") {
                numberLine(stats.weekTotal, caption: "done")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(SchemaTheme.ink)
        .schemaCard(padding: 0, cornerRadius: 14)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    // MARK: Parts

    /// "next 3:00 PM", "all clear", or nothing when the rest have no time.
    private var dueNote: String? {
        if let next = stats.nextDueTime {
            return "next \(next.formatted(date: .omitted, time: .shortened))"
        }
        return stats.dueToday == 0 ? "all clear" : nil
    }

    private func number(_ value: Int) -> some View {
        Text("\(value)")
            .font(.schema(20, weight: .semibold).monospacedDigit())
    }

    /// The number, then its caption on the same line while there is room.
    private func numberLine(_ value: Int, caption: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            number(value)
                .layoutPriority(1)
            if showsCaptions, let caption {
                Text(" · \(caption)")
                    .font(.schema(13).monospacedDigit())
                    .foregroundStyle(SchemaTheme.inkMuted)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(SchemaTheme.line)
            .frame(width: 1)
            .padding(.vertical, 12)
            .layoutValue(key: RowWeight.self, value: 0)
    }

    private func cell(
        label: String,
        weight: CGFloat = 1,
        accessibility: String,
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SchemaSectionLabel(label)
                .lineLimit(1)
            content()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
        // Done today takes a little more room for its bar.
        .layoutValue(key: RowWeight.self, value: weight)
    }
}

// MARK: - Weighted row

nonisolated private struct RowWeight: LayoutValueKey {
    static let defaultValue: CGFloat = 1
}

/// A row whose children share the width offered to it by weight; a child of
/// weight 0 (a divider) keeps its own width. As tall as the tallest child,
/// and every child gets that height.
private struct WeightedRow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = widths(for: proposal.width, subviews: subviews)
        let height = zip(subviews, widths).map { subview, width in
            subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }.max() ?? 0
        return CGSize(width: proposal.width ?? widths.reduce(0, +), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(for: bounds.width, subviews: subviews)) {
            subview.place(
                at: CGPoint(x: x, y: bounds.minY),
                proposal: ProposedViewSize(width: width, height: bounds.height)
            )
            x += width
        }
    }

    private func widths(for total: CGFloat?, subviews: Subviews) -> [CGFloat] {
        let fixed = subviews.map { $0[RowWeight.self] == 0 ? $0.sizeThatFits(.unspecified).width : 0 }
        let weights = subviews.map { $0[RowWeight.self] }
        let totalWeight = max(weights.reduce(0, +), 0.0001)
        // Unbounded: each weighted child at its ideal width.
        guard let total else {
            return subviews.map { $0.sizeThatFits(.unspecified).width }
        }
        let free = max(0, total - fixed.reduce(0, +))
        return zip(fixed, weights).map { fixed, weight in weight == 0 ? fixed : free * weight / totalWeight }
    }
}

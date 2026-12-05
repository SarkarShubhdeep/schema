//
//  ShellIsland.swift
//  Schema
//
//  The pieces of the window grid (#116): an island (a rounded surface with
//  8pt padding), the header island every page puts at its top, and the
//  room a collapsed side panel takes in that header row.
//

import SwiftUI

extension View {
    /// A floating island: 8pt padding and a 16pt corner on the island fill.
    func shellIsland() -> some View {
        padding(ShellMetrics.islandPadding)
            .background(
                RoundedRectangle(cornerRadius: ShellMetrics.islandRadius, style: .continuous)
                    .fill(SchemaTheme.island)
            )
    }
}

/// How far a page's header island stays from the collapsed panels beside
/// it: the sidebar pill on the left, the details button on the right.
struct ShellHeaderInsets: Equatable {
    var leading: CGFloat = 0
    var trailing: CGFloat = 0
}

extension EnvironmentValues {
    @Entry var shellHeaderInsets = ShellHeaderInsets()
    /// The header island is too narrow for its usual trailing controls
    /// (#162): they shrink or step aside so where you are stays readable.
    @Entry var isHeaderIslandCompact = false
}

/// The island at the top of every page: where you are (up to ⅔ of the
/// width), then the page's actions on the right.
struct HeaderIsland<Leading: View, Trailing: View>: View {
    @Environment(\.shellHeaderInsets) private var insets
    @State private var width: CGFloat = .infinity

    /// Narrower than this, the trailing controls go compact: room for back
    /// and forward, a short page name and a few compact controls.
    static var compactWidth: CGFloat { 400 }

    private var isCompact: Bool { width < Self.compactWidth }

    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HeaderSplitLayout {
            HStack(spacing: 6) {
                // A compact island keeps Back; Forward stays on ⌘] (#162).
                NavigationButtons(showsForward: !isCompact)
                    .padding(.trailing, isCompact ? 0 : 6)
                leading()
            }
            .lineLimit(1)
            .padding(.trailing, isCompact ? 4 : 12)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: ShellMetrics.innerGap) {
                trailing()
            }
            .fixedSize()
            .environment(\.isHeaderIslandCompact, isCompact)
        }
        .font(.schema(14, weight: .medium))
        .foregroundStyle(SchemaTheme.inkMuted)
        .frame(height: ShellMetrics.control)
        .shellIsland()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(.leading, insets.leading)
        .padding(.trailing, insets.trailing)
    }
}

/// Where a page is, in a header island: "Pages / Ideas". When both don't
/// fit, the page's own name stays and the path before it goes (#162),
/// instead of both shrinking to "… / …".
struct Breadcrumb<Path: View>: View {
    let title: String
    @ViewBuilder let path: () -> Path

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                path()
                Text("/").foregroundStyle(SchemaTheme.inkFaint)
                titleText
            }
            .fixedSize()
            titleText.truncationMode(.tail)
        }
    }

    private var titleText: some View {
        Text(title).foregroundStyle(SchemaTheme.ink)
    }
}

extension Breadcrumb where Path == Text {
    init(_ path: String, title: String) {
        self.init(title: title) { Text(path) }
    }
}

/// Two children: the first gets up to ⅔ of the width (all that's left in a
/// narrow island), the second its own width at the trailing edge.
private struct HeaderSplitLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? ShellMetrics.contentWidth, height: ShellMetrics.control)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let gap = ShellMetrics.innerGap
        let trailingWidth = min(subviews[1].sizeThatFits(.unspecified).width, bounds.width)
        // Up to ⅔ of a wide island; a narrow one gives where you are all the
        // room the trailing controls leave (#162).
        let cap = bounds.width >= 400 ? bounds.width * 2 / 3 : bounds.width
        let leadingWidth = max(0, min(cap, bounds.width - trailingWidth - gap))
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
            proposal: ProposedViewSize(width: leadingWidth, height: bounds.height)
        )
        subviews[1].place(
            at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing,
            proposal: ProposedViewSize(width: trailingWidth, height: bounds.height)
        )
    }
}

/// The 44pt square buttons in island headers and footers: a quiet icon,
/// an 8pt-corner hover fill, and a tooltip with the shortcut.
struct IslandIconButton: View {
    let systemImage: String
    let label: String
    var shortcut: String?
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(isHovered ? SchemaTheme.ink : SchemaTheme.inkMuted)
                .frame(width: ShellMetrics.control, height: ShellMetrics.control)
                .background(
                    RoundedRectangle(cornerRadius: ShellMetrics.innerRadius, style: .continuous)
                        .fill(isHovered ? SchemaTheme.surfaceHover : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: ShellMetrics.innerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(SchemaMotion.fast, value: isHovered)
        .help(shortcut.map { "\(label)  \($0)" } ?? label)
        .accessibilityLabel(label)
    }
}

/// Back and forward (⌘[ ⌘]) at the start of every header island (#118).
struct NavigationButtons: View {
    @Environment(Navigation.self) private var navigation
    var showsForward = true

    var body: some View {
        HStack(spacing: 0) {
            HeaderNavButton(systemImage: "chevron.left", label: "Back", shortcut: "⌘[", isEnabled: navigation.canGoBack) {
                withAnimation(SchemaMotion.smooth) { navigation.goBack() }
            }
            if showsForward {
                HeaderNavButton(systemImage: "chevron.right", label: "Forward", shortcut: "⌘]", isEnabled: navigation.canGoForward) {
                    withAnimation(SchemaMotion.smooth) { navigation.goForward() }
                }
            }
        }
    }
}

/// A compact chevron: 32pt wide, full header height, faint when there is
/// nowhere to go.
private struct HeaderNavButton: View {
    let systemImage: String
    let label: String
    let shortcut: String
    let isEnabled: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(!isEnabled ? SchemaTheme.inkFaint : (isHovered ? SchemaTheme.ink : SchemaTheme.inkMuted))
                .frame(width: 32, height: ShellMetrics.control)
                .background(
                    RoundedRectangle(cornerRadius: ShellMetrics.innerRadius, style: .continuous)
                        .fill(isHovered && isEnabled ? SchemaTheme.surfaceHover : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: ShellMetrics.innerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .onHover { isHovered = $0 }
        .animation(SchemaMotion.fast, value: isHovered)
        .help("\(label)  \(shortcut)")
        .accessibilityLabel(label)
    }
}

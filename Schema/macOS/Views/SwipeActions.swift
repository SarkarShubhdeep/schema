//
//  SwipeActions.swift
//  Schema
//
//  Swiping a task row sideways with two fingers (#143), as in Mail and
//  Reminders. Swipe right to left: a short swipe shows the action's button
//  on the right, a long one does it. For now the only action is Delete;
//  `RowSwipeAction` is where more go when they become choosable.
//

import AppKit
import SwiftUI

enum RowSwipeAction {
    case delete

    var title: String {
        switch self {
        case .delete: "Delete"
        }
    }

    var systemImage: String {
        switch self {
        case .delete: "trash"
        }
    }

    var tint: Color {
        switch self {
        case .delete: SchemaTheme.danger
        }
    }
}

private enum SwipeMetrics {
    /// How far the row stays open to show the button.
    static let revealWidth: CGFloat = 64
    /// Past this the action happens on release.
    static let commitWidth: CGFloat = 200
    /// The button is wide enough to show its icon.
    static let iconRoom: CGFloat = 40
    /// Widest the fade at the left edge gets.
    static let maxFade: CGFloat = 36
    static let cornerRadius: CGFloat = 12
}

struct TrailingSwipeAction: ViewModifier {
    let action: RowSwipeAction
    var isEnabled = true
    let perform: () -> Void

    @State private var offset: CGFloat = 0
    @State private var isTracking = false

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .mask { leadingFade }
            .background(alignment: .trailing) {
                if offset < 0 {
                    actionButton
                        .transition(.opacity)
                }
            }
            .background(
                SwipeEventMonitor(
                    isEnabled: isEnabled,
                    onBegin: { isTracking = true },
                    onChange: { delta in
                        // Only right to left; going the other way only closes it.
                        offset = min(0, offset + delta)
                    },
                    onEnd: finish
                )
            )
            .onChange(of: isEnabled) { _, enabled in
                if !enabled { close() }
            }
    }

    /// What slides past the left edge softly fades out. The fade widens with
    /// the swipe, from nothing at rest, so it never pops in.
    private var leadingFade: some View {
        HStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                .frame(width: min(-offset * 0.5, SwipeMetrics.maxFade))
            Color.black
        }
        // Reaches past the other edges so it never clips a lifted row's shadow.
        .padding(.vertical, -24)
        .padding(.trailing, -24)
    }

    private var actionButton: some View {
        let width = max(-offset, 0)
        let shape = RoundedRectangle(cornerRadius: SwipeMetrics.cornerRadius, style: .continuous)
        return Button(action: commit) {
            shape
                .fill(action.tint)
                .overlay {
                    // Icon only, and only once there's room for it; it fades
                    // in rather than spilling out of a thin sliver.
                    Image(systemName: action.systemImage)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .opacity(width >= SwipeMetrics.iconRoom ? 1 : 0)
                        .animation(SchemaMotion.fast, value: width >= SwipeMetrics.iconRoom)
                }
                .clipShape(shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .help(action.title)
        .accessibilityLabel(action.title)
    }

    private func finish() {
        isTracking = false
        if -offset >= SwipeMetrics.commitWidth {
            commit()
        } else if -offset >= SwipeMetrics.revealWidth / 2 {
            withAnimation(SchemaMotion.smooth) { offset = -SwipeMetrics.revealWidth }
        } else {
            close()
        }
    }

    private func commit() {
        withAnimation(SchemaMotion.smooth) { offset = 0 }
        perform()
    }

    private func close() {
        withAnimation(SchemaMotion.smooth) { offset = 0 }
    }
}

extension View {
    /// Swipe right to left with two fingers to show `action`, or swipe
    /// far to do it.
    func trailingSwipeAction(_ action: RowSwipeAction, isEnabled: Bool = true, perform: @escaping () -> Void) -> some View {
        modifier(TrailingSwipeAction(action: action, isEnabled: isEnabled, perform: perform))
    }
}

/// Watches two-finger scrolls over its own frame. A swipe that starts
/// mostly sideways belongs to the row (and doesn't scroll the list); one
/// that starts up or down is left to the list.
private struct SwipeEventMonitor: NSViewRepresentable {
    var isEnabled: Bool
    var onBegin: () -> Void
    var onChange: (CGFloat) -> Void
    var onEnd: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = PassthroughView()
        context.coordinator.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.setActive(isEnabled)
    }

    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        coordinator.setActive(false)
    }

    final class Coordinator {
        var parent: SwipeEventMonitor?
        weak var view: NSView?
        private var monitor: Any?
        private var phase: Phase = .idle

        private enum Phase { case idle, deciding, swiping, ignoring }

        func setActive(_ active: Bool) {
            if active, monitor == nil {
                monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                    self?.handle(event) ?? event
                }
            } else if !active, let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
                phase = .idle
            }
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            // Momentum after a swipe the row took: keep it from scrolling the list.
            if event.momentumPhase != [] {
                let isOurs = phase == .swiping || (phase == .idle && lastWasSwipe)
                if event.momentumPhase.contains(.ended) { lastWasSwipe = false }
                return isOurs ? nil : event
            }
            guard event.hasPreciseScrollingDeltas else { return event }

            if event.phase.contains(.began) {
                lastWasSwipe = false
                phase = isUnderPointer(event) ? .deciding : .ignoring
            }

            switch phase {
            case .idle, .ignoring:
                if event.phase.contains(.ended) || event.phase.contains(.cancelled) { phase = .idle }
                return event
            case .deciding:
                let dx = abs(event.scrollingDeltaX), dy = abs(event.scrollingDeltaY)
                guard dx + dy > 0 else { return event }
                if dx > dy * 1.5 {
                    phase = .swiping
                    parent?.onBegin()
                    parent?.onChange(fingerDelta(event))
                    return nil
                }
                phase = .ignoring
                return event
            case .swiping:
                if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                    phase = .idle
                    lastWasSwipe = true
                    parent?.onEnd()
                } else {
                    parent?.onChange(fingerDelta(event))
                }
                return nil
            }
        }

        private var lastWasSwipe = false

        /// Sideways movement in the direction the fingers moved (left is
        /// negative), whatever the scroll direction setting.
        private func fingerDelta(_ event: NSEvent) -> CGFloat {
            event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
        }

        private func isUnderPointer(_ event: NSEvent) -> Bool {
            guard let view, let window = view.window, event.window === window, !view.isHiddenOrHasHiddenAncestor else { return false }
            let point = view.convert(event.locationInWindow, from: nil)
            return view.bounds.contains(point)
        }
    }
}

/// Sits behind the row for its frame only; never takes clicks.
private final class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

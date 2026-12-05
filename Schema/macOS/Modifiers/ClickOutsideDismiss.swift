//
//  ClickOutsideDismiss.swift
//  Schema
//

import AppKit
import SwiftUI

struct ClickOutsideDismiss: ViewModifier {
    let isActive: Bool
    let onDismiss: () -> Void

    func body(content: Content) -> some View {
        content.background(
            ClickOutsideMonitorRepresentable(isActive: isActive, onDismiss: onDismiss)
                .frame(width: 0, height: 0)
        )
    }
}

private struct ClickOutsideMonitorRepresentable: NSViewRepresentable {
    let isActive: Bool
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.attach(to: view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onDismiss = onDismiss
        context.coordinator.setActive(isActive)
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.setActive(false)
    }

    final class Coordinator {
        var onDismiss: () -> Void
        private weak var hostView: NSView?
        private var monitor: Any?
        private var isActive = false

        init(onDismiss: @escaping () -> Void) {
            self.onDismiss = onDismiss
        }

        func attach(to view: NSView) {
            hostView = view
        }

        func setActive(_ active: Bool) {
            guard active != isActive else { return }
            isActive = active

            if active {
                installMonitor()
            } else {
                removeMonitor()
            }
        }

        private func installMonitor() {
            removeMonitor()
            monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                guard let self, self.isActive else { return event }
                guard self.shouldDismiss(for: event) else { return event }
                // Now, before the click goes on: a click on another task
                // selects it when the button comes up. Done later, a quick
                // tap's button-up could land first and lose the new
                // selection too.
                MainActor.assumeIsolated { self.onDismiss() }
                return event
            }
        }

        private func removeMonitor() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        private func isInsideProtectedView(_ view: NSView) -> Bool {
            var current: NSView? = view
            while let node = current {
                if node is NSTextField || node is NSTextView || node is NSSearchField {
                    return true
                }
                if node.className.contains("TextField") || node.className.contains("TextEditor") {
                    return true
                }
                current = node.superview
            }
            return false
        }

        /// Clicks inside views marked with `.keepsSelectionOnClick()` don't dismiss.
        private func isInsideExemptArea(point pointInWindow: NSPoint, root: NSView) -> Bool {
            var stack: [NSView] = [root]
            while let view = stack.popLast() {
                if view is ClickOutsideExemptView, !view.isHidden {
                    if view.convert(view.bounds, to: nil).contains(pointInWindow) { return true }
                }
                stack.append(contentsOf: view.subviews)
            }
            return false
        }

        private func shouldDismiss(for event: NSEvent) -> Bool {
            guard let window = event.window,
                  let contentView = window.contentView else {
                return false
            }

            // Clicks in popovers, panels, or child windows should not dismiss.
            if isInPopoverOrPanel(window: window) {
                return false
            }

            if isInsideExemptArea(point: event.locationInWindow, root: contentView) {
                return false
            }

            let locationInContent = contentView.convert(event.locationInWindow, from: nil)
            guard let hitView = contentView.hitTest(locationInContent) else {
                return true
            }

            return !isInsideProtectedView(hitView)
        }

        private func isInPopoverOrPanel(window: NSWindow) -> Bool {
            if window is NSPanel {
                return true
            }
            let className = String(describing: type(of: window))
            if className.contains("Popover") || className.contains("NSPopover") {
                return true
            }
            if window.level == .popUpMenu || window.level == .floating {
                return true
            }
            return false
        }

        deinit {
            removeMonitor()
        }
    }
}

extension View {
    func clickOutsideDismiss(isActive: Bool, onDismiss: @escaping () -> Void) -> some View {
        modifier(ClickOutsideDismiss(isActive: isActive, onDismiss: onDismiss))
    }
}

/// Marker view: clicks within its frame never trigger click-outside dismissal.
final class ClickOutsideExemptView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private struct ClickOutsideExemptRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> ClickOutsideExemptView { ClickOutsideExemptView() }
    func updateNSView(_ nsView: ClickOutsideExemptView, context: Context) {}
}

extension View {
    /// Clicks on this view keep the current selection (e.g. the selection toolbar).
    func keepsSelectionOnClick() -> some View {
        background(ClickOutsideExemptRepresentable())
    }
}

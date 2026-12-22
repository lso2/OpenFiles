// PaneDragStart.swift
// Starts a pane drag from a pin row, tab, or group header once the pointer has moved 3 points with the button down.
// Exists to give every pane drag source one start rule and one dragging source, with a picture of the dragged view.
// Defines: PaneDragStart
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/PaneDragStart.swift.md
import AppKit

final class PaneDragStart: NSObject, NSDraggingSource {
    /// The source of the drag in progress, retained while the pane is rebuilt under it.
    private static var active: PaneDragStart?
    private var pressPoint: NSPoint?
    private var started = false

    /// Call from mouseDown.
    func press(_ event: NSEvent) {
        pressPoint = event.locationInWindow
        started = false
    }

    /// Call from mouseDragged. Starts the drag once the pointer is 3 points or more from the press.
    func drag(_ event: NSEvent, from view: NSView, item: PaneDragItem) {
        guard !started, let start = pressPoint else { return }
        let now = event.locationInWindow
        guard hypot(now.x - start.x, now.y - start.y) >= 3 else { return }
        started = true
        let draggingItem = NSDraggingItem(pasteboardWriter: item.pasteboardItem)
        draggingItem.setDraggingFrame(view.bounds, contents: Self.snapshot(of: view))
        Self.active = self
        view.beginDraggingSession(with: [draggingItem], event: event, source: self)
    }

    /// Call from mouseUp. True when the press became a drag, and the mouseUp is then no click.
    func release() -> Bool {
        defer {
            pressPoint = nil
            started = false
        }
        return started
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .move : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        started = false
        pressPoint = nil
        Self.active = nil
    }

    private static func snapshot(of view: NSView) -> NSImage {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return NSImage() }
        view.cacheDisplay(in: view.bounds, to: rep)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(rep)
        return image
    }
}

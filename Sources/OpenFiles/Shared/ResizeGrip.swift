// ResizeGrip.swift
// Invisible strip with the left-right resize cursor that reports horizontal drags.
// Exists to resize the QuickPane pane edge and the search box edge with one drag handler.
// Defines: ResizeGrip
// Notes: docs/notes/app/Sources/OpenFiles/Shared/ResizeGrip.swift.md
import AppKit

final class ResizeGrip: NSView {
    /// The horizontal distance moved since the last call, positive to the right.
    var onDrag: ((CGFloat) -> Void)?
    var onDragEnd: (() -> Void)?
    private var lastX: CGFloat = 0

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .resizeLeftRight)
    }

    override func mouseDown(with event: NSEvent) {
        lastX = event.locationInWindow.x
    }

    override func mouseDragged(with event: NSEvent) {
        let x = event.locationInWindow.x
        onDrag?(x - lastX)
        lastX = x
    }

    override func mouseUp(with event: NSEvent) {
        onDragEnd?()
    }
}

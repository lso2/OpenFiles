// FlippedView.swift
// Plain container view whose coordinate origin is the top-left corner.
// Exists to give scroll view content a top-left origin, with content placed from the top down.
// Defines: FlippedView
// Notes: docs/notes/app/Sources/OpenFiles/Shared/FlippedView.swift.md
import AppKit

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

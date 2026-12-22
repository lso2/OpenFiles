// FileFormat.swift
// Text formats for the Date modified and Size columns and the status bar size.
// Exists to format every shown date and size in Explorer's formats.
// Defines: FileFormat
// Notes: docs/notes/app/Sources/OpenFiles/FileList/FileFormat.swift.md
import Foundation

nonisolated enum FileFormat {
    /// Explorer's details date, M/d/yyyy HH:mm, for example 4/20/2026 03:46.
    static func date(_ date: Date?) -> String {
        guard let date else { return "" }
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return String(format: "%d/%d/%d %02d:%02d",
                      c.month ?? 0, c.day ?? 0, c.year ?? 0, c.hour ?? 0, c.minute ?? 0)
    }

    /// Explorer's Size column: whole kilobytes of 1,024 bytes, rounded up, with digit grouping.
    static func size(_ bytes: Int64?) -> String {
        guard let bytes else { return "" }
        let kilobytes = (bytes + 1023) / 1024
        return kilobytes.formatted(.number) + " KB"
    }

    /// Status bar size: 3 significant digits in units of 1,024, for example 4.20 MB.
    static func summarySize(_ bytes: Int64) -> String {
        if bytes < 1024 { return "\(bytes) bytes" }
        let units = ["KB", "MB", "GB", "TB"]
        var value = Double(bytes) / 1024
        var index = 0
        while value >= 1000 && index < units.count - 1 {
            value /= 1024
            index += 1
        }
        let decimals = value < 10 ? 2 : (value < 100 ? 1 : 0)
        return String(format: "%.\(decimals)f", value) + " " + units[index]
    }
}

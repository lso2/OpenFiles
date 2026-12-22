// Log.swift
// Sends diagnostic lines to the unified log and appends them to debug.log.
// Exists to give every file one logging call with one line format.
// Defines: Log
// Notes: docs/notes/app/Sources/OpenFiles/Shared/Log.swift.md
import Foundation
import os

nonisolated enum Log {
    private static let logger = Logger(subsystem: "com.plexpixel.openfiles", category: "app")
    private static let writer = DispatchQueue(label: "com.plexpixel.openfiles.debuglog")

    static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
        append("INFO", message)
    }

    static func debug(_ message: String) {
        logger.debug("\(message, privacy: .public)")
        append("DEBUG", message)
    }

    private static func append(_ level: String, _ message: String) {
        let line = "\(Date.now.formatted(.iso8601)) \(level) \(message)\n"
        writer.async {
            let url = AppPaths.debugLog
            let data = Data(line.utf8)
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            } else {
                try? FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: url)
            }
        }
    }
}

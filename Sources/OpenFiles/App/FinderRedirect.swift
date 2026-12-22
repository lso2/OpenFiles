// FinderRedirect.swift
// While Use OpenFiles for All Folders is on, reopens each new Finder window's folder in OpenFiles and closes that window.
// Exists to cover the folder opens no setting can send to another app on macOS 26: Desktop folders, Spotlight results,
// Dock folders, and the open command.
// Defines: FinderRedirect
// Notes: docs/notes/app/Sources/OpenFiles/App/FinderRedirect.swift.md
import AppKit

final class FinderRedirect {
    static let shared = FinderRedirect()
    /// Receives the folders of the Finder windows just closed.
    var onFolders: (([URL]) -> Void)?
    private(set) var isRunning = false
    private var timer: Timer?
    private var observer: NSObjectProtocol?
    /// Finder's AppleScript ids of the browser windows open at the last query.
    private var seenScriptIDs: Set<Int> = []
    /// Window server numbers of Finder's on-screen windows at the last check.
    private var seenWindowNumbers: Set<Int> = []
    private static let finderID = "com.apple.finder"
    /// One record per window: its id, character 31, its folder's POSIX path, then character 30. Folder names can contain
    /// tabs and line feeds. Finder gets one call for the ids and one per window for its folder (see the notes for why).
    private static let listSource = """
        set fieldEnd to character id 31
        set recordEnd to character id 30
        tell application "Finder" to set windowIDs to id of every Finder window
        set out to ""
        repeat with windowID in windowIDs
            set wid to contents of windowID
            set p to ""
            try
                tell application "Finder" to set p to POSIX path of ((target of Finder window id wid) as alias)
            end try
            set out to out & (wid as text) & fieldEnd & p & recordEnd
        end repeat
        return out
        """
    private let listScript = NSAppleScript(source: FinderRedirect.listSource)

    private init() {}

    /// Starts watching. AllFoldersCommand calls this after FinderPermission's answer is noErr, and the first
    /// Finder query then runs with no question from macOS. The error of a failed query is thrown.
    /// Finder windows open before the start are left in Finder.
    func start() throws {
        guard !isRunning else { return }
        seenScriptIDs = Set(try finderWindows().map(\.id))
        seenWindowNumbers = Self.finderWindowNumbers()
        isRunning = true
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.schedule() }
        }
        schedule()
    }

    func stop() {
        isRunning = false
        timer?.invalidate()
        timer = nil
        if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observer = nil
    }

    /// Checks every 0.25 seconds while Finder is the front app, and every 2 seconds while another app is.
    private func schedule() {
        guard isRunning else { return }
        timer?.invalidate()
        let finderFront = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == Self.finderID
        timer = Timer.scheduledTimer(withTimeInterval: finderFront ? 0.25 : 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
    }

    /// A Finder window number not seen before leads to one Finder query, which names the new browser windows.
    private func check() {
        let numbers = Self.finderWindowNumbers()
        let appeared = !numbers.subtracting(seenWindowNumbers).isEmpty
        seenWindowNumbers = numbers
        if appeared { redirectNewWindows() }
    }

    private func redirectNewWindows() {
        let windows: [(id: Int, path: String)]
        do {
            windows = try finderWindows()
        } catch {
            Log.info("Finder window query returned \(error)")
            return
        }
        let moving = Self.windowsToMove(windows, seen: seenScriptIDs)
        seenScriptIDs = Set(windows.map(\.id))
        guard !moving.isEmpty else { return }
        do {
            try run("tell application \"Finder\"\n" + moving.map { "close Finder window id \($0.id)\n" }.joined() + "end tell")
        } catch {
            Log.info("closing Finder windows \(moving.map(\.id)) returned \(error)")
            return
        }
        Log.info("moved Finder windows to OpenFiles: \(moving.map(\.path))")
        onFolders?(moving.map { URL(fileURLWithPath: $0.path) })
    }

    /// Finder's browser windows as (AppleScript id, POSIX path of the folder shown, or "" when it has none).
    private func finderWindows() throws -> [(id: Int, path: String)] {
        Self.parseWindowList(try run(listScript))
    }

    /// The records of the list script's text. A record whose id is not a number is left out.
    nonisolated static func parseWindowList(_ text: String) -> [(id: Int, path: String)] {
        text.split(separator: "\u{1E}").compactMap { record in
            let parts = record.split(separator: "\u{1F}", maxSplits: 1, omittingEmptySubsequences: false)
            guard let id = Int(parts[0]) else { return nil }
            return (id, parts.count > 1 ? String(parts[1]) : "")
        }
    }

    /// Windows not open at the last query that show a folder. Windows with no folder path, such as Recents or
    /// AirDrop, are left in Finder.
    nonisolated static func windowsToMove(_ windows: [(id: Int, path: String)], seen: Set<Int>) -> [(id: Int, path: String)] {
        windows.filter { !seen.contains($0.id) && !$0.path.isEmpty }
    }

    @discardableResult
    private func run(_ source: String) throws -> String {
        try run(NSAppleScript(source: source))
    }

    /// Runs a script. A failure throws the error number and message NSAppleScript returned.
    private func run(_ script: NSAppleScript?) throws -> String {
        guard let script else {
            throw NSError(domain: "NSAppleScript", code: 0,
                          userInfo: [NSLocalizedDescriptionKey: "NSAppleScript(source:) returned nil."])
        }
        var errorInfo: NSDictionary?
        let result = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            let number = errorInfo[NSAppleScript.errorNumber] as? Int ?? 0
            let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "\(errorInfo)"
            throw NSError(domain: "NSAppleScript", code: number, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return result.stringValue ?? ""
    }

    /// Window server numbers of Finder's on-screen windows at the normal window layer, read with no permission needed.
    private static func finderWindowNumbers() -> Set<Int> {
        guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: finderID).first else { return [] }
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        var numbers: Set<Int> = []
        for window in info {
            guard (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == finder.processIdentifier,
                  (window[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let number = (window[kCGWindowNumber as String] as? NSNumber)?.intValue else { continue }
            numbers.insert(number)
        }
        return numbers
    }
}

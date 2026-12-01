import Darwin
import Foundation

// Finds which app a Claude session runs in, for example "Claude" or "Claude Account 2",
// by walking up from the session's process to the first process that lives inside a .app folder.
enum SessionApp {
    static let maxSteps = 8

    // Starts at `pid` and walks up the parent chain (at most 8 steps, stops at pid <= 1).
    // For the first process whose path has a ".app/" part, returns the first such part without ".app".
    static func appName(forPid pid: Int,
                        parent: (Int) -> Int? = SessionApp.parentPid,
                        path: (Int) -> String? = SessionApp.executablePath) -> String? {
        var current = pid
        for _ in 0..<maxSteps {
            guard current > 1 else { return nil }
            if let executable = path(current), let name = appName(inPath: executable) { return name }
            guard let next = parent(current) else { return nil }
            current = next
        }
        return nil
    }

    // "/Applications/Claude Account 2.app/Contents/Frameworks/Claude Helper.app/Contents/MacOS/x" -> "Claude Account 2".
    static func appName(inPath path: String) -> String? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: true)
        for part in parts.dropLast() where part.hasSuffix(".app") && part.count > ".app".count {
            return String(part.dropLast(".app".count))
        }
        return nil
    }

    private static let lock = NSLock()
    private static var cache: [Int: String?] = [:]

    // The same lookup with the real process table, remembered per pid (live sessions are few).
    // A pid that is reused by another process later keeps its old answer until the app restarts.
    static func cachedAppName(forPid pid: Int) -> String? {
        lock.lock()
        if let known = cache[pid] {
            lock.unlock()
            return known
        }
        lock.unlock()
        let found = appName(forPid: pid)
        lock.lock()
        cache[pid] = .some(found)
        lock.unlock()
        return found
    }

    static func parentPid(_ pid: Int) -> Int? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        let written = proc_pidinfo(Int32(pid), PROC_PIDTBSDINFO, 0, &info, size)
        guard written == size else { return nil }
        return Int(info.pbi_ppid)
    }

    static func executablePath(_ pid: Int) -> String? {
        let capacity = 4 * Int(MAXPATHLEN)
        var buffer = [CChar](repeating: 0, count: capacity)
        let length = proc_pidpath(Int32(pid), &buffer, UInt32(capacity))
        guard length > 0 else { return nil }
        return String(cString: buffer)
    }
}

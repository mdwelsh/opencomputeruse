import ApplicationServices
import Foundation

/// An off-screen Window Server record alone is not evidence of an actionable
/// window. Hidden apps, minimized windows and cached panels occur here too.
/// Only an explicit pin can select a candidate; AX must independently confirm it.
struct OtherSpaceWindow {
    let id: CGWindowID
    let pid: pid_t
    let frame: CGRect
    let title: String?

    init?(record: [String: Any], pin: CGWindowID, processID: pid_t) {
        guard pin != 0, (record[kCGWindowNumber as String] as? NSNumber)?.uint32Value == pin,
              (record[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == processID,
              (record[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue != true,
              (record[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
              (record[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 0 > 0,
              let bounds = record[kCGWindowBounds as String] as? NSDictionary,
              let rect = CGRect(dictionaryRepresentation: bounds),
              rect.minX.isFinite, rect.minY.isFinite, rect.width.isFinite, rect.height.isFinite,
              rect.width > 1, rect.height > 1 else { return nil }
        id = pin; pid = processID; frame = rect
        title = record[kCGWindowName as String] as? String
    }

    /// Never use frame/title matching across desktops. Identically positioned
    /// windows (even with identical titles) are common on different Spaces.
    func root<T>(in roots: [T], retained: T? = nil,
                 windowID: (T) -> CGWindowID?, equal: (T, T) -> Bool) -> T? {
        var match: T?
        for root in roots where windowID(root) == id {
            if let match, !equal(match, root) { return nil }
            match = root
        }
        if let match { return match }
        // Background activation can clear AXMainWindow and AXFocusedWindow
        // without invalidating the window itself. Never trust the cached ID:
        // read it again from the live handle, then apply normal AX checks.
        guard let retained, windowID(retained) == id else { return nil }
        return retained
    }

    func permits(owner: pid_t, hidden: Bool?, minimized: Bool?, locked: Bool?) -> Bool {
        owner == pid && hidden == false && minimized == false && locked == false
    }
}

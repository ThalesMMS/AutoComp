import ApplicationServices
import Foundation

protocol ChromeAccessibilityTreeActivating: AnyObject, Sendable {
    func isTreeActive(processID: pid_t, launchDate: Date?) -> Bool
    func activateTreeIfNeeded(processID: pid_t, launchDate: Date?, applicationElement: AXUIElement)
}

final class ChromeAccessibilityTreeActivator: ChromeAccessibilityTreeActivating, @unchecked Sendable {
    static let shared = ChromeAccessibilityTreeActivator()
    static let attributeName = "AXEnhancedUserInterface"

    private struct LaunchState {
        let launchDate: Date?
        var confirmed = false
        var failedAttempts = 0
        var nextAttemptAt = Date.distantPast
    }

    private let clock: () -> Date
    private let write: (AXUIElement) -> Void
    private let read: (AXUIElement) -> Bool?
    private let firstRetryDelay: TimeInterval
    private let maxRetryDelay: TimeInterval
    private let guardLock = NSLock()
    private var launches: [pid_t: LaunchState] = [:]

    init(
        firstRetryDelay: TimeInterval = 2,
        maxRetryDelay: TimeInterval = 30,
        clock: @escaping () -> Date = Date.init,
        write: @escaping (AXUIElement) -> Void = { application in
            _ = AXUIElementSetAttributeValue(application, ChromeAccessibilityTreeActivator.attributeName as CFString, kCFBooleanTrue)
        },
        read: @escaping (AXUIElement) -> Bool? = { application in
            var raw: CFTypeRef?
            guard AXUIElementCopyAttributeValue(application, ChromeAccessibilityTreeActivator.attributeName as CFString, &raw) == .success else {
                return nil
            }
            return (raw as? Bool) ?? (raw as? NSNumber)?.boolValue
        }
    ) {
        self.firstRetryDelay = firstRetryDelay
        self.maxRetryDelay = maxRetryDelay
        self.clock = clock
        self.write = write
        self.read = read
    }

    func isTreeActive(processID: pid_t, launchDate: Date?) -> Bool {
        guardLock.lock()
        defer { guardLock.unlock() }
        guard let state = launches[processID], state.launchDate == launchDate else { return false }
        return state.confirmed
    }

    func activateTreeIfNeeded(processID: pid_t, launchDate: Date?, applicationElement: AXUIElement) {
        guardLock.lock()
        defer { guardLock.unlock() }

        var state = launches[processID].flatMap { $0.launchDate == launchDate ? $0 : nil }
            ?? LaunchState(launchDate: launchDate)
        guard !state.confirmed, clock() >= state.nextAttemptAt else { return }

        AXUIElementSetMessagingTimeout(applicationElement, 0.1)
        defer { AXUIElementSetMessagingTimeout(applicationElement, 0) }
        if read(applicationElement) != true {
            write(applicationElement)
        }
        if read(applicationElement) == true {
            state.confirmed = true
            GeometryDebug.log("chrome-accessibility-tree outcome=active pid=\(processID)")
        } else {
            state.failedAttempts += 1
            let delay = min(maxRetryDelay, firstRetryDelay * pow(2, Double(state.failedAttempts - 1)))
            state.nextAttemptAt = clock().addingTimeInterval(delay)
            GeometryDebug.log("chrome-accessibility-tree outcome=not-confirmed attempts=\(state.failedAttempts) retryIn=\(delay) pid=\(processID)")
        }
        launches[processID] = state
    }
}

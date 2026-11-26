import ApplicationServices
import Foundation

final class BoundedAXQuery {
    private let expiresAt: Date
    private let maxCalls: Int
    private let perCallTimeout: Float
    private(set) var calls = 0
    private(set) var isSpent = false
    private(set) var lastTransportError: AXError?

    init(timeLimit: TimeInterval, maxCalls: Int, perCallTimeout: Float = 0.015) {
        self.expiresAt = Date().addingTimeInterval(timeLimit)
        self.maxCalls = maxCalls
        self.perCallTimeout = perCallTimeout
    }

    func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        perform(on: element) { element in
            var value: CFTypeRef?
            let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
            return (status, value)
        }
    }

    func string(_ attribute: String, of element: AXUIElement) -> String? {
        value(attribute, of: element) as? String
    }

    func strings(_ attribute: String, of element: AXUIElement) -> [String] {
        value(attribute, of: element) as? [String] ?? []
    }

    func flag(_ attribute: String, of element: AXUIElement) -> Bool? {
        let raw = value(attribute, of: element)
        return (raw as? Bool) ?? (raw as? NSNumber)?.boolValue
    }

    func element(_ attribute: String, of element: AXUIElement) -> AXUIElement? {
        guard let raw = value(attribute, of: element), CFGetTypeID(raw) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeDowncast(raw, to: AXUIElement.self)
    }

    func children(of element: AXUIElement, limit: Int = 512) -> [AXUIElement] {
        let rawCount: CFTypeRef? = perform(on: element) { element in
            var count = 0
            let status = AXUIElementGetAttributeValueCount(element, kAXChildrenAttribute as CFString, &count)
            return (status, status == .success ? count as CFNumber : nil)
        }
        guard let count = (rawCount as? NSNumber)?.intValue, count > 0 else {
            return []
        }
        let raw: CFTypeRef? = perform(on: element) { element in
            var values: CFArray?
            let status = AXUIElementCopyAttributeValues(
                element,
                kAXChildrenAttribute as CFString,
                0,
                min(count, limit),
                &values
            )
            return (status, values)
        }
        return raw as? [AXUIElement] ?? []
    }

    func frame(of element: AXUIElement) -> CGRect? {
        guard let position = value(kAXPositionAttribute, of: element),
              let size = value(kAXSizeAttribute, of: element),
              CFGetTypeID(position) == AXValueGetTypeID(),
              CFGetTypeID(size) == AXValueGetTypeID() else {
            return nil
        }
        var origin = CGPoint.zero
        var measuredSize = CGSize.zero
        guard AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &origin),
              AXValueGetValue(unsafeDowncast(size, to: AXValue.self), .cgSize, &measuredSize) else {
            return nil
        }
        let frame = CGRect(origin: origin, size: measuredSize)
        return frame.origin.x.isFinite && frame.origin.y.isFinite
            && frame.width.isFinite && frame.height.isFinite ? frame : nil
    }

    func selection(of element: AXUIElement) -> NSRange? {
        guard let raw = value(kAXSelectedTextRangeAttribute, of: element),
              CFGetTypeID(raw) == AXValueGetTypeID() else {
            return nil
        }
        var range = CFRange()
        guard AXValueGetValue(unsafeDowncast(raw, to: AXValue.self), .cfRange, &range),
              range.location >= 0, range.length >= 0 else {
            return nil
        }
        return NSRange(location: range.location, length: range.length)
    }

    private func perform(
        on element: AXUIElement,
        _ call: (AXUIElement) -> (AXError, CFTypeRef?)
    ) -> CFTypeRef? {
        let timeLeft = expiresAt.timeIntervalSinceNow
        guard !isSpent, calls < maxCalls, timeLeft > 0 else {
            isSpent = true
            return nil
        }
        calls += 1
        AXUIElementSetMessagingTimeout(element, min(perCallTimeout, Float(timeLeft)))
        defer { AXUIElementSetMessagingTimeout(element, 0) }
        let (status, value) = call(element)
        switch status {
        case .success:
            return value
        case .attributeUnsupported, .noValue:
            return nil
        default:
            lastTransportError = status
            isSpent = true
            return nil
        }
    }
}

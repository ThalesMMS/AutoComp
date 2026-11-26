import AppKit
import Foundation

@MainActor
final class SuggestionLifecycleController {

    private(set) var isRunning: Bool = false

    private var didActivateApplicationObserver: NSObjectProtocol?
    private var didDeactivateApplicationObserver: NSObjectProtocol?

    private let notificationCenter: NotificationCenter

    var onFocusChanged: (@MainActor () -> Void)?

    var onActiveAppChanged: (@MainActor () -> Void)?

    var onFallbackTick: (@MainActor () -> Void)?

    private var fallbackTask: Task<Void, Never>?
    private var fallbackBurstGeneration: UInt64 = 0

    init(notificationCenter: NotificationCenter = .default) {
        self.notificationCenter = notificationCenter
    }

    func start() {
        stop(clearCallbacks: false)
        isRunning = true

        didActivateApplicationObserver = notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isRunning else {
                    return
                }
                self.onActiveAppChanged?()
                self.onFocusChanged?()
            }
        }

        didDeactivateApplicationObserver = notificationCenter.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isRunning else {
                    return
                }
                self.onFocusChanged?()
            }
        }
    }

    func beginAdaptiveFallbackBurst() {
        guard isRunning else {
            return
        }

        fallbackBurstGeneration &+= 1
        let generation = fallbackBurstGeneration

        fallbackTask?.cancel()
        fallbackTask = Task { @MainActor [weak self] in
            guard let self else {
                return
            }

            let delaysNs: [UInt64] = [
                120_000_000,
                250_000_000,
                500_000_000,
                500_000_000,
                500_000_000,
                1_000_000_000,
                2_000_000_000,
                2_000_000_000,
                2_000_000_000,
                500_000_000,
                2_000_000_000,
                2_000_000_000
            ]

            for delay in delaysNs {
                if Task.isCancelled {
                    return
                }

                try? await Task.sleep(nanoseconds: delay)

                guard self.isRunning, self.fallbackBurstGeneration == generation else {
                    return
                }

                self.onFallbackTick?()
            }
        }
    }

    func stop() {
        stop(clearCallbacks: true)
    }

    private func stop(clearCallbacks: Bool) {
        isRunning = false

        if let observer = didActivateApplicationObserver {
            notificationCenter.removeObserver(observer)
            didActivateApplicationObserver = nil
        }

        if let observer = didDeactivateApplicationObserver {
            notificationCenter.removeObserver(observer)
            didDeactivateApplicationObserver = nil
        }

        fallbackTask?.cancel()
        fallbackTask = nil

        if clearCallbacks {
            onFocusChanged = nil
            onActiveAppChanged = nil
            onFallbackTick = nil
        }
    }
}

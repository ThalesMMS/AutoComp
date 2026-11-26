import AppKit
import SwiftUI

@MainActor
final class DocsAccessibilityOfferPanel {
    private static let panelSize = CGSize(width: 360, height: 132)

    private let turnOn: @MainActor (DocsAccessibilityOffer) throws -> Void
    private let model = DocsAccessibilityOfferModel()
    private var panel: NSPanel?
    private var shownOffer: DocsAccessibilityOffer?
    private var declinedOffers: [DocsAccessibilityOffer] = []

    init(turnOn: @escaping @MainActor (DocsAccessibilityOffer) throws -> Void = DocsScreenReaderSwitch.turnOn) {
        self.turnOn = turnOn
        model.onTurnOn = { [weak self] in self?.handleTurnOn() }
        model.onNotNow = { [weak self] in self?.handleNotNow() }
    }

    func present(_ offer: DocsAccessibilityOffer?) {
        guard let offer, !declinedOffers.contains(where: { $0.concernsSameEditor(as: offer) }) else {
            dismiss()
            return
        }
        if shownOffer.map({ !$0.concernsSameEditor(as: offer) }) ?? true {
            model.failureMessage = nil
        }
        shownOffer = offer
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.setFrame(frame(near: offer.anchorFrame), display: true)
        panel.orderFrontRegardless()
    }

    func dismiss() {
        panel?.orderOut(nil)
        shownOffer = nil
    }

    private func handleTurnOn() {
        guard let offer = shownOffer else { return }
        do {
            try turnOn(offer)
            dismiss()
        } catch {
            model.failureMessage = error.localizedDescription
        }
    }

    private func handleNotNow() {
        if let offer = shownOffer {
            declinedOffers.append(offer)
        }
        dismiss()
    }

    private func makePanel() -> NSPanel {
        let panel = DocsOfferWindow(
            contentRect: NSRect(origin: .zero, size: Self.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.contentView = FirstClickHostingView(rootView: DocsAccessibilityOfferView(model: model))
        return panel
    }

    private func frame(near anchor: CGRect?) -> NSRect {
        let size = Self.panelSize
        guard let anchor else {
            let visible = NSScreen.main?.visibleFrame ?? NSRect(origin: .zero, size: size)
            return NSRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2,
                          width: size.width, height: size.height)
        }
        let screen = OverlayGeometry.screen(containingAccessibilityRect: anchor)
        let primaryFrame = NSScreen.screens.first?.frame ?? screen.frame
        let anchorInAppKit = OverlayGeometry.appKitRect(accessibilityRect: anchor, screenFrame: primaryFrame)
        let bounds = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        var origin = CGPoint(x: anchorInAppKit.minX, y: anchorInAppKit.minY - size.height - 10)
        if origin.y < bounds.minY {
            origin.y = anchorInAppKit.maxY + 10
        }
        origin.x = min(max(origin.x, bounds.minX), bounds.maxX - size.width)
        origin.y = min(max(origin.y, bounds.minY), bounds.maxY - size.height)
        return NSRect(origin: origin, size: size)
    }
}

@MainActor
private final class DocsAccessibilityOfferModel: ObservableObject {
    @Published var failureMessage: String?
    var onTurnOn: () -> Void = {}
    var onNotNow: () -> Void = {}
}

private struct DocsAccessibilityOfferView: View {
    @ObservedObject var model: DocsAccessibilityOfferModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Google Docs is hiding its text from AutoComp", systemImage: "text.badge.xmark")
                .font(.headline)
            Text(model.failureMessage.map { "\($0) In Docs you can also use Tools › Accessibility." }
                 ?? "Turn on Docs' screen reader support so AutoComp can read this document and suggest text.")
                .font(.callout)
                .foregroundStyle(model.failureMessage == nil ? Color.secondary : Color.red)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button("Not Now") { model.onNotNow() }
                Button("Turn On") { model.onTurnOn() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

private final class DocsOfferWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

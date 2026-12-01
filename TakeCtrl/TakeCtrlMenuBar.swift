import AppKit
import SwiftUI

@main
@MainActor
final class TakeCtrlApp: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let menuPanel = TakeCtrlMenuPanel()
    private let interceptor = ClickInterceptor()

    static func main() {
        let app = NSApplication.shared
        let delegate = TakeCtrlApp()
        app.delegate = delegate
        app.run()
        withExtendedLifetime(delegate) {}
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            try interceptor.start()
            print("ClickInterceptor started successfully on launch.")
        } catch {
            print("Failed to start ClickInterceptor on launch: \(error)")
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // Let macOS remove the icon while the app continues running.
        item.behavior = .removalAllowed
        statusItem = item

        if let image = NSImage(named: "AppIcon"), image.size.height > 0 {
            image.size = NSSize(width: image.size.width * 18 / image.size.height, height: 18)
            item.button?.image = image
        } else {
            item.button?.image = NSImage(
                systemSymbolName: "control",
                accessibilityDescription: "TakeCtrl"
            )
        }
        item.button?.setAccessibilityLabel("TakeCtrl")
        item.button?.target = self
        item.button?.action = #selector(toggleMenu)

        menuPanel.contentView = NSHostingView(
            rootView: TakeCtrlMenu(
                interceptor: interceptor,
                hideFromMenuBar: Binding(
                    get: { [weak self] in self?.statusItem?.isVisible == false },
                    set: { [weak self] hidden in
                        if hidden {
                            self?.menuPanel.orderOut(nil)
                        }
                        self?.statusItem?.isVisible = !hidden
                    }
                ),
                onSizeChange: { [weak self] size in
                    self?.menuPanel.resizeFromTop(to: size)
                }
            )
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusItem?.isVisible = true
        return false
    }

    @objc private func toggleMenu() {
        if menuPanel.isVisible {
            menuPanel.orderOut(nil)
            return
        }

        guard let button = statusItem?.button,
              let window = button.window,
              let screen = window.screen,
              let contentView = menuPanel.contentView
        else { return }

        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let size = contentView.fittingSize
        let leftEdge = max(anchor.midX - size.width / 2, screen.visibleFrame.minX)
        let x = min(leftEdge, screen.visibleFrame.maxX - size.width)
        let frame = NSRect(
            x: x,
            y: anchor.minY - size.height - 4,
            width: size.width,
            height: size.height
        )
        menuPanel.setFrame(frame, display: false)
        menuPanel.makeKeyAndOrderFront(nil)
    }
}

private final class TakeCtrlMenuPanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }

    override func resignKey() {
        super.resignKey()
        orderOut(nil)
    }

    override func cancelOperation(_ sender: Any?) {
        orderOut(sender)
    }

    func resizeFromTop(to size: NSSize) {
        guard isVisible, frame.size != size else { return }
        var newFrame = frame
        newFrame.origin.y = frame.maxY - size.height
        newFrame.size = size
        setFrame(newFrame, display: true)
    }
}

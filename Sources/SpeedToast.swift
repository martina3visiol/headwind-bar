import AppKit

/// A non-interactive HUD that never activates Headwind Bar or steals key focus.
final class SpeedToast {
    private let panel: NSPanel
    private let value = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")
    private var dismissal: DispatchWorkItem?
    private(set) var target: Int?

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let background = NSVisualEffectView()
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 20
        background.layer?.masksToBounds = true
        let title = NSTextField(labelWithString: "HEADWIND")
        title.font = .systemFont(ofSize: 11, weight: .semibold)
        title.textColor = .secondaryLabelColor
        value.font = .monospacedDigitSystemFont(ofSize: 38, weight: .medium)
        detail.font = .systemFont(ofSize: 11)
        detail.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [title, value, detail])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: background.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: background.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualTo: background.widthAnchor, constant: -20)
        ])
        panel.contentView = background
    }

    func show(speed: Int?, confirmedSpeed: Int?) {
        target = speed
        value.stringValue = speed.map { "\($0)%" } ?? "—"
        detail.stringValue = speed == nil ? "HEADWIND not connected" : speed == confirmedSpeed ? "Confirmed by fan" : "Requested"
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let screen else { return }
        panel.setFrame(WindowLayout.toastFrame(visibleFrame: screen.visibleFrame), display: true)
        panel.orderFrontRegardless()
        dismissal?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.panel.orderOut(nil) }
        dismissal = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: task)
    }

    func update(connected: Bool, confirmedSpeed: Int?) {
        guard panel.isVisible else { return }
        if !connected {
            detail.stringValue = "HEADWIND not connected"
        } else if let target, target == confirmedSpeed {
            detail.stringValue = "Confirmed by fan"
        }
    }
}

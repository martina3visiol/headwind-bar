import AppKit
import Combine
import ServiceManagement
import SwiftUI

struct ControlPanel: View {
    @ObservedObject var fan: FanController
    @ObservedObject var login: LoginItem
    @ObservedObject var hotKeys: GlobalHotKeys
    var quit: () -> Void
    var size: NSSize

    var body: some View {
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "fanblades.fill")
                    .font(.system(size: 28)).foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Headwind Bar").font(.headline)
                    Text("WAHOO KICKR HEADWIND").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                Circle().fill(fan.ready ? Color.green : Color.secondary.opacity(0.5)).frame(width: 8, height: 8)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(fan.status).font(.callout).fixedSize(horizontal: false, vertical: true)
                Text(fan.fanStatus).font(.title2.monospacedDigit()).fontWeight(.semibold)
                if !fan.lastCommand.isEmpty {
                    Text(fan.lastCommand).font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Text("Manual speed")
                Spacer()
                Text("\(Int(fan.target))%").monospacedDigit().foregroundStyle(.secondary)
                Button("Off") { fan.setSpeed(0) }.disabled(!fan.ready)
            }
            Slider(value: $fan.target, in: 0...100, step: 1, onEditingChanged: { editing in
                if !editing { fan.setSpeed(Int(fan.target)) }
            })
            .disabled(!fan.ready)
            .accessibilityLabel("Fan speed, zero to one hundred percent")
            HStack {
                ForEach([25, 50, 75, 100], id: \.self) { speed in
                    Button("\(speed)%") { fan.setSpeed(speed) }.frame(maxWidth: .infinity)
                }
            }.disabled(!fan.ready)
            Divider()
            HStack {
                if fan.ready || fan.busy {
                    Button(fan.ready ? "Disconnect" : "Cancel search") { fan.disconnect() }
                } else {
                    Button("Connect") { fan.connect() }
                }
                Spacer()
                if fan.busy { ProgressView().controlSize(.small) }
                Button("Find another fan") { fan.forgetFan() }.font(.caption)
            }
            Toggle("Reconnect during use", isOn: $fan.automatic)
            VStack(alignment: .leading, spacing: 5) {
                Toggle("Global speed shortcuts", isOn: Binding(get: { hotKeys.enabled }, set: { hotKeys.setEnabled($0) }))
                Text("⌥ ,  −10%     ⌥ .  +10%").font(.caption).foregroundStyle(.secondary)
                if let error = hotKeys.error {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
            }
            VStack(alignment: .leading, spacing: 5) {
                Toggle("Launch at login", isOn: Binding(get: { login.enabled }, set: { login.setEnabled($0) }))
                Text(login.text).font(.caption).foregroundStyle(.secondary)
                if let error = login.error {
                    Text(error).font(.caption).foregroundStyle(.red).textSelection(.enabled)
                }
                if login.status == .requiresApproval || login.error != nil {
                    Button("Open Login Items settings") { login.openSettings() }.font(.caption)
                }
            }
            Divider()
            HStack {
                Text("Apple Silicon · 1.2").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("Quit & stop fan", action: quit).keyboardShortcut("q")
            }
          }
          .padding(20)
        }
        .frame(width: size.width, height: size.height)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private let popover = NSPopover()
    private var fan: FanController!
    private var login: LoginItem!
    private var subscriptions = Set<AnyCancellable>()
    private var terminating = false
    private var hotKeys: GlobalHotKeys!
    private var toast: SpeedToast!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // LaunchServices normally reuses this process; guard direct executable launches too.
        let bundleID = Bundle.main.bundleIdentifier ?? "it.traininglife.HeadwindBar"
        if NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            NSApp.terminate(nil)
            return
        }
        NSApp.setActivationPolicy(.accessory)
        login = LoginItem()
        if CommandLine.arguments.contains("--enable-login") { login.setEnabled(true) }
        fan = FanController()
        toast = SpeedToast()
        hotKeys = GlobalHotKeys { [weak self] direction in
            guard let self, !self.terminating else { return }
            let speed = self.fan.adjustSpeed(direction: direction)
            self.toast.show(speed: speed, confirmedSpeed: self.fan.confirmedSpeed)
        }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "fanblades", accessibilityDescription: "Headwind Bar")
            button.image?.isTemplate = true
            button.target = self
            button.action = #selector(togglePanel)
            button.toolTip = "Headwind Bar — fan control"
        }
        popover.behavior = .transient
        popover.animates = false
        fan.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.updateStatusItem() }
        }.store(in: &subscriptions)
        if !UserDefaults.standard.bool(forKey: "hasShownControls") {
            UserDefaults.standard.set(true, forKey: "hasShownControls")
            DispatchQueue.main.async { self.showPanel() }
        }
    }

    private func updateStatusItem() {
        guard let fan else { return }
        item.button?.title = fan.ready ? fan.confirmedSpeed.map { " \($0)%" } ?? "" : ""
        item.button?.toolTip = "Headwind Bar — \(fan.status) — \(fan.fanStatus)"
        toast.update(connected: fan.ready, confirmedSpeed: fan.confirmedSpeed)
    }

    @objc private func togglePanel() {
        if popover.isShown { popover.performClose(nil) }
        else { showPanel() }
    }

    private func showPanel() {
        guard let button = item?.button else { return }
        guard !popover.isShown else { return }
        login.refresh()
        // SwiftUI's status text changes its fitting height. Give AppKit the final
        // viewport BEFORE showing, rather than letting it resize an old anchor.
        let screen = button.window?.screen ?? NSScreen.main
        let size = WindowLayout.controlsSize(visibleSize: screen?.visibleFrame.size ?? NSSize(width: 1440, height: 850))
        popover.contentViewController = NSHostingController(rootView: ControlPanel(fan: fan, login: login, hotKeys: hotKeys, quit: {
            NSApp.terminate(nil)
        }, size: size))
        popover.contentSize = size
        button.window?.contentView?.layoutSubtreeIfNeeded()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let fan else { return .terminateNow }
        if terminating { return .terminateLater }
        terminating = true
        hotKeys?.stop()
        fan.shutdown {
            DispatchQueue.main.async { sender.reply(toApplicationShouldTerminate: true) }
        }
        return .terminateLater
    }
}

@main
struct HeadwindBarMain {
    static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            let item = LoginItem()
            print("Headwind Bar 1.2 | arm64 | macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
            print("Bundle: \(Bundle.main.bundlePath)")
            print("Launch at login: \(item.text) (\(item.status.rawValue))")
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

import Cocoa
import SwiftUI
import ServiceManagement

private func filterEvent(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent,
                         _ context: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    let passthrough = Unmanaged.passUnretained(event)
    guard let context else { return passthrough }
    let app = Unmanaged<Glide>.fromOpaque(context).takeUnretainedValue()
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        app.recover()
        return passthrough
    }
    guard type == .scrollWheel, let e = NSEvent(cgEvent: event), e.hasPreciseScrollingDeltas else { return passthrough }
    guard app.recording == nil else { return passthrough }
    let key = Key.resolve(e.modifierFlags,[app.volume,app.brightness]) {
        CGEventSource.keyState(.combinedSessionState, key:$0)
    }
    let input = Scroll(key: key, x: e.scrollingDeltaX, y: e.scrollingDeltaY,
                       natural: e.isDirectionInvertedFromDevice, phase: e.phase, momentum: e.momentumPhase)
    switch app.gesture.handle(input, time: e.timestamp) {
    case .pass: return passthrough
    case .consume: return nil
    case .adjust(let control, let amount):
        app.queue(control, amount)
        return nil
    }
}

final class Glide: NSObject, NSApplicationDelegate, ObservableObject {
    private let prefs = UserDefaults.standard
    fileprivate var gesture = Gesture()
    private var levels = LevelController()
    private var pending: [(Control, Double)] = []
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var item: NSStatusItem!
    private var window: NSWindow!
    private var poll: Timer?
    private let overlay = Overlay()
    @Published var granted = false
    @Published var active = false
    @Published var enabled = true
    @Published var volume: Key = .option
    @Published var brightness: Key = .control
    @Published var speed = 1.0
    @Published var reverse = false
    @Published var showHUD = true
    @Published var login = false
    @Published var loginNote = ""
    @Published var readings: [Control: String] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let id = Bundle.main.bundleIdentifier, let other = NSRunningApplication.runningApplications(withBundleIdentifier:id)
            .first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            NSWorkspace.shared.open(other.bundleURL ?? Bundle.main.bundleURL)
            NSApp.terminate(nil)
            return
        }
        prefs.register(defaults: ["speed":1.0,"enabled":true,"hud":true])
        enabled = prefs.bool(forKey:"enabled")
        volume = Key(rawValue:prefs.string(forKey:"volume") ?? "") ?? .option
        brightness = Key(rawValue:prefs.string(forKey:"brightness") ?? "") ?? .control
        speed = min(2,max(0.25,prefs.double(forKey:"speed")))
        reverse = prefs.bool(forKey:"reverse")
        showHUD = prefs.bool(forKey:"hud")
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName:"slider.vertical.3", accessibilityDescription:"Glide")
            button.target = self
            button.action = #selector(toggleWindow)
            button.toolTip = "Glide • Trackpad controls"
        }
        let host = NSHostingController(rootView: SettingsView(app:self))
        window = NSWindow(contentViewController: host)
        window.title = "Glide"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask = [.titled,.closable,.fullSizeContentView]
        window.isReleasedWhenClosed = false
        window.center()
        NotificationCenter.default.addObserver(forName:NSWindow.didResignKeyNotification,object:window,queue:.main) { [weak self] _ in
            if self?.recording != nil { self?.cancel() }
        }
        sync()
        if !granted || !prefs.bool(forKey:"welcomed") { present() }
        prefs.set(true, forKey:"welcomed")
        poll = Timer.scheduledTimer(withTimeInterval:1.25,repeats:true) { [weak self] _ in
            guard let self else { return }
            if self.granted != AXIsProcessTrusted() || (self.enabled && self.granted && !self.active) { self.checkAccess() }
            if self.window.isVisible { self.refreshReadings() }
        }
        poll?.tolerance = 0.25
        NSWorkspace.shared.notificationCenter.addObserver(self, selector:#selector(wake),name:NSWorkspace.didWakeNotification, object:nil)
    }
    @objc private func wake() { stop(); checkAccess() }
    @objc private func toggleWindow() {
        if window.isKeyWindow { window.orderOut(nil) } else { present() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if window != nil { present() }
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { stop(); poll?.invalidate() }
    func present() {
        refreshReadings()
        login = SMAppService.mainApp.status == .enabled
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
    }
    func refreshReadings() {
        var new: [Control: String] = [:]
        for c in Control.allCases {
            if let level = Endpoint.find(c)?.value { new[c] = "\(Int((level*100).rounded()))%" }
            else { new[c] = "Unavailable" }
        }
        if readings != new { readings = new }
    }
    func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            loginNote = SMAppService.mainApp.status == .requiresApproval ? "Allow Glide under Login Items in System Settings." : ""
        } catch { loginNote = "Add Glide under System Settings → General → Login Items." }
        login = SMAppService.mainApp.status == .enabled
    }
    @Published var recording: Control?
    private var monitor: Any?
    private var chord: Key?
    func cancel() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
        chord = nil
    }
    func record(_ target:Control) {
        cancel()
        recording = target
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.flagsChanged]) { [weak self] e in
            guard let self, self.window.isKeyWindow else { return e }
            if e.type == .flagsChanged {
                if let next = Key.modifiers(e.modifierFlags) {
                    if next.flag.rawValue.nonzeroBitCount >= (self.chord?.flag.rawValue.nonzeroBitCount ?? 0) { self.chord = next }
                } else if let chord = self.chord { self.assign(target,chord) }
            } else if e.keyCode == 53 { self.cancel() }
            else if !e.isARepeat { self.assign(target,Key.recorded(e)) }
            return nil
        }
    }
    func resetKeys() {
        cancel()
        volume = .option
        brightness = .control
        sync()
    }
    func assign(_ control: Control, _ key: Key) {
        cancel()
        if control == .volume {
            if key == brightness { brightness = volume }
            volume = key
        } else {
            if key == volume { volume = brightness }
            brightness = key
        }
        sync()
    }
    func sync() {
        prefs.set(enabled,forKey:"enabled")
        prefs.set(speed,forKey:"speed")
        prefs.set(volume.rawValue,forKey:"volume")
        prefs.set(brightness.rawValue,forKey:"brightness")
        prefs.set(reverse,forKey:"reverse")
        prefs.set(showHUD,forKey:"hud")
        gesture.volume = volume
        gesture.brightness = brightness
        gesture.speed = speed
        gesture.reverse = reverse
        checkAccess()
    }
    func askAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary
        if !AXIsProcessTrustedWithOptions(options),
           let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        checkAccess()
    }
    private func checkAccess() {
        granted = AXIsProcessTrusted()
        guard granted && enabled else { stop(); return }
        if let tap, CFMachPortIsValid(tap) {
            recover()
            return
        }
        stop()
        guard let port = CGEvent.tapCreate(tap:.cgSessionEventTap, place:.headInsertEventTap,
                  options:.defaultTap, eventsOfInterest:1 << CGEventType.scrollWheel.rawValue,
                  callback:filterEvent, userInfo:Unmanaged.passUnretained(self).toOpaque()),
              let source = CFMachPortCreateRunLoopSource(nil,port,0) else { return }
        self.tap = port
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        recover()
    }
    fileprivate func recover() {
        if let tap, enabled && granted {
            CGEvent.tapEnable(tap:tap, enable:true)
            active = CGEvent.tapIsEnabled(tap:tap)
        }
    }
    private func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        pending.removeAll()
        active = false
    }

    // No device calls or drawing inside the event tap. Merge samples once per frame.
    fileprivate func queue(_ control: Control, _ delta: Double) {
        if pending.isEmpty {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.012) { [weak self] in self?.flush() }
        }
        if let last = pending.last, last.0 == control {
            pending[pending.count-1].1 += delta
        } else { pending.append((control,delta)) }
    }
    private func flush() {
        let batch = pending
        pending.removeAll(keepingCapacity:true)
        guard active else { return }
        for (control,amount) in batch {
            let result = levels.adjust(control, by:amount, at:ProcessInfo.processInfo.systemUptime)
            if showHUD || result == nil { overlay.show(control, result) }
            if window.isVisible { refreshReadings() }
        }
    }
}

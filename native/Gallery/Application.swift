import SwiftUI

#if !SNAPSHOT
@main
#endif
@MainActor
final class GalleryController: NSObject, NSApplicationDelegate, NSWindowDelegate, ObservableObject {
    let preview = Surface(frame: .zero)
    private(set) var thumbnails: [UInt32: CGImage] = [:]
    private(set) var smallWindow = false
    private(set) var window: NSWindow!
    private(set) var session: Playback?
    private var events: Any?
    private var timer: Timer?
    private var sleeping = false
    private var clock: Double = 0
    private var last = CACurrentMediaTime()
    @Published var paused = false { didSet { schedule() } }
    @Published var settings = Preferences.load() {
        didSet {
            if settings.scene != oldValue.scene {
                clock = Scenes.poses[Int(settings.scene)]
            }
            if settings.fps != oldValue.fps { schedule() }
            if paused || settings.scene != oldValue.scene { render() }
        }
    }

    static func main() {
        let application = NSApplication.shared
        let delegate = GalleryController()
        application.delegate = delegate
        application.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { application.run() }
    }

    func prepareThumbnails(_ renderer: Renderer) {
        for i in Scenes.all {
            var values = nc_defaults()
            values.scene = i
            values.brightness = 85
            let shot = Shot(settings: values, time: Scenes.poses[Int(i)])
            thumbnails[i] = renderer.bitmap(shot, width: 256, height: 136)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let gpu = GPU.shared else {
            let alert = NSAlert()
            alert.messageText = "MacSaver couldn’t start Metal."
            alert.informativeText = "Use a Mac with Metal support and keep the application bundle intact."
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        prepareThumbnails(Renderer(gpu))

        let visible = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1060, height: 700)
        smallWindow = visible.height < 692
        let size = CGSize(width: min(1060, visible.width), height: min(smallWindow ? 622 : 692, visible.height))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        self.window = window
        window.title = "MacSaver"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .black
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        let host = NSHostingView(rootView: Gallery(app: self))
        host.sizingOptions = []
        window.contentView = host
        window.center()
        buildMenus()
        events = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .mouseMoved, .leftMouseDown, .rightMouseDown,
                                                              .otherMouseDown, .scrollWheel, .leftMouseDragged]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleepDisplay), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wakeDisplay), name: NSWorkspace.screensDidWakeNotification, object: nil)
        clock = Scenes.poses[Int(settings.scene)]
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        schedule()
    }

    func buildMenus() {
        let bar = NSMenu()
        func submenu(_ name: String) -> NSMenu {
            let menu = NSMenu(title: name)
            let item = bar.addItem(withTitle: name, action: nil, keyEquivalent: "")
            item.submenu = menu
            return menu
        }
        let app = submenu("MacSaver")
        app.addItem(withTitle: "About MacSaver", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide MacSaver", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit MacSaver", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let view = submenu("View")
        view.addItem(withTitle: "Play on All Displays", action: #selector(play), keyEquivalent: "f").target = self
        view.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        view.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        NSApp.mainMenu = bar
    }

    func handle(_ event: NSEvent) -> NSEvent? {
        if let session {
            if session.dismisses(event) { stop() }
            return nil
        }
        guard event.type == .keyDown, window.isKeyWindow, window.attachedSheet == nil,
              event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return event }
        // Native controls retain their own arrow and space key handling.
        if window.firstResponder is NSSlider { return event }
        switch event.keyCode {
        case 123: browse(-1)
        case 124: browse(1)
        case 36, 76, 103: if !event.isARepeat { play() }
        case 49: if !event.isARepeat { paused.toggle() }
        case 53: window.performClose(nil)
        default: return event
        }
        return nil
    }

    func browse(_ step: Int) {
        let count = Scenes.all.count
        settings.scene = UInt32((Int(settings.scene) + step + count) % count)
    }

    func schedule() {
        timer?.invalidate()
        timer = nil
        guard !paused, !sleeping, session == nil, window?.occlusionState.contains(.visible) == true else { return }
        last = CACurrentMediaTime()
        timer = frameTimer(fps: settings.fps) { [weak self] in
            guard let self else { return }
            let now = CACurrentMediaTime()
            self.clock += min(now - self.last, 0.1) * Double(self.settings.speed) / 100
            self.last = now
            self.render()
        }
    }

    func render() {
        preview.present(Shot(settings: settings, time: clock))
    }

    @objc func play() {
        guard session == nil, !NSScreen.screens.isEmpty else { return }
        session = Playback(settings)
        window.orderOut(nil)
        schedule()
    }

    func stop() {
        session?.finish()
        session = nil
        window.makeKeyAndOrderFront(nil)
        schedule()
        render()
    }

    @objc private func sleepDisplay() {
        sleeping = true
        session?.suspend()
        schedule()
    }

    @objc private func wakeDisplay() {
        sleeping = false
        session?.resume()
        schedule()
    }

    func windowDidChangeOcclusionState(_ notification: Notification) { schedule() }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if !sleeping { session?.rebuild() }
    }
    func applicationDidResignActive(_ notification: Notification) {
        if session != nil { stop() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) {
        session?.finish()
        if let events { NSEvent.removeMonitor(events) }
    }

    func setup() {
        let installed = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Screen Savers/MacSaver.saver")
        let present = FileManager.default.fileExists(atPath: installed.path)
        let alert = NSAlert()
        alert.messageText = present ? "Choose MacSaver in System Settings" : "Install MacSaver for your account"
        alert.informativeText = present
            ? "Save these settings and open Screen Saver. Select MacSaver under Other and use Options to adjust its playback."
            : "Save your preferences, then confirm installation in macOS. Choose MacSaver under Other in Screen Saver settings. You can quit the gallery afterward."
        alert.addButton(withTitle: present ? "Open Settings" : "Continue")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: window) { [weak self] result in
            guard result == .alertFirstButtonReturn, let self else { return }
            let target = present ? URL(string: "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension")
                                 : Bundle.main.url(forResource: "MacSaver", withExtension: "saver")
            guard Preferences.save(self.settings), let target, NSWorkspace.shared.open(target) else {
                let error = NSAlert()
                error.messageText = "Couldn’t complete setup"
                error.informativeText = "Open MacSaver.saver from the download, then choose MacSaver in System Settings."
                error.beginSheetModal(for: self.window)
                return
            }
        }
    }
}

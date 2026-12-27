import AppKit

@MainActor
func frameTimer(fps: UInt32, _ tick: @escaping @MainActor () -> Void) -> Timer {
    let interval = 1 / Double(fps)
    let timer = Timer(timeInterval: interval, repeats: true) { _ in
        MainActor.assumeIsolated { tick() }
    }
    timer.tolerance = interval * 0.02
    RunLoop.main.add(timer, forMode: .common)
    return timer
}

private final class PlaybackWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

/// Interactive, standalone playback. No event taps or global keyboard monitors.
@MainActor
final class Playback {
    private let settings: NCSettings
    private let seed = UInt32.random(in: .min ... .max)
    private let start = CACurrentMediaTime()
    private let mouse = NSEvent.mouseLocation
    private let previousOptions = NSApp.presentationOptions
    private var timer: Timer?
    private(set) var windows: [NSWindow] = []

    init(_ settings: NCSettings) {
        self.settings = settings
        NSApp.presentationOptions = [.autoHideDock, .autoHideMenuBar]
        NSCursor.hide()
        rebuild()
    }

    func rebuild() {
        let old = windows
        windows = NSScreen.screens.map { screen in
            let window = PlaybackWindow(contentRect: screen.frame, styleMask: .borderless,
                                        backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: false)
            window.level = .init(rawValue: NSWindow.Level.statusBar.rawValue + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            window.isReleasedWhenClosed = false
            window.hasShadow = false
            window.backgroundColor = .black
            window.acceptsMouseMovedEvents = true
            window.contentView = Surface(frame: NSRect(origin: .zero, size: screen.frame.size))
            window.orderFrontRegardless()
            return window
        }
        windows.first?.makeKey()
        old.forEach { $0.orderOut(nil) }
        resume()
    }

    func suspend() {
        timer?.invalidate()
        timer = nil
    }

    func resume() {
        suspend()
        timer = frameTimer(fps: settings.fps) { [weak self] in self?.tick() }
        tick()
    }

    func tick() {
        let seconds = CACurrentMediaTime() - start
        var black = true
        for (index, window) in windows.enumerated() {
            let shot = Shot(settings: settings, time: seconds, seed: seed &+ UInt32(index) &* 8317, gallery: false)
            if (window.contentView as? Surface)?.present(shot) != true { black = false }
        }
        if black { suspend() }
    }

    func dismisses(_ event: NSEvent) -> Bool {
        if event.type == .mouseMoved {
            let now = NSEvent.mouseLocation
            return hypot(now.x - mouse.x, now.y - mouse.y) > 4
        }
        return true
    }

    func finish() {
        suspend()
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        NSApp.presentationOptions = previousOptions
        NSCursor.unhide()
    }
}

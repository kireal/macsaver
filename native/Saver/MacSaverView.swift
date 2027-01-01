import ScreenSaver
import SwiftUI

/// The system supplies a view per display, handles dismissal and owns the lock screen.
@objc(MacSaverView)
final class MacSaverView: ScreenSaverView {
    // legacyScreenSaver can retain the view without calling stopAnimation().
    private static let dismissalSignals = [
        Notification.Name("com.apple.screensaver.willstop"),
        Notification.Name("com.apple.screensaver.didstop"),
        Notification.Name("com.apple.screenIsUnlocked"),
    ]

    private var surface: Surface?
    private var settings = nc_defaults()
    private var seed: UInt32 = 0
    private var started: CFTimeInterval = 0
    private var sleeping = false
    private var wasOrderedIn = false
    private var sheet: NSWindow?

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleepDisplay), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wakeDisplay), name: NSWorkspace.screensDidWakeNotification, object: nil)
    }

    required init?(coder: NSCoder) { nil }

    private func refresh() {
        settings = Preferences.load()
        if isPreview {
            settings.fps = min(15, settings.fps)
            settings.interval = 30
            settings.blackAfter = 0
        }
        animationTimeInterval = 1 / Double(settings.fps)
        seed = .random(in: .min ... .max)
        started = CACurrentMediaTime()
    }

    override func startAnimation() {
        guard !isAnimating else { return }
        refresh()
        let view = Surface(frame: bounds)
        view.autoresizingMask = [.width, .height]
        addSubview(view)
        surface = view
        wasOrderedIn = false
        if !isPreview {
            for name in Self.dismissalSignals {
                DistributedNotificationCenter.default().addObserver(
                    self, selector: #selector(dismissed(_:)), name: name, object: nil,
                    suspensionBehavior: .deliverImmediately)
            }
        }
        super.startAnimation()
        animateOneFrame()
    }

    override func stopAnimation() {
        super.stopAnimation()
        guard let surface else { return }
        if !isPreview {
            for name in Self.dismissalSignals {
                DistributedNotificationCenter.default().removeObserver(self, name: name, object: nil)
            }
        }
        surface.removeFromSuperview()
        self.surface = nil
    }

    @objc private func dismissed(_ notification: Notification) { stopAnimation() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil && isAnimating { stopAnimation() }
    }

    @objc private func sleepDisplay() { sleeping = true }
    @objc private func wakeDisplay() { sleeping = false }

    override func animateOneFrame() {
        guard let surface, let window else { return }
        // A remote host can start offscreen. Only a transition out of an
        // ordered window indicates dismissal. A preview can reappear in place.
        if window.isVisible {
            wasOrderedIn = true
        } else if wasOrderedIn {
            if !isPreview { stopAnimation() }
            return
        }
        guard !sleeping, !isHiddenOrHasHiddenAncestor else { return }
        let elapsed = CACurrentMediaTime() - started
        let shot = Shot(settings: settings, time: elapsed + (isPreview ? 1.2 : 0), seed: seed,
                        gallery: false, startSelected: isPreview)
        if surface.present(shot) == true {
            // The inherited view draws black. Stop its timer as well as Metal.
            stopAnimation()
        }
    }

    override var hasConfigureSheet: Bool { true }
    override var configureSheet: NSWindow? {
        if let sheet { return sheet }
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 368, height: 620),
                            styleMask: [.titled], backing: .buffered, defer: false)
        panel.title = "MacSaver"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: Options(settings: Preferences.load()) { [weak self, weak panel] save in
            guard let panel else { return }
            if save, self?.isPreview == true { self?.refresh() }
            panel.sheetParent?.endSheet(panel, returnCode: save ? .OK : .cancel)
            panel.orderOut(nil)
            self?.sheet = nil
        })
        sheet = panel
        return panel
    }
}

private struct Options: View {
    @State var settings: NCSettings
    var close: (Bool) -> Void
    @State private var failed = false

    var body: some View {
        VStack(spacing: 18) {
            Picker("Scene", selection: $settings.scene) {
                ForEach(Scenes.all, id: \.self) { i in Text(Scenes.text(i)).tag(i) }
            }
            Controls(settings: $settings, compact: true)
            HStack {
                Spacer()
                Button("Cancel") { close(false) }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    if Preferences.save(settings) { close(true) } else { failed = true }
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 368)
        .background(Ink.sidebar)
        .preferredColorScheme(.dark)
        .alert("Couldn’t save screen saver settings.", isPresented: $failed) {}
    }
}

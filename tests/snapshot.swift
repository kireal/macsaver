import SwiftUI

/// Render our own view hierarchy offscreen. A Metal layer isn't part of an
/// AppKit bitmap cache, so composite its exact pixel rectangle separately.
@main
@MainActor
enum Snapshot {
    static func main() throws {
        let application = NSApplication.shared
        application.appearance = NSAppearance(named: .darkAqua)
        let controller = GalleryController()
        controller.settings = nc_defaults()
        controller.settings.scene = 2
        let renderer = Renderer(GPU.shared!)
        controller.prepareThumbnails(renderer)
        let bounds = NSRect(x: 0, y: 0, width: 1060, height: 692)
        let window = NSWindow(contentRect: bounds, styleMask: .borderless, backing: .buffered, defer: false)
        let view = NSHostingView(rootView: Gallery(app: controller))
        view.sizingOptions = []
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        window.display()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.25))
        let cache = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
        view.cacheDisplay(in: view.bounds, to: cache)
        let stage = controller.preview
        let rect = stage.convert(stage.bounds, to: nil)
        let size = stage.convertToBacking(stage.bounds).size
        let shot = Shot(settings: controller.settings, time: 1.5)
        let image = renderer.bitmap(shot, width: Int(size.width), height: Int(size.height))!
        let context = NSGraphicsContext(bitmapImageRep: cache)!.cgContext
        let scale = CGFloat(cache.pixelsWide) / bounds.width / context.ctm.a
        context.draw(image, in: rect.applying(.init(scaleX: scale, y: scale)))
        let path = URL(fileURLWithPath: "docs/gallery.png")
        try cache.representation(using: .png, properties: [:])!.write(to: path)
    }
}

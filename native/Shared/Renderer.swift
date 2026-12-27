import AppKit
import Metal
import QuartzCore

/// One pipeline per host process. A screen saver is loaded by another app, so the
/// shader must come from our module's bundle, never the host's main bundle.
final class GPU: NSObject {
    static let shared: GPU? = {
        do { return try GPU(resourceBundle: Bundle(for: GPU.self)) }
        catch {
            NSLog("MacSaver cannot initialize Metal: %@", error.localizedDescription)
            return nil
        }
    }()

    let device: MTLDevice
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState

    init(resourceBundle: Bundle) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let url = resourceBundle.url(forResource: "Strokes", withExtension: "metal")
        else { throw CocoaError(.featureUnsupported) }
        self.device = device
        self.queue = queue
        let source = try String(contentsOf: url, encoding: .utf8)
        let library = try device.makeLibrary(source: source, options: nil)
        let spec = MTLRenderPipelineDescriptor()
        spec.vertexFunction = library.makeFunction(name: "luminous")
        spec.fragmentFunction = library.makeFunction(name: "illuminate")
        let color = spec.colorAttachments[0]!
        color.pixelFormat = .bgra8Unorm
        color.isBlendingEnabled = true
        color.rgbBlendOperation = .max
        color.alphaBlendOperation = .max
        pipeline = try device.makeRenderPipelineState(descriptor: spec)
    }
}

struct Shot {
    var settings: NCSettings
    var time: Double
    var seed: UInt32 = 0
    var gallery = true
    var startSelected = true
}

final class Renderer {
    let gpu: GPU
    private let frame = nc_create()!
    private final class Slot {
        var buffer: MTLBuffer?
        let available = DispatchSemaphore(value: 1)
    }
    private let slots = [Slot(), Slot(), Slot()]
    private var index = 0

    init(_ gpu: GPU) { self.gpu = gpu }
    deinit { nc_destroy(frame) }

    /// A nil result means the target was temporarily unavailable. A true result
    /// means the final black frame has been submitted and drawing can stop.
    func draw(_ shot: Shot, to target: MTLTexture, drawable: CAMetalDrawable? = nil) -> Bool? {
        let slot = slots[index]
        guard slot.available.wait(timeout: .now()) == .success else { return nil }
        var submitted = false
        defer { if !submitted { slot.available.signal() } }

        let drawing = nc_render(frame, shot.settings, UInt32(target.width), UInt32(target.height),
                                shot.time, shot.seed, shot.gallery, shot.startSelected)
        let bytes = drawing.count * 28
        if bytes > (slot.buffer?.length ?? 0) {
            slot.buffer = gpu.device.makeBuffer(length: max(28 * 8192, bytes), options: .storageModeShared)
        }
        if bytes > 0 {
            guard let buffer = slot.buffer else { return nil }
            memcpy(buffer.contents(), drawing.strokes, bytes)
        }

        let pass = MTLRenderPassDescriptor()
        let color = pass.colorAttachments[0]!
        color.texture = target
        color.loadAction = .clear
        color.clearColor = MTLClearColorMake(0, 0, 0, 1)
        color.storeAction = .store
        guard let command = gpu.queue.makeCommandBuffer(),
              let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        if drawing.count > 0 && drawing.brightness > 0 {
            var view = SIMD4<Float>(2 / Float(target.width), -2 / Float(target.height), drawing.brightness, 0)
            encoder.setRenderPipelineState(gpu.pipeline)
            encoder.setVertexBuffer(slot.buffer, offset: 0, index: 0)
            encoder.setVertexBytes(&view, length: MemoryLayout.size(ofValue: view), index: 1)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: drawing.count)
        }
        encoder.endEncoding()
        if let drawable { command.present(drawable) }
        command.addCompletedHandler { [gate = slot.available] _ in gate.signal() }
        submitted = true
        index = (index + 1) % slots.count
        command.commit()
        if drawable == nil {
            command.waitUntilCompleted()
            if command.status != .completed { return nil }
        }
        return drawing.finished
    }

    /// Gallery thumbnails and pixel tests use the same shader as the live view.
    func bitmap(_ shot: Shot, width: Int, height: Int) -> CGImage? {
        let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width,
                                                            height: height, mipmapped: false)
        spec.usage = .renderTarget
        spec.storageMode = .shared
        guard let texture = gpu.device.makeTexture(descriptor: spec),
              draw(shot, to: texture) != nil else { return nil }
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: info), let data = context.data else { return nil }
        texture.getBytes(data, bytesPerRow: context.bytesPerRow,
                         from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return context.makeImage()
    }
}

final class Surface: NSView {
    private let renderer = GPU.shared.map(Renderer.init)
    private let metal = CAMetalLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        metal.device = renderer?.gpu.device
        metal.pixelFormat = .bgra8Unorm
        metal.backgroundColor = NSColor.black.cgColor
        metal.isOpaque = true
        metal.framebufferOnly = true
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer = metal
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }
    override var isOpaque: Bool { true }

    @discardableResult
    func present(_ shot: Shot) -> Bool? {
        let size = convertToBacking(bounds).size
        guard size.width > 0, size.height > 0, let renderer else { return nil }
        let pixels = CGSize(width: size.width.rounded(), height: size.height.rounded())
        if metal.drawableSize != pixels { metal.drawableSize = pixels }
        guard let drawable = metal.nextDrawable() else { return nil }
        return renderer.draw(shot, to: drawable.texture, drawable: drawable)
    }
}

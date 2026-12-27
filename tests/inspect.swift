import AppKit
import Metal
import ScreenSaver

func checkPreferences() {
    let module = "com.kireal.MacSaver.tests." + UUID().uuidString
    let store = ScreenSaverDefaults(forModuleWithName: module)!
    defer {
        store.removeObject(forKey: "Playback")
        store.synchronize()
    }
    var s = nc_defaults()
    s.scene = 4
    s.shuffle = 0
    s.interval = 120
    s.brightness = 83
    s.speed = 125
    s.fps = 24
    s.blackAfter = 0
    precondition(Preferences.save(s, to: store))
    let loaded = Preferences.load(from: ScreenSaverDefaults(forModuleWithName: module))
    precondition(loaded.scene == 4 && loaded.shuffle == 0 && loaded.interval == 120)
    precondition(loaded.brightness == 83 && loaded.speed == 125 && loaded.fps == 24 && loaded.blackAfter == 0)
    store.set(["scene": 1000, "fps": 18, "blackAfter": -50, "brightness": 99, "speed": "oops"], forKey: "Playback")
    let safe = Preferences.load(from: store)
    precondition(safe.scene == 0 && safe.fps == 30 && safe.blackAfter == 10 && safe.brightness == 85 && safe.speed == 100)
    print("PASS: settings and invalid preference recovery")
}

func texture(_ renderer: Renderer, width: Int, height: Int) -> MTLTexture {
    let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width,
                                                        height: height, mipmapped: false)
    spec.usage = .renderTarget
    spec.storageMode = .shared
    return renderer.gpu.device.makeTexture(descriptor: spec)!
}

func audit(_ renderer: Renderer, width: Int, height: Int, samples: Int) {
    let target = texture(renderer, width: width, height: height)
    let pixels = width * height
    let region = MTLRegionMake2D(0, 0, width, height)
    var image = [UInt32](repeating: 0, count: pixels)
    var settings = nc_defaults()
    settings.shuffle = 0
    print("Scene,\(width)×\(height) minimum black,peak code,pixels always lit")
    for i in Scenes.all {
        settings.scene = i
        var peak = 0
        var minimum = pixels
        var prior: [UInt32] = []
        var lit = [UInt8](repeating: 1, count: pixels)
        for n in 0..<samples {
            autoreleasepool {
                let shot = Shot(settings: settings, time: Double(n) * 0.731)
                precondition(renderer.draw(shot, to: target) == false)
                image.withUnsafeMutableBytes { raw in
                    target.getBytes(raw.baseAddress!, bytesPerRow: width * 4, from: region, mipmapLevel: 0)
                }
                if n == 0 { prior = image }
                if n == 1 { precondition(prior != image, "No motion") }
                var black = 0
                for p in 0..<pixels {
                    let rgb = image[p] & 0x00ff_ffff
                    if rgb == 0 {
                        black += 1
                        lit[p] = 0
                    } else {
                        peak = max(peak, Int(rgb & 255), Int((rgb >> 8) & 255), Int(rgb >> 16))
                    }
                }
                minimum = min(black, minimum)
                precondition(black < pixels && peak <= 174)
            }
        }
        let percent = String(format: "%.2f%%", 100 * Double(minimum) / Double(pixels))
        let permanent = lit.reduce(0) { $0 + Int($1) }
        print("\(Scenes.text(i)),\(percent),\(peak),\(permanent)")
        fflush(stdout)
        if samples >= 150 { precondition(permanent == 0) }
    }
    for t in [0.0, 600.0, 7200.0] {
        let shot = Shot(settings: settings, time: t, gallery: false)
        precondition(renderer.draw(shot, to: target) == (t >= 600))
        image.withUnsafeMutableBytes { raw in
            target.getBytes(raw.baseAddress!, bytesPerRow: width * 4, from: region, mipmapLevel: 0)
        }
        precondition(image.allSatisfy { $0 == 0xff00_0000 })
    }
    print("PASS: initial fade and final opaque black")
}

// A four-second excerpt of each scene as raw BGRA, for the release preview.
func movie(_ renderer: Renderer) {
    let width = 1920, height = 1080
    let target = texture(renderer, width: width, height: height)
    let region = MTLRegionMake2D(0, 0, width, height)
    var bytes = Data(count: width * height * 4)
    for index: UInt32 in [2, 0, 1, 3, 4, 5, 6, 7, 8, 9] {
        for n in 0..<120 {
            autoreleasepool {
                var settings = nc_defaults()
                settings.scene = index
                settings.brightness = UInt32(85 * min(10, n, 119 - n) / 10)
                let shot = Shot(settings: settings, time: Scenes.poses[Int(index)] + Double(n) / 30)
                precondition(renderer.draw(shot, to: target) == false)
                bytes.withUnsafeMutableBytes { raw in
                    target.getBytes(raw.baseAddress!, bytesPerRow: width * 4, from: region, mipmapLevel: 0)
                }
                FileHandle.standardOutput.write(bytes)
            }
        }
    }
}

@main
enum Inspector {
    static func main() throws {
        let args = CommandLine.arguments
        let bundle = Bundle(path: "dist/MacSaver.app")!
        let renderer = try Renderer(GPU(resourceBundle: bundle))
        switch args.dropFirst().first {
        case "audit":
            checkPreferences()
            print(renderer.gpu.device.name)
            audit(renderer, width: Int(args[2])!, height: Int(args[3])!, samples: Int(args[4])!)
        case "movie":
            movie(renderer)
        case "thumbnails":
            var settings = nc_defaults()
            settings.scene = 2
            settings.brightness = 85
            for scale in 1...2 {
                let shot = Shot(settings: settings, time: 1.5)
                let image = renderer.bitmap(shot, width: 180 * scale, height: 116 * scale)!
                let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
                let path = "native/Saver/thumbnail" + (scale == 2 ? "@2x" : "") + ".png"
                try data.write(to: URL(fileURLWithPath: path))
            }
        default:
            checkPreferences()
            audit(renderer, width: 1920, height: 1080, samples: 6)
            audit(renderer, width: 480, height: 800, samples: 6)
        }
    }
}

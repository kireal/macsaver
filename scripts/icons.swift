import AppKit

// The three orbits of Nocturne, redrawn over a midnight gradient.
func draw(_ size: Int, to url: URL) throws {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: size * 4, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    let mask = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 188, cornerHeight: 188, transform: nil)
    func tint(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ opacity: CGFloat = 1) -> CGColor {
        CGColor(colorSpace: space, components: [red, green, blue, opacity])!
    }
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 24, color: tint(0, 0, 0, 0.50))
    ctx.addPath(mask)
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(mask)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: space, colors: [tint(0.015, 0.024, 0.07), tint(0.105, 0.14, 0.23)] as CFArray, locations: nil)!
    ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 190, y: 900), options: [])
    ctx.addPath(mask)
    ctx.setLineWidth(8)
    ctx.setStrokeColor(tint(1, 1, 1, 0.16))
    ctx.strokePath()
    ctx.translateBy(x: 512, y: 512)
    let colors = [tint(0.60, 0.48, 1), tint(0.24, 0.68, 1), tint(0.49, 1, 0.87)]
    for (index, color) in colors.enumerated() {
        ctx.saveGState()
        ctx.rotate(by: 0.91 - 0.45 * CGFloat(index))
        ctx.setStrokeColor(color)
        ctx.setShadow(offset: .zero, blur: 24, color: color.copy(alpha: 0.50))
        ctx.setLineWidth(size < 64 ? 54 : 41)
        ctx.strokeEllipse(in: CGRect(x: -315, y: -132, width: 630, height: 264))
        ctx.restoreGState()
    }
    ctx.setFillColor(tint(0.87, 1, 0.97))
    ctx.fillEllipse(in: CGRect(x: 152, y: 186, width: 92, height: 92))
    let image = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try image.representation(using: .png, properties: [:])!.write(to: url)
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for side in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let name = "icon_\(side)x\(side)" + (scale == 2 ? "@2x" : "") + ".png"
        try draw(side * scale, to: folder.appendingPathComponent(name))
    }
}

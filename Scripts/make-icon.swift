import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Geometry is in a 1024-unit space; the plate follows Apple's icon template (824 of 1024 with a shadow margin).
let canvas: CGFloat = 1024
let plate: CGFloat = 824
let cornerRadius: CGFloat = 185

let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r, g, b, a])!
}

let plateTop = rgb(0.16, 0.22, 0.52)
let plateBottom = rgb(0.07, 0.10, 0.26)
let cloudShadow = rgb(0.03, 0.05, 0.18, 0.45)

struct Cloud {
    var center: CGFloat
    var base: CGFloat
    var width: CGFloat
    var alpha: CGFloat
}

let clouds = [
    Cloud(center: 560, base: 600, width: 360, alpha: 0.42),
    Cloud(center: 470, base: 460, width: 470, alpha: 0.72),
    Cloud(center: 530, base: 300, width: 600, alpha: 1.0),
]

// Puffs sit tangent to the base line so the cloud keeps a flat bottom.
let puffs: [(dx: CGFloat, r: CGFloat)] = [(-0.3, 0.17), (-0.05, 0.25), (0.25, 0.19)]

func cloudPath(_ cloud: Cloud) -> CGPath {
    let path = CGMutablePath()
    let w = cloud.width
    let ledge = CGRect(x: cloud.center - w / 2, y: cloud.base, width: w, height: 0.18 * w)
    path.addRoundedRect(in: ledge, cornerWidth: 0.09 * w, cornerHeight: 0.09 * w)
    for puff in puffs {
        let r = puff.r * w
        path.addEllipse(in: CGRect(x: cloud.center + puff.dx * w - r, y: cloud.base, width: 2 * r, height: 2 * r))
    }
    return path
}

func draw(in ctx: CGContext, scale: CGFloat) {
    ctx.scaleBy(x: scale, y: scale)
    let plateRect = CGRect(x: (canvas - plate) / 2, y: (canvas - plate) / 2, width: plate, height: plate)
    let platePath = CGPath(roundedRect: plateRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0, 0, 0, 0.35))
    ctx.setFillColor(plateBottom)
    ctx.addPath(platePath)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(platePath)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: colorSpace, colors: [plateTop, plateBottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(
        gradient, start: CGPoint(x: canvas / 2, y: plateRect.maxY), end: CGPoint(x: canvas / 2, y: plateRect.minY),
        options: [])

    for cloud in clouds {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: cloudShadow)
        ctx.setFillColor(rgb(1, 1, 1, cloud.alpha))
        ctx.addPath(cloudPath(cloud))
        ctx.fillPath()
        ctx.restoreGState()
    }
    ctx.restoreGState()
}

func render(pixels: Int) -> CGImage {
    let ctx = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(in: ctx, scale: CGFloat(pixels) / canvas)
    return ctx.makeImage()!
}

func write(_ image: CGImage, to url: URL) throws {
    let failure = NSError(domain: "make-icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "could not write \(url.path)"])
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw failure }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw failure }
}

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: make-icon.swift <iconset-dir>\n".utf8))
    exit(2)
}
let outDir = URL(fileURLWithPath: arguments[1])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try write(render(pixels: points), to: outDir.appendingPathComponent("icon_\(points)x\(points).png"))
    try write(render(pixels: points * 2), to: outDir.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}

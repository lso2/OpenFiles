// make-app-icon.swift
// Draws the OpenFiles app icon, a blue folder on the macOS rounded-square base, and writes AppIcon.icns.
// Exists to rebuild the icon from code: swift scripts/make-app-icon.swift Resources/AppIcon.icns
// Globals: design, sizes, output, iconset
// Notes: docs/notes/app/scripts/make-app-icon.swift.md
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Shapes in a 1024-point design canvas, origin at the bottom left.
struct Shape {
    let rect: CGRect
    let radius: CGFloat
    let color: (CGFloat, CGFloat, CGFloat)
}

func rgb(_ hex: UInt32) -> (CGFloat, CGFloat, CGFloat) {
    (CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
}

let design: [Shape] = [
    // macOS icon base: 824 x 824 rounded square with a 100-point margin.
    Shape(rect: CGRect(x: 100, y: 100, width: 824, height: 824), radius: 185, color: rgb(0xFFFFFF)),
    // Folder tab and back panel.
    Shape(rect: CGRect(x: 222, y: 640, width: 250, height: 90), radius: 30, color: rgb(0x1967D2)),
    Shape(rect: CGRect(x: 222, y: 300, width: 580, height: 390), radius: 36, color: rgb(0x1967D2)),
    // Folder front panel.
    Shape(rect: CGRect(x: 222, y: 300, width: 580, height: 330), radius: 36, color: rgb(0x3D8BFD)),
]

func render(pixels: Int) -> CGImage? {
    guard let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    let scale = CGFloat(pixels) / 1024
    context.scaleBy(x: scale, y: scale)
    for shape in design {
        context.setFillColor(red: shape.color.0, green: shape.color.1, blue: shape.color.2, alpha: 1)
        context.addPath(CGPath(roundedRect: shape.rect, cornerWidth: shape.radius,
                               cornerHeight: shape.radius, transform: nil))
        context.fillPath()
    }
    return context.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) -> Bool {
    guard let destination = CGImageDestinationCreateWithURL(
        url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
    CGImageDestinationAddImage(destination, image, nil)
    return CGImageDestinationFinalize(destination)
}

// iconset file name and pixel size for each slot iconutil expects.
let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    print("usage: swift scripts/make-app-icon.swift <output.icns>")
    exit(2)
}
let output = URL(fileURLWithPath: arguments[1])
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("OpenFilesAppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for (name, pixels) in sizes {
    guard let image = render(pixels: pixels), writePNG(image, to: iconset.appendingPathComponent(name)) else {
        print("rendering \(name) at \(pixels) px returned no image")
        exit(1)
    }
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try iconutil.run()
iconutil.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
print(iconutil.terminationStatus == 0 ? "wrote \(output.path)" : "iconutil exited with \(iconutil.terminationStatus)")
exit(iconutil.terminationStatus)

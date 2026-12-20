import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 2 || (arguments.count == 4 && arguments[2] == "--export") else {
    fatalError("Usage: swift scripts/make-icon.swift output.iconset [--export output.png]")
}
let destination = URL(fileURLWithPath: arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
let artwork = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("icons/BudsBloom.svg")
guard let icon = NSImage(contentsOf: artwork) else { fatalError("Cannot load BudsBloom.svg") }

func render(_ size: Int) throws -> Data {
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
        bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    // Leave the macOS icon margin outside the blue tile.
    let side = CGFloat(size) * 0.805
    let inset = (CGFloat(size) - side) / 2
    icon.draw(in: NSRect(x: inset, y: inset, width: side, height: side))
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = base * scale
        let filename = "icon_\(base)x\(base)\(scale == 2 ? "@2x" : "").png"
        let png = try render(size)
        try png.write(to: destination.appendingPathComponent(filename), options: .atomic)
        if arguments.count == 4 && size == 512 {
            try png.write(to: URL(fileURLWithPath: arguments[3]), options: .atomic)
        }
    }
}

// Package the generated PNG representations without a GUI icon service.
func chunk(_ type:String,_ payload:Data) -> Data {
    var length=UInt32(payload.count+8).bigEndian
    return Data(type.utf8) + withUnsafeBytes(of:&length) { Data($0) } + payload
}
var representations=Data()
for (size,code,retina) in [(16,"icp4","ic11"),(32,"icp5","ic12"),(128,"ic07","ic13"),(256,"ic08","ic14"),(512,"ic09","ic10")] {
    for (suffix,identifier) in [("",code),("@2x",retina)] {
        let path=destination.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
        representations.append(chunk(identifier,try Data(contentsOf:path)))
    }
}
try chunk("icns",representations).write(to:destination.deletingPathExtension().appendingPathExtension("icns"))

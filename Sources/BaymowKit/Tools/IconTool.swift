import AppKit

/// `--render-icon <ud-mappe>`: tegner gåsen i de størrelser, macOS bruger til programmets ikon. Bruges af Scripts/lav-ikon.sh.
@MainActor
public enum IconTool {
    public static func run(outputDirectory: String) -> Int32 {
        let out = URL(fileURLWithPath: outputDirectory)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            for factor in [1, 2] {
                let name = "icon_\(points)x\(points)\(factor == 2 ? "@2x" : "").png"
                guard let png = png(AppIconChoice.goose.appImage(side: CGFloat(points * factor)), pixels: points * factor),
                      (try? png.write(to: out.appendingPathComponent(name))) != nil else {
                    print("Kunne ikke tegne \(name)")
                    return 1
                }
            }
        }
        return 0
    }

    static func bitmap(_ image: NSImage, pixels: Int) -> NSBitmapImageRep? {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                            bytesPerRow: 0, bitsPerPixel: 0)?.retagging(with: .sRGB) else { return nil }
        bitmap.size = NSSize(width: pixels, height: pixels)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        return bitmap
    }

    private static func png(_ image: NSImage, pixels: Int) -> Data? {
        bitmap(image, pixels: pixels)?.representation(using: .png, properties: [:])
    }
}

// Laver filmen og billedet til opslag (LinkedIn, Facebook m.m.) ud fra filmen på forsiden. 1080 × 1080 punkter, uden lyd.
//
//   swift tools/film/opslag.swift docs/billeder/baymow.gif site/img/ikon.svg build/deling/opslag
//
// Første fil er filmen, anden fil er logoet, og tredje er mappen, der får film.mp4 og billede.png.
import AppKit
import AVFoundation
import ImageIO

let arguments = CommandLine.arguments
guard arguments.count == 4, let gif = CGImageSourceCreateWithURL(URL(fileURLWithPath: arguments[1]) as CFURL, nil),
      let logo = NSImage(contentsOfFile: arguments[2]) else { fatalError("brug: opslag.swift <film.gif> <logo> <mappe>") }
let folder = URL(fileURLWithPath: arguments[3]), side = 1080
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func write(_ string: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, centerY: CGFloat) {
    let text = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
    text.draw(at: NSPoint(x: (CGFloat(side) - text.size().width) / 2, y: centerY - text.size().height / 2))
}

/// Ét billede: logo og tekst øverst, filmen nederst, så gåsen står på kanten.
func draw(_ film: CGImage, into context: CGContext) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    NSColor.white.setFill(); NSRect(x: 0, y: 0, width: side, height: side).fill()
    let ink = NSColor(white: 0.09, alpha: 1), grey = NSColor(white: 0.36, alpha: 1)
    logo.draw(in: NSRect(x: (side - 168) / 2, y: 842, width: 168, height: 168))
    write("Baymow", size: 84, weight: .bold, color: ink, centerY: 774)
    write("Få tekst læst højt på din Mac", size: 46, weight: .semibold, color: ink, centerY: 692)
    write("Gratis · på dansk · baymow.com", size: 36, weight: .regular, color: grey, centerY: 632)
    context.interpolationQuality = .high
    context.draw(film, in: CGRect(x: (side - film.width) / 2, y: 0, width: film.width, height: film.height))
    NSGraphicsContext.restoreGraphicsState()
}

var frames: [(image: CGImage, delay: Double)] = []
for index in 0..<CGImageSourceGetCount(gif) {
    let properties = CGImageSourceCopyPropertiesAtIndex(gif, index, nil) as? [String: Any]
    let delay = (properties?["{GIF}"] as? [String: Any])?["UnclampedDelayTime"] as? Double ?? 0.1
    frames.append((CGImageSourceCreateImageAtIndex(gif, index, nil)!, delay))
}

// Billedet: midt i oplæsningen, hvor "249,95 kr." er gult.
let still = frames[min(frames.count - 1, 40)].image
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                              isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
draw(still, into: NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext)
try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("billede.png"))

// Filmen: 30 billeder i sekundet, så den virker alle steder.
let output = folder.appendingPathComponent("film.mp4")
try? FileManager.default.removeItem(at: output)
let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: side, AVVideoHeightKey: side,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 4_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: side, kCVPixelBufferHeightKey as String: side,
])
writer.add(input)
guard writer.startWriting() else { fatalError("kunne ikke skrive filmen: \(String(describing: writer.error))") }
writer.startSession(atSourceTime: .zero)
var count = 0, time = 0.0
for frame in frames {
    var buffer: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
    CVPixelBufferLockBaseAddress(buffer!, [])
    let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer!), width: side, height: side, bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer!), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    draw(frame.image, into: context)
    CVPixelBufferUnlockBaseAddress(buffer!, [])
    time += frame.delay
    while Double(count) / 30 < time {
        while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
        adaptor.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(count), timescale: 30))
        count += 1
    }
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
guard writer.status == .completed else { fatalError("filmen blev ikke færdig: \(String(describing: writer.error))") }
print("film.mp4: \(count) billeder, \(String(format: "%.1f", Double(count) / 30)) sekunder · billede.png")

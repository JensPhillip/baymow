// Laver den korte film øverst i README: markér → tryk → lyt.
//
//   .build/debug/Baymow --render-ui /tmp/ui
//   swift tools/film/film.swift /tmp/ui/afspiller-lys.png site/index.html docs/billeder/baymow.gif
//
// Filmen er tegnet, men afspilleren er et rigtigt billede fra appen, og den gule farve er den samme som i appen.
// Gåsen hentes fra hjemmesiden, så den kun er tegnet ét sted. Den er ikke udgivet under GPL: se docs/NAVN-OG-LOGO.md.
import AppKit
import ImageIO
import UniformTypeIdentifiers

let arguments = CommandLine.arguments
guard arguments.count == 4, let player = NSImage(contentsOfFile: arguments[1]), let page = try? String(contentsOfFile: arguments[2], encoding: .utf8),
      let start = page.range(of: "<svg class=\"gaasen\""), let end = page.range(of: "</svg>", range: start.upperBound..<page.endIndex)
else { fatalError("brug: film.swift <afspiller.png> <site/index.html> <ud.gif>") }

/// Den store gås. `open` flytter underbiddet ned, som når den taler på hjemmesiden.
func goose(open: CGFloat) -> NSImage {
    let svg = String(page[start.lowerBound..<end.upperBound])
        .replacingOccurrences(of: "<svg ", with: "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"600\" height=\"600\" ")
        .replacingOccurrences(of: "class=\"naeb-ned\"", with: "transform=\"translate(0 \(open))\"")
    guard svg.contains("translate(0 "), let image = NSImage(data: Data(svg.utf8)) else { fatalError("gåsen kunne ikke læses fra hjemmesiden") }
    return image
}
let quiet = goose(open: 0), talking = goose(open: 5)
let playerSize = NSSize(width: player.representations[0].pixelsWide, height: player.representations[0].pixelsHigh)

let size = NSSize(width: 1000, height: 490)
// Det, der står sammen her, bliver gult på samme tid.
let parts = ["Toget ", "til ", "Aarhus ", "kører ", "kl. 14.30 ", "og ", "tager ", "3 ", "timer. ", "En ", "billet ", "koster ", "249,95 kr. ",
             "Husk ", "at ", "vise ", "den ", "i ", "toget."]
let text = parts.joined()
var ranges: [NSRange] = [], position = 0
for part in parts {
    ranges.append(NSRange(location: position, length: (part.trimmingCharacters(in: .whitespaces) as NSString).length))
    position += (part as NSString).length
}

let blue = NSColor(srgbRed: 0.04, green: 0.36, blue: 0.83, alpha: 1), ink = NSColor(white: 0.11, alpha: 1), grey = NSColor(white: 0.43, alpha: 1)

struct Frame { var step = 1; var selected = 0; var keys = false; var spoken: Int?; var talks = false; var player = false; var delay = 0.1 }

func write(_ string: String, _ font: NSFont, _ color: NSColor, at point: NSPoint) {
    NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color]).draw(at: point)
}

func draw(_ frame: Frame) -> CGImage {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSColor.white.setFill(); NSRect(origin: .zero, size: size).fill()

    // De tre trin, som på siden Start i appen.
    for (index, title) in ["Markér", "Tryk", "Lyt"].enumerated() {
        let on = frame.step == index + 1, x = 218 + CGFloat(index) * 208, circle = NSRect(x: x, y: 428, width: 38, height: 38)
        (on ? blue : NSColor(white: 0.88, alpha: 1)).setFill(); NSBezierPath(ovalIn: circle).fill()
        let number = NSAttributedString(string: "\(index + 1)", attributes: [.font: NSFont.systemFont(ofSize: 20, weight: .bold), .foregroundColor: on ? NSColor.white : grey])
        number.draw(at: NSPoint(x: circle.midX - number.size().width / 2, y: circle.midY - number.size().height / 2))
        write(title, .systemFont(ofSize: 25, weight: on ? .bold : .regular), on ? ink : grey, at: NSPoint(x: x + 48, y: 432))
    }

    // Et almindeligt vindue med tekst.
    let window = NSRect(x: 60, y: 170, width: 880, height: 224)
    let shape = NSBezierPath(roundedRect: window, xRadius: 16, yRadius: 16)
    NSColor.white.setFill(); shape.fill(); NSColor(white: 0.8, alpha: 1).setStroke(); shape.lineWidth = 2; shape.stroke()
    for (index, color) in [NSColor(srgbRed: 1, green: 0.37, blue: 0.34, alpha: 1), NSColor(srgbRed: 1, green: 0.74, blue: 0.18, alpha: 1),
                           NSColor(srgbRed: 0.16, green: 0.79, blue: 0.26, alpha: 1)].enumerated() {
        color.setFill(); NSBezierPath(ovalIn: NSRect(x: 84 + CGFloat(index) * 26, y: 360, width: 15, height: 15)).fill()
    }
    let paragraph = NSMutableParagraphStyle(); paragraph.lineSpacing = 16
    let content = NSMutableAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 37), .foregroundColor: ink, .paragraphStyle: paragraph])
    if frame.selected > 0 {
        content.addAttribute(.backgroundColor, value: NSColor(srgbRed: 0.70, green: 0.84, blue: 1, alpha: 1), range: NSRange(location: 0, length: min(frame.selected, content.length)))
    }
    if let spoken = frame.spoken {
        // systemYellow med 60 % som i `ReadingWindowController.highlightColor`, lagt på hvidt.
        content.addAttribute(.backgroundColor, value: NSColor(srgbRed: 1, green: 0.88, blue: 0.40, alpha: 1), range: ranges[spoken])
        content.addAttribute(.foregroundColor, value: NSColor.black, range: ranges[spoken])
    }
    content.draw(with: NSRect(x: 96, y: 186, width: 812, height: 156), options: [.usesLineFragmentOrigin])

    // Gåsen kigger op nede fra kanten og taler, mens teksten bliver læst.
    (frame.talks ? talking : quiet).draw(in: NSRect(x: 26, y: 0, width: 168, height: 168))

    if frame.keys {
        for (index, key) in ["⌃", "⌥", "S"].enumerated() {
            let down = frame.step == 2 && frame.selected > content.length
            let cap = NSRect(x: 371 + CGFloat(index) * 90, y: down ? 50 : 56, width: 78, height: 78)
            if !down { NSColor(white: 0.72, alpha: 1).setFill(); NSBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: -6), xRadius: 14, yRadius: 14).fill() }
            let shape = NSBezierPath(roundedRect: cap, xRadius: 14, yRadius: 14)
            (down ? NSColor(srgbRed: 0.86, green: 0.92, blue: 1, alpha: 1) : NSColor(white: 0.98, alpha: 1)).setFill(); shape.fill()
            (down ? blue : NSColor(white: 0.72, alpha: 1)).setStroke(); shape.lineWidth = 2; shape.stroke()
            let label = NSAttributedString(string: key, attributes: [.font: NSFont.systemFont(ofSize: 34, weight: .medium), .foregroundColor: ink])
            label.draw(at: NSPoint(x: cap.midX - label.size().width / 2, y: cap.midY - label.size().height / 2))
        }
    }
    if frame.player {
        let place = NSRect(x: (size.width - playerSize.width) / 2, y: 34, width: playerSize.width, height: playerSize.height)
        player.draw(in: place)
        // Bjælken følger med teksten i stedet for at stå stille.
        let bar = NSRect(x: place.minX + 20, y: place.minY + 21, width: 538, height: 13), done = CGFloat((frame.spoken ?? parts.count - 1) + 1) / CGFloat(parts.count)
        NSColor(white: 0.88, alpha: 1).setFill(); NSBezierPath(roundedRect: bar, xRadius: 6, yRadius: 6).fill()
        NSColor(white: 0.62, alpha: 1).setFill(); NSBezierPath(roundedRect: NSRect(x: bar.minX, y: bar.minY, width: max(13, bar.width * done), height: 13), xRadius: 6, yRadius: 6).fill()
    }
    return bitmap.cgImage!
}

let length = (text as NSString).length
var frames = [Frame(delay: 1.0)]
for step in 1...7 { frames.append(Frame(selected: length * step / 7, delay: step == 7 ? 0.7 : 0.09)) }
frames.append(Frame(step: 2, selected: length, keys: true, delay: 0.7))
frames.append(Frame(step: 2, selected: length + 1, keys: true, delay: 0.6))
for index in parts.indices {
    // Næbbet går op og i igen, mens ordet bliver sagt.
    let time = 0.14 + 0.035 * Double(parts[index].count) + (parts[index].contains(where: \.isNumber) ? 0.45 : 0), halves = max(1, Int((time / 0.34).rounded()))
    for turn in 0..<halves * 2 {
        frames.append(Frame(step: 3, selected: length, spoken: index, talks: turn % 2 == 0, player: true, delay: time / Double(halves * 2)))
    }
}
frames[frames.count - 1].delay = 1.6

let output = URL(fileURLWithPath: arguments[3])
let gif = CGImageDestinationCreateWithURL(output as CFURL, UTType.gif.identifier as CFString, frames.count, nil)!
CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for frame in frames {
    CGImageDestinationAddImage(gif, draw(frame), [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: frame.delay, kCGImagePropertyGIFDelayTime: frame.delay]] as CFDictionary)
}
guard CGImageDestinationFinalize(gif) else { fatalError("kunne ikke skrive filmen") }
// Fire billeder til kontrol, når BAYMOW_FILM_KONTROL peger på en mappe.
if let folder = ProcessInfo.processInfo.environment["BAYMOW_FILM_KONTROL"] {
    for index in [4, 9, 14, 22] {
        try! NSBitmapImageRep(cgImage: draw(frames[index])).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(folder)/film-\(index).png"))
    }
}
print("\(frames.count) billeder, \(String(format: "%.1f", frames.map(\.delay).reduce(0, +))) sekunder")

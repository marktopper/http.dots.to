#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Darwin
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Status {
    let code: Int
    let title: String
}

private let styles = ["troll-face", "pepe", "this-is-fine", "anonymous", "yao-ming"]
private let posterWidth = 1080
private let posterHeight = 1350

private func fail(_ message: String) -> Never {
    fputs("error: \(message)\n", stderr)
    exit(1)
}

private func repositoryRoot() -> URL {
    let scriptURL = URL(fileURLWithPath: #filePath)
    return scriptURL.deletingLastPathComponent().deletingLastPathComponent()
}

private func statuses(at root: URL) throws -> [Status] {
    let source = try String(contentsOf: root.appendingPathComponent("assets/statuses.js"), encoding: .utf8)
    let regex = try NSRegularExpression(pattern: #"\[(\d{3}),\s*"([^"]+)""#)
    let nsSource = source as NSString
    return regex.matches(in: source, range: NSRange(location: 0, length: nsSource.length)).compactMap { match in
        guard match.numberOfRanges == 3,
              let code = Int(nsSource.substring(with: match.range(at: 1))) else { return nil }
        return Status(code: code, title: nsSource.substring(with: match.range(at: 2)))
    }
}

private func pngImage(at url: URL) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
}

private func writePNG(_ image: CGImage, to url: URL) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "PosterBuilder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create PNG destination at \(url.path)"])
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw NSError(domain: "PosterBuilder", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not write PNG at \(url.path)"])
    }
}

private func alphaCutout(_ image: CGImage) throws -> (CGImage, CGRect?) {
    let width = image.width
    let height = image.height
    let bytesPerRow = width * 4
    let byteCount = bytesPerRow * height
    let pixels = UnsafeMutablePointer<UInt8>.allocate(capacity: byteCount)
    defer { pixels.deallocate() }
    pixels.initialize(repeating: 0, count: byteCount)
    guard let context = CGContext(data: pixels, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {
        throw NSError(domain: "PosterBuilder", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not decode image pixels"])
    }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

    // Remove only near-white pixels connected to the canvas edge. This preserves
    // enclosed white illustration details while converting the plain backdrop.
    var visited = [UInt8](repeating: 0, count: width * height)
    var queue: [Int] = []
    queue.reserveCapacity(width * 3)
    func isBackground(_ index: Int) -> Bool {
        let offset = index * 4
        let r = Int(pixels[offset]), g = Int(pixels[offset + 1]), b = Int(pixels[offset + 2])
        return min(r, g, b) >= 232 && max(r, g, b) - min(r, g, b) <= 24
    }
    func add(_ index: Int) {
        guard visited[index] == 0, isBackground(index) else { return }
        visited[index] = 1
        queue.append(index)
    }
    for x in 0..<width {
        add(x)
        add((height - 1) * width + x)
    }
    for y in 1..<(height - 1) {
        add(y * width)
        add(y * width + width - 1)
    }
    var cursor = 0
    while cursor < queue.count {
        let index = queue[cursor]
        cursor += 1
        let x = index % width
        let y = index / width
        if x > 0 { add(index - 1) }
        if x + 1 < width { add(index + 1) }
        if y > 0 { add(index - width) }
        if y + 1 < height { add(index + width) }
    }

    var minX = width, minY = height, maxX = -1, maxY = -1
    for index in queue {
        let offset = index * 4
        let light = min(Int(pixels[offset]), Int(pixels[offset + 1]), Int(pixels[offset + 2]))
        // A small alpha ramp softens antialiased edges while keeping a clean cutout.
        let alpha = UInt8(max(0, min(255, (255 - light) * 5)))
        pixels[offset] = alpha
        pixels[offset + 1] = alpha
        pixels[offset + 2] = alpha
        pixels[offset + 3] = alpha
    }
    for index in 0..<(width * height) {
        if pixels[index * 4 + 3] > 8 {
            let x = index % width, y = index / width
            minX = min(minX, x); maxX = max(maxX, x)
            minY = min(minY, y); maxY = max(maxY, y)
        }
    }
    guard let cutout = context.makeImage() else {
        throw NSError(domain: "PosterBuilder", code: 4, userInfo: [NSLocalizedDescriptionKey: "Could not create transparent image"])
    }
    let bounds = maxX >= minX && maxY >= minY
        ? CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        : nil
    return (cutout, bounds)
}

private func color(for code: Int) -> NSColor {
    switch code / 100 {
    case 1: return NSColor(calibratedRed: 0.19, green: 0.48, blue: 0.72, alpha: 1)
    case 2: return NSColor(calibratedRed: 0.20, green: 0.57, blue: 0.26, alpha: 1)
    case 3: return NSColor(calibratedRed: 0.48, green: 0.31, blue: 0.66, alpha: 1)
    case 4: return NSColor(calibratedRed: 0.91, green: 0.38, blue: 0.06, alpha: 1)
    default: return NSColor(calibratedRed: 0.75, green: 0.20, blue: 0.16, alpha: 1)
    }
}

private func caption(for status: Status) -> String {
    let custom: [Int: String] = [
        100: "Hold that thought. The server is still talking.",
        101: "New protocol. Same unresolved vibes.",
        102: "Processing… emotionally and technically.",
        103: "A hint of success. That's all you get.",
        104: "Upload resumed. Go grab a snack.",
        200: "It worked. Don’t touch anything.",
        201: "Look at us, making things.",
        202: "Accepted. The server made no promises about when.",
        203: "Here’s the answer, with a tiny footnote.",
        204: "Nothing to see here. Literally.",
        205: "Reset complete. Enjoy the clean slate.",
        206: "You asked for a slice. Here’s your slice.",
        207: "Many statuses, one response. Group project.",
        208: "Already reported. The server remembers.",
        226: "We improved the protocol by one.",
        300: "Pick a door. The server has options.",
        301: "We moved. Please update your bookmarks.",
        302: "Plot twist: the answer is over there.",
        303: "The answer lives elsewhere. Go fetch.",
        304: "Nothing changed. We checked so you don’t have to.",
        305: "A proxy? In this economy? Deprecated.",
        306: "Unused. Nothing to see here.",
        307: "Temporary route. We’ll be back. Probably.",
        308: "This redirect is permanent. Commit to it.",
        400: "The request arrived like this. The server noticed.",
        401: "Nice try. Now authenticate yourself.",
        402: "Payment required. The invoice is vague.",
        403: "I know who you are. Still no access.",
        404: "Looked everywhere. Still gone.",
        405: "Wrong method. The server has boundaries.",
        406: "Request declined. Not the server’s taste.",
        407: "Authenticate with the proxy. The bouncer has a bouncer.",
        408: "Request timed out. You blinked.",
        409: "Conflict. Both sides refuse to budge.",
        410: "Gone. This time it means it.",
        411: "Content length, please. The server can’t weigh vibes.",
        412: "Precondition failed. Read the tiny print.",
        413: "That payload needs its own zip code.",
        414: "URL too long. Give it a shorter backstory.",
        415: "The server doesn’t speak this media type.",
        416: "That range isn’t in the collection.",
        417: "Expectation failed. It was optimistic.",
        418: "The teapot refuses this request.",
        421: "Wrong server. Awkward conversation.",
        422: "Request understood. Still a mess.",
        423: "Locked. Try again when it’s unlocked.",
        424: "This request’s friend forgot to show up.",
        425: "Too early. Give the server a second.",
        426: "Upgrade required. Your protocol is vintage.",
        428: "Required precondition missing. Details, details.",
        429: "Easy there. There’s a queue.",
        431: "Those headers need a diet.",
        451: "Unavailable here, for legal reasons.",
        500: "Everything is fine. Absolutely fine.",
        501: "The server hasn’t learned that trick yet.",
        502: "The gateway got questionable intel.",
        503: "Out to lunch. Possibly for maintenance.",
        504: "The server is typing… the server stopped typing.",
        505: "This server and protocol aren’t speaking.",
        506: "Variant negotiations became a group chat.",
        507: "Storage full. Delete the old screenshots.",
        508: "Loop detected. We’ve been here before.",
        510: "Extension required. The server wants accessories.",
        511: "Network auth. The Wi-Fi wants to know you."
    ]
    if let line = custom[status.code] { return line }
    switch status.code / 100 {
    case 1: return "Still in progress. Please admire the loading energy."
    case 2: return "Success! Let’s quietly take the win."
    case 3: return "The answer moved. Follow the plot."
    case 4: return "The server saw what happened and has concerns."
    default: return "The server needs a minute. Maybe several."
    }
}

private func drawText(_ text: String, at point: CGPoint, font: NSFont, color: NSColor) {
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    (text as NSString).draw(at: point, withAttributes: attributes)
}

private func poster(for status: Status, art: CGImage) -> CGImage? {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(data: nil, width: posterWidth, height: posterHeight, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: colorSpace,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    context.setFillColor(NSColor(calibratedRed: 1, green: 0.993, blue: 0.970, alpha: 1).cgColor)
    context.fill(CGRect(x: 0, y: 0, width: posterWidth, height: posterHeight))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)

    let badgeColor = color(for: status.code)
    let badge = CGRect(x: 68, y: 1160, width: 194, height: 100)
    context.setFillColor(badgeColor.cgColor)
    context.addPath(CGPath(roundedRect: badge, cornerWidth: 22, cornerHeight: 22, transform: nil))
    context.fillPath()
    let codeFont = NSFont.systemFont(ofSize: 61, weight: .heavy)
    let codeString = "\(status.code)" as NSString
    let codeSize = codeString.size(withAttributes: [.font: codeFont])
    drawText("\(status.code)", at: CGPoint(x: badge.midX - codeSize.width / 2, y: badge.minY + 17), font: codeFont, color: .white)

    var titleSize: CGFloat = 58
    let maxTitleWidth: CGFloat = 740
    while titleSize > 30 && (status.title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: titleSize, weight: .bold)]).width > maxTitleWidth {
        titleSize -= 1
    }
    drawText(status.title, at: CGPoint(x: 292, y: 1183), font: .systemFont(ofSize: titleSize, weight: .bold), color: .black)

    let artBox = CGRect(x: 58, y: 220, width: 964, height: 880)
    let imageRect: CGRect
    if let source = art.cropping(to: CGRect(x: 0, y: 0, width: art.width, height: art.height)) {
        let scale = min(artBox.width / CGFloat(source.width), artBox.height / CGFloat(source.height))
        let size = CGSize(width: CGFloat(source.width) * scale, height: CGFloat(source.height) * scale)
        imageRect = CGRect(x: artBox.midX - size.width / 2, y: artBox.midY - size.height / 2, width: size.width, height: size.height)
        context.interpolationQuality = .high
        context.draw(source, in: imageRect)
    } else {
        return nil
    }

    context.setStrokeColor(NSColor(calibratedRed: 0.84, green: 0.79, blue: 0.72, alpha: 1).cgColor)
    context.setLineWidth(2)
    context.move(to: CGPoint(x: 68, y: 194)); context.addLine(to: CGPoint(x: 1012, y: 194)); context.strokePath()
    let line = caption(for: status)
    var captionSize: CGFloat = 34
    while captionSize > 23 && (line as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: captionSize, weight: .semibold)]).width > 940 {
        captionSize -= 1
    }
    drawText(line, at: CGPoint(x: 70, y: 103), font: .systemFont(ofSize: captionSize, weight: .semibold), color: NSColor(calibratedRed: 0.13, green: 0.09, blue: 0.07, alpha: 1))
    _ = imageRect
    let result = context.makeImage()
    NSGraphicsContext.restoreGraphicsState()
    return result
}

private func build(style: String, status: Status, root: URL) throws {
    let folder = root.appendingPathComponent(style, isDirectory: true)
    let oldOriginal = folder.appendingPathComponent("originals/\(status.code).png")
    let flatOriginal = folder.appendingPathComponent("\(status.code).png")
    let sourceURL = FileManager.default.fileExists(atPath: oldOriginal.path) ? oldOriginal : flatOriginal
    guard let sourceImage = pngImage(at: sourceURL) else { fail("Missing or unreadable source art: \(sourceURL.path)") }
    let (cutout, bounds) = try alphaCutout(sourceImage)
    try writePNG(cutout, to: flatOriginal)
    let croppedArt = bounds.flatMap { cutout.cropping(to: $0) } ?? cutout
    guard let rendered = poster(for: status, art: croppedArt) else { fail("Could not render \(style) status \(status.code)") }
    try writePNG(rendered, to: folder.appendingPathComponent("status-\(status.code).png"))
}

let root = repositoryRoot()
let allStatuses: [Status]
do { allStatuses = try statuses(at: root) } catch { fail(error.localizedDescription) }
let args = Array(CommandLine.arguments.dropFirst())
let jobs: [(String, Status)]
if args == ["--all"] {
    jobs = styles.flatMap { style in allStatuses.map { (style, $0) } }
} else if args.count == 2, styles.contains(args[0]), let code = Int(args[1]), let status = allStatuses.first(where: { $0.code == code }) {
    jobs = [(args[0], status)]
} else {
    fail("Usage: swift scripts/build-posters.swift --all | <style> <registered-code>")
}

for (index, job) in jobs.enumerated() {
    do { try build(style: job.0, status: job.1, root: root) } catch { fail(error.localizedDescription) }
    if (index + 1) % 20 == 0 || index + 1 == jobs.count {
        print("Built \(index + 1)/\(jobs.count) posters and transparent originals")
        fflush(stdout)
    }
}

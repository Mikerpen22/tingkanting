// Draws the App Store images. Run Store/art/render.sh.
import AppKit
import SwiftUI

let screens = CommandLine.arguments[1], output = URL(filePath: CommandLine.arguments[2])
Screens.folder = URL(filePath: screens)

/// The two sizes App Store Connect asks for.
for (name, width, height) in [("6.9", 1320, 2868), ("6.3", 1206, 2622)] {
    let folder = output.appending(path: name)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for panel in Panel.allCases {
        let renderer = ImageRenderer(content: panel.body)
        renderer.scale = 3
        // App Store Connect refuses images with transparency.
        let canvas = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        canvas.interpolationQuality = .high
        canvas.draw(renderer.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: height))
        let image = NSBitmapImageRep(cgImage: canvas.makeImage()!)
        try image.representation(using: .png, properties: [:])!.write(to: folder.appending(path: "\(panel.rawValue).png"))
    }
}

/// All six in a row for the README, on a clear background so it suits GitHub's light and dark pages.
let row = HStack(spacing: 28) {
    ForEach(Panel.allCases, id: \.self) { $0.body.clipShape(.rect(cornerRadius: 52, style: .continuous)) }
}
let hero = ImageRenderer(content: row)
hero.scale = 0.9
try NSBitmapImageRep(cgImage: hero.cgImage!).representation(using: .png, properties: [:])!.write(to: output.appending(path: "hero.png"))

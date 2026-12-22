// Draws the app icons from the shapes the app uses:
//   swiftc -swift-version 6 -target arm64-apple-macos26.0 Shared/Hand/PalmShape.swift Shared/Hand/StillPalm.swift App/Settings/AppIcon.swift App/Settings/IconArt.swift Scripts/render_icon.swift -o .build/render_icon
//   .build/render_icon App/Assets.xcassets
import AppKit
import SwiftUI

@main
struct RenderIcon {
    private static let eyes = Color(red: 0.07, green: 0.09, blue: 0.17)
    private static let sky = LinearGradient(
        colors: [Color(red: 0.32, green: 0.53, blue: 1), Color(red: 0.08, green: 0.21, blue: 0.81)], startPoint: .topLeading, endPoint: .bottomTrailing
    )

    @MainActor static func main() throws {
        let catalog = URL(filePath: CommandLine.arguments[1])
        let folder = catalog.appending(path: "AppIcon.appiconset")
        // iOS puts its own dark background behind the dark icon, and colours the tinted one itself.
        try save(palm(Color.white, eyes: eyes).background(sky), isOpaque: true, to: folder.appending(path: "icon.png"))
        try save(palm(sky, eyes: .white), isOpaque: false, to: folder.appending(path: "icon-dark.png"))
        try save(palm(Color.white, eyes: Color(white: 0.2)).background(.black), isOpaque: true, to: folder.appending(path: "icon-tinted.png"))

        // The others keep their own ground in the dark. The bear would vanish on iOS's.
        for icon in AppIcon.allCases where icon != .palm {
            let folder = catalog.appending(path: "\(icon.rawValue).appiconset")
            try save(IconArt(icon: icon).frame(width: 1024), isOpaque: true, to: folder.appending(path: "icon.png"))
            try save(IconArt(icon: icon, night: 0.45).frame(width: 1024), isOpaque: true, to: folder.appending(path: "icon-dark.png"))
            try save(IconArt(icon: icon, night: 0.45).frame(width: 1024).grayscale(1), isOpaque: true, to: folder.appending(path: "icon-tinted.png"))
        }
    }

    @MainActor private static func palm(_ fill: some ShapeStyle, eyes: Color) -> some View {
        StillPalm()
            .foregroundStyle(fill)
            .background { Ellipse().fill(eyes).frame(width: 330, height: 200).offset(y: 100) }
            .frame(width: 780, height: 815)
            .offset(x: 6, y: 6)
            .frame(width: 1024, height: 1024)
    }

    @MainActor private static func save(_ icon: some View, isOpaque: Bool, to url: URL) throws {
        let renderer = ImageRenderer(content: icon)
        renderer.isOpaque = isOpaque
        try NSBitmapImageRep(cgImage: renderer.cgImage!).representation(using: .png, properties: [:])!.write(to: url)
    }
}

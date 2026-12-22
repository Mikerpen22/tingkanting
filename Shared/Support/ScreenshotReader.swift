import ImageIO
import ScamKit
import Vision

/// Reads the text in a screenshot on the device.
enum ScreenshotReader {
    static func text(in image: Data) async throws -> String {
        var request = RecognizeTextRequest()
        request.recognitionLanguages = [Locale.Language(identifier: "zh-Hant"), Locale.Language(identifier: "en-US")]
        request.usesLanguageCorrection = true
        let heightPerWidth = aspect(of: image)
        return try await request.perform(on: image).compactMap { line in
            line.topCandidates(1).first.map {
                let box = line.boundingBox
                return ScannedLine(
                    text: $0.string, left: box.origin.x, right: box.origin.x + box.width,
                    characterWidth: box.height * heightPerWidth
                )
            }
        }.unwrapped
    }

    private static func aspect(of image: Data) -> Double {
        guard let source = CGImageSourceCreateWithData(image as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Double,
              let height = properties[kCGImagePropertyPixelHeight] as? Double else { return 2 }
        return height / width
    }
}

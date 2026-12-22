import CoreImage
import ImageIO
import ScamKit
import Vision

/// Reads the text in a screenshot on the device.
enum ScreenshotReader {
    static func text(in image: Data) async throws -> String {
        unwrap(try await request.perform(on: image), heightPerWidth: aspect(of: image))
    }

    static func text(in picture: CVReadOnlyPixelBuffer) async throws -> String {
        let image = picture.withUnsafeBuffer { CIImage(cvPixelBuffer: $0) }
        return unwrap(try await request.perform(on: image), heightPerWidth: image.extent.height / image.extent.width)
    }

    private static var request: RecognizeTextRequest {
        var request = RecognizeTextRequest()
        request.recognitionLanguages = [Locale.Language(identifier: "zh-Hant"), Locale.Language(identifier: "en-US")]
        request.usesLanguageCorrection = true
        return request
    }

    private static func unwrap(_ lines: [RecognizedTextObservation], heightPerWidth: Double) -> String {
        lines.compactMap { line in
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

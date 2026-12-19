import Flutter
import Foundation
import Vision

/// Korean OCR for iOS. The ML Kit Flutter package currently ships only its
/// Latin iOS recognizer, while Vision provides Korean recognition from iOS 16.
final class KoreanOcr {
  static let channelName = "comic_ocr/korean"

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "recognize" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let image = call.arguments as? FlutterStandardTypedData else {
        result(FlutterError(code: "BAD_ARGUMENT", message: "Korean OCR expects image bytes", details: nil))
        return
      }
      recognize(image.data, result: result)
    }
  }

  private static func recognize(_ data: Data, result: @escaping FlutterResult) {
    guard #available(iOS 16.0, *) else {
      result(FlutterError(code: "UNAVAILABLE", message: "Korean OCR requires iOS 16 or newer", details: nil))
      return
    }

    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let request = VNRecognizeTextRequest()
        request.revision = VNRecognizeTextRequestRevision3
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ko-KR"]
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(data: data, options: [:])
        try handler.perform([request])

        let lines = (request.results ?? []).compactMap { observation -> [String: Any]? in
          guard let text = observation.topCandidates(1).first, !text.string.isEmpty else { return nil }
          let box = observation.boundingBox
          // Vision uses a bottom-left origin; Flutter's image coordinates use
          // a top-left origin. Keep the values normalized for Dart to scale.
          return [
            "text": text.string,
            "left": box.minX,
            "top": 1 - box.maxY,
            "right": box.maxX,
            "bottom": 1 - box.minY,
            "confidence": text.confidence,
          ]
        }
        DispatchQueue.main.async { result(lines) }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: "OCR_FAILED", message: error.localizedDescription, details: nil))
        }
      }
    }
  }
}

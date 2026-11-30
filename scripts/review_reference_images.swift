// Local-only OCR audit of the supplied flow captures. Does not send images to
// an external service or copy them into the application bundle.
import Foundation
import Vision

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2])
let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
  .filter { $0.lastPathComponent.range(of: #"^(Mindtrip Web|Airbnb iOS|Airbnb Web) Nov 2026 \d{3}\.png$"#, options: .regularExpression) != nil }
  .sorted { $0.lastPathComponent < $1.lastPathComponent }
var records: [[String: Any]] = []
for (index, file) in files.enumerated() {
  try autoreleasepool {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["en-US"]
    request.usesLanguageCorrection = false
    try VNImageRequestHandler(url: file).perform([request])
    let observations = (request.results ?? []).sorted {
      if abs($0.boundingBox.midY - $1.boundingBox.midY) > 0.012 { return $0.boundingBox.midY > $1.boundingBox.midY }
      return $0.boundingBox.minX < $1.boundingBox.minX
    }
    let lines = observations.compactMap { observation -> [String: Any]? in
      guard let candidate = observation.topCandidates(1).first else { return nil }
      return ["text": candidate.string, "confidence": candidate.confidence,
        "x": observation.boundingBox.minX, "y": observation.boundingBox.minY,
        "width": observation.boundingBox.width, "height": observation.boundingBox.height]
    }
    records.append(["file": file.lastPathComponent, "lines": lines])
  }
  if (index + 1) % 25 == 0 { print("OCR reviewed \(index + 1)/\(files.count)") }
}
try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys]).write(to: output)
print("Saved \(records.count) image OCR records to \(output.path)")

import Foundation
import Vision
import AppKit

// OCR a screen region and print "cx\tcy\ttext" for every recognized line,
// with cx/cy in screen coordinates (top-left origin).
// Usage: menutext <full-screen.png> <x> <y> <w> <h>
let args = CommandLine.arguments
guard args.count >= 6,
      let x = Int(args[2]), let y = Int(args[3]), let w = Int(args[4]), let h = Int(args[5]),
      let img = NSImage(contentsOfFile: args[1]),
      let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("usage: menutext <image.png> <x> <y> <w> <h>\n", stderr)
    exit(2)
}

fputs("OCR image=\(cg.width)x\(cg.height) crop=\(x),\(y),\(w),\(h)\n", stderr)

func recognize(_ crop: CGImage) -> [(Int, Int, String)] {
    // macOS 27 rejects some explicit revisions; try the default accurate
    // request first, then the fast one, and report failures instead of
    // silently returning nothing.
    for level in [VNRequestTextRecognitionLevel.accurate, .fast] {
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = level
        req.usesLanguageCorrection = false
        req.recognitionLanguages = ["en-US"]
        let handler = VNImageRequestHandler(cgImage: crop, options: [:])
        do {
            try handler.perform([req])
        } catch {
            fputs("OCR perform error (\(level)): \(error)\n", stderr)
            continue
        }
        let results = req.results ?? []
        fputs("OCR level=\(level) results=\(results.count)\n", stderr)
        if results.isEmpty { continue }
        var out: [(Int, Int, String)] = []
        for obs in results {
            guard let c = obs.topCandidates(1).first else { continue }
            let bb = obs.boundingBox
            let cx = x + Int(bb.midX * Double(w))
            let cy = y + Int((1.0 - bb.midY) * Double(h))
            out.append((cx, cy, c.string))
        }
        return out
    }
    return []
}

// If the requested region covers the whole image, OCR it directly. Otherwise
// CGImage.cropping() has proven to interpret y from the bottom in this
// environment; try the top-left interpretation first, then the flipped one.
var rows: [(Int, Int, String)] = []
if x == 0 && y == 0 && w >= cg.width && h >= cg.height {
    rows = recognize(cg)
} else if let crop = cg.cropping(to: CGRect(x: x, y: y, width: w, height: h)) {
    rows = recognize(crop)
}
if rows.isEmpty, let crop = cg.cropping(to: CGRect(x: x, y: cg.height - y - h, width: w, height: h)) {
    rows = recognize(crop)
}

rows.sort { $0.1 < $1.1 }
for r in rows { print("\(r.0)\t\(r.1)\t\(r.2)") }

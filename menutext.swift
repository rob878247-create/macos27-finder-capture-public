import Foundation
import Vision
import AppKit

// OCR menu region and print "cx\tcy\ttext" for every recognized line.
// Usage: menutext <image.png> <x> <y> <w> <h>
let args = CommandLine.arguments
guard args.count >= 6,
      let x = Int(args[2]), let y = Int(args[3]), let w = Int(args[4]), let h = Int(args[5]),
      let img = NSImage(contentsOfFile: args[1]),
      let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil),
      let crop = cg.cropping(to: CGRect(x: x, y: y, width: w, height: h)) else {
    fputs("usage: menutext <image.png> <x> <y> <w> <h>\n", stderr)
    exit(2)
}

let req = VNRecognizeTextRequest()
req.recognitionLevel = .accurate
req.usesLanguageCorrection = false
if #available(macOS 13.0, *) { req.revision = VNRecognizeTextRequestRevision3 }

let handler = VNImageRequestHandler(cgImage: crop, options: [:])
do { try handler.perform([req]) } catch { exit(3) }

var rows: [(Int, Int, String)] = []
for obs in req.results ?? [] {
    guard let c = obs.topCandidates(1).first else { continue }
    let bb = obs.boundingBox
    let cx = x + Int(bb.midX * Double(w))
    let cy = y + Int((1.0 - bb.midY) * Double(h))
    rows.append((cx, cy, c.string))
}
rows.sort { $0.1 < $1.1 }
for r in rows { print("\(r.0)\t\(r.1)\t\(r.2)") }

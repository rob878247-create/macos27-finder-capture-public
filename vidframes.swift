import AVFoundation
import AppKit

// Extract frames from a screen recording.
// Usage: vidframes <input.mov> <outDir> <fps>

let args = CommandLine.arguments
guard args.count >= 4 else {
    fputs("usage: vidframes <input.mov> <outDir> <fps>\n", stderr)
    exit(2)
}
let inPath = args[1]
let outDir = args[2]
let fps = Double(args[3]) ?? 30.0

try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

let asset = AVURLAsset(url: URL(fileURLWithPath: inPath))
let duration = CMTimeGetSeconds(asset.duration)
if duration.isNaN || duration <= 0 {
    fputs("cannot read duration\n", stderr)
    exit(3)
}

let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = CMTime(seconds: 0.002, preferredTimescale: 600)
gen.requestedTimeToleranceAfter = CMTime(seconds: 0.002, preferredTimescale: 600)

var idx = 0
var t = 0.0
while t < duration {
    let time = CMTime(seconds: t, preferredTimescale: 600)
    do {
        let cg = try gen.copyCGImage(at: time, actualTime: nil)
        let rep = NSBitmapImageRep(cgImage: cg)
        if let data = rep.representation(using: .png, properties: [:]) {
            let name = String(format: "frame_%05d.png", idx)
            try data.write(to: URL(fileURLWithPath: outDir + "/" + name))
        }
    } catch {
        // skip unreadable frame
    }
    idx += 1
    t += 1.0 / fps
}
print("frames=\(idx) duration=\(String(format: "%.2f", duration))")

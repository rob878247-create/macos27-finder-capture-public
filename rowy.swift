import Foundation
import AppKit

// Detect the blue highlighted menu row in a screenshot and print its absolute
// screen Y center. Usage: rowy <image.png> <offsetX> <offsetY>
// The offset is the screen position of the image's top-left corner.
let args = CommandLine.arguments
guard args.count >= 4,
      let ox = Int(args[2]), let oy = Int(args[3]),
      let img = NSImage(contentsOfFile: args[1]),
      let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("usage: rowy <image.png> <offsetX> <offsetY>\n", stderr)
    exit(2)
}

let w = cg.width
let h = cg.height
var pixels = [UInt8](repeating: 0, count: w * h * 4)
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8,
                          bytesPerRow: w * 4, space: cs,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    exit(3)
}
// Flip so buffer row 0 is the top row of the screenshot.
ctx.translateBy(x: 0, y: CGFloat(h))
ctx.scaleBy(x: 1, y: -1)
ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

var counts = [Int](repeating: 0, count: h)
for y in 0..<h {
    var n = 0
    var first = -1
    for x in 0..<w {
        let i = (y * w + x) * 4
        let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2])
        if b > 170 && b - r > 110 && g > 50 && g < 200 {
            n += 1
            if first < 0 { first = x }
        }
    }
    // Menu rows highlight from the left edge; skip accent buttons on the right.
    counts[y] = (first >= 0 && first < 110 && n >= 100) ? n : 0
}

// Longest contiguous run of highlighted rows.
var bestStart = -1, bestLen = 0, curStart = -1
for y in 0..<h {
    if counts[y] > 0 {
        if curStart < 0 { curStart = y }
        let len = y - curStart + 1
        if len > bestLen { bestLen = len; bestStart = curStart }
    } else {
        curStart = -1
    }
}
if bestStart < 0 || bestLen < 10 {
    print("")
    exit(0)
}
print(oy + bestStart + bestLen / 2)

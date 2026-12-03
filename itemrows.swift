import Foundation
import AppKit

// Find menu item rows inside a context-menu screenshot and print them as
//   index <TAB> screenY <TAB> height <TAB> colorful
// The image is expected to be the menu plus an 8 px margin on each side.
// Usage: itemrows <image.png> <offsetX> <offsetY>
let args = CommandLine.arguments
guard args.count >= 4,
      let ox = Int(args[2]), let oy = Int(args[3]),
      let img = NSImage(contentsOfFile: args[1]),
      let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("usage: itemrows <image.png> <offsetX> <offsetY>\n", stderr)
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

let x0 = 8
let y0 = 8
let x1 = max(x0 + 1, w - 8)
let y1 = max(y0 + 1, h - 8)

// Most common opaque colour in the menu interior (the menu background).
var hist: [UInt32: Int] = [:]
var yy = y0
while yy < y1 {
    var xx = x0
    while xx < x1 {
        let i = (yy * w + xx) * 4
        if pixels[i + 3] > 200 {
            let key = (UInt32(pixels[i]) << 16) | (UInt32(pixels[i + 1]) << 8) | UInt32(pixels[i + 2])
            hist[key, default: 0] += 1
        }
        xx += 2
    }
    yy += 2
}
guard let bgKey = hist.max(by: { $0.value < $1.value })?.key else { exit(4) }
let bgLum = (Int((bgKey >> 16) & 0xff) + Int((bgKey >> 8) & 0xff) + Int(bgKey & 0xff)) / 3

var counts = [Int](repeating: 0, count: h)
for y in y0..<y1 {
    var n = 0
    for x in x0..<x1 {
        let i = (y * w + x) * 4
        if pixels[i + 3] > 200 {
            let lum = (Int(pixels[i]) + Int(pixels[i + 1]) + Int(pixels[i + 2])) / 3
            if abs(lum - bgLum) > 40 { n += 1 }
        }
    }
    counts[y] = n
}

var ordinal = 0
var y = y0
while y < y1 {
    if counts[y] >= 8 {
        let start = y
        while y < y1 && counts[y] >= 8 { y += 1 }
        let end = y - 1
        let bandH = end - start + 1
        if bandH >= 4 && bandH <= 22 {
            let center = (start + end) / 2
            // Skip the rounded border / shadow along the top and bottom edge.
            if center >= 16 && center <= h - 16 {
                var colored = 0
                var total = 0
                for yy2 in start...end {
                    for x in x0..<x1 {
                        let i = (yy2 * w + x) * 4
                        if pixels[i + 3] > 200 {
                            total += 1
                            let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2])
                            if max(r, max(g, b)) - min(r, min(g, b)) > 50 { colored += 1 }
                        }
                    }
                }
                let frac = total > 0 ? Double(colored) / Double(total) : 0
                ordinal += 1
                print("\(ordinal)\t\(oy + center)\t\(bandH)\t\(frac > 0.15 ? 1 : 0)")
            }
        }
    } else {
        y += 1
    }
}

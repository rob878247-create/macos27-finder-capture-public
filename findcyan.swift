import Foundation
import CoreGraphics
import ImageIO

// Print the centre and size of the largest saturated-cyan UI button in a PNG.
// Usage: findcyan <screenshot.png>
// Output: "cx<TAB>cy<TAB>w<TAB>h" in image pixel coordinates (top-left origin).
// The Freeform onboarding Continue buttons are wide cyan pills; Vision OCR
// misses the white-on-cyan label, so color is the reliable way to locate them.

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("usage: findcyan <image.png>\n", stderr)
    exit(2)
}
let url = URL(fileURLWithPath: args[1]) as CFURL
guard let src = CGImageSourceCreateWithURL(url, nil),
      let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
    fputs("findcyan: cannot read \(args[1])\n", stderr)
    exit(2)
}
let w = img.width, h = img.height
var px = [UInt8](repeating: 0, count: w * h * 4)
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8,
                          bytesPerRow: w * 4, space: cs,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
    exit(2)
}
// Flip so row 0 is the top of the screenshot, matching screen coordinates.
ctx.translateBy(x: 0, y: CGFloat(h))
ctx.scaleBy(x: 1, y: -1)
ctx.draw(img, in: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)))

var mask = [Bool](repeating: false, count: w * h)
for y in 0..<h {
    for x in 0..<w {
        let i = (y * w + x) * 4
        let r = Int(px[i]), g = Int(px[i + 1]), b = Int(px[i + 2])
        if r <= 90 && g >= 170 && b >= 205 && b >= g { mask[y * w + x] = true }
    }
}

var seen = [Bool](repeating: false, count: w * h)
var stack = [Int]()
var best = (x: 0, y: 0, w: 0, h: 0, n: 0)
for sy in 0..<h {
    for sx in 0..<w {
        let si = sy * w + sx
        if !mask[si] || seen[si] { continue }
        stack.removeAll(keepingCapacity: true)
        stack.append(si)
        seen[si] = true
        var minx = sx, maxx = sx, miny = sy, maxy = sy, n = 0
        while let ci = stack.popLast() {
            n += 1
            let cy = ci / w, cx = ci - cy * w
            if cx < minx { minx = cx }; if cx > maxx { maxx = cx }
            if cy < miny { miny = cy }; if cy > maxy { maxy = cy }
            if cx > 0 { let ni = ci - 1; if mask[ni] && !seen[ni] { seen[ni] = true; stack.append(ni) } }
            if cx + 1 < w { let ni = ci + 1; if mask[ni] && !seen[ni] { seen[ni] = true; stack.append(ni) } }
            if cy > 0 { let ni = ci - w; if mask[ni] && !seen[ni] { seen[ni] = true; stack.append(ni) } }
            if cy + 1 < h { let ni = ci + w; if mask[ni] && !seen[ni] { seen[ni] = true; stack.append(ni) } }
        }
        let bw = maxx - minx + 1, bh = maxy - miny + 1
        if n > best.n && bw >= 100 && bh >= 24 && n >= 3000 {
            best = (minx, miny, bw, bh, n)
        }
    }
}
if best.n == 0 { exit(1) }
print("\(best.x + best.w / 2)\t\(best.y + best.h / 2)\t\(best.w)\t\(best.h)")

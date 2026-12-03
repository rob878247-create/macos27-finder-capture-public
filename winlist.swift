import Foundation
import CoreGraphics

// List on-screen windows: id, layer, owner, name, bounds.
let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else {
    exit(1)
}
for w in list {
    let num = w[kCGWindowNumber as String] as? Int ?? -1
    let layer = w[kCGWindowLayer as String] as? Int ?? -1
    let owner = w[kCGWindowOwnerName as String] as? String ?? ""
    let name = w[kCGWindowName as String] as? String ?? ""
    var bx = 0, by = 0, bw = 0, bh = 0
    if let b = w[kCGWindowBounds as String] as? [String: Any] {
        bx = Int((b["X"] as? Double) ?? 0)
        by = Int((b["Y"] as? Double) ?? 0)
        bw = Int((b["Width"] as? Double) ?? 0)
        bh = Int((b["Height"] as? Double) ?? 0)
    }
    print("\(num)\t\(layer)\t\(owner)\t\(name)\t\(bx),\(by),\(bw),\(bh)")
}

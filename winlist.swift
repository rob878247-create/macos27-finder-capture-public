import Foundation
import CoreGraphics

// winlist            - list on-screen windows: id, layer, owner, name, bounds
// winlist --menus    - union rect of menu-level windows as "x,y,w,h" (or empty)
let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else {
    exit(1)
}

func bounds(_ w: [String: Any]) -> (Int, Int, Int, Int) {
    guard let b = w[kCGWindowBounds as String] as? [String: Any] else { return (0, 0, 0, 0) }
    return (Int((b["X"] as? Double) ?? 0), Int((b["Y"] as? Double) ?? 0),
            Int((b["Width"] as? Double) ?? 0), Int((b["Height"] as? Double) ?? 0))
}

if CommandLine.arguments.count > 1 && CommandLine.arguments[1] == "--menus" {
    var x1 = Int.max, y1 = Int.max, x2 = Int.min, y2 = Int.min
    let wantedOwner = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "Finder"
    for w in list {
        let layer = w[kCGWindowLayer as String] as? Int ?? -1
        let owner = w[kCGWindowOwnerName as String] as? String ?? ""
        let (x, y, bw, bh) = bounds(w)
        // Context menus are app-owned layer-101 windows. Other apps put
        // status items and panels at high layers, so filter by owner too.
        if owner == wantedOwner && layer >= 100 && bw > 20 && bh > 20 {
            x1 = min(x1, x); y1 = min(y1, y)
            x2 = max(x2, x + bw); y2 = max(y2, y + bh)
        }
    }
    if x1 == Int.max { print(""); exit(0) }
    print("\(x1),\(y1),\(x2 - x1),\(y2 - y1)")
    exit(0)
}

for w in list {
    let num = w[kCGWindowNumber as String] as? Int ?? -1
    let layer = w[kCGWindowLayer as String] as? Int ?? -1
    let owner = w[kCGWindowOwnerName as String] as? String ?? ""
    let name = w[kCGWindowName as String] as? String ?? ""
    let (x, y, bw, bh) = bounds(w)
    print("\(num)\t\(layer)\t\(owner)\t\(name)\t\(x),\(y),\(bw),\(bh)")
}

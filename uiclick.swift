import Foundation
import CoreGraphics

// Tiny mouse driver for the capture VM.
// Usage: uiclick <move|click|right|cmdclick|dblclick> x y
//        uiclick drag x1 y1 x2 y2

let args = CommandLine.arguments
guard args.count >= 4 else {
    fputs("usage: uiclick <move|click|right|cmdclick|dblclick> x y | uiclick drag x1 y1 x2 y2\n", stderr)
    exit(2)
}
guard let x = Double(args[2]), let y = Double(args[3]) else {
    fputs("bad coordinates\n", stderr)
    exit(2)
}
let mode = args[1]
let point = CGPoint(x: x, y: y)

func post(_ type: CGEventType, _ pt: CGPoint, _ button: CGMouseButton, _ flags: CGEventFlags = [], _ clickCount: Int64 = 1) {
    guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: pt, mouseButton: button) else { return }
    event.flags = flags
    event.setIntegerValueField(.mouseEventClickState, value: clickCount)
    event.post(tap: .cghidEventTap)
}

switch mode {
case "move":
    CGWarpMouseCursorPosition(point)
    post(.mouseMoved, point, .left)
    usleep(150_000)
case "drag":
    guard args.count >= 6, let x2 = Double(args[4]), let y2 = Double(args[5]) else {
        fputs("usage: uiclick drag x1 y1 x2 y2\n", stderr)
        exit(2)
    }
    let end = CGPoint(x: x2, y: y2)
    post(.mouseMoved, point, .left)
    usleep(120_000)
    post(.leftMouseDown, point, .left)
    usleep(90_000)
    for i in 1...20 {
        let t = Double(i) / 20.0
        let p = CGPoint(x: point.x + (end.x - point.x) * t,
                        y: point.y + (end.y - point.y) * t)
        post(.leftMouseDragged, p, .left)
        usleep(18_000)
    }
    post(.leftMouseUp, end, .left)
    usleep(150_000)
case "click", "dblclick", "cmdclick", "ctrlclick", "right":
    let button: CGMouseButton = (mode == "right") ? .right : .left
    let downType: CGEventType = (mode == "right") ? .rightMouseDown : .leftMouseDown
    let upType: CGEventType = (mode == "right") ? .rightMouseUp : .leftMouseUp
    var flags: CGEventFlags = []
    if mode == "cmdclick" { flags = .maskCommand }
    if mode == "ctrlclick" { flags = .maskControl }
    post(.mouseMoved, point, .left, flags)
    usleep(120_000)
    post(downType, point, button, flags)
    usleep(90_000)
    post(upType, point, button, flags)
    if mode == "dblclick" {
        usleep(90_000)
        post(downType, point, button, flags, 2)
        usleep(70_000)
        post(upType, point, button, flags, 2)
    }
    usleep(120_000)
default:
    fputs("unknown mode\n", stderr)
    exit(2)
}

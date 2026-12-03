import Foundation
import CoreGraphics

// Tiny mouse driver for the capture VM.
// Usage: uiclick <move|click|right|cmdclick|dblclick> x y

let args = CommandLine.arguments
guard args.count >= 4 else {
    fputs("usage: uiclick <move|click|right|cmdclick|dblclick> x y\n", stderr)
    exit(2)
}
guard let x = Double(args[2]), let y = Double(args[3]) else {
    fputs("bad coordinates\n", stderr)
    exit(2)
}
let mode = args[1]
let point = CGPoint(x: x, y: y)

func post(_ type: CGEventType, _ pt: CGPoint, _ button: CGMouseButton, _ flags: CGEventFlags = []) {
    guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: pt, mouseButton: button) else { return }
    event.flags = flags
    event.post(tap: .cghidEventTap)
}

switch mode {
case "move":
    CGWarpMouseCursorPosition(point)
    post(.mouseMoved, point, .left)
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
        post(downType, point, button, flags)
        usleep(70_000)
        post(upType, point, button, flags)
    }
    usleep(120_000)
default:
    fputs("unknown mode\n", stderr)
    exit(2)
}

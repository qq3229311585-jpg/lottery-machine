// 生成 1024 图标:墨色圆角方块 + 白色胶囊 + 三颗分类色圆点
import AppKit

let s: CGFloat = 1024
let img = NSImage(size: NSSize(width: s, height: s))
img.lockFocus()
let inset: CGFloat = 100
let rect = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
let shadow = NSShadow()
shadow.shadowColor = NSColor(white: 0, alpha: 0.28)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -12)
NSGraphicsContext.current?.saveGraphicsState()
shadow.set()
let bg = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(srgbRed: 0.20, green: 0.20, blue: 0.21, alpha: 1),
           ending: NSColor(srgbRed: 0.09, green: 0.09, blue: 0.10, alpha: 1))!.draw(in: bg, angle: -90)
NSGraphicsContext.current?.restoreGraphicsState()

// 胶囊
let pw: CGFloat = 560, ph: CGFloat = 210
let pill = NSBezierPath(roundedRect: NSRect(x: (s - pw) / 2, y: (s - ph) / 2, width: pw, height: ph), xRadius: ph / 2, yRadius: ph / 2)
NSColor(srgbRed: 0.96, green: 0.96, blue: 0.97, alpha: 1).setFill()
pill.fill()

let colors: [UInt32] = [0xd38546, 0x43a568, 0x5b82d6]
let d: CGFloat = 92, gap: CGFloat = 52
let startX = (s - (d * 3 + gap * 2)) / 2
for (i, c) in colors.enumerated() {
    NSColor(srgbRed: CGFloat((c >> 16) & 0xff) / 255, green: CGFloat((c >> 8) & 0xff) / 255, blue: CGFloat(c & 0xff) / 255, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: startX + CGFloat(i) * (d + gap), y: (s - d) / 2, width: d, height: d)).fill()
}
img.unlockFocus()

let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))

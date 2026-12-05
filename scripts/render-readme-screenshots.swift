#!/usr/bin/env swift
import AppKit
import Foundation

private struct Palette {
  let background: NSColor
  let window: NSColor
  let panel: NSColor
  let inset: NSColor
  let text: NSColor
  let secondary: NSColor
  let accent: NSColor
  let green: NSColor
  let purple: NSColor
  let border: NSColor
  let grid: NSColor
}

private let light = Palette(
  background: color(0xEEF2F6), window: color(0xFAFBFD), panel: .white,
  inset: color(0xF5F7FA), text: color(0x18202B), secondary: color(0x687586),
  accent: color(0x1F66E5), green: color(0x26985B), purple: color(0x8958D8),
  border: color(0xDCE3EB), grid: color(0xE7ECF2))

private let dark = Palette(
  background: color(0x11151B), window: color(0x1A2028), panel: color(0x232B35),
  inset: color(0x1D242D), text: color(0xF2F5F9), secondary: color(0x9BA8B8),
  accent: color(0x5C96FF), green: color(0x53C987), purple: color(0xB18BFF),
  border: color(0x35404D), grid: color(0x303A46))

private func color(_ rgb: Int) -> NSColor {
  NSColor(
    calibratedRed: CGFloat((rgb >> 16) & 0xFF) / 255,
    green: CGFloat((rgb >> 8) & 0xFF) / 255,
    blue: CGFloat(rgb & 0xFF) / 255,
    alpha: 1)
}

private func text(
  _ value: String, in rect: NSRect, size: CGFloat = 13,
  weight: NSFont.Weight = .regular, color: NSColor, alignment: NSTextAlignment = .left
) {
  let paragraph = NSMutableParagraphStyle()
  paragraph.alignment = alignment
  paragraph.lineBreakMode = .byTruncatingTail
  let attributes: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: size, weight: weight),
    .foregroundColor: color,
    .paragraphStyle: paragraph,
  ]
  (value as NSString).draw(in: rect, withAttributes: attributes)
}

private func rounded(_ rect: NSRect, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil) {
  fill.setFill()
  let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
  path.fill()
  if let stroke {
    stroke.setStroke()
    path.lineWidth = 1
    path.stroke()
  }
}

private func line(_ start: NSPoint, _ end: NSPoint, color: NSColor, width: CGFloat = 1) {
  color.setStroke()
  let path = NSBezierPath()
  path.move(to: start)
  path.line(to: end)
  path.lineWidth = width
  path.stroke()
}

private func dot(_ x: CGFloat, _ y: CGFloat, _ color: NSColor, diameter: CGFloat = 7) {
  color.setFill()
  NSBezierPath(ovalIn: NSRect(x: x, y: y, width: diameter, height: diameter)).fill()
}

private func card(_ rect: NSRect, palette: Palette) {
  rounded(rect, radius: 16, fill: palette.panel, stroke: palette.border)
}

private func drawDashboard(palette: Palette, to url: URL) throws {
  let size = NSSize(width: 1320, height: 920)
  guard
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
    let context = NSGraphicsContext(bitmapImageRep: bitmap)
  else { throw CocoaError(.fileWriteUnknown) }

  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer { NSGraphicsContext.restoreGraphicsState() }

  palette.background.setFill()
  NSRect(origin: .zero, size: size).fill()
  let window = NSRect(x: 44, y: 38, width: 1232, height: 844)
  rounded(window, radius: 22, fill: palette.window, stroke: palette.border)

  // Synthetic values stay in this renderer; it never opens or reads the app database.
  text(
    "▥", in: NSRect(x: 78, y: 819, width: 28, height: 28), size: 23, weight: .semibold,
    color: palette.accent)
  text(
    "TokenGlance", in: NSRect(x: 112, y: 827, width: 180, height: 22), size: 19, weight: .semibold,
    color: palette.text)
  dot(113, 806, palette.green, diameter: 6)
  text(
    "Synthetic sample data", in: NSRect(x: 126, y: 801, width: 190, height: 16), size: 11,
    color: palette.secondary)

  rounded(NSRect(x: 1000, y: 813, width: 154, height: 32), radius: 9, fill: palette.inset)
  text(
    "▦     ⚙     ◉", in: NSRect(x: 1014, y: 820, width: 124, height: 17), size: 12,
    color: palette.secondary, alignment: .center)
  rounded(NSRect(x: 1164, y: 813, width: 82, height: 32), radius: 9, fill: palette.inset)
  text(
    "↻  Refresh", in: NSRect(x: 1170, y: 820, width: 70, height: 17), size: 10, color: palette.text,
    alignment: .center)
  line(NSPoint(x: 60, y: 790), NSPoint(x: 1260, y: 790), color: palette.border)

  rounded(NSRect(x: 70, y: 738, width: 1178, height: 34), radius: 9, fill: palette.inset)
  text(
    "Today", in: NSRect(x: 89, y: 747, width: 70, height: 16), size: 12, weight: .semibold,
    color: palette.accent)
  text(
    "Last 24 Hours", in: NSRect(x: 172, y: 747, width: 106, height: 16), size: 12,
    color: palette.secondary)
  text(
    "Last 7 Days", in: NSRect(x: 294, y: 747, width: 90, height: 16), size: 12,
    color: palette.secondary)
  text(
    "Last 30 Days", in: NSRect(x: 399, y: 747, width: 100, height: 16), size: 12,
    color: palette.secondary)
  text(
    "All Tools   ⌄", in: NSRect(x: 930, y: 747, width: 105, height: 16), size: 11,
    color: palette.secondary)
  text(
    "All Models   ⌄", in: NSRect(x: 1100, y: 747, width: 125, height: 16), size: 11,
    color: palette.secondary)

  card(NSRect(x: 70, y: 600, width: 1178, height: 120), palette: palette)
  text(
    "2.4M", in: NSRect(x: 96, y: 642, width: 150, height: 48), size: 34, weight: .semibold,
    color: palette.text)
  text(
    "tokens today", in: NSRect(x: 100, y: 622, width: 140, height: 18), size: 12,
    color: palette.secondary)
  line(NSPoint(x: 277, y: 620), NSPoint(x: 277, y: 700), color: palette.border)
  dot(305, 684, palette.accent)
  text(
    "Input", in: NSRect(x: 320, y: 679, width: 58, height: 17), size: 12, color: palette.secondary)
  text(
    "1.4M", in: NSRect(x: 393, y: 679, width: 80, height: 17), size: 12, weight: .medium,
    color: palette.text)
  dot(305, 656, palette.green)
  text(
    "Output", in: NSRect(x: 320, y: 651, width: 58, height: 17), size: 12, color: palette.secondary)
  text(
    "820K", in: NSRect(x: 393, y: 651, width: 80, height: 17), size: 12, weight: .medium,
    color: palette.text)
  dot(305, 628, palette.purple)
  text(
    "Cached", in: NSRect(x: 320, y: 623, width: 58, height: 17), size: 12, color: palette.secondary)
  text(
    "184K", in: NSRect(x: 393, y: 623, width: 80, height: 17), size: 12, weight: .medium,
    color: palette.text)
  line(NSPoint(x: 548, y: 620), NSPoint(x: 548, y: 700), color: palette.border)
  text(
    "Estimated cost", in: NSRect(x: 578, y: 676, width: 170, height: 18), size: 12,
    color: palette.secondary)
  text(
    "$0.84", in: NSRect(x: 578, y: 632, width: 160, height: 42), size: 31, weight: .semibold,
    color: palette.text)
  text(
    "USD · based on published rates", in: NSRect(x: 755, y: 645, width: 235, height: 16), size: 11,
    color: palette.secondary)
  rounded(NSRect(x: 1022, y: 640, width: 184, height: 34), radius: 9, fill: palette.inset)
  text(
    "Estimate · not an invoice", in: NSRect(x: 1031, y: 650, width: 166, height: 15), size: 10,
    color: palette.secondary, alignment: .center)

  card(NSRect(x: 70, y: 516, width: 1178, height: 64), palette: palette)
  rounded(NSRect(x: 88, y: 528, width: 106, height: 38), radius: 10, fill: palette.inset)
  dot(101, 543, palette.green, diameter: 8)
  text(
    "Active", in: NSRect(x: 115, y: 539, width: 68, height: 17), size: 13, weight: .semibold,
    color: palette.text)
  text(
    "Token Weather", in: NSRect(x: 211, y: 540, width: 120, height: 16), size: 11,
    color: palette.secondary)
  text(
    "Burn rate", in: NSRect(x: 517, y: 540, width: 90, height: 16), size: 11,
    color: palette.secondary)
  text(
    "96K tokens/h", in: NSRect(x: 517, y: 522, width: 130, height: 17), size: 13, weight: .semibold,
    color: palette.text)
  text(
    "Projected today", in: NSRect(x: 1004, y: 540, width: 118, height: 16), size: 11,
    color: palette.secondary, alignment: .right)
  text(
    "3.1M tokens", in: NSRect(x: 1072, y: 522, width: 145, height: 17), size: 13, weight: .semibold,
    color: palette.text, alignment: .right)

  card(NSRect(x: 70, y: 290, width: 1178, height: 208), palette: palette)
  text(
    "Usage", in: NSRect(x: 94, y: 463, width: 180, height: 24), size: 16, weight: .semibold,
    color: palette.text)
  text(
    "Today · hourly", in: NSRect(x: 1065, y: 467, width: 150, height: 17), size: 11,
    color: palette.secondary, alignment: .right)
  let chartLeft: CGFloat = 144
  let chartBottom: CGFloat = 326
  for index in 0..<4 {
    let y = chartBottom + CGFloat(index) * 39
    line(NSPoint(x: chartLeft, y: y), NSPoint(x: 1210, y: y), color: palette.grid)
    text(
      ["0", "300K", "600K", "900K"][index], in: NSRect(x: 91, y: y - 6, width: 42, height: 13),
      size: 9, color: palette.secondary, alignment: .right)
  }
  let bars: [CGFloat] = [
    20, 32, 25, 45, 37, 61, 54, 41, 75, 96, 66, 53, 82, 108, 79, 58, 42, 64, 50, 93, 73, 48, 57, 34,
  ]
  for (index, height) in bars.enumerated() {
    rounded(
      NSRect(x: chartLeft + CGFloat(index) * 43, y: chartBottom + 1, width: 22, height: height),
      radius: 5, fill: palette.accent)
  }
  for (label, x) in [("00", 145), ("06", 402), ("12", 660), ("18", 918), ("Now", 1165)] {
    text(label, in: NSRect(x: x, y: 303, width: 48, height: 14), size: 9, color: palette.secondary)
  }

  card(NSRect(x: 70, y: 128, width: 1178, height: 144), palette: palette)
  text(
    "Model Efficiency", in: NSRect(x: 94, y: 241, width: 260, height: 22), size: 16,
    weight: .semibold, color: palette.text)
  text(
    "MODEL", in: NSRect(x: 95, y: 211, width: 260, height: 14), size: 9, weight: .medium,
    color: palette.secondary)
  text(
    "EVENTS", in: NSRect(x: 541, y: 211, width: 95, height: 14), size: 9, weight: .medium,
    color: palette.secondary, alignment: .right)
  text(
    "CACHE SHARE", in: NSRect(x: 700, y: 211, width: 115, height: 14), size: 9, weight: .medium,
    color: palette.secondary, alignment: .right)
  text(
    "ESTIMATED COST", in: NSRect(x: 1011, y: 211, width: 200, height: 14), size: 9, weight: .medium,
    color: palette.secondary, alignment: .right)
  line(NSPoint(x: 94, y: 201), NSPoint(x: 1224, y: 201), color: palette.border)
  text(
    "gpt-5.1-codex", in: NSRect(x: 95, y: 174, width: 260, height: 18), size: 12, weight: .medium,
    color: palette.text)
  text(
    "42", in: NSRect(x: 541, y: 174, width: 95, height: 18), size: 12, color: palette.text,
    alignment: .right)
  text(
    "18.4%", in: NSRect(x: 700, y: 174, width: 115, height: 18), size: 12, color: palette.text,
    alignment: .right)
  text(
    "$0.51", in: NSRect(x: 1011, y: 174, width: 200, height: 18), size: 12, weight: .medium,
    color: palette.text, alignment: .right)
  text(
    "claude-sonnet-4-5", in: NSRect(x: 95, y: 149, width: 260, height: 18), size: 12,
    weight: .medium, color: palette.text)
  text(
    "17", in: NSRect(x: 541, y: 149, width: 95, height: 18), size: 12, color: palette.text,
    alignment: .right)
  text(
    "6.2%", in: NSRect(x: 700, y: 149, width: 115, height: 18), size: 12, color: palette.text,
    alignment: .right)
  text(
    "$0.33", in: NSRect(x: 1011, y: 149, width: 200, height: 18), size: 12, weight: .medium,
    color: palette.text, alignment: .right)

  text(
    "SAMPLE DATA · No real usage history", in: NSRect(x: 70, y: 65, width: 380, height: 16),
    size: 10, weight: .medium, color: palette.secondary)
  try writePNG(bitmap, to: url)
}

private func drawMenuBarPreview(to url: URL) throws {
  let size = NSSize(width: 1440, height: 900)
  guard
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
    let context = NSGraphicsContext(bitmapImageRep: bitmap)
  else { throw CocoaError(.fileWriteUnknown) }

  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  defer { NSGraphicsContext.restoreGraphicsState() }

  let wallpaper = NSGradient(colors: [color(0x314766), color(0x18283E), color(0x101923)])!
  wallpaper.draw(in: NSRect(origin: .zero, size: size), angle: 90)
  let menu = NSRect(x: 0, y: 860, width: 1440, height: 40)
  rounded(menu, radius: 0, fill: color(0xEAF0F7).withAlphaComponent(0.94))
  text(
    "●", in: NSRect(x: 26, y: 871, width: 24, height: 17), size: 12, weight: .semibold,
    color: color(0x222A35))
  text(
    "Finder", in: NSRect(x: 58, y: 871, width: 54, height: 17), size: 12, weight: .semibold,
    color: color(0x222A35))
  text(
    "File     Edit     View     Go     Window     Help",
    in: NSRect(x: 123, y: 871, width: 330, height: 17), size: 11, color: color(0x424B58))
  text(
    "Wi-Fi   ◉   ◧   10:42", in: NSRect(x: 1120, y: 871, width: 180, height: 17), size: 11,
    color: color(0x424B58), alignment: .right)
  rounded(NSRect(x: 1310, y: 864, width: 112, height: 30), radius: 8, fill: color(0xDCE7F5))
  text(
    "▥  $0.84 Today", in: NSRect(x: 1316, y: 871, width: 100, height: 17), size: 11,
    weight: .semibold, color: color(0x1D3554), alignment: .center)

  let popover = NSRect(x: 924, y: 190, width: 460, height: 640)
  rounded(popover, radius: 22, fill: light.window, stroke: light.border)
  text(
    "▥", in: NSRect(x: 950, y: 784, width: 26, height: 26), size: 21, weight: .semibold,
    color: light.accent)
  text(
    "TokenGlance", in: NSRect(x: 983, y: 789, width: 170, height: 22), size: 17, weight: .semibold,
    color: light.text)
  dot(984, 773, light.green, diameter: 6)
  text(
    "Synthetic sample data", in: NSRect(x: 996, y: 769, width: 190, height: 16), size: 10,
    color: light.secondary)
  line(NSPoint(x: 940, y: 752), NSPoint(x: 1368, y: 752), color: light.border)
  rounded(NSRect(x: 944, y: 706, width: 420, height: 32), radius: 8, fill: light.inset)
  text(
    "Today          Last 24 Hours          Last 7 Days",
    in: NSRect(x: 959, y: 714, width: 388, height: 16), size: 10, color: light.secondary)

  card(NSRect(x: 944, y: 596, width: 420, height: 96), palette: light)
  text(
    "2.4M", in: NSRect(x: 964, y: 631, width: 128, height: 39), size: 29, weight: .semibold,
    color: light.text)
  text(
    "tokens today", in: NSRect(x: 968, y: 611, width: 118, height: 16), size: 10,
    color: light.secondary)
  line(NSPoint(x: 1100, y: 610), NSPoint(x: 1100, y: 678), color: light.border)
  text(
    "Estimated cost", in: NSRect(x: 1120, y: 652, width: 190, height: 16), size: 10,
    color: light.secondary)
  text(
    "$0.84 USD", in: NSRect(x: 1120, y: 620, width: 210, height: 28), size: 21, weight: .semibold,
    color: light.text)

  card(NSRect(x: 944, y: 522, width: 420, height: 54), palette: light)
  text(
    "ACTIVE", in: NSRect(x: 964, y: 551, width: 100, height: 16), size: 10, weight: .semibold,
    color: light.green)
  text(
    "96K tokens / hour", in: NSRect(x: 964, y: 531, width: 170, height: 17), size: 12,
    weight: .medium, color: light.text)
  text(
    "Projected 3.1M today", in: NSRect(x: 1156, y: 531, width: 187, height: 17), size: 11,
    color: light.secondary, alignment: .right)

  card(NSRect(x: 944, y: 336, width: 420, height: 166), palette: light)
  text(
    "Usage", in: NSRect(x: 964, y: 476, width: 140, height: 20), size: 14, weight: .semibold,
    color: light.text)
  for index in 0..<3 {
    let y = CGFloat(366 + index * 34)
    line(NSPoint(x: 980, y: y), NSPoint(x: 1342, y: y), color: light.grid)
  }
  let heights: [CGFloat] = [28, 46, 34, 58, 43, 76, 62, 89, 55, 74, 46, 61]
  for (index, height) in heights.enumerated() {
    rounded(
      NSRect(x: 985 + CGFloat(index) * 29, y: 366, width: 14, height: height), radius: 4,
      fill: light.accent)
  }

  card(NSRect(x: 944, y: 214, width: 420, height: 100), palette: light)
  text(
    "Model Efficiency", in: NSRect(x: 964, y: 288, width: 230, height: 20), size: 14,
    weight: .semibold, color: light.text)
  text(
    "gpt-5.1-codex", in: NSRect(x: 964, y: 257, width: 198, height: 17), size: 11, weight: .medium,
    color: light.text)
  text(
    "$0.51", in: NSRect(x: 1264, y: 257, width: 78, height: 17), size: 11, weight: .medium,
    color: light.text, alignment: .right)
  text(
    "claude-sonnet-4-5", in: NSRect(x: 964, y: 231, width: 198, height: 17), size: 11,
    weight: .medium, color: light.text)
  text(
    "$0.33", in: NSRect(x: 1264, y: 231, width: 78, height: 17), size: 11, weight: .medium,
    color: light.text, alignment: .right)
  text(
    "SAMPLE DATA", in: NSRect(x: 924, y: 160, width: 200, height: 16), size: 10, weight: .medium,
    color: color(0xD3DFEB))

  try writePNG(bitmap, to: url)
}

private func writePNG(_ bitmap: NSBitmapImageRep, to url: URL) throws {
  guard let png = bitmap.representation(using: .png, properties: [:])
  else { throw CocoaError(.fileWriteUnknown) }
  try png.write(to: url)
}

let root = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent()
  .deletingLastPathComponent()
let output = root.appendingPathComponent("docs/assets", isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
try drawDashboard(palette: light, to: output.appendingPathComponent("token-glance-light.png"))
try drawDashboard(palette: dark, to: output.appendingPathComponent("token-glance-dark.png"))
try drawMenuBarPreview(to: output.appendingPathComponent("token-glance-menu-bar.png"))

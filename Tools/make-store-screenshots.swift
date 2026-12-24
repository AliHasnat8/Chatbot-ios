// make-store-screenshots.swift
// Builds Nexa AI's App Store screenshots: iPhone 6.9" (1320 × 2868), or iPad 13" (2064 × 2752)
// with --ipad:
//   • a vivid, glowing brand gradient on every slide (one dark slide), with soft colour
//     clouds, sparkles and a fine film grain;
//   • a glass "tag" pill, a big white headline with the key words in a warm accent, a subline;
//   • the real screen in a titanium iPhone frame, slightly tilted;
//   • the best part of each screen popping out as a large floating card (or the mascot,
//     or the created picture as a print), plus little floating pills.
// Colours come from Chatbot-ios/Assets.xcassets/Colors.
//
// Run from the project folder:
//   swift Tools/make-store-screenshots.swift <raw folder> <output folder> [--ipad]
// The raw folder holds the Simulator screenshots 1-hero.png … 8-goal.png, plus mascot.png
// (from LUMI_EXPORT_ICON) and cafe.img (the created picture). See SLIDES below.

import AppKit
import CoreGraphics
import Foundation
import ImageIO

let isPad = CommandLine.arguments.contains("--ipad")
let args = CommandLine.arguments.filter { !$0.hasPrefix("--") }
let W: CGFloat = isPad ? 2064 : 1320, H: CGFloat = isPad ? 2752 : 2868
/// Text, pills and bubbles grow with the canvas.
let k: CGFloat = isPad ? 1.3 : 1

/// The device frame around the screenshot.
struct Device {
    let screenWidth, bezel, bodyRadius, screenRadius: CGFloat
    let island: Bool
}
let device = isPad ? Device(screenWidth: 1400, bezel: 40, bodyRadius: 96, screenRadius: 60, island: false)
                   : Device(screenWidth: 900, bezel: 28, bodyRadius: 158, screenRadius: 132, island: true)
let rawFolder = URL(fileURLWithPath: args.count > 1 ? args[1] : "raw")
let outFolder = URL(fileURLWithPath: args.count > 2 ? args[2] : "screenshots")
try? FileManager.default.createDirectory(at: outFolder, withIntermediateDirectories: true)

// MARK: - Colours (asset catalog)

func colour(_ name: String, dark: Bool = false) -> NSColor {
    let url = URL(fileURLWithPath: "Chatbot-ios/Assets.xcassets/Colors/\(name).colorset/Contents.json")
    let json = try! JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
    let entries = json["colors"] as! [[String: Any]]
    let entry = entries.first { e in
        let isDark = (e["appearances"] as? [[String: String]])?.contains { $0["value"] == "dark" } ?? false
        return isDark == dark
    } ?? entries[0]
    let c = (entry["color"] as! [String: Any])["components"] as! [String: String]
    func v(_ key: String) -> CGFloat {
        let s = c[key]!
        return s.hasPrefix("0x") ? CGFloat(Int(s.dropFirst(2), radix: 16)!) / 255 : CGFloat(Double(s)!)
    }
    return NSColor(srgbRed: v("red"), green: v("green"), blue: v("blue"), alpha: v("alpha"))
}

func mix(_ first: NSColor, _ second: NSColor, _ t: CGFloat) -> NSColor {
    let a = first.usingColorSpace(.sRGB)!, b = second.usingColorSpace(.sRGB)!
    return NSColor(srgbRed: a.redComponent + (b.redComponent - a.redComponent) * t,
                   green: a.greenComponent + (b.greenComponent - a.greenComponent) * t,
                   blue: a.blueComponent + (b.blueComponent - a.blueComponent) * t, alpha: 1)
}

let purple = colour("PremiumAccent"), deepBlue = colour("OrbDeep"), skyBlue = colour("OrbMid"), glowBlue = colour("LumiGlow")
let pink = colour("ConfettiPink"), mint = colour("ConfettiMint"), orange = colour("ChipOrange"), yellow = colour("ChipYellow")
let ink = colour("LumiEye"), white = colour("ShineHighlight"), night = colour("BackgroundPrimary", dark: true)
let accentText = mix(white, yellow, 0.55)          // warm, soft gold for the key words
func deep(_ c: NSColor, _ t: CGFloat = 0.22) -> NSColor { mix(c, ink, t) }

// MARK: - Slides

struct Card {
    enum Source { case crop(String, CGRect), image(String) }
    let source: Source
    let centre: CGPoint
    let width: CGFloat
    var rotation: CGFloat = 0
    var radius: CGFloat = 44
    var border: CGFloat = 0
    /// Pops out of the phone: sits exactly over its spot on the screen, `zoom` times bigger,
    /// turned by `rotation` more than the phone (centre and width are then ignored).
    var anchored = false
    var zoom: CGFloat = 1.18
}

/// A crop card that pops out of the phone over the part of the screen it shows.
func popOut(_ file: String, _ crop: CGRect, zoom: CGFloat = 1.18, turn: CGFloat = 0, radius: CGFloat = 44) -> Card {
    Card(source: .crop(file, crop), centre: .zero, width: 0, rotation: turn, radius: radius, anchored: true, zoom: zoom)
}

struct Pill {
    let text: String
    let centre: CGPoint
    var rotation: CGFloat = 0
}

struct Slide {
    let file, tag, headline, accent, subline: String
    let colours: (NSColor, NSColor, NSColor)        // gradient start, end, glow
    var dark = false
    var phoneX: CGFloat = 0
    var phoneTilt: CGFloat = 0
    var cards: [Card] = []
    var pills: [Pill] = []
    var bubble: (text: String, centre: CGPoint)? = nil
    var rings = false
    /// Where the rings centre, in raw screenshot pixels (the voice orb).
    var ringCentre = CGPoint(x: 603, y: 802)
}

let SLIDES: [Slide] = [
    Slide(file: "1-hero", tag: "AI ASSISTANT", headline: "Meet Nexa,\nyour AI assistant", accent: "AI assistant",
          subline: "Ask, write, plan and create in one friendly app.",
          colours: (deep(deepBlue), deep(purple, 0.12), pink), phoneX: 120, phoneTilt: 3,
          cards: [Card(source: .image("mascot.png"), centre: CGPoint(x: 300, y: 2150), width: 600, rotation: -6, radius: 0)],
          bubble: ("Hi! I'm Nexa 👋", CGPoint(x: 330, y: 1640))),
    Slide(file: "2-chat", tag: "SMART ANSWERS", headline: "Ask anything.\nGet clear answers.", accent: "clear answers.",
          subline: "Plans, lists and summaries that are easy to read.",
          colours: (deep(glowBlue, 0.25), deep(purple, 0.15), skyBlue), phoneX: -80, phoneTilt: -3,
          cards: [popOut("2-chat", CGRect(x: 30, y: 950, width: 1146, height: 560), zoom: 1.16, turn: 5)]),
    Slide(file: "3-image", tag: "IMAGE CREATION", headline: "Turn your words\ninto images", accent: "images",
          subline: "Photo, 3D, anime, watercolor and more.",
          colours: (deep(purple, 0.15), deep(pink, 0.18), orange), phoneX: -120, phoneTilt: -4,
          cards: [Card(source: .image("cafe.img"), centre: CGPoint(x: 930, y: 1900), width: 600, rotation: 7, radius: 26, border: 20)],
          pills: [Pill(text: "🎨  Watercolor", centre: CGPoint(x: 1010, y: 1260), rotation: 5),
                  Pill(text: "🧊  3D", centre: CGPoint(x: 1120, y: 2520), rotation: -4),
                  Pill(text: "🌸  Anime", centre: CGPoint(x: 900, y: 2650), rotation: 4)]),
    Slide(file: "4-studio", tag: "IMAGE STUDIO", headline: "Your own\nimage studio", accent: "image studio",
          subline: "Pick a style and a shape. Save or share in a tap.",
          colours: (deep(purple, 0.2), deep(deepBlue, 0.25), pink),
          cards: [popOut("4-studio", CGRect(x: 24, y: 868, width: 1182, height: 310), zoom: 1.2, turn: -3, radius: 40)]),
    Slide(file: "5-voice", tag: "VOICE MODE", headline: "Just talk.\nNexa listens.", accent: "Nexa listens.",
          subline: "Hands-free voice chat with spoken answers.",
          colours: (mix(night, NSColor.black, 0.55), mix(night, deepBlue, 0.18), deepBlue), dark: true,
          pills: [Pill(text: "🎙  Hands-free", centre: CGPoint(x: 1030, y: 1060), rotation: 5),
                  Pill(text: "🔊  Spoken answers", centre: CGPoint(x: 300, y: 2470), rotation: -4)],
          rings: true),
    Slide(file: "6-calendar", tag: "CALENDAR", headline: "Your day,\nplanned in a tap", accent: "planned",
          subline: "See your schedule and let Nexa plan it.",
          colours: (deep(deepBlue, 0.2), deep(skyBlue, 0.3), mint), phoneX: 90, phoneTilt: 3,
          cards: [popOut("6-calendar", CGRect(x: 45, y: 637, width: 1116, height: 270), zoom: 1.2, turn: -5, radius: 40)]),
    Slide(file: "7-event", tag: "JUST ASK", headline: "Just ask.\nNexa adds it.", accent: "Nexa adds it.",
          subline: "Add, move or cancel events, always with your OK.",
          colours: (deep(purple, 0.2), deep(deepBlue, 0.2), glowBlue), phoneX: -70, phoneTilt: -3,
          cards: [popOut("7-event", CGRect(x: 46, y: 1462, width: 1114, height: 640), zoom: 1.18, turn: 5, radius: 48)]),
    Slide(file: "8-goal", tag: "GOALS", headline: "Turn goals into\nsimple steps", accent: "simple steps",
          subline: "Make a plan, tick off steps and keep going.",
          colours: (deep(mint, 0.42), deep(deepBlue, 0.25), mint), phoneX: 100, phoneTilt: 3,
          cards: [popOut("8-goal", CGRect(x: 45, y: 345, width: 1116, height: 940), zoom: 1.14, turn: -5)],
          pills: [Pill(text: "✅  3 of 5 steps done", centre: CGPoint(x: 900, y: 2560), rotation: 3)])
]

let SLIDES_IPAD: [Slide] = [
    Slide(file: "1-hero", tag: "AI ASSISTANT", headline: "Meet Nexa,\nyour AI assistant", accent: "AI assistant",
          subline: "Ask, write, plan and create in one friendly app.",
          colours: (deep(deepBlue), deep(purple, 0.12), pink), phoneX: 130, phoneTilt: 2,
          cards: [Card(source: .image("mascot.png"), centre: CGPoint(x: 420, y: 2120), width: 760, rotation: -6, radius: 0)],
          bubble: ("Hi! I'm Nexa 👋", CGPoint(x: 470, y: 1520))),
    Slide(file: "2-chat", tag: "SMART ANSWERS", headline: "Ask anything.\nGet clear answers.", accent: "clear answers.",
          subline: "Plans, lists and summaries that are easy to read.",
          colours: (deep(glowBlue, 0.25), deep(purple, 0.15), skyBlue), phoneTilt: -2,
          cards: [popOut("2-chat", CGRect(x: 80, y: 1385, width: 1060, height: 410), zoom: 1.3, turn: 4)],
          pills: [Pill(text: "📝  Summaries", centre: CGPoint(x: 680, y: 1260), rotation: -5),
                  Pill(text: "📊  Tables", centre: CGPoint(x: 1470, y: 1150), rotation: 4),
                  Pill(text: "✍️  Writing help", centre: CGPoint(x: 1180, y: 1520), rotation: -3)]),
    Slide(file: "3-image", tag: "IMAGE CREATION", headline: "Turn your words\ninto images", accent: "images",
          subline: "Photo, 3D, anime, watercolor and more.",
          colours: (deep(purple, 0.15), deep(pink, 0.18), orange), phoneX: -110, phoneTilt: -2,
          cards: [Card(source: .image("cafe.img"), centre: CGPoint(x: 1480, y: 1880), width: 780, rotation: 7, radius: 30, border: 26)],
          pills: [Pill(text: "🎨  Watercolor", centre: CGPoint(x: 1600, y: 1180), rotation: 5),
                  Pill(text: "🧊  3D", centre: CGPoint(x: 1780, y: 2500), rotation: -4),
                  Pill(text: "🌸  Anime", centre: CGPoint(x: 1450, y: 2620), rotation: 4)]),
    Slide(file: "4-studio", tag: "IMAGE STUDIO", headline: "Your own\nimage studio", accent: "image studio",
          subline: "Pick a style and a shape. Save or share in a tap.",
          colours: (deep(purple, 0.2), deep(deepBlue, 0.25), pink),
          cards: [popOut("4-studio", CGRect(x: 55, y: 700, width: 1955, height: 258), zoom: 1.1, turn: -3, radius: 40)]),
    Slide(file: "5-voice", tag: "VOICE MODE", headline: "Just talk.\nNexa listens.", accent: "Nexa listens.",
          subline: "Hands-free voice chat with spoken answers.",
          colours: (mix(night, NSColor.black, 0.55), mix(night, deepBlue, 0.18), deepBlue), dark: true,
          pills: [Pill(text: "🎙  Hands-free", centre: CGPoint(x: 1620, y: 1080), rotation: 5),
                  Pill(text: "🔊  Spoken answers", centre: CGPoint(x: 560, y: 2150), rotation: -4)],
          rings: true, ringCentre: CGPoint(x: 1032, y: 1126)),
    Slide(file: "6-calendar", tag: "CALENDAR", headline: "Your day,\nplanned in a tap", accent: "planned",
          subline: "See your schedule and let Nexa plan it.",
          colours: (deep(deepBlue, 0.2), deep(skyBlue, 0.3), mint), phoneTilt: 2,
          cards: [popOut("6-calendar", CGRect(x: 43, y: 490, width: 1975, height: 258), zoom: 1.08, turn: -3, radius: 44)],
          pills: [Pill(text: "🗓  Your day at a glance", centre: CGPoint(x: 1290, y: 2260), rotation: 3),
                  Pill(text: "⏰  Reminders", centre: CGPoint(x: 700, y: 2500), rotation: -4)]),
    Slide(file: "7-event", tag: "JUST ASK", headline: "Just ask.\nNexa adds it.", accent: "Nexa adds it.",
          subline: "Add, move or cancel events, always with your OK.",
          colours: (deep(purple, 0.2), deep(deepBlue, 0.2), glowBlue), phoneTilt: -2,
          cards: [popOut("7-event", CGRect(x: 95, y: 1760, width: 1142, height: 550), zoom: 1.3, turn: 4, radius: 52)],
          pills: [Pill(text: "📅  Add events", centre: CGPoint(x: 680, y: 1260), rotation: -5),
                  Pill(text: "⏰  Set reminders", centre: CGPoint(x: 1450, y: 1150), rotation: 4),
                  Pill(text: "🔁  Move or cancel", centre: CGPoint(x: 1150, y: 1540), rotation: -3)]),
    Slide(file: "8-goal", tag: "GOALS", headline: "Turn goals into\nsimple steps", accent: "simple steps",
          subline: "Make a plan, tick off steps and keep going.",
          colours: (deep(mint, 0.42), deep(deepBlue, 0.25), mint), phoneTilt: 2,
          cards: [popOut("8-goal", CGRect(x: 110, y: 225, width: 1844, height: 846), zoom: 1.08, turn: -3, radius: 52)],
          pills: [Pill(text: "✅  3 of 5 steps done", centre: CGPoint(x: 1450, y: 2590), rotation: 3)])
]

// MARK: - Helpers

let space = CGColorSpace(name: CGColorSpace.sRGB)!

func load(_ name: String) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(rawFolder.appendingPathComponent(name) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

func radial(_ ctx: CGContext, _ c: NSColor, alpha: CGFloat, at p: CGPoint, radius: CGFloat) {
    let g = CGGradient(colorsSpace: space, colors: [c.withAlphaComponent(alpha).cgColor, c.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: radius, options: [])
}

func rounded(_ r: CGRect, _ radius: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil) }

/// Draws an image upright in a top-left-origin context.
func drawImage(_ ctx: CGContext, _ image: CGImage, in rect: CGRect) {
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.maxY); ctx.scaleBy(x: 1, y: -1)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: rect.width, height: rect.height))
    ctx.restoreGState()
}

func sparkle(_ ctx: CGContext, at c: CGPoint, radius r: CGFloat, alpha: CGFloat) {
    let k = r * 0.27
    let p = CGMutablePath()
    p.move(to: CGPoint(x: c.x, y: c.y - r))
    p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + k, y: c.y - k))
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x + k, y: c.y + k))
    p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - k, y: c.y + k))
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x - k, y: c.y - k))
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: r * 0.8, color: white.withAlphaComponent(alpha).cgColor)
    ctx.setFillColor(white.withAlphaComponent(alpha).cgColor)
    ctx.addPath(p); ctx.fillPath()
    ctx.restoreGState()
}

/// Seeded random numbers, so every run gives the same grain and sparkles.
struct Seeded { var state: UInt64
    mutating func next() -> CGFloat { state = state &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(state >> 33) / CGFloat(1 << 31) }
}

// MARK: - Layers

func background(_ ctx: CGContext, _ slide: Slide, seed: UInt64) {
    let (start, end, glow) = slide.colours
    let g = CGGradient(colorsSpace: space, colors: [start.cgColor, end.cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W, y: H), options: [])
    // Colour clouds.
    radial(ctx, glow, alpha: slide.dark ? 0.55 : 0.5, at: CGPoint(x: W * 0.95, y: H * 0.18), radius: W * 0.8)
    radial(ctx, slide.dark ? deepBlue : purple, alpha: slide.dark ? 0.6 : 0.35, at: CGPoint(x: W * 0.05, y: H * 0.72), radius: W * 0.9)
    radial(ctx, white, alpha: slide.dark ? 0.08 : 0.16, at: CGPoint(x: W * 0.5, y: H * 0.09), radius: W * 0.62)
    // Film grain.
    var rng = Seeded(state: seed)
    for _ in 0..<70_000 {
        let x = rng.next() * W, y = rng.next() * H
        let light = rng.next() > 0.5
        ctx.setFillColor((light ? white : NSColor.black).withAlphaComponent(0.045).cgColor)
        ctx.fill(CGRect(x: x, y: y, width: 1.6, height: 1.6))
    }
    // Sparkles around the edges.
    let spots: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(0.09, 0.05, 26, 0.7), (0.9, 0.07, 18, 0.55), (0.06, 0.3, 14, 0.45),
                                                          (0.95, 0.36, 22, 0.5), (0.04, 0.52, 12, 0.35), (0.97, 0.62, 16, 0.4)]
    for (x, y, r, a) in spots { sparkle(ctx, at: CGPoint(x: W * x, y: H * y), radius: r, alpha: a) }
}

func glassPill(_ ctx: CGContext, text: String, centre: CGPoint, font: NSFont, kern: CGFloat, height: CGFloat,
               fill: NSColor, stroke: NSColor, textColour: NSColor, rotation: CGFloat = 0, shadow: Bool = false) {
    let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: textColour, .kern: kern])
    let size = attributed.size()
    let rect = CGRect(x: -size.width / 2 - height * 0.5, y: -height / 2, width: size.width + height, height: height)
    ctx.saveGState()
    ctx.translateBy(x: centre.x, y: centre.y); ctx.rotate(by: rotation * .pi / 180)
    if shadow { ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 40, color: NSColor.black.withAlphaComponent(0.28).cgColor) }
    ctx.addPath(rounded(rect, height / 2)); ctx.setFillColor(fill.cgColor); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(rounded(rect.insetBy(dx: 1.5, dy: 1.5), height / 2)); ctx.setStrokeColor(stroke.cgColor); ctx.setLineWidth(3); ctx.strokePath()
    attributed.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2))
    ctx.restoreGState()
}

func headline(_ ctx: CGContext, _ slide: Slide) -> CGFloat {
    glassPill(ctx, text: "✦  " + slide.tag, centre: CGPoint(x: W / 2, y: isPad ? 230 : 190),
              font: NSFont.systemFont(ofSize: 34 * k, weight: .bold), kern: 4 * k, height: 82 * k,
              fill: white.withAlphaComponent(0.16), stroke: white.withAlphaComponent(0.42), textColour: white)

    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineHeightMultiple = 0.9
    let shadow = NSShadow(); shadow.shadowColor = NSColor.black.withAlphaComponent(0.22); shadow.shadowBlurRadius = 26; shadow.shadowOffset = NSSize(width: 0, height: -6)
    let text = NSMutableAttributedString(string: slide.headline, attributes: [
        .font: NSFont.systemFont(ofSize: 124 * k, weight: .heavy), .foregroundColor: white, .kern: -3.2 * k,
        .paragraphStyle: paragraph, .shadow: shadow
    ])
    let range = (slide.headline as NSString).range(of: slide.accent)
    if range.location != NSNotFound { text.addAttribute(.foregroundColor, value: accentText, range: range) }
    let box = CGSize(width: W - 140, height: 10_000)
    let size = text.boundingRect(with: box, options: [.usesLineFragmentOrigin, .usesFontLeading]).size
    let top: CGFloat = isPad ? 350 : 278
    text.draw(with: CGRect(x: 70, y: top, width: W - 140, height: size.height + 10), options: [.usesLineFragmentOrigin, .usesFontLeading])

    let subParagraph = NSMutableParagraphStyle(); subParagraph.alignment = .center; subParagraph.lineHeightMultiple = 1.05
    let sub = NSAttributedString(string: slide.subline, attributes: [
        .font: NSFont.systemFont(ofSize: 50 * k, weight: .medium), .foregroundColor: white.withAlphaComponent(0.86),
        .kern: -0.4, .paragraphStyle: subParagraph
    ])
    let subSize = sub.boundingRect(with: CGSize(width: W - 220, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading]).size
    let subTop = top + size.height + 30
    sub.draw(with: CGRect(x: 110, y: subTop, width: W - 220, height: subSize.height + 10), options: [.usesLineFragmentOrigin, .usesFontLeading])
    return subTop + subSize.height
}

struct PhoneGeometry {
    let centre: CGPoint, tilt: CGFloat, screenRect: CGRect, scale: CGFloat
    /// A point of the raw screenshot, on the canvas.
    func canvas(_ raw: CGPoint) -> CGPoint {
        let local = CGPoint(x: screenRect.minX + raw.x * scale, y: screenRect.minY + raw.y * scale)
        let a = tilt * .pi / 180
        return CGPoint(x: centre.x + local.x * cos(a) - local.y * sin(a), y: centre.y + local.x * sin(a) + local.y * cos(a))
    }
}

@discardableResult
func phone(_ ctx: CGContext, screen: CGImage, slide: Slide, top: CGFloat) -> PhoneGeometry {
    let screenW = device.screenWidth
    let screenH = screenW * CGFloat(screen.height) / CGFloat(screen.width)
    let bezel = device.bezel
    let body = CGRect(x: -screenW / 2 - bezel, y: -screenH / 2 - bezel, width: screenW + bezel * 2, height: screenH + bezel * 2)
    let centre = CGPoint(x: W / 2 + slide.phoneX, y: top + body.height / 2)
    let geometry = PhoneGeometry(centre: centre, tilt: slide.phoneTilt, screenRect: body.insetBy(dx: bezel, dy: bezel),
                                 scale: screenW / CGFloat(screen.width))

    ctx.saveGState()
    ctx.translateBy(x: centre.x, y: centre.y); ctx.rotate(by: slide.phoneTilt * .pi / 180)

    if slide.rings {
        let s = geometry.scale
        let c = CGPoint(x: geometry.screenRect.minX + slide.ringCentre.x * s, y: geometry.screenRect.minY + slide.ringCentre.y * s)
        for (i, base) in [560.0, 700.0, 860.0].enumerated() {
            let r = CGFloat(base) * k
            ctx.setStrokeColor(skyBlue.withAlphaComponent(0.34 - CGFloat(i) * 0.09).cgColor)
            ctx.setLineWidth(4 * k); ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        }
        radial(ctx, skyBlue, alpha: 0.45, at: c, radius: 760 * k)
    }

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: 50), blur: 130, color: NSColor.black.withAlphaComponent(slide.dark ? 0.7 : 0.42).cgColor)
    ctx.addPath(rounded(body, device.bodyRadius)); ctx.setFillColor(mix(night, NSColor.black, 0.65).cgColor); ctx.fillPath()
    ctx.restoreGState()

    // Buttons.
    ctx.setFillColor(mix(night, white, 0.2).cgColor)
    if isPad {
        ctx.addPath(rounded(CGRect(x: body.maxX - 300, y: body.minY - 7, width: 170, height: 10), 4)); ctx.fillPath()
        for y in [200.0, 360.0] {
            ctx.addPath(rounded(CGRect(x: body.maxX - 3, y: body.minY + y, width: 10, height: 130), 4)); ctx.fillPath()
        }
    } else {
        for (y, h) in [(300.0, 110.0), (440.0, 180.0), (650.0, 180.0)] {
            ctx.addPath(rounded(CGRect(x: body.minX - 7, y: body.minY + y, width: 10, height: h), 4)); ctx.fillPath()
        }
        ctx.addPath(rounded(CGRect(x: body.maxX - 3, y: body.minY + 500, width: 10, height: 260), 4)); ctx.fillPath()
    }

    // Titanium rim with a glassy highlight.
    let rim = CGGradient(colorsSpace: space, colors: [mix(night, white, 0.62).cgColor, mix(night, white, 0.18).cgColor, mix(night, white, 0.5).cgColor] as CFArray,
                         locations: [0, 0.5, 1])!
    ctx.saveGState()
    ctx.addPath(rounded(body.insetBy(dx: 3, dy: 3), device.bodyRadius - 3)); ctx.setLineWidth(6); ctx.replacePathWithStrokedPath(); ctx.clip()
    ctx.drawLinearGradient(rim, start: CGPoint(x: body.minX, y: body.minY), end: CGPoint(x: body.maxX, y: body.maxY), options: [])
    ctx.restoreGState()

    // Screen.
    let screenRect = body.insetBy(dx: bezel, dy: bezel)
    ctx.saveGState()
    ctx.addPath(rounded(screenRect, device.screenRadius)); ctx.clip()
    drawImage(ctx, screen, in: screenRect)
    // A faint diagonal reflection on the glass.
    let glare = CGGradient(colorsSpace: space, colors: [white.withAlphaComponent(0.1).cgColor, white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(glare, start: CGPoint(x: screenRect.minX, y: screenRect.minY), end: CGPoint(x: screenRect.midX, y: screenRect.midY * 0.2), options: [])
    ctx.restoreGState()

    // Dynamic Island (iPhone).
    if device.island {
        ctx.addPath(rounded(CGRect(x: -118, y: screenRect.minY + 28, width: 236, height: 70), 35))
        ctx.setFillColor(NSColor.black.cgColor); ctx.fillPath()
    }
    ctx.restoreGState()
    return geometry
}

func card(_ ctx: CGContext, _ original: Card, phone: PhoneGeometry) {
    var card = original
    if card.anchored, case let .crop(_, rect) = card.source {
        card = Card(source: card.source, centre: phone.canvas(CGPoint(x: rect.midX, y: rect.midY)),
                    width: rect.width * phone.scale * card.zoom, rotation: phone.tilt + card.rotation,
                    radius: card.radius, border: card.border)
    }
    let image: CGImage?
    switch card.source {
    case let .crop(file, rect):
        image = load("\(file).png").flatMap { $0.cropping(to: rect) }
    case let .image(file):
        image = load(file)
    }
    guard let image else { print("Missing card image"); return }
    let height = card.width * CGFloat(image.height) / CGFloat(image.width)
    let rect = CGRect(x: -card.width / 2, y: -height / 2, width: card.width, height: height)

    ctx.saveGState()
    ctx.translateBy(x: card.centre.x, y: card.centre.y); ctx.rotate(by: card.rotation * .pi / 180)
    if card.radius == 0 {
        // A cut-out (the mascot): a soft glow behind, then the picture.
        radial(ctx, white, alpha: 0.45, at: .zero, radius: card.width * 0.62)
        ctx.setShadow(offset: CGSize(width: 0, height: 30), blur: 60, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        drawImage(ctx, image, in: rect)
    } else {
        let frame = rect.insetBy(dx: -card.border, dy: -card.border)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 44), blur: 90, color: NSColor.black.withAlphaComponent(0.38).cgColor)
        ctx.addPath(rounded(frame, card.radius + card.border * 0.6)); ctx.setFillColor(white.cgColor); ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(rounded(rect, card.radius)); ctx.clip()
        drawImage(ctx, image, in: rect)
        ctx.restoreGState()
        ctx.addPath(rounded(frame.insetBy(dx: 1, dy: 1), card.radius + card.border * 0.6))
        ctx.setStrokeColor(white.withAlphaComponent(0.9).cgColor); ctx.setLineWidth(2); ctx.strokePath()
    }
    ctx.restoreGState()
}

func speechBubble(_ ctx: CGContext, text: String, centre: CGPoint) {
    let attributed = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 50 * k, weight: .semibold), .foregroundColor: ink])
    let size = attributed.size()
    let rect = CGRect(x: -size.width / 2 - 44 * k, y: -56 * k, width: size.width + 88 * k, height: 112 * k)
    ctx.saveGState()
    ctx.translateBy(x: centre.x, y: centre.y); ctx.rotate(by: -4 * .pi / 180)
    ctx.setShadow(offset: CGSize(width: 0, height: 22), blur: 50, color: NSColor.black.withAlphaComponent(0.3).cgColor)
    let path = CGMutablePath()
    path.addPath(rounded(rect, 56 * k))
    path.move(to: CGPoint(x: -40 * k, y: rect.maxY - 4)); path.addLine(to: CGPoint(x: -90 * k, y: rect.maxY + 54 * k)); path.addLine(to: CGPoint(x: 20 * k, y: rect.maxY - 4))
    ctx.addPath(path); ctx.setFillColor(white.cgColor); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    attributed.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2))
    ctx.restoreGState()
}

// MARK: - Render

for (index, slide) in (isPad ? SLIDES_IPAD : SLIDES).enumerated() {
    guard let screen = load("\(slide.file).png") else { print("Missing \(slide.file).png"); continue }
    let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.translateBy(x: 0, y: H); ctx.scaleBy(x: 1, y: -1)      // top-left origin
    let previous = NSGraphicsContext.current
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)

    background(ctx, slide, seed: UInt64(index + 7) * 977)
    let textBottom = headline(ctx, slide)
    let geometry = phone(ctx, screen: screen, slide: slide, top: textBottom + (isPad ? 100 : 110))
    for c in slide.cards { card(ctx, c, phone: geometry) }
    if let bubble = slide.bubble { speechBubble(ctx, text: bubble.text, centre: bubble.centre) }
    for pill in slide.pills {
        glassPill(ctx, text: pill.text, centre: pill.centre, font: NSFont.systemFont(ofSize: 44 * k, weight: .semibold), kern: 0,
                  height: 104 * k, fill: white.withAlphaComponent(0.94), stroke: white, textColour: ink, rotation: pill.rotation, shadow: true)
    }

    NSGraphicsContext.current = previous
    let url = outFolder.appendingPathComponent("\(slide.file).png")
    let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print("Wrote \(url.lastPathComponent)")
}

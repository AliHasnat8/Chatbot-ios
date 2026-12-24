//
//  AppIconExporter.swift
//  Nexa
//
//  Debug builds only: draws the app icon from the real 3D mascot, so the icon
//  always matches the character (run it again when the designer's model
//  arrives). `LUMI_EXPORT_ICON=1` writes three 1024 × 1024 PNGs to the app's
//  Documents folder; copy them into `Assets.xcassets/AppIcon.appiconset` as
//  `AppIcon.png`, `AppIcon-Dark.png` and `AppIcon-Tinted.png`.
//
//  • Light: the mascot on a blue → purple → pink gradient with a soft glow and
//    a few sparkles.
//  • Dark: the dark-mode mascot on a deep purple-navy background, same sparkles.
//  • Tinted: the mascot in grey on a transparent background (iOS tints it).
//  Light and dark are written without an alpha channel (App Store rule).
//

#if DEBUG
import CoreImage
import ImageIO
import UIKit

enum AppIconExporter {

    private static let side: CGFloat = 1024

    /// How tall the mascot (with its floor shadow) is, as a share of the icon.
    private static let mascotShare: CGFloat = 0.8

    static func exportAll() {
        let lightRender = LumiSnapshot.image(points: 1400, scale: 1, style: .light)
        let darkRender = LumiSnapshot.image(points: 1400, scale: 1, style: .dark)
        guard let lightMascot = lightRender.flatMap({ trimmed($0) }),
              let darkMascot = darkRender.flatMap({ trimmed($0) }) else {
            print("[Nexa AI] Icon export: the mascot could not be rendered.")
            return
        }
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        write(light(lightMascot), to: folder.appending(path: "AppIcon-Light.png"), opaque: true)
        write(dark(darkMascot), to: folder.appending(path: "AppIcon-Dark.png"), opaque: true)
        if let grey = greyscale(lightMascot) {
            write(tinted(grey), to: folder.appending(path: "AppIcon-Tinted.png"))
        }
        // The mascot alone (transparent), for store screenshots and marketing.
        write(lightMascot, to: folder.appending(path: "Mascot.png"))
        print("[Nexa AI] Icons exported to \(folder.path)")
    }

    // MARK: - Variants

    private static func light(_ mascot: UIImage) -> UIImage {
        let traits = UITraitCollection(userInterfaceStyle: .light)
        let blue = UIColor(resource: .orbMid).resolvedColor(with: traits)
        let purple = UIColor(resource: .premiumAccent).resolvedColor(with: traits)
        let pink = UIColor(resource: .confettiPink).resolvedColor(with: traits)
        let shine = UIColor(resource: .shineHighlight).resolvedColor(with: traits)

        return render(opaque: true) { context in
            let space = CGColorSpaceCreateDeviceRGB()
            let background = CGGradient(colorsSpace: space, colors: [blue.cgColor, purple.cgColor, pink.cgColor] as CFArray,
                                        locations: [0, 0.6, 1])!
            context.drawLinearGradient(background, start: .zero, end: CGPoint(x: side, y: side), options: [])

            let glow = CGGradient(colorsSpace: space, colors: [shine.withAlphaComponent(0.5).cgColor, shine.withAlphaComponent(0).cgColor] as CFArray,
                                  locations: [0, 1])!
            let centre = CGPoint(x: side * 0.5, y: side * 0.52)
            context.drawRadialGradient(glow, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: side * 0.47, options: [])

            sparkles(in: context, color: shine, strength: 1)
            draw(mascot, in: context)
        }
    }

    private static func dark(_ mascot: UIImage) -> UIImage {
        let traits = UITraitCollection(userInterfaceStyle: .dark)
        let night = UIColor(resource: .backgroundPrimary).resolvedColor(with: traits)
        let deep = UIColor(resource: .orbDeep).resolvedColor(with: traits)
        let purple = UIColor(resource: .premiumAccent).resolvedColor(with: traits)
        let shine = UIColor(resource: .shineHighlight).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        return render(opaque: true) { context in
            let space = CGColorSpaceCreateDeviceRGB()
            night.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let wash = CGGradient(colorsSpace: space,
                                  colors: [deep.withAlphaComponent(0.55).cgColor, purple.withAlphaComponent(0.6).cgColor] as CFArray,
                                  locations: [0, 1])!
            context.drawLinearGradient(wash, start: .zero, end: CGPoint(x: side, y: side), options: [])
            let glow = CGGradient(colorsSpace: space,
                                  colors: [purple.withAlphaComponent(0.55).cgColor, purple.withAlphaComponent(0).cgColor] as CFArray,
                                  locations: [0, 1])!
            let centre = CGPoint(x: side * 0.5, y: side * 0.52)
            context.drawRadialGradient(glow, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: side * 0.46, options: [])

            sparkles(in: context, color: shine, strength: 0.85)
            draw(mascot, in: context)
        }
    }

    private static func tinted(_ mascot: UIImage) -> UIImage {
        render(opaque: false) { context in draw(mascot, in: context) }
    }

    // MARK: - Drawing

    private static func render(opaque: Bool, _ body: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { body($0.cgContext) }
    }

    /// The mascot, `mascotShare` of the icon tall, centred across, its middle a little below centre.
    private static func draw(_ mascot: UIImage, in context: CGContext) {
        var scale = side * mascotShare / mascot.size.height
        if mascot.size.width * scale > side * 0.86 { scale = side * 0.86 / mascot.size.width }
        let size = CGSize(width: mascot.size.width * scale, height: mascot.size.height * scale)
        let origin = CGPoint(x: (side - size.width) / 2, y: side * 0.56 - size.height / 2)
        mascot.draw(in: CGRect(origin: origin, size: size))
    }

    private static func sparkles(in context: CGContext, color: UIColor, strength: CGFloat) {
        sparkle(in: context, at: CGPoint(x: side * 0.79, y: side * 0.2), radius: side * 0.06, color: color.withAlphaComponent(0.95 * strength))
        sparkle(in: context, at: CGPoint(x: side * 0.88, y: side * 0.33), radius: side * 0.03, color: color.withAlphaComponent(0.85 * strength))
        sparkle(in: context, at: CGPoint(x: side * 0.17, y: side * 0.26), radius: side * 0.025, color: color.withAlphaComponent(0.75 * strength))
    }

    /// A soft four-point star.
    private static func sparkle(in context: CGContext, at centre: CGPoint, radius r: CGFloat, color: UIColor) {
        let inner = r * 0.28
        let path = UIBezierPath()
        path.move(to: CGPoint(x: centre.x, y: centre.y - r))
        path.addQuadCurve(to: CGPoint(x: centre.x + r, y: centre.y), controlPoint: CGPoint(x: centre.x + inner, y: centre.y - inner))
        path.addQuadCurve(to: CGPoint(x: centre.x, y: centre.y + r), controlPoint: CGPoint(x: centre.x + inner, y: centre.y + inner))
        path.addQuadCurve(to: CGPoint(x: centre.x - r, y: centre.y), controlPoint: CGPoint(x: centre.x - inner, y: centre.y + inner))
        path.addQuadCurve(to: CGPoint(x: centre.x, y: centre.y - r), controlPoint: CGPoint(x: centre.x - inner, y: centre.y - inner))
        color.setFill()
        path.fill()
    }

    // MARK: - Image helpers

    /// Cuts away the empty, transparent space around the mascot.
    private static func trimmed(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let width = cg.width, height = cg.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        var minX = width, minY = height, maxX = -1, maxY = -1
        pixels.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            for y in 0..<height {
                let row = base + y * width * 4
                var x = 0
                while x < width {
                    if row[x * 4 + 3] > 10 {
                        if x < minX { minX = x }
                        if x > maxX { maxX = x }
                        if y < minY { minY = y }
                        maxY = y
                    }
                    x += 1
                }
            }
        }
        guard maxX > minX, maxY > minY,
              let cropped = cg.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)) else { return nil }
        return UIImage(cgImage: cropped)
    }

    private static func greyscale(_ image: UIImage) -> UIImage? {
        guard let input = CIImage(image: image),
              let filter = CIFilter(name: "CIColorControls") else { return nil }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(0, forKey: kCIInputSaturationKey)
        filter.setValue(0.05, forKey: kCIInputBrightnessKey)
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private static func write(_ image: UIImage, to url: URL, opaque: Bool = false) {
        let data = opaque ? opaquePNG(image) : image.pngData()
        do {
            try data?.write(to: url)
        } catch {
            print("[Nexa AI] Icon export failed for \(url.lastPathComponent)")
        }
    }

    /// PNG data with no alpha channel at all (the App Store refuses icons with one).
    private static func opaquePNG(_ image: UIImage) -> Data? {
        guard let cg = image.cgImage,
              let context = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard let flat = context.makeImage() else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, flat, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
#endif

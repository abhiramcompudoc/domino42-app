import Foundation

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct PixelImage {
    let width: Int
    let height: Int
    /// RGBA8, row-major.
    var bytes: [UInt8]

    init(width: Int, height: Int, bytes: [UInt8]) {
        self.width = width
        self.height = height
        self.bytes = bytes
    }

    init?(pngData: Data) {
        #if canImport(UIKit)
        guard let image = UIImage(data: pngData)?.cgImage else { return nil }
        #elseif canImport(AppKit)
        guard let image = NSImage(data: pngData)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        #else
        return nil
        #endif

        width = image.width
        height = image.height

        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        bytes = [UInt8](repeating: 0, count: height * bytesPerRow)

        guard let ctx = CGContext(
            data: &bytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }

    func pngData() -> Data? {
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var tmp = bytes
        let cg: CGImage? = tmp.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return nil }
            guard let ctx = CGContext(
                data: base,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
        guard let cg else { return nil }

        #if canImport(UIKit)
        return UIImage(cgImage: cg).pngData()
        #elseif canImport(AppKit)
        let rep = NSBitmapImageRep(cgImage: cg)
        return rep.representation(using: .png, properties: [:])
        #else
        return nil
        #endif
    }

    static func diff(_ a: PixelImage, _ b: PixelImage) -> PixelImage? {
        guard a.width == b.width, a.height == b.height else { return nil }
        var out = a.bytes
        var any = false
        for i in stride(from: 0, to: out.count, by: 4) {
            let dr = abs(Int(a.bytes[i + 0]) - Int(b.bytes[i + 0]))
            let dg = abs(Int(a.bytes[i + 1]) - Int(b.bytes[i + 1]))
            let db = abs(Int(a.bytes[i + 2]) - Int(b.bytes[i + 2]))
            let da = abs(Int(a.bytes[i + 3]) - Int(b.bytes[i + 3]))
            let d = max(max(dr, dg), max(db, da))
            if d == 0 {
                out[i + 0] = 0
                out[i + 1] = 0
                out[i + 2] = 0
                out[i + 3] = 0
            } else {
                any = true
                // Bright magenta diff pixel, opaque.
                out[i + 0] = 255
                out[i + 1] = 0
                out[i + 2] = 255
                out[i + 3] = 255
            }
        }
        return any ? PixelImage(width: a.width, height: a.height, bytes: out) : nil
    }
}


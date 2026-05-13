import SwiftUI

#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
typealias PlatformImage = NSImage
#endif

enum ApkAssets {
    static let subdirectory = "ApkAssets"

    private static var uiImageCache: [String: PlatformImage] = [:]
    private static let lock = NSLock()

    private final class BundleToken {}
    private static let resourceBundle: Bundle = {
        #if SWIFT_PACKAGE
        return .module
        #else
        return Bundle(for: BundleToken.self)
        #endif
    }()

    static func uiImage(named name: String, ext: String = "png") -> PlatformImage? {
        let key = "\(name).\(ext)"
        lock.lock()
        if let cached = uiImageCache[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        // SwiftPM keeps resources in a subdirectory; Xcode projects may flatten resources and/or
        // place them in the main app bundle (especially when embedding frameworks is misconfigured).
        let url =
            resourceBundle.url(forResource: name, withExtension: ext, subdirectory: subdirectory)
            ?? resourceBundle.url(forResource: name, withExtension: ext)
            ?? Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdirectory)
            ?? Bundle.main.url(forResource: name, withExtension: ext)
        guard let url else { return nil }

        #if canImport(UIKit)
        guard let img = UIImage(contentsOfFile: url.path) else { return nil }
        #elseif canImport(AppKit)
        guard let img = NSImage(contentsOf: url) else { return nil }
        #else
        return nil
        #endif

        lock.lock()
        uiImageCache[key] = img
        lock.unlock()
        return img
    }

    static func image(named name: String, ext: String = "png") -> Image? {
        guard let ui = uiImage(named: name, ext: ext) else { return nil }
        #if canImport(UIKit)
        return Image(uiImage: ui)
        #elseif canImport(AppKit)
        return Image(nsImage: ui)
        #else
        return nil
        #endif
    }

    enum PipSide: String { case left = "l", right = "r" }
    enum PipStyle: String { case black = "b", colored = "c" }

    static func pipSprite(pips: Int, side: PipSide, style: PipStyle) -> Image? {
        guard (1...6).contains(pips) else { return nil }
        return image(named: "pip\(pips)\(side.rawValue)\(style.rawValue)")
    }
}


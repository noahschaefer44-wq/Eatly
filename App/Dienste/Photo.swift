import ImageIO
import SwiftUI
import UIKit

/// Fotos aus der App und aus geteilten Videos, verkleinert auf das, was gezeigt wird.
@MainActor enum Photo {
    private static let cache = { let c = NSCache<NSString, UIImage>(); c.totalCostLimit = 90_000_000; return c }()
    private static let own = URL.applicationSupportDirectory.appending(path: "Fotos", directoryHint: .isDirectory)

    static func url(_ name: String) -> URL? {
        let mine = own.appending(path: name + ".jpg")
        if FileManager.default.fileExists(atPath: mine.path) { return mine }
        let name = name == "zutat-risottoreis" ? "zutat-reis" : name
        for e in ["jpg", "png"] { if let u = Bundle.main.url(forResource: name, withExtension: e, subdirectory: "Bilder") { return u } }
        return nil
    }
    static func image(_ name: String, side: CGFloat) -> UIImage? {
        let px = side <= 90 ? 270 : side <= 200 ? 600 : 1400, key = "\(name)-\(px)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let u = url(name), let s = CGImageSourceCreateWithURL(u as CFURL, nil),
              let c = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: px, kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return nil }
        let i = UIImage(cgImage: c); cache.setObject(i, forKey: key, cost: c.bytesPerRow * c.height)
        return i
    }
    static func store(_ i: UIImage, for name: String) {
        try? FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        try? i.jpegData(compressionQuality: 0.85)?.write(to: own.appending(path: name + ".jpg"), options: .atomic)
        for px in [270, 600, 1400] { cache.removeObject(forKey: "\(name)-\(px)" as NSString) }
    }
    static func data(_ name: String) -> Data? { try? Data(contentsOf: own.appending(path: name + ".jpg")) }
    static func drop(_ name: String) { try? FileManager.default.removeItem(at: own.appending(path: name + ".jpg")) }
}

/// Foto, das seinen Platz füllt. Fehlt es, steht dort der Anfangsbuchstabe.
struct Pic: View {
    var name: String
    var side: CGFloat = 400
    var letter = ""
    var fit = false
    var body: some View {
        Color.clear.overlay {
            if let i = Photo.image(name, side: side) { Image(uiImage: i).resizable().aspectRatio(contentMode: fit ? .fit : .fill) }
            else { ZStack { Ink.field; Text(letter.prefix(1)).font(.ui(20, .semibold)).foregroundStyle(Ink.secondary) } }
        }.clipped().accessibilityHidden(true)
    }
}

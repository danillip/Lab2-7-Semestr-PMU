import UIKit
import ImageIO
import MobileCoreServices

final class ProgressiveImageLoader {
    // incremental source для подгрузки сверху вниз вроде прикольная штука
    private var isrc: CGImageSource = CGImageSourceCreateIncremental(nil)
    private var expectedSize: Int = 0

    // if final = true — закрываем поток
    func append(_ data: Data, isFinal: Bool) -> UIImage? {
        let cfData = data as CFData
        CGImageSourceUpdateData(isrc, cfData, isFinal)

        // properties чтобы узнать размер
        if expectedSize == 0,
           let props = CGImageSourceCopyPropertiesAtIndex(isrc, 0, nil) as? [CFString: Any],
           let w = props[kCGImagePropertyPixelWidth] as? Int,
           let h = props[kCGImagePropertyPixelHeight] as? Int {
            expectedSize = max(w, h)
        }

        // частичное изображение
        if let cg = CGImageSourceCreateImageAtIndex(isrc, 0, [
            kCGImageSourceShouldCache: true,
            kCGImageSourceCreateThumbnailFromImageAlways: false
        ] as CFDictionary) {
            return UIImage(cgImage: cg, scale: UIScreen.main.scale, orientation: .up)
        }
        return nil
    }
}

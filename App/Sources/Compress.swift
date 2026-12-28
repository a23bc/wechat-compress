import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

enum Compress {
    // 基础 JPEG 重编码（原分辨率 + 质量）。缩放/降采样在 M4 完善。
    static func reencodeJPEG(inputPath: String, quality: CGFloat = 0.75) -> Data? {
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: inputPath) as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let mutable = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(mutable, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, img, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return mutable as Data
    }
}

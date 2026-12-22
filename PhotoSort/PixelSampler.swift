import UIKit
import PhotoSortCore

enum PixelSampler {
    static func pixels(from image: UIImage, side: Int = 32) -> [RGBColor] {
        guard let cgImage = image.cgImage else { return [] }
        let width = side
        let height = side
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &data,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return []
        }
        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var pixels: [RGBColor] = []
        pixels.reserveCapacity(width * height)
        for index in stride(from: 0, to: data.count, by: 4) {
            let alpha = data[index + 3]
            if alpha < 16 { continue }
            pixels.append(
                RGBColor(
                    r8: Int(data[index]),
                    g8: Int(data[index + 1]),
                    b8: Int(data[index + 2])
                )
            )
        }
        return pixels
    }

    static func cgImage(from image: UIImage) -> CGImage? {
        if let cgImage = image.cgImage {
            return cgImage
        }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return rendered.cgImage
    }

    static func cropFace(from image: CGImage, boundingBox: CGRect) -> CGImage? {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        var rect = CGRect(
            x: boundingBox.origin.x * width,
            y: (1 - boundingBox.origin.y - boundingBox.height) * height,
            width: boundingBox.width * width,
            height: boundingBox.height * height
        )
        let insetX = rect.width * 0.18
        let insetY = rect.height * 0.18
        rect = rect.insetBy(dx: -insetX, dy: -insetY)
        rect = rect.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard rect.width > 4, rect.height > 4 else { return nil }
        return image.cropping(to: rect.integral)
    }

    static func floats(from data: Data, count: Int) -> [Float] {
        var values = [Float](repeating: 0, count: count)
        data.withUnsafeBytes { buffer in
            let pointer = buffer.bindMemory(to: Float.self)
            let limit = min(count, pointer.count)
            for index in 0..<limit {
                values[index] = pointer[index]
            }
        }
        return values
    }
}

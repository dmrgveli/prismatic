import CoreGraphics
import CoreImage
import Foundation
import Vision

/// The outline of a champion in the splash: where the figure is, and how far it reaches to both sides at every height.
public struct FigureOutline: Codable, Sendable, Equatable {
    /// The splash is measured in 24 rows. A row without the figure is nil.
    public static let rowCount = 24
    /// Splash pixels from the top left.
    public var box: CGRect
    public var rows: [ClosedRange<Double>?]

    public init(box: CGRect, rows: [ClosedRange<Double>?]) {
        self.box = box
        self.rows = rows
    }
}

public extension InkEngine {
    /// The largest figure in front of the background, white on black. For champions whose cut-out does not ship with the app.
    static func findMask(_ splash: CGImage) -> CGImage? {
        let handler = VNImageRequestHandler(cgImage: splash), request = VNGenerateForegroundInstanceMaskRequest()
        guard (try? handler.perform([request])) != nil, let seen = request.results?.first else { return nil }
        let context = CIContext(options: [.workingColorSpace: NSNull()])
        var best: (area: Float, mask: CIImage)?
        for one in seen.allInstances {
            guard let buffer = try? seen.generateScaledMaskForImage(forInstances: IndexSet(integer: one), from: handler) else { continue }
            let mask = CIImage(cvPixelBuffer: buffer)
            let mean = mask.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: mask.extent)])
            var pixel = [Float](repeating: 0, count: 4)
            context.render(mean, toBitmap: &pixel, rowBytes: 16, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBAf, colorSpace: nil)
            if pixel[0] > best?.area ?? 0 { best = (pixel[0], mask) }
        }
        guard let mask = best?.mask else { return nil }
        return context.createCGImage(mask, from: mask.extent, format: .L8, colorSpace: CGColorSpaceCreateDeviceGray())
    }

    /// A rough print of a picture. Two versions of the same picture share almost all of its 64 bits.
    static func fingerprint(_ picture: CGImage) -> UInt64 {
        guard let bytes = gray(picture, 8, 8) else { return 0 }
        let mean = bytes.reduce(0) { $0 + Int($1) } / 64
        return bytes.enumerated().reduce(0) { Int($1.element) > mean ? $0 | 1 << UInt64($1.offset) : $0 }
    }

    static func outline(_ mask: CGImage) -> FigureOutline? {
        let w = 405, h = 240, k = Double(mask.width) / Double(w), rows = FigureOutline.rowCount
        guard let bytes = gray(mask, w, h) else { return nil }
        var found: [ClosedRange<Double>?] = [], top = h, low = -1, left = w, right = -1
        for row in 0..<rows {
            var a = w, b = -1
            for y in row * h / rows..<(row + 1) * h / rows {
                for x in 0..<w where bytes[y * w + x] > 120 {
                    a = min(a, x)
                    b = max(b, x)
                    top = min(top, y)
                    low = max(low, y)
                }
            }
            left = min(left, a)
            right = max(right, b)
            found.append(b < 0 ? nil : Double(a) * k...Double(b + 1) * k)
        }
        guard right > left, low > top else { return nil }
        return FigureOutline(box: CGRect(x: Double(left) * k, y: Double(top) * k, width: Double(right + 1 - left) * k, height: Double(low + 1 - top) * k), rows: found)
    }

    private static func gray(_ picture: CGImage, _ w: Int, _ h: Int) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: w * h)
        let isDrawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return isDrawn ? bytes : nil
    }

    /// Reads a picture and unpacks it for good. One that still hangs on its file is unpacked a second time by Core Animation, on the main thread.
    static func open(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let packed = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let isSolid = [.none, .noneSkipFirst, .noneSkipLast].contains(packed.alphaInfo), space = packed.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!
        let info = (isSolid ? CGImageAlphaInfo.noneSkipFirst : .premultipliedFirst).rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let context = CGContext(data: nil, width: packed.width, height: packed.height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info) else { return packed }
        context.interpolationQuality = .none
        context.draw(packed, in: CGRect(x: 0, y: 0, width: packed.width, height: packed.height))
        return context.makeImage()
    }

    /// The same picture, smaller.
    static func scaled(_ picture: CGImage, width: Int) -> CGImage? {
        guard picture.width > width else { return picture }
        let h = max(1, picture.height * width / picture.width)
        guard let context = CGContext(data: nil, width: width, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: h))
        return context.makeImage()
    }
}

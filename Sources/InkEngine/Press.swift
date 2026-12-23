import CoreGraphics
import Foundation
import Metal

/// Runs picture passes on the graphics chip: lifts a champion out of the splash, lights, paints, prints or photographs them.
/// A pass takes sheets and numbers and gives back a sheet. Long passes are cut into strips, so the rest of the screen never waits.
public final class Press: @unchecked Sendable {
    public static let shared = Press()

    /// A picture on the graphics chip.
    public struct Sheet: @unchecked Sendable {
        let texture: MTLTexture
        public var width: Int { texture.width }
        public var height: Int { texture.height }
    }

    private let device: MTLDevice?
    private let queue: MTLCommandQueue?
    private let lock = NSLock()
    private var library: MTLLibrary?
    private var isBroken = false
    private var pipelines: [String: MTLComputePipelineState] = [:]

    private init() {
        device = MTLCreateSystemDefaultDevice()
        queue = device?.makeCommandQueue()
    }

    private func pipeline(_ name: String) -> MTLComputePipelineState? {
        lock.lock()
        defer { lock.unlock() }
        if let known = pipelines[name] { return known }
        guard let device, !isBroken else { return nil }
        if library == nil {
            let options = MTLCompileOptions()
            if #available(macOS 15.0, *) { options.mathMode = .fast } else { options.fastMathEnabled = true }
            library = try? device.makeLibrary(source: PressSource.text, options: options)
            if library == nil { isBroken = true }
        }
        guard let function = library?.makeFunction(name: name), let made = try? device.makeComputePipelineState(function: function) else { return nil }
        pipelines[name] = made
        return made
    }

    public func sheet(_ image: CGImage) -> Sheet? {
        let w = image.width, h = image.height
        guard let device, w > 0, h > 0, w <= 8192, h <= 8192 else { return nil }
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let isDrawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        let plan = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: true)
        plan.usage = .shaderRead
        guard isDrawn, let texture = device.makeTexture(descriptor: plan) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: bytes, bytesPerRow: w * 4)
        shrink(texture)
        return Sheet(texture: texture)
    }

    /// Smaller copies for soft and wide reads.
    private func shrink(_ texture: MTLTexture) {
        guard texture.mipmapLevelCount > 1, let command = queue?.makeCommandBuffer(), let blit = command.makeBlitCommandEncoder() else { return }
        blit.generateMipmaps(for: texture)
        blit.endEncoding()
        command.commit()
        command.waitUntilCompleted()
    }

    /// One pass. `sheets` become t[0], t[1]… of the kernel, `numbers` its b.
    public func run(_ kernel: String, width: Int, height: Int, sheets: [Sheet?], numbers: [Float] = [], strip: Int = 96) -> Sheet? {
        guard let device, let queue, let pipeline = pipeline(kernel), width > 0, height > 0, width <= 8192, height <= 8192 else { return nil }
        let plan = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: true)
        plan.usage = [.shaderRead, .shaderWrite]
        let blankPlan = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        let values = numbers.isEmpty ? [0] : numbers
        guard let out = device.makeTexture(descriptor: plan), let blank = device.makeTexture(descriptor: blankPlan),
              let buffer = device.makeBuffer(bytes: values, length: values.count * MemoryLayout<Float>.stride) else { return nil }
        blank.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: [UInt8](repeating: 0, count: 4), bytesPerRow: 4)
        var y = 0, count = UInt32(values.count)
        while y < height {
            let rows = min(strip, height - y)
            var offset = SIMD2<UInt32>(0, UInt32(y))
            guard let command = queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { return nil }
            encoder.setComputePipelineState(pipeline)
            encoder.setTexture(out, index: 0)
            for i in 0..<12 { encoder.setTexture((sheets.indices.contains(i) ? sheets[i]?.texture : nil) ?? blank, index: i + 1) }
            encoder.setBuffer(buffer, offset: 0, index: 0)
            encoder.setBytes(&offset, length: 8, index: 1)
            encoder.setBytes(&count, length: 4, index: 2)
            encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            guard command.error == nil else { return nil }
            y += rows
        }
        shrink(out)
        return Sheet(texture: out)
    }

    /// Back to a picture the rest of the app can show, cut to `crop` (from the top left, in pixels) if there is one.
    public func picture(_ sheet: Sheet, crop: CGRect? = nil) -> CGImage? {
        let whole = CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height), part = (crop ?? whole).integral.intersection(whole)
        guard part.width >= 1, part.height >= 1 else { return nil }
        let w = Int(part.width), h = Int(part.height)
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        sheet.texture.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(Int(part.minX), Int(part.minY), w, h), mipmapLevel: 0)
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}

/// What the regions do to a champion who has been cut out of the splash.
public enum FigureLook: String, Sendable, CaseIterable {
    /// As painted, only without the background.
    case plain
    /// By a fire at night, and out in the snow away from it.
    case fireside, frozen
    /// A print in silver, with the light of the lantern on one side.
    case silver
    /// Mineral pigment and ink on a gold screen.
    case pigment
    /// A die-cut sticker with a foil edge, and one with a white edge.
    case foil, vinyl
    /// Five inks through stencils: warm for the one to look at, cold for the other.
    case stencil, shade
}

public extension Press {
    /// Splashes are 1215 by 717. Around them the press keeps some room, so a white border fits where the painter cut the picture off.
    static let splashSize = CGSize(width: 1215, height: 717)
    static let room: CGFloat = 24

    /// The champion alone, `k` times as large as in the splash. `mask` is white where the champion is.
    private func lift(_ splash: Sheet, _ mask: Sheet, _ k: CGFloat) -> Sheet? {
        let size = Self.splashSize, room = Self.room
        return run("lift", width: Int((size.width + room * 2) * k), height: Int((size.height + room * 2) * k), sheets: [splash, mask], numbers: [Float(room * k)])
    }

    /// A finished figure, cut to `box`, which is measured in splash pixels and may reach `room` outside the splash.
    /// `k` is how many pixels a splash pixel gets: two for something large, one for the rest. `inks` picks one of the three sets of the poster.
    func figure(splash: CGImage, mask: CGImage, look: FigureLook, box: CGRect, k: CGFloat = 2, inks: Int = 0) -> CGImage? {
        guard let s = sheet(splash), let m = sheet(mask) else { return nil }
        let full = Self.splashSize, room = [.fireside, .frozen, .silver].contains(look) ? 0 : Self.room
        let w = Int((full.width + room * 2) * k), h = Int((full.height + room * 2) * k)
        func brushed() -> (colour: Sheet, line: Sheet)? {
            guard let raw = lift(s, m, k), let way = run("orient", width: w, height: h, sheets: [raw]),
                  let colour = run("brush", width: w, height: h, sheets: [raw, way], numbers: [Float(4.5 * k)], strip: 48),
                  let line = run("contour", width: w, height: h, sheets: [colour, way]) else { return nil }
            return (colour, line)
        }
        let done: Sheet?
        switch look {
        case .plain: done = lift(s, m, k)
        // The fire burns at the feet, on the left.
        case .fireside: done = run("night", width: w, height: h, sheets: [s, m], numbers: [Float(max(0, box.minX - 60)), Float(min(640, box.maxY - 60))])
        case .frozen: done = run("frost", width: w, height: h, sheets: [s, m])
        case .silver: done = run("silverprint", width: w, height: h, sheets: [s, m])
        case .pigment: done = brushed().flatMap { run("pigment", width: w, height: h, sheets: [$0.colour, $0.line]) }
        case .stencil, .shade: done = brushed().flatMap { run("poster", width: w, height: h, sheets: [$0.colour, $0.line], numbers: [Float(1 / k), look == .stencil ? 1 : 0, Float(inks)]) }
        case .foil: done = lift(s, m, k).flatMap { run("sticker", width: w, height: h, sheets: [$0], numbers: [Float(7.5 * k), Float(8.5 * k), 1, 0.5], strip: 64) }
        case .vinyl: done = lift(s, m, k).flatMap { run("sticker", width: w, height: h, sheets: [$0], numbers: [Float(8.5 * k), 0, 0.7, 0.5], strip: 64) }
        }
        return done.flatMap { picture($0, crop: CGRect(x: (box.minX + room) * k, y: (box.minY + room) * k, width: box.width * k, height: box.height * k)) }
    }

    /// The glass plate of a spirit photographer. Every champion comes with the mask. The numbers are explained at the kernel.
    func plate(sitter: (CGImage, CGImage)?, spirit: (CGImage, CGImage)?, backdrop: CGImage?, lantern: CGImage?, width: Int, height: Int, numbers: [Float]) -> CGImage? {
        func lifted(_ pair: (CGImage, CGImage)?) -> Sheet? {
            guard let pair, let s = sheet(pair.0), let m = sheet(pair.1) else { return nil }
            return run("lift", width: Int(Self.splashSize.width * 2), height: Int(Self.splashSize.height * 2), sheets: [s, m])
        }
        return run("spirit", width: width, height: height, sheets: [lifted(sitter), lifted(spirit), backdrop.flatMap(sheet), lantern.flatMap(sheet)], numbers: numbers, strip: 48).flatMap { picture($0) }
    }

    /// The printed sheet of the fair: rays, hexagon, city and the inked ground.
    func fair(city: CGImage?, width: Int, height: Int, numbers: [Float]) -> CGImage? {
        run("fair", width: width, height: height, sheets: [city.flatMap(sheet)], numbers: numbers, strip: 96).flatMap { picture($0) }
    }
}

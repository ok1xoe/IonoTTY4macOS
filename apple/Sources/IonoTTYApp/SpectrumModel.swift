import CoreGraphics
import Foundation
import IonoTTYKit

/// The spectrum as shown: smoothing, noise floor, scale (fixed or automatic) and the waterfall picture. The rules of
/// `win/main.c`.
struct SpectrumModel {
    static let fullSpan = 3000.0
    static let points = 600
    static let rows = 160
    /// Spectrum units per dB (spectrum.c).
    private static let unitsPerDB = 2.5

    private var full: [Float] = []
    private var zoom: ZoomFrame?
    private var floorLevel = -1.0
    private var agcDB = 10.0
    private(set) var low = 0.0
    private(set) var divisionDB = 10.0
    let divisions = 6.0
    /// The shown values at `points` frequencies across the view.
    private(set) var trace: [Float] = []
    private(set) var viewStart = 0.0
    private(set) var viewWidth = fullSpan
    private var pixels = [UInt32](repeating: 0xFF00_0000, count: SpectrumModel.points * SpectrumModel.rows)
    private(set) var waterfall: CGImage?

    var range: Double { divisionDB * divisions * Self.unitsPerDB }

    private static func smooth(_ new: [Float], into old: [Float]?) -> [Float] {
        var out = [Float](repeating: 0, count: new.count)
        for i in new.indices {
            let v = 0.25 * new[max(0, i - 1)] + 0.5 * new[i] + 0.25 * new[min(new.count - 1, i + 1)]
            if let old, old.count == new.count { out[i] = old[i] + 0.6 * (v - old[i]) } else { out[i] = v }
        }
        return out
    }

    /// Returns true when the picture changed.
    mutating func update(spectrum: [Float]?, zoom newZoom: ZoomFrame?, centre: Double, span: Double,
                         autoScale: Bool) -> Bool {
        if let spectrum { full = Self.smooth(spectrum, into: full) }
        if span == 0 {
            zoom = nil
        } else if let newZoom {
            let same = zoom.map { $0.f0 == newZoom.f0 && $0.df == newZoom.df } ?? false
            zoom = ZoomFrame(bins: Self.smooth(newZoom.bins, into: same ? zoom?.bins : nil),
                             f0: newZoom.f0, df: newZoom.df)
        }
        viewWidth = span == 0 ? Self.fullSpan : span
        viewStart = span == 0 ? 0 : max(0, centre - span / 2)
        guard span != 0 && zoom != nil ? newZoom != nil : spectrum != nil, !full.isEmpty else { return false }

        trace = (0 ..< Self.points).map { x in
            value(at: viewStart + (Double(x) + 0.5) / Double(Self.points) * viewWidth)
        }
        // Noise floor: the 20th percentile above 200 Hz, tracked slowly.
        let first = max(0, Int((200 - viewStart) / viewWidth * Double(Self.points)))
        let band = trace.dropFirst(first).sorted()
        guard band.count >= 10 else { return false }
        let percentile = Double(band[band.count / 5])
        floorLevel = floorLevel < 0 ? percentile : floorLevel + 0.1 * (percentile - floorLevel)
        if autoScale {
            // The noise sits one division up, the strongest peak fits in the rest; widens at once, narrows slowly.
            let target = (Double(band.last!) - floorLevel) / Self.unitsPerDB
            agcDB = target > agcDB ? target : agcDB + 0.03 * (target - agcDB)
            divisionDB = [1.0, 2, 3, 5, 10, 20].first { 4.5 * $0 >= agcDB * 1.1 } ?? 20
            low = floorLevel - divisionDB * Self.unitsPerDB
        } else {
            divisionDB = 10
            low = floorLevel - 8 * Self.unitsPerDB
        }
        pushWaterfall()
        return true
    }

    private func value(at hz: Double) -> Float {
        if let zoom, zoom.bins.count > 2 {
            let b = (hz - zoom.f0) / zoom.df
            if b >= 0, b < Double(zoom.bins.count - 1) {
                let i = Int(b), f = Float(b - Double(i))
                return zoom.bins[i] * (1 - f) + zoom.bins[i + 1] * f
            }
        }
        let b = hz / (rxSampleRate / 2048)
        let i = min(max(Int(b), 1), full.count - 2)
        let f = Float(min(max(b - Double(i), 0), 1))
        return full[i] * (1 - f) + full[i + 1] * f
    }

    /// Black – blue – cyan – yellow – red – white, as 0xAABBGGRR.
    private static func colour(_ t: Double) -> UInt32 {
        let stops: [(Double, Double, Double)] = [(0, 0, 0), (0, 40, 160), (0, 200, 220), (240, 230, 40),
                                                 (230, 40, 30), (255, 255, 255)]
        let x = min(max(t, 0), 0.9999) * Double(stops.count - 1)
        let i = Int(x), f = x - Double(i)
        let a = stops[i], b = stops[i + 1]
        let r = UInt32(a.0 + (b.0 - a.0) * f), g = UInt32(a.1 + (b.1 - a.1) * f), bl = UInt32(a.2 + (b.2 - a.2) * f)
        return 0xFF00_0000 | bl << 16 | g << 8 | r
    }

    private mutating func pushWaterfall() {
        pixels.removeLast(Self.points)
        pixels.insert(contentsOf: trace.map { Self.colour((Double($0) - low) / range) }, at: 0)
        let data = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData) else { return }
        waterfall = CGImage(width: Self.points, height: Self.rows, bitsPerComponent: 8, bitsPerPixel: 32,
                            bytesPerRow: Self.points * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

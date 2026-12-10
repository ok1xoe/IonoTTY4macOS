import CIonoTTY
import Foundation

/// The audio rate of the whole receive chain (as MMTTY).
public let rxSampleRate: Double = 11025

/// Everything new since the last `drain()`.
public struct EngineFrame: Sendable {
    /// Decoded characters of A, B and C (`DecoderID.rawValue`).
    public var chars: [[RttyChar]] = [[], [], []]
    /// Full-band spectrum (bin i at i·11025/2048 Hz), when a new one is ready.
    public var spectrum: [Float]?
    /// Fine spectrum of the zoomed span, when a new one is ready.
    public var zoom: ZoomFrame?
    /// XY scope: mark filter, space filter, wide reference; oldest first.
    public var xy: [(x: Float, y: Float, r: Float)] = []
    public var xyReferenceGain: Float = 1
    public var acquired = false
    public var squelchOpen = false
    /// 0…1023, MMTTY's scale.
    public var level = 0
    /// Input peak 0…1 since the last frame.
    public var peak: Float = 0
    public var deepState = DeepState.off
}

public struct ZoomFrame: Sendable {
    public var bins: [Float]
    public var f0: Double
    public var df: Double

    public init(bins: [Float], f0: Double, df: Double) {
        self.bins = bins
        self.f0 = f0
        self.df = df
    }
}

extension RttyChar: @retroactive @unchecked Sendable {}

/// Audio → three decoders, spectra and the XY scope. `feed` runs on the audio queue, `drain` on the UI; decoder C
/// has its own thread. The chain of `win/main.c`.
public final class RTTYEngine: @unchecked Sendable {

    private static let xyCount = 1024
    private static let ringLimit = 8192

    private let lock = NSLock()
    private var config: DecoderConfig
    private var zoomSpan: Double = 0
    private var front: OpaquePointer?
    private var decoders: [OpaquePointer] = []
    private var spectrum: OpaquePointer
    private var zoom: OpaquePointer?
    private var deep: OpaquePointer?
    private var deepGeneration = 0
    private var deepState = DeepState.off
    private var muted = false
    private var markFilter = BandPass()
    private var spaceFilter = BandPass()
    private var referenceFilter = BandPass()
    private var referenceGain: Float = 1
    private var xy = [(x: Float, y: Float, r: Float)](repeating: (0, 0, 0), count: RTTYEngine.xyCount)
    private var xyHead = 0
    private var pending = EngineFrame()
    private var peak: Float = 0
    private var deepThread: Thread?
    private var stopped = false
    /// Signalled when decoder C's thread has left.
    private let deepDone = DispatchSemaphore(value: 0)

    public init(config: DecoderConfig = DecoderConfig()) {
        self.config = config
        self.spectrum = spectrum_new(rxSampleRate)
        rebuild()
        let thread = Thread { [weak self] in self?.deepLoop() }
        thread.name = "ionotty.deep"
        thread.qualityOfService = .userInitiated
        deepThread = thread
        thread.start()
    }

    deinit {
        front.map { front_free($0) }
        decoders.forEach { rtty_free($0) }
        spectrum_free(spectrum)
        zoom.map { zoom_free($0) }
        deep.map { deep_free($0) }
    }

    /// Ends decoder C's thread (which holds the engine). Call before dropping the engine.
    public func shutdown() {
        lock.withLock { stopped = true }
        deepDone.wait()
        deepDone.signal()
    }

    public var currentConfig: DecoderConfig { lock.withLock { config } }

    public func configure(_ new: DecoderConfig) {
        lock.withLock {
            guard new != config else { return }
            config = new
            rebuild()
        }
    }

    /// The span of the fine spectrum around the pair in Hz; 0 = none (the full band is shown).
    public func setZoomSpan(_ span: Double) {
        lock.withLock {
            zoomSpan = span
            rebuildZoom()
        }
    }

    /// Decoding pauses while transmitting.
    public func setMuted(_ on: Bool) {
        lock.withLock {
            if muted, !on { decoders.forEach { rtty_resync($0) } }
            muted = on
        }
    }

    /// Mono samples at `rxSampleRate`.
    public func feed(_ samples: [Float]) {
        var offset = 0
        while offset < samples.count {
            let count = min(4096, samples.count - offset)
            samples.withUnsafeBufferPointer { all in
                let block = UnsafeBufferPointer(rebasing: all[offset ..< offset + count])
                lock.withLock { process(block) }
            }
            offset += count
        }
    }

    public func drain() -> EngineFrame {
        lock.withLock {
            var frame = pending
            pending = EngineFrame()
            var status = RttyStatus()
            if let first = decoders.first { rtty_status(first, &status) }
            frame.acquired = status.acquired != 0
            frame.squelchOpen = status.sq_open != 0
            frame.level = status.acquired == 0 ? 0 : max(0, min(1023, Int(status.snr_db * 33)))
            frame.peak = peak
            peak = 0
            frame.deepState = deepState
            frame.xy = Array(xy[xyHead...]) + Array(xy[..<xyHead])
            frame.xyReferenceGain = referenceGain
            return frame
        }
    }

    // MARK: - under the lock

    private var captureHz: Double { config.afc ? 60 : 20 }

    private func rebuild() {
        front.map { front_free($0) }
        decoders.forEach { rtty_free($0) }
        decoders = []
        let shift = config.shift
        front = front_new(rxSampleRate, config.mark, config.space, front_min_rate(shift, captureHz))

        var bandwidth = min(config.baud, shift * 0.5)
        bandwidth = max(bandwidth, 30)
        markFilter.set(config.mark, bandwidth: bandwidth, sections: 2)
        spaceFilter.set(config.space, bandwidth: bandwidth, sections: 2)
        let wide = shift + 4 * config.baud
        referenceFilter.set((config.mark + config.space) / 2, bandwidth: wide, sections: 1)
        referenceGain = Float(1 / (1 + (shift / wide) * (shift / wide)).squareRoot())

        var p = RttyParams()
        p.tuned = 1
        p.afc = config.afc ? 1 : 0
        p.sync = 1
        p.ml = 1
        p.sq_llr = 5.0
        p.sq_q = 2.5
        p.rate = front_out_rate(front)
        p.baud = config.baud
        p.shift = shift
        p.capture_hz = captureHz
        p.uos = config.uos ? 1 : 0
        p.raw = 1
        p.rev = config.reverse ? 1 : 0
        decoders.append(rtty_new(&p))
        p.ml = 0
        p.bayes = 1
        p.sq_llr = 2.0
        decoders.append(rtty_new(&p))
        rebuildZoom()
        rebuildDeep()
    }

    private func rebuildZoom() {
        zoom.map { zoom_free($0) }
        zoom = nil
        pending.zoom = nil
        guard zoomSpan > 0 else { return }
        let centre = max(zoomSpan / 2, (config.mark + config.space) / 2)
        zoom = zoom_new(rxSampleRate, centre, zoomSpan)
    }

    private func rebuildDeep() {
        deep.map { deep_free($0) }
        deep = nil
        deepGeneration += 1
        deepState = .off
        guard config.deepOn else { return }
        if let error = DeepWeights.load() {
            deepState = .unavailable(error)
        } else if abs(config.baud - 45.45) > 3 || abs(config.shift - 170) > 15 {
            deepState = .unsupportedMode
        } else if let new = deep_new(rxSampleRate, config.mark, config.space, config.reverse ? 1 : 0,
                                     config.deepLowCPU ? 2.0 : 0.5) {
            deep_set_window(new, config.deepLowCPU ? 8.0 : 6.0, 0.5)
            deep = new
            deepState = .running
        } else {
            deepState = .unavailable("deep_new")
        }
    }

    private func process(_ block: UnsafeBufferPointer<Float>) {
        guard let input = block.baseAddress, let front else { return }
        let count = Int32(block.count)
        var iq = [Float](repeating: 0, count: 8192)
        let frames = front_process(front, input, count, &iq, 4096)
        peak = max(peak, front_take_peak(front))
        if !muted {
            if let deep { deep_push(deep, input, count) }
            var out = [RttyChar](repeating: RttyChar(), count: 512)
            for (index, decoder) in decoders.enumerated() {
                let n = rtty_process_ex(decoder, iq, frames, &out, 512)
                append(out[..<Int(n)], to: index)
            }
        }
        for sample in block {
            xy[xyHead] = (markFilter.run(sample), spaceFilter.run(sample), referenceFilter.run(sample))
            xyHead = (xyHead + 1) % Self.xyCount
        }
        if let zoom, zoom_feed(zoom, input, count) != 0 {
            var n: Int32 = 0
            var f0 = 0.0, df = 0.0
            if let bins = zoom_bins(zoom, &n, &f0, &df) {
                pending.zoom = ZoomFrame(bins: Array(UnsafeBufferPointer(start: bins, count: Int(n))), f0: f0, df: df)
            }
        }
        if spectrum_feed(spectrum, input, count) != 0, let bins = spectrum_bins(spectrum) {
            pending.spectrum = Array(UnsafeBufferPointer(start: bins, count: Int(SPEC_N) / 2))
        }
    }

    private func append(_ chars: ArraySlice<RttyChar>, to index: Int) {
        guard pending.chars[index].count < Self.ringLimit else { return }
        pending.chars[index].append(contentsOf: chars)
    }

    // MARK: - decoder C

    private func deepLoop() {
        defer { deepDone.signal() }
        var window = [Float](repeating: 0, count: 12 * Int(DEEP_RATE))
        var out = [RttyChar](repeating: RttyChar(), count: 1024)
        while true {
            var start: Int64 = 0
            var index: UInt32 = 0
            let job: (generation: Int, length: Int32)? = lock.withLock {
                guard !stopped, let deep, deep_take(deep, &window, &start, &index) != 0 else { return nil }
                return (deepGeneration, deep_window_len(deep))
            }
            if lock.withLock({ stopped }) { return }
            guard let job else {
                Thread.sleep(forTimeInterval: 0.05)
                continue
            }
            // The network runs outside the lock; the result is dropped if the chain was rebuilt meanwhile.
            guard let tokens = deep_infer(window, job.length, start, index) else { continue }
            lock.withLock {
                if let deep, job.generation == deepGeneration {
                    let n = deep_merge(deep, start, tokens, 0, &out, 1024)
                    append(out[..<Int(n)], to: 2)
                }
            }
            deep_tokens_free(tokens)
        }
    }
}

/// Cascaded RBJ band-pass biquads (the XY scope's filters).
struct BandPass {
    private var b0 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    private var z1 = [0.0, 0.0], z2 = [0.0, 0.0]
    private var sections = 1

    mutating func set(_ centre: Double, bandwidth: Double, sections: Int) {
        self.sections = sections
        let w0 = 2 * Double.pi * centre / rxSampleRate
        let alpha = sin(w0) / (2 * centre / bandwidth)
        let a0 = 1 + alpha
        b0 = alpha / a0
        b2 = -alpha / a0
        a1 = -2 * cos(w0) / a0
        a2 = (1 - alpha) / a0
        z1 = [0, 0]
        z2 = [0, 0]
    }

    mutating func run(_ x: Float) -> Float {
        var v = Double(x)
        for k in 0 ..< sections {
            let y = b0 * v + z1[k]
            z1[k] = -a1 * y + z2[k]
            z2[k] = b2 * v - a2 * y
            v = y
        }
        return Float(v)
    }
}

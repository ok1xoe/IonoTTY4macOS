import CIonoTTY
import Foundation

/// AFSK transmit: text → Baudot → tones. `render` is called by the audio output, everything else by the UI.
public final class Transmitter: @unchecked Sendable {
    private let lock = NSLock()
    private let baudot: OpaquePointer
    private var afsk: OpaquePointer?
    private var endRequested = false
    private var echo: [UInt8] = []
    private var finished = true

    public init() {
        baudot = rtx_new(Int32(TX_USOS_MMTTY))
    }

    deinit {
        afsk.map { afsk_free($0) }
        rtx_free(baudot)
    }

    /// Starts a transmission: the lead tone, then what is queued, mark idle until `finishWhenEmpty`.
    public func start(config: DecoderConfig, sampleRate: Double, level: Double) {
        lock.withLock {
            afsk.map { afsk_free($0) }
            var p = AfskParams()
            p.rate = sampleRate
            p.mark = config.reverse ? config.space : config.mark
            p.space = config.reverse ? config.mark : config.space
            p.baud = config.baud
            p.stop_bits = 1.5
            p.lead_s = 0.15
            p.tail_s = 0.05
            p.amp = max(0.01, min(1, level))
            afsk = afsk_new(&p)
            rtx_begin(baudot)
            endRequested = false
            finished = false
            echo = []
            afsk_start(afsk)
        }
    }

    /// Queues text (what ITA2 cannot say is dropped).
    public func queue(_ text: String) {
        lock.withLock {
            for scalar in text.uppercased().unicodeScalars where scalar.isASCII {
                _ = rtx_put(baudot, Int32(scalar.value))
            }
        }
    }

    /// Back to receive once the queued text is out.
    public func finishWhenEmpty(_ finish: Bool = true) {
        lock.withLock { endRequested = finish }
    }

    /// Stops at once.
    public func abort() {
        lock.withLock {
            rtx_clear(baudot)
            afsk.map { afsk_abort($0) }
            endRequested = true
        }
    }

    public var isFinished: Bool { lock.withLock { finished } }

    /// Characters that have gone out since the last call.
    public func takeEcho() -> [UInt8] {
        lock.withLock {
            defer { echo = [] }
            return echo
        }
    }

    /// Fills the buffer (silence after the end).
    public func render(_ out: UnsafeMutableBufferPointer<Float>) {
        guard let base = out.baseAddress else { return }
        base.update(repeating: 0, count: out.count)
        lock.withLock {
            guard !finished, let afsk else { return }
            var sent = [CChar](repeating: 0, count: 64)
            var n: Int32 = 0
            if afsk_render(afsk, baudot, endRequested ? 1 : 0, base, Int32(out.count), &sent, &n, 64) == 0 {
                finished = true
            }
            echo.append(contentsOf: sent.prefix(Int(n)).map(UInt8.init(bitPattern:)))
        }
    }
}

/// The message keys' macros: `{MYCALL}`, `{CALL}` (the call picked in the window).
public enum Macros {
    public static func expand(_ text: String, myCall: String, call: String) -> String {
        text.replacingOccurrences(of: "{MYCALL}", with: myCall, options: .caseInsensitive)
            .replacingOccurrences(of: "{CALL}", with: call, options: .caseInsensitive)
    }
}

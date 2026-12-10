import CIonoTTY
import Foundation

/// The tuning the decoders and the transmitter share. Defaults as `win/main.c`.
public struct DecoderConfig: Codable, Equatable, Sendable {
    public var mark: Double = 2125
    public var space: Double = 2295
    public var baud: Double = 45.45
    public var afc = true
    public var reverse = false
    public var uos = true
    /// Decoder C (DeepRTTY) runs. It reads 45.45 Bd / 170 Hz only.
    public var deepOn = true
    /// 6-s windows every 0.5 s (about 1.5 s late) or 8-s windows every 2 s (about 4 s late).
    public var deepLowCPU = false

    public init() {}

    public var shift: Double { abs(space - mark) }
}

public enum DeepState: Equatable, Sendable {
    case off, running
    /// Not 45.45 Bd / 170 Hz.
    case unsupportedMode
    case unavailable(String)
}

/// One decoder pane.
public enum DecoderID: Int, CaseIterable, Sendable, Codable {
    case a = 0, b = 1, c = 2

    public var title: String {
        switch self {
        case .a: "A: ML"
        case .b: "B: ATC + Bayes"
        case .c: "C: DeepRTTY"
        }
    }
}

/// A decoded character with its confidence (0…255).
public struct DecodedChar: Equatable, Sendable {
    public var ascii: UInt8
    public var confidence: UInt8

    public init(ascii: UInt8, confidence: UInt8 = 255) {
        self.ascii = ascii
        self.confidence = confidence
    }
}

/// The decoded character of the C core, for the application.
public typealias RttyChar = CIonoTTY.RttyChar

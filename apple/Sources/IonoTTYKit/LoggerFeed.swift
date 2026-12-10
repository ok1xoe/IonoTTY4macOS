import Foundation

/// Which decoder's text goes to the logger.
public enum LoggerSource: Int, CaseIterable, Sendable, Codable {
    case a, b, c, aPlusC, bPlusC

    public var title: String {
        switch self {
        case .a: "A"
        case .b: "B"
        case .c: "C"
        case .aPlusC: "A + C"
        case .bPlusC: "B + C"
        }
    }

    /// The decoder whose characters go out as they come. C that cannot run is replaced by A.
    public func live(deepRunning: Bool) -> DecoderID {
        switch self {
        case .a, .aPlusC: .a
        case .b, .bPlusC: .b
        case .c: deepRunning ? .c : .a
        }
    }

    public var mixesC: Bool { self == .aPlusC || self == .bPlusC }
}

/// The text for the logger: the live decoder, and with "A+C"/"B+C" C's finished words on lines of their own put
/// between the live text's words (`mix_c` of `win/main.c`). Time is passed in, so the rules are testable.
public struct LoggerFeed: Sendable {
    private var buffer: [UInt8] = []
    private var cTime: TimeInterval = 0
    private var liveTime: TimeInterval = 0
    private var last = UInt8(ascii: "\n")
    private var lastWasC = false

    public init() {}

    private static func isBreak(_ c: UInt8) -> Bool { c == 13 || c == 10 }

    /// Text of the live decoder.
    public mutating func live(_ chars: [UInt8], mixing: Bool, now: TimeInterval) -> [UInt8] {
        var out: [UInt8] = []
        for c in chars {
            if mixing, lastWasC, !Self.isBreak(last) { out += [13, 10] }
            lastWasC = false
            out.append(c)
            last = c
            liveTime = now
        }
        return out
    }

    /// Characters of C waiting to be put in (mixing modes only).
    public mutating func addC(_ chars: [UInt8], now: TimeInterval) {
        guard !chars.isEmpty else { return }
        buffer.append(contentsOf: chars.prefix(max(0, 511 - buffer.count)))
        cTime = now
    }

    public mutating func flushC(mixing: Bool, now: TimeInterval) -> [UInt8] {
        guard mixing else {
            buffer = []
            return []
        }
        guard !buffer.isEmpty else { return [] }
        let quiet = now - liveTime > 1
        guard quiet || last == 32 || Self.isBreak(last) else { return [] }
        var out: [UInt8] = []
        if quiet {
            for c in buffer {
                if c == 10, last == 13 { last = c; continue }
                if Self.isBreak(c) { out += [13, 10]; last = 10; continue }
                if c == 32, last == 32 || last == 10 { continue }
                if !lastWasC, !Self.isBreak(last) { out += [13, 10] }
                lastWasC = true
                out.append(c)
                last = c
            }
            buffer = []
            return out
        }
        var send = (buffer.lastIndex { $0 == 32 || Self.isBreak($0) }).map { $0 + 1 } ?? 0
        if send == 0, now - cTime >= 1.2 { send = buffer.count }
        guard send > 0 else { return [] }
        var line: [UInt8] = []
        for c in buffer[..<send] {
            let c: UInt8 = Self.isBreak(c) ? 32 : c
            if c == 32, line.isEmpty || line.last == 32 { continue }
            line.append(c)
        }
        while line.last == 32 { line.removeLast() }
        buffer.removeFirst(send)
        guard !line.isEmpty else { return [] }
        if !Self.isBreak(last) { out += [13, 10] }
        out += line + [13, 10]
        last = 10
        lastWasC = false
        return out
    }
}

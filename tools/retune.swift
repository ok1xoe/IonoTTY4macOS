// retune.swift: follows the strongest 170 Hz tone pair of an off-air recording (USB: mark is the higher tone) and
// moves it to mark 2125 / space 2295, so that decoders with fixed tuning can be compared on it.
//   swiftc -O tools/retune.swift -o /tmp/retune && /tmp/retune in.wav out.wav     (16 bit mono 11025 Hz WAV)
// GPL-3.0-or-later.
import Foundation
let args = CommandLine.arguments
let data = try Data(contentsOf: URL(fileURLWithPath: args[1]))
var off = 12
while String(decoding: data[off..<off+4], as: UTF8.self) != "data" {
    off += 8 + data[off+4..<off+8].reversed().reduce(0) { $0 << 8 | Int($1) }
}
off += 8
let x: [Float] = data[off...].withUnsafeBytes { raw in (0..<raw.count/2).map { Float(raw.loadUnaligned(fromByteOffset: $0*2, as: Int16.self)) / 32768 } }
let fs = 11025.0, win = 4096, hop = 2756   // 0.25 s
let lo = 250.0, step = 5.0
let freqs = stride(from: lo, through: 1800, by: step).map { $0 }
var frames: [[Double]] = []
var i = 0
while i < x.count {
    var w = [Double](repeating: 0, count: win)
    for k in 0..<win where i + k - win/2 >= 0 && i + k - win/2 < x.count { w[k] = Double(x[i+k-win/2]) * (0.5 - 0.5*cos(2 * .pi * Double(k)/Double(win))) }
    frames.append(freqs.map { f in
        let c = 2 * cos(2 * .pi * f / fs); var a = 0.0, b = 0.0
        for v in w { let s = v + c*a - b; b = a; a = s }
        return a*a + b*b - c*a*b
    })
    i += hop
}
let half = Int(85/step)
// per frame: the best pair centre and its strength (both tones must be there)
var best: [(c: Double, p: Double)] = frames.map { p in
    var bc = 0.0, bp = 0.0
    for k in half..<(freqs.count-half) where freqs[k] >= 350 && freqs[k] <= 1500 {
        let s = (p[k-half] * p[k+half]).squareRoot()
        if s > bp { bp = s; bc = freqs[k] }
    }
    return (bc, bp)
}
let strong = best.map(\.p).sorted()[Int(Double(best.count) * 0.75)]
// a new tuning counts when it is strong and stays within 20 Hz for 1.5 s
var tune = [Double](repeating: 0, count: best.count)
var current = 635.0, f = 0
while f < best.count {
    if best[f].p > strong * 0.25 {
        let c = best[f].c
        var g = f, hits = 0
        while g < min(best.count, f + 6) { if best[g].p > strong * 0.2, abs(best[g].c - c) <= 20 { hits += 1 }; g += 1 }
        if hits >= 5 { current = abs(c - current) < 40 ? current * 0.7 + c * 0.3 : c }
    }
    tune[f] = current; f += 1
}
// SSB mirror-shift with a 511 tap Hilbert transformer: out = 2210 + centre - in
let m = 255
let h: [Float] = (-m...m).map { n in n % 2 == 0 ? 0 : Float(2 / (.pi * Double(n)) * (0.54 + 0.46 * cos(.pi * Double(n) / Double(m)))) }
var out = [Int16](repeating: 0, count: x.count)
var phase = 0.0
var q = [Float](repeating: 0, count: x.count)
x.withUnsafeBufferPointer { xp in h.withUnsafeBufferPointer { hp in
    for n in 0..<x.count {
        var acc: Float = 0
        var k = -m
        while k <= m { let j = n - k; if j >= 0 && j < xp.count { acc += hp[k+m] * xp[j] }; k += 2 }
        q[n] = acc
    }
}}
for n in 0..<x.count {
    let c = tune[min(tune.count-1, (n + hop/2) / hop)]
    phase += 2 * .pi * (2210 + c) / fs; if phase > 2 * .pi { phase -= 2 * .pi }
    let v = Double(x[n]) * cos(phase) + Double(q[n]) * sin(phase)
    out[n] = Int16(max(-32767, min(32767, v * 30000)))
}
var wav = Data("RIFF".utf8)
func le32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { wav.append(contentsOf: $0) } }
func le16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { wav.append(contentsOf: $0) } }
le32(36 + out.count*2); wav.append(contentsOf: "WAVEfmt ".utf8); le32(16); le16(1); le16(1); le32(11025); le32(22050); le16(2); le16(16)
wav.append(contentsOf: "data".utf8); le32(out.count*2); out.withUnsafeBytes { wav.append(contentsOf: $0) }
try wav.write(to: URL(fileURLWithPath: args[2]))
var last = 0.0
for (k, t) in tune.enumerated() where abs(t - last) > 30 { print(String(format: "%7.1f s  %4.0f Hz", Double(k) * 0.25, t)); last = t }
